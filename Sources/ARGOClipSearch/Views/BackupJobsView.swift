import ClipSearchCore
import SwiftUI

struct BackupJobsView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        NavigationSplitView {
            BackupJobsSidebar(store: store)
        } detail: {
            BackupJobDetailView(store: store)
        }
        .navigationTitle("Backup Jobs")
    }
}

private struct BackupJobsSidebar: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    store.createBackupJobInteractive()
                } label: {
                    Label("New", systemImage: "plus")
                }

                Button {
                    store.createBackupJobFromCurrentComparison()
                } label: {
                    Label("From Compare", systemImage: "arrow.left.arrow.right")
                }
                .disabled(store.compareSourceRoot == nil || store.compareBackupRoot == nil)

                Spacer()

                if store.isRefreshingBackupJobs {
                    ProgressView()
                        .controlSize(.small)
                }

                Button {
                    store.refreshBackupJobs()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh jobs")
            }
            .padding(10)

            Divider()

            if store.backupJobs.isEmpty {
                ContentUnavailableView {
                    Label("No Backup Jobs", systemImage: "externaldrive.badge.plus")
                } description: {
                    Text("Create reusable source/backup pairs for projects you maintain often.")
                }
                .padding()
            } else {
                List(selection: $store.selectedBackupJobID) {
                    ForEach(store.backupJobs) { job in
                        BackupJobRow(job: job)
                            .tag(job.id)
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(minWidth: 300, idealWidth: 340)
    }
}

private struct BackupJobRow: View {
    let job: BackupJob

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: iconName)
                .foregroundStyle(color)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 3) {
                Text(job.name)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(job.healthBand.rawValue)
                        .foregroundStyle(color)
                    if let lastRun = job.lastRun {
                        Text("Health \(Int(lastRun.healthScore))%")
                        if lastRun.conflicts > 0 {
                            Text("\(lastRun.conflicts) conflicts")
                                .foregroundStyle(.red)
                        }
                    } else {
                        Text("Never run")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Text(job.sourceRoot)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.vertical, 3)
    }

    private var iconName: String {
        switch job.healthBand {
        case .healthy:
            return "checkmark.circle"
        case .attention:
            return "exclamationmark.triangle"
        case .critical:
            return "xmark.octagon"
        case .notRun:
            return "circle"
        }
    }

    private var color: Color {
        switch job.healthBand {
        case .healthy:
            return .green
        case .attention:
            return .orange
        case .critical:
            return .red
        case .notRun:
            return .secondary
        }
    }
}

private struct BackupJobDetailView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        if let job = store.selectedBackupJob {
            VStack(spacing: 0) {
                BackupJobToolbar(store: store, job: job)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        BackupJobSummaryCards(store: store, job: job)
                        BackupJobPaths(store: store, job: job)
                        BackupJobLastRun(job: job)
                        BackupJobAnalyticsHistory(store: store, job: job)
                        BackupJobCurrentComparison(store: store, job: job)
                        BackupJobDatabaseInfo(store: store)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } else {
            ContentUnavailableView {
                Label("Select a Backup Job", systemImage: "externaldrive.badge.checkmark")
            } description: {
                Text("Jobs turn repeated backup maintenance into one-click compare, copy, and conflict review.")
            } actions: {
                Button("New Backup Job") {
                    store.createBackupJobInteractive()
                }
            }
        }
    }
}

private struct BackupJobToolbar: View {
    @ObservedObject var store: ScannerStore
    let job: BackupJob

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(job.name)
                    .font(.headline)
                if let message = store.backupJobsStatusMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                store.runBackupJob(job)
            } label: {
                Label("Run Compare", systemImage: "play")
            }
            .disabled(store.isComparing || store.isUpdatingBackup)

            Button {
                store.copySelectedBackupJobSafeItems()
            } label: {
                Label("Copy Safe", systemImage: "doc.on.doc")
            }
            .disabled(store.selectedJobSafeBackupUpdateItems.isEmpty || store.isComparing || store.isUpdatingBackup)

            Button {
                store.isConflictResolverPresented = true
            } label: {
                Label("Resolve", systemImage: "exclamationmark.triangle")
            }
            .disabled(!store.currentComparisonMatchesSelectedJob || store.conflictItems.isEmpty)

            Menu {
                Button("Load in Backup Compare") {
                    store.loadBackupJobIntoCompare(job)
                }
                Button("Export Jobs CSV") {
                    store.exportBackupJobsCSV()
                }
                Button("Reveal Jobs Database") {
                    store.revealBackupJobsDatabase()
                }
                Divider()
                Button("Rename") {
                    store.renameBackupJob(job)
                }
                Button(role: .destructive) {
                    store.deleteBackupJob(job)
                } label: {
                    Text("Delete")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.button)

            if store.isComparing && store.runningBackupJobID == job.id {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .sheet(isPresented: $store.isConflictResolverPresented) {
            ConflictResolverView(store: store)
                .frame(minWidth: 880, minHeight: 520)
        }
    }
}

private struct BackupJobSummaryCards: View {
    @ObservedObject var store: ScannerStore
    let job: BackupJob

    var body: some View {
        LazyVGrid(columns: [
            GridItem(.adaptive(minimum: 170), spacing: 10, alignment: .leading)
        ], spacing: 10) {
            JobMetricCard(
                title: "Job State",
                value: job.healthBand.rawValue,
                detail: job.lastError ?? lastRunText(job),
                color: color(for: job.healthBand)
            )

            JobMetricCard(
                title: "Health",
                value: job.lastRun.map { "\(Int($0.healthScore))%" } ?? "-",
                detail: "Last successful compare",
                color: scoreColor(job.lastRun?.healthScore)
            )

            JobMetricCard(
                title: "Safe Pending",
                value: "\(job.pendingSafeItems)",
                detail: job.lastRun.map { ByteCountFormatter.clipSearch.string(fromByteCount: $0.bytesToUpdate) } ?? "No run yet",
                color: job.pendingSafeItems > 0 ? .orange : .secondary
            )

            JobMetricCard(
                title: "Conflicts",
                value: job.lastRun.map { "\($0.conflicts)" } ?? "-",
                detail: "Manual resolver only",
                color: (job.lastRun?.conflicts ?? 0) > 0 ? .red : .secondary
            )

            JobMetricCard(
                title: "Warnings",
                value: job.lastRun.map { "\($0.warnings)" } ?? "-",
                detail: "Scan/root warnings",
                color: (job.lastRun?.warnings ?? 0) > 0 ? .orange : .secondary
            )

            JobMetricCard(
                title: "Current Compare",
                value: store.currentComparisonMatchesSelectedJob ? "\(store.comparisonItems.count)" : "-",
                detail: store.currentComparisonMatchesSelectedJob ? "Loaded rows" : "Run this job to load",
                color: store.currentComparisonMatchesSelectedJob ? .primary : .secondary
            )
        }
    }

    private func lastRunText(_ job: BackupJob) -> String {
        guard let lastRun = job.lastRun else { return "No compare run yet" }
        return DateFormatter.clipSearch.string(from: lastRun.ranAt)
    }

    private func color(for band: BackupJobHealthBand) -> Color {
        switch band {
        case .healthy:
            return .green
        case .attention:
            return .orange
        case .critical:
            return .red
        case .notRun:
            return .secondary
        }
    }

    private func scoreColor(_ score: Double?) -> Color {
        guard let score else { return .secondary }
        if score >= 98 { return .green }
        if score >= 85 { return .orange }
        return .red
    }
}

private struct JobMetricCard: View {
    let title: String
    let value: String
    let detail: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3)
                .bold()
                .foregroundStyle(color)
                .monospacedDigit()
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct BackupJobPaths: View {
    @ObservedObject var store: ScannerStore
    let job: BackupJob

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Folders", systemImage: "folder")

            PathRow(
                title: "Source",
                path: job.sourceRoot,
                systemImage: "externaldrive.fill"
            ) {
                store.revealBackupJobRoot(job, preferSource: true)
            }

            PathRow(
                title: "Backup",
                path: job.backupRoot,
                systemImage: "externaldrive.badge.checkmark"
            ) {
                store.revealBackupJobRoot(job, preferSource: false)
            }
        }
    }
}

private struct PathRow: View {
    let title: String
    let path: String
    let systemImage: String
    let reveal: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Label(title, systemImage: systemImage)
                .frame(width: 90, alignment: .leading)
            Text(path)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .lineLimit(2)
                .truncationMode(.middle)
            Spacer()
            Button("Reveal", action: reveal)
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct BackupJobLastRun: View {
    let job: BackupJob

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Last Run", systemImage: "clock")

            if let lastRun = job.lastRun {
                LazyVGrid(columns: [
                    GridItem(.adaptive(minimum: 160), spacing: 10, alignment: .leading)
                ], spacing: 8) {
                    SmallRunStat(title: "Ran", value: DateFormatter.clipSearch.string(from: lastRun.ranAt))
                    SmallRunStat(title: "Source Files", value: "\(lastRun.sourceFiles)")
                    SmallRunStat(title: "Backup Files", value: "\(lastRun.backupFiles)")
                    SmallRunStat(title: "Verified", value: "\(lastRun.verified)")
                    SmallRunStat(title: "Safe Copy", value: "\(lastRun.safeToCopy)")
                    SmallRunStat(title: "Safe Refresh", value: "\(lastRun.safeToRefresh)")
                    SmallRunStat(title: "Manual Review", value: "\(lastRun.manualReview)")
                    SmallRunStat(title: "Bytes Pending", value: ByteCountFormatter.clipSearch.string(fromByteCount: lastRun.bytesToUpdate))
                }
            } else {
                EmptyJobLine(text: "This job has not been compared yet.")
            }
        }
    }
}

private struct BackupJobAnalyticsHistory: View {
    @ObservedObject var store: ScannerStore
    let job: BackupJob

    private var history: WorkspaceJobHistory {
        store.backupJobHistory(for: job)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Analytics History", systemImage: "chart.xyaxis.line")

            if history.points.isEmpty {
                EmptyJobLine(text: "No analytics snapshots match this job yet. Run Compare once to attach history.")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    BackupJobHistorySummary(history: history)

                    VStack(spacing: 6) {
                        ForEach(history.points.prefix(8)) { point in
                            BackupJobHistoryRow(point: point)
                        }
                    }
                }
            }
        }
    }
}

private struct BackupJobHistorySummary: View {
    let history: WorkspaceJobHistory

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            TrendBadge(trend: history.trend)

            if let latest = history.latest {
                SmallRunStat(title: "Snapshots", value: "\(history.points.count)")
                SmallRunStat(title: "Latest Health", value: "\(Int(latest.healthScore))%")
                SmallRunStat(title: "Pending", value: ByteCountFormatter.clipSearch.string(fromByteCount: latest.bytesToUpdate))
                SmallRunStat(title: "Conflicts", value: "\(latest.conflicts)")
                SmallRunStat(title: "Persistent", value: "\(history.persistentConflictRuns)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TrendBadge: View {
    let trend: WorkspaceJobTrend

    var body: some View {
        Label(trend.rawValue, systemImage: systemImage)
            .font(.caption)
            .bold()
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }

    private var color: Color {
        switch trend {
        case .improving:
            return .green
        case .needsCopy:
            return .orange
        case .worse, .persistentConflicts:
            return .red
        case .stable, .noHistory:
            return .secondary
        }
    }

    private var systemImage: String {
        switch trend {
        case .noHistory:
            return "clock.badge.questionmark"
        case .improving:
            return "arrow.up.right.circle"
        case .stable:
            return "equal.circle"
        case .worse:
            return "arrow.down.right.circle"
        case .needsCopy:
            return "externaldrive.badge.plus"
        case .persistentConflicts:
            return "exclamationmark.triangle"
        }
    }
}

private struct BackupJobHistoryRow: View {
    let point: WorkspaceJobHistoryPoint

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DateFormatter.clipSearch.string(from: point.date))
                    .font(.caption)
                    .bold()
                Text(point.sourceRoot)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(minWidth: 180, maxWidth: .infinity, alignment: .leading)

            HistoryPill(title: "Health", value: "\(Int(point.healthScore))%", color: point.healthScore >= 98 ? .green : .orange)
            HistoryPill(title: "Safe", value: "\(point.safeItems)", color: point.safeItems > 0 ? .blue : .secondary)
            HistoryPill(title: "Conflicts", value: "\(point.conflicts)", color: point.conflicts > 0 ? .red : .secondary)
            HistoryPill(title: "Pending", value: ByteCountFormatter.clipSearch.string(fromByteCount: point.bytesToUpdate), color: point.bytesToUpdate > 0 ? .orange : .secondary)
            HistoryPill(title: "Warnings", value: "\(point.warnings)", color: point.warnings > 0 ? .orange : .secondary)
            if point.occurrenceCount > 1 {
                HistoryPill(title: "Seen", value: "x\(point.occurrenceCount)", color: .secondary)
            }
        }
        .padding(10)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct HistoryPill: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption)
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(minWidth: 62, alignment: .trailing)
    }
}

private struct BackupJobCurrentComparison: View {
    @ObservedObject var store: ScannerStore
    let job: BackupJob

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Loaded Comparison", systemImage: "arrow.left.arrow.right")

            if store.isUpdatingBackup, let progress = store.backupUpdateProgress {
                VStack(alignment: .leading, spacing: 5) {
                    ProgressView(value: progress.fractionCompleted)
                    HStack {
                        Text("\(progress.completedItems) of \(progress.totalItems) files")
                        Text(ByteCountFormatter.clipSearch.string(fromByteCount: progress.completedBytes))
                        Text("of")
                            .foregroundStyle(.secondary)
                        Text(ByteCountFormatter.clipSearch.string(fromByteCount: progress.totalBytes))
                        Spacer()
                        Text("\(Int(progress.fractionCompleted * 100))%")
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    if let current = progress.currentRelativePath {
                        Text(current)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(12)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if store.currentComparisonMatchesSelectedJob, let summary = store.comparisonSummary {
                HStack(spacing: 14) {
                    Text("\(summary.items) compared")
                    Text("\(summary.safeToCopy) copy")
                        .foregroundStyle(.blue)
                    Text("\(summary.safeToRefresh) refresh")
                        .foregroundStyle(.orange)
                    Text("\(summary.conflicts) conflicts")
                        .foregroundStyle(summary.conflicts > 0 ? Color.red : Color.secondary)
                    Text("Health \(Int(summary.healthScore))%")
                        .foregroundStyle(summary.healthScore >= 98 ? Color.green : Color.orange)
                    Spacer()
                    Text(ByteCountFormatter.clipSearch.string(fromByteCount: summary.bytesToUpdate))
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
                .padding(12)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                if !store.comparisonWarnings.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(store.comparisonWarnings.prefix(5)) { warning in
                            Text("\(warning.side.rawValue): \(warning.message)")
                                .font(.caption)
                                .foregroundStyle(warning.severity == .error ? Color.red : Color.orange)
                                .lineLimit(1)
                        }
                    }
                    .padding(12)
                    .background(.thinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            } else {
                EmptyJobLine(text: "Run this job to load its current comparison and enable Copy Safe / Resolve.")
            }
        }
    }
}

private struct BackupJobDatabaseInfo: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Database", systemImage: "cylinder.split.1x2")
            if let url = store.backupJobsDatabaseURL {
                Text(url.path)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
        }
    }
}

private struct SmallRunStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption)
                .monospacedDigit()
                .lineLimit(1)
        }
        .padding(10)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct SectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.title3)
            .bold()
    }
}

private struct EmptyJobLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
