import AppKit
import ClipSearchCore
import Foundation
import UniformTypeIdentifiers

@MainActor
final class ScannerStore: ObservableObject {
    @Published private(set) var records: [MediaRecord] = []
    @Published private(set) var summary: ScanSummary?
    @Published private(set) var selectedRoots: [URL] = []
    @Published private(set) var isScanning = false
    @Published var selectedRecordID: MediaRecord.ID?
    @Published var searchText = ""
    @Published var enabledKinds = Set(MediaKind.allCases)
    @Published var showOnlyAvidManaged = false
    @Published var showOnlyOrphanCandidates = false
    @Published var errorMessage: String?
    @Published private(set) var compareSourceRoot: URL?
    @Published private(set) var compareBackupRoot: URL?
    @Published private(set) var comparisonItems: [BackupComparisonItem] = []
    @Published private(set) var comparisonSummary: BackupComparisonSummary?
    @Published private(set) var comparisonWarnings: [BackupScanWarning] = []
    @Published private(set) var isComparing = false
    @Published private(set) var isUpdatingBackup = false
    @Published private(set) var backupUpdateProgress: BackupUpdateProgress?
    @Published private(set) var backupUpdateResult: BackupUpdateResult?
    @Published private(set) var backupPreflightResult: BackupPreflightResult?
    @Published var enabledComparisonStatuses = Set(BackupComparisonStatus.allCases)
    @Published var enabledFileFamilies = Set(BackupFileFamily.allCases)
    @Published var checksumVerificationMode: ChecksumVerificationMode = .sizeOnly
    @Published var isConflictResolverPresented = false
    @Published var comparisonSearchText = ""
    @Published private(set) var workspaceAnalysisReport: WorkspaceAnalysisReport = .empty
    @Published private(set) var analyticsDatabaseURL: URL?
    @Published private(set) var analyticsStatusMessage: String?
    @Published private(set) var isRefreshingWorkspaceAnalysis = false
    @Published private(set) var backupJobs: [BackupJob] = []
    @Published var selectedBackupJobID: BackupJob.ID?
    @Published private(set) var backupJobsDatabaseURL: URL?
    @Published private(set) var backupJobsStatusMessage: String?
    @Published private(set) var isRefreshingBackupJobs = false
    @Published private(set) var runningBackupJobID: BackupJob.ID?

    private let analyticsDatabase: WorkspaceAnalyticsDatabase?
    private let backupJobsDatabase: BackupJobsDatabase?

    init() {
        do {
            let database = try WorkspaceAnalyticsDatabase.makeDefault()
            analyticsDatabase = database
            analyticsDatabaseURL = database.databaseURL
            workspaceAnalysisReport = (try? database.loadReport()) ?? WorkspaceAnalysisReport.make(
                snapshots: [],
                databaseURL: database.databaseURL
            )
        } catch {
            analyticsDatabase = nil
            analyticsStatusMessage = "Analytics database unavailable: \(error.localizedDescription)"
        }

        do {
            let database = try BackupJobsDatabase.makeDefault()
            backupJobsDatabase = database
            backupJobsDatabaseURL = database.databaseURL
            backupJobs = (try? database.loadJobs()) ?? []
            selectedBackupJobID = backupJobs.first?.id
        } catch {
            backupJobsDatabase = nil
            backupJobsStatusMessage = "Backup jobs database unavailable: \(error.localizedDescription)"
        }
    }

    var filteredRecords: [MediaRecord] {
        records.filter { record in
            guard enabledKinds.contains(record.kind) else { return false }
            if showOnlyAvidManaged && !record.flags.contains(.managedAvidMedia) {
                return false
            }
            if showOnlyOrphanCandidates && !record.flags.contains(.orphanCandidate) {
                return false
            }
            guard !searchText.isEmpty else { return true }
            return record.fileName.localizedCaseInsensitiveContains(searchText) ||
                record.path.localizedCaseInsensitiveContains(searchText) ||
                record.kind.rawValue.localizedCaseInsensitiveContains(searchText)
        }
    }

    var selectedRecord: MediaRecord? {
        guard let selectedRecordID else { return nil }
        return records.first { $0.id == selectedRecordID }
    }

    var filteredComparisonItems: [BackupComparisonItem] {
        comparisonItems.filter { item in
            guard enabledComparisonStatuses.contains(item.status) else { return false }
            let family = BackupFileFamily.infer(
                relativePath: item.relativePath,
                absolutePath: item.source?.path ?? item.backup?.path
            )
            guard enabledFileFamilies.contains(family) else { return false }
            guard !comparisonSearchText.isEmpty else { return true }
            return item.relativePath.localizedCaseInsensitiveContains(comparisonSearchText) ||
                item.status.rawValue.localizedCaseInsensitiveContains(comparisonSearchText) ||
                (item.source?.path.localizedCaseInsensitiveContains(comparisonSearchText) ?? false) ||
                (item.backup?.path.localizedCaseInsensitiveContains(comparisonSearchText) ?? false)
        }
    }

    var safeBackupUpdateItems: [BackupComparisonItem] {
        comparisonItems.filter { $0.status.needsBackupUpdate }
    }

    var conflictItems: [BackupComparisonItem] {
        comparisonItems.filter { $0.safetyClass == .conflict }
    }

    var selectedBackupJob: BackupJob? {
        guard let selectedBackupJobID else { return nil }
        return backupJobs.first { $0.id == selectedBackupJobID }
    }

    var currentComparisonMatchesSelectedJob: Bool {
        guard let selectedBackupJob, let comparisonSummary else { return false }
        return job(selectedBackupJob, matches: comparisonSummary)
    }

    var selectedJobSafeBackupUpdateItems: [BackupComparisonItem] {
        currentComparisonMatchesSelectedJob ? safeBackupUpdateItems : []
    }

    func backupJobHistory(for job: BackupJob) -> WorkspaceJobHistory {
        workspaceAnalysisReport.jobHistory(for: job)
    }

    func selectAndScanFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Scan"
        panel.message = "Choose one or more volumes or folders containing Avid MediaFiles, OMFI MediaFiles, AMA Management, bins, or MXF media."

        guard panel.runModal() == .OK else { return }
        scan(roots: panel.urls)
    }

    func scan(roots: [URL]) {
        isScanning = true
        errorMessage = nil
        selectedRoots = roots
        selectedRecordID = nil

        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try AvidMediaScanner().scan(roots: roots)
                }.value
                records = result.records
                summary = result.summary
                if let first = result.records.first {
                    selectedRecordID = first.id
                }
                recordInventoryAnalytics(roots: roots, records: result.records, summary: result.summary)
            } catch {
                records = []
                summary = nil
                errorMessage = error.localizedDescription
            }
            isScanning = false
        }
    }

    func exportCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "argo-clip-search.csv"
        panel.message = "Export the current filtered table as CSV."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let csv = CSVExporter.makeCSV(records: filteredRecords)
            try csv.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revealInFinder(_ record: MediaRecord) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: record.path)])
    }

    func selectCompareSourceFolder() {
        selectCompareFolder(title: "Choose Source MXF Folder", prompt: "Use as Source") { [weak self] url in
            self?.compareSourceRoot = url
        }
    }

    func selectCompareBackupFolder() {
        selectCompareFolder(title: "Choose Backup MXF Folder", prompt: "Use as Backup") { [weak self] url in
            self?.compareBackupRoot = url
        }
    }

    func runBackupComparison(clearUpdateResult: Bool = true) {
        guard let compareSourceRoot, let compareBackupRoot else {
            errorMessage = "Choose both source and backup folders before comparing."
            return
        }

        isComparing = true
        errorMessage = nil
        comparisonItems = []
        comparisonSummary = nil
        comparisonWarnings = []
        if clearUpdateResult {
            backupUpdateResult = nil
            backupPreflightResult = nil
        }
        let activeBackupJobRunID = runningBackupJobID

        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try BackupComparator().compare(sourceRoot: compareSourceRoot, backupRoot: compareBackupRoot)
                }.value
                comparisonItems = result.items
                comparisonSummary = result.summary
                comparisonWarnings = result.warnings
                recordBackupComparisonAnalytics(
                    summary: result.summary,
                    items: result.items,
                    warnings: result.warnings,
                    preferredJobID: activeBackupJobRunID
                )
                recordBackupJobRunIfMatching(
                    summary: result.summary,
                    warningCount: result.warnings.count,
                    preferredJobID: activeBackupJobRunID
                )
            } catch {
                errorMessage = error.localizedDescription
                if let activeBackupJobRunID {
                    recordBackupJobError(jobID: activeBackupJobRunID, message: error.localizedDescription)
                }
            }
            isComparing = false
            if runningBackupJobID == activeBackupJobRunID {
                runningBackupJobID = nil
            }
        }
    }

    func exportBackupComparisonCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "argo-backup-compare.csv"
        panel.message = "Export the current filtered backup comparison as CSV."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let csv = CSVExporter.makeBackupComparisonCSV(items: filteredComparisonItems)
            try csv.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func copySafeBackupItems() {
        guard let comparisonSummary else {
            errorMessage = "Run a backup comparison before copying."
            return
        }

        let items = safeBackupUpdateItems
        guard !items.isEmpty else {
            errorMessage = "There are no safe items to copy. Conflicts and manual-review items are intentionally skipped."
            return
        }

        backupUpdateProgress = BackupUpdateProgress(
            completedItems: 0,
            totalItems: items.count,
            completedBytes: 0,
            totalBytes: items.reduce(Int64(0)) { $0 + ($1.source?.sizeBytes ?? 0) },
            currentRelativePath: items.first?.relativePath
        )
        let backupRoot = URL(fileURLWithPath: comparisonSummary.backupRoot, isDirectory: true)
        let requiredBytes = items.reduce(Int64(0)) { $0 + ($1.source?.sizeBytes ?? 0) }

        do {
            let preflight = try BackupPreflight().evaluate(backupRoot: backupRoot, requiredBytes: requiredBytes)
            backupPreflightResult = preflight
            guard preflight.hasEnoughSpace else {
                showMessage(
                    title: "Not Enough Free Space",
                    message: "Required: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.requiredBytes))\nAvailable: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.availableBytes))\nSafety margin: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.safetyMarginBytes))"
                )
                backupUpdateProgress = nil
                return
            }

            guard confirmDryRun(items: items, preflight: preflight) else {
                backupUpdateProgress = nil
                return
            }
        } catch {
            errorMessage = error.localizedDescription
            backupUpdateProgress = nil
            return
        }

        isUpdatingBackup = true
        errorMessage = nil
        backupUpdateResult = nil
        let verificationMode = checksumVerificationMode

        Task {
            let progressHandler: @Sendable (BackupUpdateProgress) -> Void = { [weak self] progress in
                Task { @MainActor in
                    self?.backupUpdateProgress = progress
                }
            }
            let result = await Task.detached(priority: .userInitiated) {
                BackupUpdater().updateSafeItems(
                    items: items,
                    backupRoot: backupRoot,
                    verificationMode: verificationMode,
                    progressHandler: progressHandler
                )
            }.value
            backupUpdateResult = result
            isUpdatingBackup = false
            backupUpdateProgress = nil
            runBackupComparison(clearUpdateResult: false)
        }
    }

    func exportBackupUpdateCSV() {
        guard let backupUpdateResult else {
            errorMessage = "No backup update result to export."
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "argo-backup-update-log.csv"
        panel.message = "Export the last backup copy/update log as CSV."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let csv = CSVExporter.makeBackupUpdateCSV(results: backupUpdateResult.results)
            try csv.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func resumeInterruptedCopy() {
        copySafeBackupItems()
    }

    func refreshWorkspaceAnalysis() {
        guard let analyticsDatabase else {
            analyticsStatusMessage = "Analytics database is not available."
            workspaceAnalysisReport = .empty
            return
        }

        isRefreshingWorkspaceAnalysis = true
        analyticsStatusMessage = "Loading analytics database..."

        Task {
            do {
                let report = try await Task.detached(priority: .utility) {
                    try analyticsDatabase.loadReport()
                }.value
                workspaceAnalysisReport = report
                analyticsStatusMessage = "Analytics loaded: \(report.snapshots.count) snapshot\(report.snapshots.count == 1 ? "" : "s")."
            } catch {
                analyticsStatusMessage = "Analytics load failed: \(error.localizedDescription)"
            }
            isRefreshingWorkspaceAnalysis = false
        }
    }

    func exportWorkspaceAnalysisCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "argo-workspace-analysis.csv"
        panel.message = "Export the analytics database summary, warnings, recommendations, and history as CSV."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let csv = CSVExporter.makeWorkspaceAnalysisCSV(report: workspaceAnalysisReport)
            try csv.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearWorkspaceAnalytics() {
        guard confirmClearAnalyticsDatabase() else { return }
        guard let analyticsDatabase else {
            analyticsStatusMessage = "Analytics database is not available."
            return
        }

        isRefreshingWorkspaceAnalysis = true
        analyticsStatusMessage = "Clearing analytics database..."

        Task {
            do {
                let report = try await Task.detached(priority: .utility) {
                    try analyticsDatabase.clear()
                }.value
                workspaceAnalysisReport = report
                analyticsStatusMessage = "Analytics database cleared."
            } catch {
                analyticsStatusMessage = "Analytics clear failed: \(error.localizedDescription)"
            }
            isRefreshingWorkspaceAnalysis = false
        }
    }

    func compactWorkspaceAnalytics() {
        guard confirmCompactAnalyticsDatabase() else { return }
        guard let analyticsDatabase else {
            analyticsStatusMessage = "Analytics database is not available."
            return
        }

        isRefreshingWorkspaceAnalysis = true
        analyticsStatusMessage = "Compacting analytics database..."

        Task {
            do {
                let outcome = try await Task.detached(priority: .utility) {
                    try analyticsDatabase.compactWithBackup()
                }.value
                workspaceAnalysisReport = outcome.report
                analyticsStatusMessage = """
                Compacted analytics: \(outcome.result.snapshotsBefore) to \(outcome.result.snapshotsAfter) snapshots, \
                \(ByteCountFormatter.clipSearch.string(fromByteCount: outcome.result.beforeBytes)) to \
                \(ByteCountFormatter.clipSearch.string(fromByteCount: outcome.result.afterBytes)). Backup: \(outcome.result.backupURL.lastPathComponent)
                """
            } catch {
                analyticsStatusMessage = "Analytics compact failed: \(error.localizedDescription)"
            }
            isRefreshingWorkspaceAnalysis = false
        }
    }

    func revealAnalyticsDatabase() {
        guard let analyticsDatabaseURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([analyticsDatabaseURL])
    }

    func refreshBackupJobs() {
        guard let backupJobsDatabase else {
            backupJobsStatusMessage = "Backup jobs database is not available."
            return
        }

        isRefreshingBackupJobs = true
        backupJobsStatusMessage = "Loading backup jobs..."

        Task {
            do {
                let jobs = try await Task.detached(priority: .utility) {
                    try backupJobsDatabase.loadJobs()
                }.value
                backupJobs = jobs
                if selectedBackupJobID == nil || !jobs.contains(where: { $0.id == selectedBackupJobID }) {
                    selectedBackupJobID = jobs.first?.id
                }
                backupJobsStatusMessage = "Loaded \(jobs.count) backup job\(jobs.count == 1 ? "" : "s")."
            } catch {
                backupJobsStatusMessage = "Backup jobs load failed: \(error.localizedDescription)"
            }
            isRefreshingBackupJobs = false
        }
    }

    func createBackupJobInteractive() {
        guard let source = chooseFolder(
            title: "Choose Job Source Folder",
            prompt: "Use as Source",
            message: "Choose the current Avid MediaFiles/MXF folder or project folder for this backup job."
        ) else {
            return
        }

        guard let backup = chooseFolder(
            title: "Choose Job Backup Folder",
            prompt: "Use as Backup",
            message: "Choose the matching backup folder for this job."
        ) else {
            return
        }

        let defaultName = makeDefaultBackupJobName(sourceRoot: source, backupRoot: backup)
        guard let name = promptForBackupJobName(
            title: "New Backup Job",
            message: "Name this reusable source/backup pair.",
            defaultName: defaultName
        ) else {
            return
        }

        saveBackupJob(name: name, sourceRoot: source, backupRoot: backup)
    }

    func createBackupJobFromCurrentComparison() {
        guard let compareSourceRoot, let compareBackupRoot else {
            errorMessage = "Choose source and backup folders before saving a backup job."
            return
        }

        let defaultName = makeDefaultBackupJobName(sourceRoot: compareSourceRoot, backupRoot: compareBackupRoot)
        guard let name = promptForBackupJobName(
            title: "Save Backup Job",
            message: "Save the current source/backup pair as a reusable job.",
            defaultName: defaultName
        ) else {
            return
        }

        saveBackupJob(name: name, sourceRoot: compareSourceRoot, backupRoot: compareBackupRoot)
    }

    func renameBackupJob(_ job: BackupJob) {
        guard let name = promptForBackupJobName(
            title: "Rename Backup Job",
            message: "Update the job name. Source and backup roots are unchanged.",
            defaultName: job.name
        ) else {
            return
        }
        persistBackupJob(job.renamed(name))
    }

    func deleteBackupJob(_ job: BackupJob) {
        guard confirmDeleteBackupJob(job) else { return }
        guard let backupJobsDatabase else {
            backupJobsStatusMessage = "Backup jobs database is not available."
            return
        }

        do {
            backupJobs = try backupJobsDatabase.delete(id: job.id)
            if selectedBackupJobID == job.id {
                selectedBackupJobID = backupJobs.first?.id
            }
            backupJobsStatusMessage = "Deleted backup job: \(job.name)."
        } catch {
            backupJobsStatusMessage = "Backup job delete failed: \(error.localizedDescription)"
        }
    }

    func loadBackupJobIntoCompare(_ job: BackupJob) {
        selectedBackupJobID = job.id
        compareSourceRoot = URL(fileURLWithPath: job.sourceRoot, isDirectory: true)
        compareBackupRoot = URL(fileURLWithPath: job.backupRoot, isDirectory: true)
        backupJobsStatusMessage = "Loaded job into Backup Compare: \(job.name)."
    }

    func runSelectedBackupJob() {
        guard let selectedBackupJob else {
            errorMessage = "Select a backup job before running."
            return
        }
        runBackupJob(selectedBackupJob)
    }

    func runBackupJob(_ job: BackupJob) {
        selectedBackupJobID = job.id
        compareSourceRoot = URL(fileURLWithPath: job.sourceRoot, isDirectory: true)
        compareBackupRoot = URL(fileURLWithPath: job.backupRoot, isDirectory: true)
        runningBackupJobID = job.id
        backupJobsStatusMessage = "Running backup job: \(job.name)."
        runBackupComparison()
    }

    func copySelectedBackupJobSafeItems() {
        guard currentComparisonMatchesSelectedJob else {
            errorMessage = "Run this backup job before copying. The current comparison does not match the selected job."
            return
        }
        copySafeBackupItems()
    }

    func revealBackupJobRoot(_ job: BackupJob, preferSource: Bool) {
        let path = preferSource ? job.sourceRoot : job.backupRoot
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    func exportBackupJobsCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "argo-backup-jobs.csv"
        panel.message = "Export backup job definitions and last run status as CSV."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let csv = CSVExporter.makeBackupJobsCSV(jobs: backupJobs)
            try csv.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revealBackupJobsDatabase() {
        guard let backupJobsDatabaseURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([backupJobsDatabaseURL])
    }

    /// Resolves conflicts by overwriting the backup with the source. Destructive:
    /// requires two explicit confirmations and a passing free-space preflight.
    /// `items` defaults to every conflict; pass a single item to resolve one row.
    func overwriteConflictsWithSource(_ items: [BackupComparisonItem]? = nil) {
        guard let comparisonSummary else {
            errorMessage = "Run a backup comparison before resolving conflicts."
            return
        }

        let targets = (items ?? conflictItems).filter { $0.source != nil }
        guard !targets.isEmpty else {
            errorMessage = "No conflict has a source file to copy from."
            return
        }

        let requiredBytes = targets.reduce(Int64(0)) { $0 + ($1.source?.sizeBytes ?? 0) }
        let backupRoot = URL(fileURLWithPath: comparisonSummary.backupRoot, isDirectory: true)

        // First confirmation: spell out the destructive nature.
        guard confirmOverwrite(count: targets.count, bytes: requiredBytes, stage: .first) else { return }

        do {
            let preflight = try BackupPreflight().evaluate(backupRoot: backupRoot, requiredBytes: requiredBytes)
            backupPreflightResult = preflight
            guard preflight.hasEnoughSpace else {
                showMessage(
                    title: "Not Enough Free Space",
                    message: "Required: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.requiredBytes))\nAvailable: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.availableBytes))\nSafety margin: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.safetyMarginBytes))"
                )
                return
            }
        } catch {
            errorMessage = error.localizedDescription
            return
        }

        // Second confirmation: final go/no-go right before writing.
        guard confirmOverwrite(count: targets.count, bytes: requiredBytes, stage: .second) else { return }

        isConflictResolverPresented = false
        isUpdatingBackup = true
        errorMessage = nil
        backupUpdateResult = nil
        let verificationMode = checksumVerificationMode
        backupUpdateProgress = BackupUpdateProgress(
            completedItems: 0,
            totalItems: targets.count,
            completedBytes: 0,
            totalBytes: requiredBytes,
            currentRelativePath: targets.first?.relativePath
        )

        Task {
            let progressHandler: @Sendable (BackupUpdateProgress) -> Void = { [weak self] progress in
                Task { @MainActor in
                    self?.backupUpdateProgress = progress
                }
            }
            let result = await Task.detached(priority: .userInitiated) {
                BackupUpdater().overwriteItems(
                    items: targets,
                    backupRoot: backupRoot,
                    verificationMode: verificationMode,
                    progressHandler: progressHandler
                )
            }.value
            backupUpdateResult = result
            isUpdatingBackup = false
            backupUpdateProgress = nil
            runBackupComparison(clearUpdateResult: false)
        }
    }

    func revealComparisonItem(_ item: BackupComparisonItem, preferSource: Bool) {
        let path = preferSource ? item.source?.path : item.backup?.path
        guard let path else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    private func confirmDryRun(items: [BackupComparisonItem], preflight: BackupPreflightResult) -> Bool {
        let copyCount = items.filter { $0.status == .missingInBackup }.count
        let refreshCount = items.filter { $0.status == .sourceNewer }.count
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Dry Run: Copy Safe Items?"
        alert.informativeText = """
        Copy missing files: \(copyCount)
        Refresh stale files: \(refreshCount)
        Conflicts skipped: \(conflictItems.count)
        Files deleted: 0
        Required: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.requiredBytes))
        Available: \(ByteCountFormatter.clipSearch.string(fromByteCount: preflight.availableBytes))
        Verification: \(checksumVerificationMode.rawValue)
        """
        alert.addButton(withTitle: "Copy")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private enum OverwriteConfirmStage { case first, second }

    private func recordInventoryAnalytics(roots: [URL], records: [MediaRecord], summary: ScanSummary) {
        guard let analyticsDatabase else { return }
        analyticsStatusMessage = "Saving inventory analytics..."

        Task {
            do {
                let report = try await Task.detached(priority: .utility) {
                    try analyticsDatabase.recordInventoryScan(
                        roots: roots,
                        records: records,
                        summary: summary
                    )
                }.value
                workspaceAnalysisReport = report
                analyticsStatusMessage = "Inventory analytics saved."
            } catch {
                analyticsStatusMessage = "Analytics save failed: \(error.localizedDescription)"
            }
        }
    }

    private func recordBackupComparisonAnalytics(
        summary: BackupComparisonSummary,
        items: [BackupComparisonItem],
        warnings: [BackupScanWarning],
        preferredJobID: BackupJob.ID? = nil
    ) {
        guard let analyticsDatabase else { return }
        analyticsStatusMessage = "Saving backup comparison analytics..."
        let analyticsJob = matchingBackupJob(for: summary, preferredJobID: preferredJobID)

        Task {
            do {
                let report = try await Task.detached(priority: .utility) {
                    try analyticsDatabase.recordBackupComparison(
                        summary: summary,
                        items: items,
                        warnings: warnings,
                        backupJobID: analyticsJob?.id,
                        backupJobName: analyticsJob?.name,
                        backupJobSignature: analyticsJob?.analyticsSignature
                    )
                }.value
                workspaceAnalysisReport = report
                analyticsStatusMessage = "Backup comparison analytics saved."
            } catch {
                analyticsStatusMessage = "Analytics save failed: \(error.localizedDescription)"
            }
        }
    }

    private func saveBackupJob(name: String, sourceRoot: URL, backupRoot: URL) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            errorMessage = "Backup job name cannot be empty."
            return
        }

        let sourcePath = sourceRoot.standardizedFileURL.path
        let backupPath = backupRoot.standardizedFileURL.path
        if sourcePath == backupPath {
            errorMessage = "Source and backup roots cannot be the same folder."
            return
        }

        if let existing = backupJobs.first(where: {
            normalizedPath($0.sourceRoot) == normalizedPath(sourcePath) &&
                normalizedPath($0.backupRoot) == normalizedPath(backupPath)
        }) {
            persistBackupJob(existing.renamed(cleanName))
            return
        }

        persistBackupJob(BackupJob(name: cleanName, sourceRoot: sourcePath, backupRoot: backupPath))
    }

    private func persistBackupJob(_ job: BackupJob) {
        guard let backupJobsDatabase else {
            backupJobsStatusMessage = "Backup jobs database is not available."
            return
        }

        do {
            backupJobs = try backupJobsDatabase.upsert(job)
            selectedBackupJobID = job.id
            backupJobsStatusMessage = "Saved backup job: \(job.name)."
        } catch {
            backupJobsStatusMessage = "Backup job save failed: \(error.localizedDescription)"
        }
    }

    private func recordBackupJobRunIfMatching(
        summary: BackupComparisonSummary,
        warningCount: Int,
        preferredJobID: BackupJob.ID? = nil
    ) {
        guard let backupJobsDatabase else { return }
        let jobID = preferredJobID ?? backupJobs.first(where: { job($0, matches: summary) })?.id
        guard let jobID else { return }

        Task {
            do {
                let jobs = try await Task.detached(priority: .utility) {
                    try backupJobsDatabase.recordRun(
                        jobID: jobID,
                        summary: summary,
                        warningCount: warningCount
                    )
                }.value
                backupJobs = jobs
                selectedBackupJobID = jobID
                if let job = jobs.first(where: { $0.id == jobID }) {
                    backupJobsStatusMessage = "Updated backup job status: \(job.name)."
                }
            } catch {
                backupJobsStatusMessage = "Backup job status update failed: \(error.localizedDescription)"
            }
        }
    }

    private func matchingBackupJob(
        for summary: BackupComparisonSummary,
        preferredJobID: BackupJob.ID?
    ) -> BackupJob? {
        if let preferredJobID,
           let preferred = backupJobs.first(where: { $0.id == preferredJobID }) {
            return preferred
        }
        return backupJobs.first { job($0, matches: summary) }
    }

    private func recordBackupJobError(jobID: BackupJob.ID, message: String) {
        guard let backupJobsDatabase else { return }

        Task {
            do {
                let jobs = try await Task.detached(priority: .utility) {
                    try backupJobsDatabase.recordError(jobID: jobID, message: message)
                }.value
                backupJobs = jobs
                selectedBackupJobID = jobID
                backupJobsStatusMessage = "Backup job failed: \(message)"
            } catch {
                backupJobsStatusMessage = "Backup job error update failed: \(error.localizedDescription)"
            }
        }
    }

    private func job(_ job: BackupJob, matches summary: BackupComparisonSummary) -> Bool {
        let sourceCandidates = [
            summary.selectedSourceRoot,
            summary.sourceRoot
        ].map(normalizedPath)
        let backupCandidates = [
            summary.selectedBackupRoot,
            summary.backupRoot
        ].map(normalizedPath)

        return sourceCandidates.contains(normalizedPath(job.sourceRoot)) &&
            backupCandidates.contains(normalizedPath(job.backupRoot))
    }

    private func normalizedPath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    private func makeDefaultBackupJobName(sourceRoot: URL, backupRoot: URL) -> String {
        let sourceName = sourceRoot.lastPathComponent.isEmpty ? sourceRoot.deletingLastPathComponent().lastPathComponent : sourceRoot.lastPathComponent
        let backupName = backupRoot.lastPathComponent.isEmpty ? backupRoot.deletingLastPathComponent().lastPathComponent : backupRoot.lastPathComponent
        if sourceName == backupName {
            return sourceName
        }
        return "\(sourceName) to \(backupName)"
    }

    private func promptForBackupJobName(title: String, message: String, defaultName: String) -> String? {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")

        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 420, height: 24))
        textField.stringValue = defaultName
        textField.lineBreakMode = .byTruncatingMiddle
        alert.accessoryView = textField

        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = textField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    private func confirmDeleteBackupJob(_ job: BackupJob) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Delete Backup Job?"
        alert.informativeText = "Delete \"\(job.name)\" from the job list. This does not delete media, backups, analytics snapshots, or copy logs."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func confirmOverwrite(count: Int, bytes: Int64, stage: OverwriteConfirmStage) -> Bool {
        let sizeText = ByteCountFormatter.clipSearch.string(fromByteCount: bytes)
        let alert = NSAlert()
        alert.alertStyle = .critical
        switch stage {
        case .first:
            alert.messageText = "Overwrite \(count) backup file\(count == 1 ? "" : "s") with the source?"
            alert.informativeText = """
            This REPLACES the backup copy with the source for each conflict \
            (size mismatch / backup-newer). The current backup content is lost.
            Total to copy: \(sizeText)

            This cannot be undone. You will be asked to confirm once more.
            """
            alert.addButton(withTitle: "Continue…")
            alert.addButton(withTitle: "Cancel")
        case .second:
            alert.messageText = "Final confirmation"
            alert.informativeText = "Overwrite \(count) backup file\(count == 1 ? "" : "s") (\(sizeText)) now? The backup versions will be permanently replaced."
            alert.addButton(withTitle: "Overwrite Now")
            alert.addButton(withTitle: "Cancel")
        }
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func confirmClearAnalyticsDatabase() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Clear Analytics Database?"
        alert.informativeText = "This deletes stored scan and backup-comparison history used by Workspace Analysis. It does not touch Avid media or backup files."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func confirmCompactAnalyticsDatabase() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Compact Analytics Database?"
        alert.informativeText = """
        ARGO MDVx will first make a backup of workspace-analytics.json, then rewrite the analytics database as a lighter file: duplicated snapshots are merged, raw records/comparison rows are moved out of the main JSON, and the file is saved without pretty-printing.

        This does not touch Avid media or backup files.
        """
        alert.addButton(withTitle: "Compact")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func showMessage(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func selectCompareFolder(title: String, prompt: String, completion: (URL) -> Void) {
        guard let url = chooseFolder(
            title: title,
            prompt: prompt,
            message: "Choose a matching MXF folder, numbered media folder, or project backup folder. The comparison uses relative paths below the selected folder."
        ) else {
            return
        }
        completion(url)
    }

    private func chooseFolder(title: String, prompt: String, message: String) -> URL? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = prompt
        panel.message = message

        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url
    }
}
