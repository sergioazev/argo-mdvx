import Foundation

public enum WorkspaceAnalyticsSnapshotKind: String, CaseIterable, Codable, Sendable {
    case inventory = "Inventory Scan"
    case backupComparison = "Backup Comparison"
}

public struct WorkspaceMetric: Identifiable, Codable, Hashable, Sendable {
    public let label: String
    public let count: Int
    public let bytes: Int64

    public var id: String { label }

    public init(label: String, count: Int, bytes: Int64) {
        self.label = label
        self.count = count
        self.bytes = bytes
    }
}

public struct WorkspaceFolderStat: Identifiable, Codable, Hashable, Sendable {
    public let folder: String
    public let count: Int
    public let bytes: Int64

    public var id: String { folder }

    public init(folder: String, count: Int, bytes: Int64) {
        self.folder = folder
        self.count = count
        self.bytes = bytes
    }
}

public struct WorkspaceDuplicateCandidate: Identifiable, Codable, Hashable, Sendable {
    public let fileName: String
    public let sizeBytes: Int64
    public let paths: [String]

    public var id: String { "\(fileName)::\(sizeBytes)" }

    public init(fileName: String, sizeBytes: Int64, paths: [String]) {
        self.fileName = fileName
        self.sizeBytes = sizeBytes
        self.paths = paths
    }
}

public struct WorkspacePathStat: Identifiable, Codable, Hashable, Sendable {
    public let path: String
    public let fileName: String
    public let kind: String
    public let bytes: Int64

    public var id: String { path }

    public init(path: String, fileName: String, kind: String, bytes: Int64) {
        self.path = path
        self.fileName = fileName
        self.kind = kind
        self.bytes = bytes
    }
}

public struct WorkspaceComparisonRiskItem: Identifiable, Codable, Hashable, Sendable {
    public let relativePath: String
    public let status: BackupComparisonStatus
    public let safetyClass: BackupSafetyClass
    public let sourcePath: String?
    public let backupPath: String?
    public let sourceBytes: Int64?
    public let backupBytes: Int64?

    public var id: String { "\(status.rawValue)::\(relativePath)" }

    public init(
        relativePath: String,
        status: BackupComparisonStatus,
        safetyClass: BackupSafetyClass,
        sourcePath: String?,
        backupPath: String?,
        sourceBytes: Int64?,
        backupBytes: Int64?
    ) {
        self.relativePath = relativePath
        self.status = status
        self.safetyClass = safetyClass
        self.sourcePath = sourcePath
        self.backupPath = backupPath
        self.sourceBytes = sourceBytes
        self.backupBytes = backupBytes
    }
}

public struct WorkspaceWarningDigest: Identifiable, Hashable, Sendable {
    public let snapshotID: UUID
    public let date: Date
    public let side: BackupSide
    public let severity: BackupScanWarningSeverity
    public let message: String
    public let path: String?

    public var id: String {
        "\(snapshotID.uuidString)::\(side.rawValue)::\(severity.rawValue)::\(path ?? "")::\(message)"
    }

    public init(
        snapshotID: UUID,
        date: Date,
        side: BackupSide,
        severity: BackupScanWarningSeverity,
        message: String,
        path: String?
    ) {
        self.snapshotID = snapshotID
        self.date = date
        self.side = side
        self.severity = severity
        self.message = message
        self.path = path
    }
}

public struct WorkspaceGrowthPoint: Identifiable, Hashable, Sendable {
    public let snapshotID: UUID
    public let date: Date
    public let rootSummary: String
    public let fileCount: Int
    public let bytes: Int64

    public var id: UUID { snapshotID }

    public init(snapshotID: UUID, date: Date, rootSummary: String, fileCount: Int, bytes: Int64) {
        self.snapshotID = snapshotID
        self.date = date
        self.rootSummary = rootSummary
        self.fileCount = fileCount
        self.bytes = bytes
    }
}

public struct WorkspaceHealthPoint: Identifiable, Hashable, Sendable {
    public let snapshotID: UUID
    public let date: Date
    public let sourceRoot: String
    public let backupRoot: String
    public let healthScore: Double
    public let conflicts: Int
    public let bytesToUpdate: Int64

    public var id: UUID { snapshotID }

    public init(
        snapshotID: UUID,
        date: Date,
        sourceRoot: String,
        backupRoot: String,
        healthScore: Double,
        conflicts: Int,
        bytesToUpdate: Int64
    ) {
        self.snapshotID = snapshotID
        self.date = date
        self.sourceRoot = sourceRoot
        self.backupRoot = backupRoot
        self.healthScore = healthScore
        self.conflicts = conflicts
        self.bytesToUpdate = bytesToUpdate
    }
}

public enum WorkspaceJobTrend: String, Codable, Sendable {
    case noHistory = "No History"
    case improving = "Improving"
    case stable = "Stable"
    case worse = "Worse"
    case needsCopy = "Needs Copy"
    case persistentConflicts = "Persistent Conflicts"
}

public struct WorkspaceJobHistoryPoint: Identifiable, Hashable, Sendable {
    public let snapshotID: UUID
    public let date: Date
    public let jobID: UUID?
    public let jobName: String?
    public let jobSignature: String
    public let sourceRoot: String
    public let backupRoot: String
    public let healthScore: Double
    public let safeToCopy: Int
    public let safeToRefresh: Int
    public let conflicts: Int
    public let manualReview: Int
    public let verified: Int
    public let warnings: Int
    public let bytesToUpdate: Int64
    public let occurrenceCount: Int

    public var id: UUID { snapshotID }

    public var safeItems: Int {
        safeToCopy + safeToRefresh
    }

    public init(
        snapshotID: UUID,
        date: Date,
        jobID: UUID?,
        jobName: String?,
        jobSignature: String,
        sourceRoot: String,
        backupRoot: String,
        healthScore: Double,
        safeToCopy: Int,
        safeToRefresh: Int,
        conflicts: Int,
        manualReview: Int,
        verified: Int,
        warnings: Int,
        bytesToUpdate: Int64,
        occurrenceCount: Int
    ) {
        self.snapshotID = snapshotID
        self.date = date
        self.jobID = jobID
        self.jobName = jobName
        self.jobSignature = jobSignature
        self.sourceRoot = sourceRoot
        self.backupRoot = backupRoot
        self.healthScore = healthScore
        self.safeToCopy = safeToCopy
        self.safeToRefresh = safeToRefresh
        self.conflicts = conflicts
        self.manualReview = manualReview
        self.verified = verified
        self.warnings = warnings
        self.bytesToUpdate = bytesToUpdate
        self.occurrenceCount = occurrenceCount
    }
}

public struct WorkspaceJobHistory: Sendable {
    public let jobID: BackupJob.ID
    public let jobName: String
    public let points: [WorkspaceJobHistoryPoint]
    public let trend: WorkspaceJobTrend
    public let persistentConflictRuns: Int

    public var latest: WorkspaceJobHistoryPoint? {
        points.first
    }

    public init(
        jobID: BackupJob.ID,
        jobName: String,
        points: [WorkspaceJobHistoryPoint],
        trend: WorkspaceJobTrend,
        persistentConflictRuns: Int
    ) {
        self.jobID = jobID
        self.jobName = jobName
        self.points = points
        self.trend = trend
        self.persistentConflictRuns = persistentConflictRuns
    }
}

public struct WorkspaceRecommendation: Identifiable, Hashable, Sendable {
    public enum Severity: String, Codable, Sendable {
        case info = "Info"
        case warning = "Warning"
        case critical = "Critical"
    }

    public let title: String
    public let detail: String
    public let severity: Severity

    public var id: String { "\(severity.rawValue)::\(title)::\(detail)" }

    public init(title: String, detail: String, severity: Severity) {
        self.title = title
        self.detail = detail
        self.severity = severity
    }
}

public struct WorkspaceMediaDigest: Codable, Hashable, Sendable {
    public let scannedFiles: Int
    public let fileCount: Int
    public let totalBytes: Int64
    public let startedAt: Date?
    public let finishedAt: Date?
    public let earliestModifiedAt: Date?
    public let latestModifiedAt: Date?
    public let kindBreakdown: [WorkspaceMetric]
    public let locationBreakdown: [WorkspaceMetric]
    public let familyBreakdown: [WorkspaceMetric]
    public let managedFiles: Int
    public let orphanCandidates: Int
    public let databaseFiles: Int
    public let binFiles: Int
    public let amaFiles: Int
    public let zeroByteMXFFiles: Int

    public init(
        scannedFiles: Int,
        fileCount: Int,
        totalBytes: Int64,
        startedAt: Date?,
        finishedAt: Date?,
        earliestModifiedAt: Date?,
        latestModifiedAt: Date?,
        kindBreakdown: [WorkspaceMetric],
        locationBreakdown: [WorkspaceMetric],
        familyBreakdown: [WorkspaceMetric],
        managedFiles: Int,
        orphanCandidates: Int,
        databaseFiles: Int,
        binFiles: Int,
        amaFiles: Int,
        zeroByteMXFFiles: Int
    ) {
        self.scannedFiles = scannedFiles
        self.fileCount = fileCount
        self.totalBytes = totalBytes
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.earliestModifiedAt = earliestModifiedAt
        self.latestModifiedAt = latestModifiedAt
        self.kindBreakdown = kindBreakdown
        self.locationBreakdown = locationBreakdown
        self.familyBreakdown = familyBreakdown
        self.managedFiles = managedFiles
        self.orphanCandidates = orphanCandidates
        self.databaseFiles = databaseFiles
        self.binFiles = binFiles
        self.amaFiles = amaFiles
        self.zeroByteMXFFiles = zeroByteMXFFiles
    }

    public static func make(records: [MediaRecord], summary: ScanSummary) -> WorkspaceMediaDigest {
        let modifiedDates = records.compactMap(\.modifiedAt)
        return WorkspaceMediaDigest(
            scannedFiles: summary.scannedFiles,
            fileCount: records.count,
            totalBytes: records.reduce(Int64(0)) { $0 + $1.sizeBytes },
            startedAt: summary.startedAt,
            finishedAt: summary.finishedAt,
            earliestModifiedAt: modifiedDates.min(),
            latestModifiedAt: modifiedDates.max(),
            kindBreakdown: makeMetrics(records: records, key: { $0.kind.rawValue }),
            locationBreakdown: makeMetrics(records: records, key: { $0.avidLocation.rawValue }),
            familyBreakdown: makeMetrics(records: records, key: {
                BackupFileFamily.infer(relativePath: $0.path, absolutePath: $0.path).rawValue
            }),
            managedFiles: records.filter { $0.flags.contains(.managedAvidMedia) }.count,
            orphanCandidates: records.filter { $0.flags.contains(.orphanCandidate) }.count,
            databaseFiles: records.filter { $0.kind == .avidDatabase }.count,
            binFiles: records.filter { $0.kind == .avidBin || $0.kind == .aaf }.count,
            amaFiles: records.filter { $0.kind == .amaMetadata || $0.flags.contains(.amaManagement) }.count,
            zeroByteMXFFiles: records.filter { $0.kind == .mxf && $0.sizeBytes == 0 }.count
        )
    }

    public static func makeComparison(summary: BackupComparisonSummary, items: [BackupComparisonItem]) -> WorkspaceMediaDigest {
        let sourceEntries = items.compactMap(\.source)
        let modifiedDates = sourceEntries.compactMap(\.modifiedAt)
        return WorkspaceMediaDigest(
            scannedFiles: summary.sourceFiles + summary.backupFiles,
            fileCount: summary.sourceFiles,
            totalBytes: sourceEntries.reduce(Int64(0)) { $0 + $1.sizeBytes },
            startedAt: nil,
            finishedAt: nil,
            earliestModifiedAt: modifiedDates.min(),
            latestModifiedAt: modifiedDates.max(),
            kindBreakdown: [],
            locationBreakdown: [],
            familyBreakdown: makeFamilyMetrics(entries: sourceEntries),
            managedFiles: summary.sourceFiles,
            orphanCandidates: 0,
            databaseFiles: summary.sourceDatabaseFiles,
            binFiles: summary.sourceBinFiles,
            amaFiles: summary.sourceAMAItems,
            zeroByteMXFFiles: sourceEntries.filter {
                URL(fileURLWithPath: $0.path).pathExtension.lowercased() == "mxf" && $0.sizeBytes == 0
            }.count
        )
    }

    private static func makeMetrics(records: [MediaRecord], key: (MediaRecord) -> String) -> [WorkspaceMetric] {
        let grouped = Dictionary(grouping: records, by: key)
        return grouped.map { label, records in
            WorkspaceMetric(
                label: label,
                count: records.count,
                bytes: records.reduce(Int64(0)) { $0 + $1.sizeBytes }
            )
        }
        .sorted { lhs, rhs in
            if lhs.bytes == rhs.bytes { return lhs.label < rhs.label }
            return lhs.bytes > rhs.bytes
        }
    }

    private static func makeFamilyMetrics(entries: [BackupFileEntry]) -> [WorkspaceMetric] {
        let grouped = Dictionary(grouping: entries) {
            BackupFileFamily.infer(relativePath: $0.relativePath, absolutePath: $0.path).rawValue
        }
        return grouped.map { label, entries in
            WorkspaceMetric(
                label: label,
                count: entries.count,
                bytes: entries.reduce(Int64(0)) { $0 + $1.sizeBytes }
            )
        }
        .sorted { lhs, rhs in
            if lhs.bytes == rhs.bytes { return lhs.label < rhs.label }
            return lhs.bytes > rhs.bytes
        }
    }
}

public struct WorkspaceComparisonDigest: Codable, Hashable, Sendable {
    public let selectedSourceRoot: String
    public let selectedBackupRoot: String
    public let sourceRoot: String
    public let backupRoot: String
    public let sourceFiles: Int
    public let backupFiles: Int
    public let bytesToUpdate: Int64
    public let safeToCopy: Int
    public let safeToRefresh: Int
    public let conflicts: Int
    public let manualReview: Int
    public let verified: Int
    public let warningCount: Int
    public let healthScore: Double
    public let statusBreakdown: [WorkspaceMetric]
    public let safetyBreakdown: [WorkspaceMetric]

    public init(summary: BackupComparisonSummary, items: [BackupComparisonItem]) {
        self.selectedSourceRoot = summary.selectedSourceRoot
        self.selectedBackupRoot = summary.selectedBackupRoot
        self.sourceRoot = summary.sourceRoot
        self.backupRoot = summary.backupRoot
        self.sourceFiles = summary.sourceFiles
        self.backupFiles = summary.backupFiles
        self.bytesToUpdate = summary.bytesToUpdate
        self.safeToCopy = summary.safeToCopy
        self.safeToRefresh = summary.safeToRefresh
        self.conflicts = summary.conflicts
        self.manualReview = summary.manualReview
        self.verified = summary.verified
        self.warningCount = summary.warningCount
        self.healthScore = summary.healthScore
        self.statusBreakdown = Self.makeStatusMetrics(items: items)
        self.safetyBreakdown = Self.makeSafetyMetrics(items: items)
    }

    private static func makeStatusMetrics(items: [BackupComparisonItem]) -> [WorkspaceMetric] {
        BackupComparisonStatus.allCases.map { status in
            let matches = items.filter { $0.status == status }
            return WorkspaceMetric(
                label: status.rawValue,
                count: matches.count,
                bytes: matches.reduce(Int64(0)) { $0 + ($1.source?.sizeBytes ?? $1.backup?.sizeBytes ?? 0) }
            )
        }
        .filter { $0.count > 0 }
    }

    private static func makeSafetyMetrics(items: [BackupComparisonItem]) -> [WorkspaceMetric] {
        BackupSafetyClass.allCases.map { safetyClass in
            let matches = items.filter { $0.safetyClass == safetyClass }
            return WorkspaceMetric(
                label: safetyClass.rawValue,
                count: matches.count,
                bytes: matches.reduce(Int64(0)) { $0 + ($1.source?.sizeBytes ?? $1.backup?.sizeBytes ?? 0) }
            )
        }
        .filter { $0.count > 0 }
    }
}

public struct WorkspaceAnalyticsSnapshot: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let kind: WorkspaceAnalyticsSnapshotKind
    public let createdAt: Date
    public let lastSeenAt: Date
    public let occurrenceCount: Int
    public let backupJobID: UUID?
    public let backupJobName: String?
    public let backupJobSignature: String?
    public let title: String
    public let roots: [String]
    public let mediaDigest: WorkspaceMediaDigest
    public let comparisonDigest: WorkspaceComparisonDigest?
    public let largestFolders: [WorkspaceFolderStat]
    public let duplicateCandidates: [WorkspaceDuplicateCandidate]
    public let orphanCandidates: [WorkspacePathStat]
    public let comparisonRisks: [WorkspaceComparisonRiskItem]
    public let detailFileName: String?
    public let records: [MediaRecord]
    public let comparisonItems: [BackupComparisonItem]
    public let warnings: [BackupScanWarning]

    public init(
        id: UUID = UUID(),
        kind: WorkspaceAnalyticsSnapshotKind,
        createdAt: Date = Date(),
        lastSeenAt: Date? = nil,
        occurrenceCount: Int = 1,
        backupJobID: UUID? = nil,
        backupJobName: String? = nil,
        backupJobSignature: String? = nil,
        title: String,
        roots: [String],
        mediaDigest: WorkspaceMediaDigest,
        comparisonDigest: WorkspaceComparisonDigest?,
        largestFolders: [WorkspaceFolderStat] = [],
        duplicateCandidates: [WorkspaceDuplicateCandidate] = [],
        orphanCandidates: [WorkspacePathStat] = [],
        comparisonRisks: [WorkspaceComparisonRiskItem] = [],
        detailFileName: String? = nil,
        records: [MediaRecord],
        comparisonItems: [BackupComparisonItem],
        warnings: [BackupScanWarning]
    ) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.lastSeenAt = lastSeenAt ?? createdAt
        self.occurrenceCount = max(1, occurrenceCount)
        self.backupJobID = backupJobID
        self.backupJobName = backupJobName
        self.backupJobSignature = backupJobSignature
        self.title = title
        self.roots = roots
        self.mediaDigest = mediaDigest
        self.comparisonDigest = comparisonDigest
        self.largestFolders = largestFolders
        self.duplicateCandidates = duplicateCandidates
        self.orphanCandidates = orphanCandidates
        self.comparisonRisks = comparisonRisks
        self.detailFileName = detailFileName
        self.records = records
        self.comparisonItems = comparisonItems
        self.warnings = warnings
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case kind
        case createdAt
        case lastSeenAt
        case occurrenceCount
        case backupJobID
        case backupJobName
        case backupJobSignature
        case title
        case roots
        case mediaDigest
        case comparisonDigest
        case largestFolders
        case duplicateCandidates
        case orphanCandidates
        case comparisonRisks
        case detailFileName
        case records
        case comparisonItems
        case warnings
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(UUID.self, forKey: .id)
        let kind = try container.decode(WorkspaceAnalyticsSnapshotKind.self, forKey: .kind)
        let createdAt = try container.decode(Date.self, forKey: .createdAt)
        let lastSeenAt = try container.decodeIfPresent(Date.self, forKey: .lastSeenAt) ?? createdAt
        let occurrenceCount = try container.decodeIfPresent(Int.self, forKey: .occurrenceCount) ?? 1
        self.init(
            id: id,
            kind: kind,
            createdAt: createdAt,
            lastSeenAt: lastSeenAt,
            occurrenceCount: occurrenceCount,
            backupJobID: try container.decodeIfPresent(UUID.self, forKey: .backupJobID),
            backupJobName: try container.decodeIfPresent(String.self, forKey: .backupJobName),
            backupJobSignature: try container.decodeIfPresent(String.self, forKey: .backupJobSignature),
            title: try container.decode(String.self, forKey: .title),
            roots: try container.decode([String].self, forKey: .roots),
            mediaDigest: try container.decode(WorkspaceMediaDigest.self, forKey: .mediaDigest),
            comparisonDigest: try container.decodeIfPresent(WorkspaceComparisonDigest.self, forKey: .comparisonDigest),
            largestFolders: try container.decodeIfPresent([WorkspaceFolderStat].self, forKey: .largestFolders) ?? [],
            duplicateCandidates: try container.decodeIfPresent([WorkspaceDuplicateCandidate].self, forKey: .duplicateCandidates) ?? [],
            orphanCandidates: try container.decodeIfPresent([WorkspacePathStat].self, forKey: .orphanCandidates) ?? [],
            comparisonRisks: try container.decodeIfPresent([WorkspaceComparisonRiskItem].self, forKey: .comparisonRisks) ?? [],
            detailFileName: try container.decodeIfPresent(String.self, forKey: .detailFileName),
            records: try container.decodeIfPresent([MediaRecord].self, forKey: .records) ?? [],
            comparisonItems: try container.decodeIfPresent([BackupComparisonItem].self, forKey: .comparisonItems) ?? [],
            warnings: try container.decodeIfPresent([BackupScanWarning].self, forKey: .warnings) ?? []
        )
    }

    public func lightened(
        detailFileName: String?,
        largestFolders: [WorkspaceFolderStat],
        duplicateCandidates: [WorkspaceDuplicateCandidate],
        orphanCandidates: [WorkspacePathStat],
        comparisonRisks: [WorkspaceComparisonRiskItem]
    ) -> WorkspaceAnalyticsSnapshot {
        return WorkspaceAnalyticsSnapshot(
            id: id,
            kind: kind,
            createdAt: createdAt,
            lastSeenAt: lastSeenAt,
            occurrenceCount: occurrenceCount,
            backupJobID: backupJobID,
            backupJobName: backupJobName,
            backupJobSignature: backupJobSignature,
            title: title,
            roots: roots,
            mediaDigest: mediaDigest,
            comparisonDigest: comparisonDigest,
            largestFolders: largestFolders,
            duplicateCandidates: duplicateCandidates,
            orphanCandidates: orphanCandidates,
            comparisonRisks: comparisonRisks,
            detailFileName: detailFileName,
            records: [],
            comparisonItems: [],
            warnings: warnings
        )
    }

    public func mergingSeen(_ other: WorkspaceAnalyticsSnapshot) -> WorkspaceAnalyticsSnapshot {
        let preferred = other.lastSeenAt >= lastSeenAt ? other : self
        let previous = other.lastSeenAt >= lastSeenAt ? self : other
        return WorkspaceAnalyticsSnapshot(
            id: id,
            kind: kind,
            createdAt: min(createdAt, other.createdAt),
            lastSeenAt: max(lastSeenAt, other.lastSeenAt),
            occurrenceCount: occurrenceCount + other.occurrenceCount,
            backupJobID: preferred.backupJobID ?? previous.backupJobID,
            backupJobName: preferred.backupJobName ?? previous.backupJobName,
            backupJobSignature: preferred.backupJobSignature ?? previous.backupJobSignature,
            title: preferred.title,
            roots: preferred.roots,
            mediaDigest: preferred.mediaDigest,
            comparisonDigest: preferred.comparisonDigest,
            largestFolders: preferred.largestFolders.isEmpty ? previous.largestFolders : preferred.largestFolders,
            duplicateCandidates: preferred.duplicateCandidates.isEmpty ? previous.duplicateCandidates : preferred.duplicateCandidates,
            orphanCandidates: preferred.orphanCandidates.isEmpty ? previous.orphanCandidates : preferred.orphanCandidates,
            comparisonRisks: preferred.comparisonRisks.isEmpty ? previous.comparisonRisks : preferred.comparisonRisks,
            detailFileName: preferred.detailFileName ?? previous.detailFileName,
            records: [],
            comparisonItems: [],
            warnings: preferred.warnings.isEmpty ? previous.warnings : preferred.warnings
        )
    }
}

private enum WorkspaceAnalyticsSummaries {
    static func makeLargestFolders(records: [MediaRecord]) -> [WorkspaceFolderStat] {
        let grouped = Dictionary(grouping: records, by: \.folder)
        return grouped.map { folder, records in
            WorkspaceFolderStat(
                folder: folder,
                count: records.count,
                bytes: records.reduce(Int64(0)) { $0 + $1.sizeBytes }
            )
        }
        .sorted { lhs, rhs in
            if lhs.bytes == rhs.bytes { return lhs.folder.localizedStandardCompare(rhs.folder) == .orderedAscending }
            return lhs.bytes > rhs.bytes
        }
        .prefix(12)
        .map { $0 }
    }

    static func makeDuplicateCandidates(records: [MediaRecord]) -> [WorkspaceDuplicateCandidate] {
        let grouped = Dictionary(grouping: records.filter { $0.sizeBytes > 0 }) {
            "\($0.fileName.lowercased())::\($0.sizeBytes)"
        }
        return grouped.values.compactMap { records in
            guard records.count > 1, let first = records.first else { return nil }
            return WorkspaceDuplicateCandidate(
                fileName: first.fileName,
                sizeBytes: first.sizeBytes,
                paths: records.map(\.path).sorted()
            )
        }
        .sorted { lhs, rhs in
            if lhs.paths.count == rhs.paths.count { return lhs.sizeBytes > rhs.sizeBytes }
            return lhs.paths.count > rhs.paths.count
        }
        .prefix(20)
        .map { $0 }
    }

    static func makeOrphanCandidates(records: [MediaRecord]) -> [WorkspacePathStat] {
        records
            .filter { $0.flags.contains(.orphanCandidate) }
            .sorted { lhs, rhs in
                if lhs.sizeBytes == rhs.sizeBytes {
                    return lhs.path.localizedStandardCompare(rhs.path) == .orderedAscending
                }
                return lhs.sizeBytes > rhs.sizeBytes
            }
            .prefix(20)
            .map {
                WorkspacePathStat(
                    path: $0.path,
                    fileName: $0.fileName,
                    kind: $0.kind.rawValue,
                    bytes: $0.sizeBytes
                )
            }
    }

    static func makeComparisonRisks(items: [BackupComparisonItem]) -> [WorkspaceComparisonRiskItem] {
        items
            .filter { $0.safetyClass != .verified }
            .sorted { lhs, rhs in
                let lhsRank = riskRank(lhs)
                let rhsRank = riskRank(rhs)
                if lhsRank == rhsRank {
                    return lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
                }
                return lhsRank < rhsRank
            }
            .prefix(50)
            .map {
                WorkspaceComparisonRiskItem(
                    relativePath: $0.relativePath,
                    status: $0.status,
                    safetyClass: $0.safetyClass,
                    sourcePath: $0.source?.path,
                    backupPath: $0.backup?.path,
                    sourceBytes: $0.source?.sizeBytes,
                    backupBytes: $0.backup?.sizeBytes
                )
            }
    }

    private static func riskRank(_ item: BackupComparisonItem) -> Int {
        switch item.safetyClass {
        case .conflict:
            return 0
        case .safeToCopy, .safeToRefresh:
            return 1
        case .manualReview:
            return 2
        case .verified:
            return 3
        }
    }
}

public struct WorkspaceAnalysisReport: Sendable {
    public let databaseURL: URL?
    public let generatedAt: Date
    public let snapshots: [WorkspaceAnalyticsSnapshot]
    public let latestInventory: WorkspaceAnalyticsSnapshot?
    public let latestComparison: WorkspaceAnalyticsSnapshot?
    public let observedRootCount: Int
    public let latestTotalBytes: Int64
    public let latestFileCount: Int
    public let analysisScore: Double?
    public let kindBreakdown: [WorkspaceMetric]
    public let familyBreakdown: [WorkspaceMetric]
    public let locationBreakdown: [WorkspaceMetric]
    public let backupStatusBreakdown: [WorkspaceMetric]
    public let backupSafetyBreakdown: [WorkspaceMetric]
    public let largestFolders: [WorkspaceFolderStat]
    public let duplicateCandidates: [WorkspaceDuplicateCandidate]
    public let orphanCandidates: [WorkspacePathStat]
    public let recentWarnings: [WorkspaceWarningDigest]
    public let growthHistory: [WorkspaceGrowthPoint]
    public let backupHealthHistory: [WorkspaceHealthPoint]
    public let recommendations: [WorkspaceRecommendation]

    public static let empty = WorkspaceAnalysisReport(
        databaseURL: nil,
        generatedAt: Date(),
        snapshots: [],
        latestInventory: nil,
        latestComparison: nil,
        observedRootCount: 0,
        latestTotalBytes: 0,
        latestFileCount: 0,
        analysisScore: nil,
        kindBreakdown: [],
        familyBreakdown: [],
        locationBreakdown: [],
        backupStatusBreakdown: [],
        backupSafetyBreakdown: [],
        largestFolders: [],
        duplicateCandidates: [],
        orphanCandidates: [],
        recentWarnings: [],
        growthHistory: [],
        backupHealthHistory: [],
        recommendations: [
            WorkspaceRecommendation(
                title: "Scan a workspace",
                detail: "Run an inventory scan or backup comparison to seed the analytics database.",
                severity: .info
            )
        ]
    )

    public static func make(snapshots: [WorkspaceAnalyticsSnapshot], databaseURL: URL?) -> WorkspaceAnalysisReport {
        let sorted = snapshots.sorted { $0.lastSeenAt > $1.lastSeenAt }
        let latestInventory = sorted.first { $0.kind == .inventory }
        let latestComparison = sorted.first { $0.kind == .backupComparison }
        let latestRecords = latestInventory?.records ?? []
        let observedRootCount = Set(snapshots.flatMap(\.roots)).count
        let comparisonDigest = latestComparison?.comparisonDigest
        let score = makeAnalysisScore(inventory: latestInventory, comparison: comparisonDigest)
        let largestFolders = latestInventory?.largestFolders.isEmpty == false ?
            latestInventory?.largestFolders ?? [] :
            WorkspaceAnalyticsSummaries.makeLargestFolders(records: latestRecords)
        let duplicateCandidates = latestInventory?.duplicateCandidates.isEmpty == false ?
            latestInventory?.duplicateCandidates ?? [] :
            WorkspaceAnalyticsSummaries.makeDuplicateCandidates(records: latestRecords)
        let orphanCandidates = latestInventory?.orphanCandidates.isEmpty == false ?
            latestInventory?.orphanCandidates ?? [] :
            WorkspaceAnalyticsSummaries.makeOrphanCandidates(records: latestRecords)

        return WorkspaceAnalysisReport(
            databaseURL: databaseURL,
            generatedAt: Date(),
            snapshots: sorted,
            latestInventory: latestInventory,
            latestComparison: latestComparison,
            observedRootCount: observedRootCount,
            latestTotalBytes: latestInventory?.mediaDigest.totalBytes ?? latestComparison?.mediaDigest.totalBytes ?? 0,
            latestFileCount: latestInventory?.mediaDigest.fileCount ?? comparisonDigest?.sourceFiles ?? 0,
            analysisScore: score,
            kindBreakdown: latestInventory?.mediaDigest.kindBreakdown ?? [],
            familyBreakdown: latestInventory?.mediaDigest.familyBreakdown ?? latestComparison?.mediaDigest.familyBreakdown ?? [],
            locationBreakdown: latestInventory?.mediaDigest.locationBreakdown ?? [],
            backupStatusBreakdown: comparisonDigest?.statusBreakdown ?? [],
            backupSafetyBreakdown: comparisonDigest?.safetyBreakdown ?? [],
            largestFolders: largestFolders,
            duplicateCandidates: duplicateCandidates,
            orphanCandidates: orphanCandidates,
            recentWarnings: makeRecentWarnings(snapshots: sorted),
            growthHistory: makeGrowthHistory(snapshots: snapshots),
            backupHealthHistory: makeBackupHealthHistory(snapshots: snapshots),
            recommendations: makeRecommendations(
                snapshots: snapshots,
                inventory: latestInventory,
                comparison: comparisonDigest,
                duplicateCount: duplicateCandidates.count,
                orphanCount: latestInventory?.mediaDigest.orphanCandidates ?? 0
            )
        )
    }

    public func jobHistory(for job: BackupJob) -> WorkspaceJobHistory {
        let jobSignatures = job.analyticsCandidateSignatures
        let points = snapshots.compactMap { snapshot -> WorkspaceJobHistoryPoint? in
            guard snapshot.kind == .backupComparison,
                  let digest = snapshot.comparisonDigest else {
                return nil
            }

            let snapshotSignatures = Self.snapshotJobSignatures(snapshot: snapshot, digest: digest)
            let matchesByID = snapshot.backupJobID == job.id
            let matchesBySignature = !jobSignatures.isDisjoint(with: snapshotSignatures)
            guard matchesByID || matchesBySignature else { return nil }

            return WorkspaceJobHistoryPoint(
                snapshotID: snapshot.id,
                date: snapshot.lastSeenAt,
                jobID: snapshot.backupJobID,
                jobName: snapshot.backupJobName,
                jobSignature: snapshot.backupJobSignature ?? BackupJobIdentity.signature(
                    sourceRoot: digest.sourceRoot,
                    backupRoot: digest.backupRoot
                ),
                sourceRoot: digest.sourceRoot,
                backupRoot: digest.backupRoot,
                healthScore: digest.healthScore,
                safeToCopy: digest.safeToCopy,
                safeToRefresh: digest.safeToRefresh,
                conflicts: digest.conflicts,
                manualReview: digest.manualReview,
                verified: digest.verified,
                warnings: digest.warningCount,
                bytesToUpdate: digest.bytesToUpdate,
                occurrenceCount: snapshot.occurrenceCount
            )
        }
        .sorted { $0.date > $1.date }

        return WorkspaceJobHistory(
            jobID: job.id,
            jobName: job.name,
            points: points,
            trend: Self.makeJobTrend(points: points),
            persistentConflictRuns: Self.persistentConflictRuns(points: points)
        )
    }

    private static func snapshotJobSignatures(
        snapshot: WorkspaceAnalyticsSnapshot,
        digest: WorkspaceComparisonDigest
    ) -> Set<String> {
        var signatures: Set<String> = []
        if let signature = snapshot.backupJobSignature {
            signatures.insert(signature)
        }
        signatures.formUnion(BackupJobIdentity.candidateSignatures(
            sourceRoot: digest.sourceRoot,
            backupRoot: digest.backupRoot
        ))
        signatures.formUnion(BackupJobIdentity.candidateSignatures(
            sourceRoot: digest.selectedSourceRoot,
            backupRoot: digest.selectedBackupRoot
        ))
        return signatures
    }

    private static func makeJobTrend(points: [WorkspaceJobHistoryPoint]) -> WorkspaceJobTrend {
        guard let latest = points.first else {
            return .noHistory
        }
        if persistentConflictRuns(points: points) >= 2 {
            return .persistentConflicts
        }
        if latest.bytesToUpdate > 0 || latest.safeItems > 0 {
            return .needsCopy
        }
        guard points.count > 1 else {
            return .stable
        }
        let previous = points[1]
        if latest.healthScore > previous.healthScore ||
            latest.conflicts < previous.conflicts ||
            latest.bytesToUpdate < previous.bytesToUpdate {
            return .improving
        }
        if latest.healthScore < previous.healthScore ||
            latest.conflicts > previous.conflicts ||
            latest.bytesToUpdate > previous.bytesToUpdate {
            return .worse
        }
        return .stable
    }

    private static func persistentConflictRuns(points: [WorkspaceJobHistoryPoint]) -> Int {
        guard let latest = points.first, latest.conflicts > 0 else {
            return 0
        }
        var total = 0
        for point in points {
            guard point.conflicts == latest.conflicts, point.conflicts > 0 else {
                break
            }
            total += point.occurrenceCount
        }
        return total
    }

    private static func makeLargestFolders(records: [MediaRecord]) -> [WorkspaceFolderStat] {
        let grouped = Dictionary(grouping: records, by: \.folder)
        return grouped.map { folder, records in
            WorkspaceFolderStat(
                folder: folder,
                count: records.count,
                bytes: records.reduce(Int64(0)) { $0 + $1.sizeBytes }
            )
        }
        .sorted { lhs, rhs in
            if lhs.bytes == rhs.bytes { return lhs.folder.localizedStandardCompare(rhs.folder) == .orderedAscending }
            return lhs.bytes > rhs.bytes
        }
        .prefix(12)
        .map { $0 }
    }

    private static func makeDuplicateCandidates(records: [MediaRecord]) -> [WorkspaceDuplicateCandidate] {
        let grouped = Dictionary(grouping: records.filter { $0.sizeBytes > 0 }) {
            "\($0.fileName.lowercased())::\($0.sizeBytes)"
        }
        return grouped.values.compactMap { records in
            guard records.count > 1, let first = records.first else { return nil }
            return WorkspaceDuplicateCandidate(
                fileName: first.fileName,
                sizeBytes: first.sizeBytes,
                paths: records.map(\.path).sorted()
            )
        }
        .sorted { lhs, rhs in
            if lhs.paths.count == rhs.paths.count { return lhs.sizeBytes > rhs.sizeBytes }
            return lhs.paths.count > rhs.paths.count
        }
        .prefix(20)
        .map { $0 }
    }

    private static func makeOrphanCandidates(records: [MediaRecord]) -> [WorkspacePathStat] {
        records
            .filter { $0.flags.contains(.orphanCandidate) }
            .sorted { lhs, rhs in
                if lhs.sizeBytes == rhs.sizeBytes {
                    return lhs.path.localizedStandardCompare(rhs.path) == .orderedAscending
                }
                return lhs.sizeBytes > rhs.sizeBytes
            }
            .prefix(20)
            .map {
                WorkspacePathStat(
                    path: $0.path,
                    fileName: $0.fileName,
                    kind: $0.kind.rawValue,
                    bytes: $0.sizeBytes
                )
            }
    }

    private static func makeRecentWarnings(snapshots: [WorkspaceAnalyticsSnapshot]) -> [WorkspaceWarningDigest] {
        snapshots.flatMap { snapshot in
            snapshot.warnings.map {
                WorkspaceWarningDigest(
                    snapshotID: snapshot.id,
                    date: snapshot.lastSeenAt,
                    side: $0.side,
                    severity: $0.severity,
                    message: $0.message,
                    path: $0.path
                )
            }
        }
        .sorted { lhs, rhs in
            if lhs.date == rhs.date { return lhs.severity.rawValue > rhs.severity.rawValue }
            return lhs.date > rhs.date
        }
        .prefix(30)
        .map { $0 }
    }

    private static func makeGrowthHistory(snapshots: [WorkspaceAnalyticsSnapshot]) -> [WorkspaceGrowthPoint] {
        snapshots
            .filter { $0.kind == .inventory }
            .sorted { $0.lastSeenAt < $1.lastSeenAt }
            .map {
                WorkspaceGrowthPoint(
                    snapshotID: $0.id,
                    date: $0.lastSeenAt,
                    rootSummary: summarize(roots: $0.roots),
                    fileCount: $0.mediaDigest.fileCount,
                    bytes: $0.mediaDigest.totalBytes
                )
            }
    }

    private static func makeBackupHealthHistory(snapshots: [WorkspaceAnalyticsSnapshot]) -> [WorkspaceHealthPoint] {
        snapshots
            .filter { $0.kind == .backupComparison }
            .compactMap { snapshot -> WorkspaceHealthPoint? in
                guard let digest = snapshot.comparisonDigest else { return nil }
                return WorkspaceHealthPoint(
                    snapshotID: snapshot.id,
                    date: snapshot.lastSeenAt,
                    sourceRoot: digest.sourceRoot,
                    backupRoot: digest.backupRoot,
                    healthScore: digest.healthScore,
                    conflicts: digest.conflicts,
                    bytesToUpdate: digest.bytesToUpdate
                )
            }
            .sorted { $0.date < $1.date }
    }

    private static func makeRecommendations(
        snapshots: [WorkspaceAnalyticsSnapshot],
        inventory: WorkspaceAnalyticsSnapshot?,
        comparison: WorkspaceComparisonDigest?,
        duplicateCount: Int,
        orphanCount: Int
    ) -> [WorkspaceRecommendation] {
        guard !snapshots.isEmpty else {
            return [
                WorkspaceRecommendation(
                    title: "Seed analytics",
                    detail: "Run Inventory and Backup Compare on representative project folders before trusting trend analysis.",
                    severity: .info
                )
            ]
        }

        var recommendations: [WorkspaceRecommendation] = []

        if let comparison {
            if comparison.conflicts > 0 {
                recommendations.append(WorkspaceRecommendation(
                    title: "Resolve backup conflicts",
                    detail: "\(comparison.conflicts) backup item\(comparison.conflicts == 1 ? "" : "s") need manual conflict resolution before the backup can be considered clean.",
                    severity: .critical
                ))
            }
            let safeCount = comparison.safeToCopy + comparison.safeToRefresh
            if safeCount > 0 {
                let updateText = ByteCountFormatter.string(
                    fromByteCount: comparison.bytesToUpdate,
                    countStyle: .file
                )
                recommendations.append(WorkspaceRecommendation(
                    title: "Run safe copy",
                    detail: "\(safeCount) safe item\(safeCount == 1 ? "" : "s") totaling \(updateText) can update the backup without touching manual-review items.",
                    severity: .warning
                ))
            }
            if comparison.warningCount > 0 {
                recommendations.append(WorkspaceRecommendation(
                    title: "Inspect scan warnings",
                    detail: "\(comparison.warningCount) warning\(comparison.warningCount == 1 ? "" : "s") were reported in the latest backup comparison.",
                    severity: .warning
                ))
            }
        } else {
            recommendations.append(WorkspaceRecommendation(
                title: "Run Backup Compare",
                detail: "Inventory alone cannot prove the backup state. Compare source and backup roots to establish a health baseline.",
                severity: .info
            ))
        }

        if let inventory {
            if inventory.mediaDigest.zeroByteMXFFiles > 0 {
                recommendations.append(WorkspaceRecommendation(
                    title: "Check zero-byte MXF files",
                    detail: "\(inventory.mediaDigest.zeroByteMXFFiles) zero-byte MXF file\(inventory.mediaDigest.zeroByteMXFFiles == 1 ? "" : "s") appeared in the latest inventory.",
                    severity: .critical
                ))
            }
            if inventory.mediaDigest.databaseFiles == 0 && inventory.mediaDigest.kindBreakdown.contains(where: { $0.label == MediaKind.mxf.rawValue }) {
                recommendations.append(WorkspaceRecommendation(
                    title: "No Avid database files found",
                    detail: "MXF media exists, but the inventory did not see .pmr or .mdb files. Rebuild or verify Avid database folders.",
                    severity: .warning
                ))
            }
        }

        if orphanCount > 0 {
            recommendations.append(WorkspaceRecommendation(
                title: "Review orphan candidates",
                detail: "\(orphanCount) MXF item\(orphanCount == 1 ? "" : "s") are outside normal Avid-managed roots.",
                severity: .warning
            ))
        }

        if duplicateCount > 0 {
            recommendations.append(WorkspaceRecommendation(
                title: "Review duplicate candidates",
                detail: "\(duplicateCount) repeated name/size group\(duplicateCount == 1 ? "" : "s") may be duplicate media, renders, or copied bins.",
                severity: .info
            ))
        }

        if recommendations.isEmpty {
            recommendations.append(WorkspaceRecommendation(
                title: "No immediate analytics action",
                detail: "Latest snapshots show no conflicts, warnings, orphan candidates, or obvious duplicate groups.",
                severity: .info
            ))
        }

        return recommendations
    }

    private static func makeAnalysisScore(
        inventory: WorkspaceAnalyticsSnapshot?,
        comparison: WorkspaceComparisonDigest?
    ) -> Double? {
        if let comparison {
            let warningPenalty = min(12, Double(comparison.warningCount) * 2)
            let conflictPenalty = min(18, Double(comparison.conflicts) * 3)
            return max(0, min(100, comparison.healthScore - warningPenalty - conflictPenalty))
        }

        guard let inventory else { return nil }
        var score = 100.0
        let digest = inventory.mediaDigest
        if digest.fileCount == 0 {
            return 0
        }
        if digest.zeroByteMXFFiles > 0 {
            score -= min(30, Double(digest.zeroByteMXFFiles) * 5)
        }
        if digest.databaseFiles == 0 && digest.kindBreakdown.contains(where: { $0.label == MediaKind.mxf.rawValue }) {
            score -= 15
        }
        if digest.orphanCandidates > 0 {
            let ratio = Double(digest.orphanCandidates) / Double(max(1, digest.fileCount))
            score -= min(25, ratio * 100)
        }
        return max(0, min(100, score))
    }

    private static func summarize(roots: [String]) -> String {
        guard let first = roots.first else { return "No root" }
        if roots.count == 1 {
            return URL(fileURLWithPath: first).lastPathComponent
        }
        return "\(URL(fileURLWithPath: first).lastPathComponent) +\(roots.count - 1)"
    }
}

public struct WorkspaceAnalyticsCompactionResult: Sendable {
    public let backupURL: URL
    public let beforeBytes: Int64
    public let afterBytes: Int64
    public let snapshotsBefore: Int
    public let snapshotsAfter: Int
    public let duplicatesRemoved: Int
    public let detailFilesWritten: Int

    public init(
        backupURL: URL,
        beforeBytes: Int64,
        afterBytes: Int64,
        snapshotsBefore: Int,
        snapshotsAfter: Int,
        duplicatesRemoved: Int,
        detailFilesWritten: Int
    ) {
        self.backupURL = backupURL
        self.beforeBytes = beforeBytes
        self.afterBytes = afterBytes
        self.snapshotsBefore = snapshotsBefore
        self.snapshotsAfter = snapshotsAfter
        self.duplicatesRemoved = duplicatesRemoved
        self.detailFilesWritten = detailFilesWritten
    }
}

public struct WorkspaceAnalyticsCompactionOutcome: Sendable {
    public let report: WorkspaceAnalysisReport
    public let result: WorkspaceAnalyticsCompactionResult

    public init(report: WorkspaceAnalysisReport, result: WorkspaceAnalyticsCompactionResult) {
        self.report = report
        self.result = result
    }
}

private struct WorkspaceAnalyticsDocument: Codable, Sendable {
    let schemaVersion: Int
    var snapshots: [WorkspaceAnalyticsSnapshot]

    static let currentSchemaVersion = 2

    static var empty: WorkspaceAnalyticsDocument {
        WorkspaceAnalyticsDocument(schemaVersion: currentSchemaVersion, snapshots: [])
    }
}

private struct WorkspaceAnalyticsDetailDocument: Codable, Sendable {
    let schemaVersion: Int
    let snapshotID: UUID
    let createdAt: Date
    let kind: WorkspaceAnalyticsSnapshotKind
    let roots: [String]
    let records: [MediaRecord]
    let comparisonItems: [BackupComparisonItem]

    static let currentSchemaVersion = 1
}

private struct WorkspaceAnalyticsFingerprint: Hashable {
    let kind: WorkspaceAnalyticsSnapshotKind
    let roots: [String]
    let fileCount: Int
    let sourceFileCount: Int?
    let backupFileCount: Int?
    let totalBytes: Int64
    let kindBreakdown: [WorkspaceMetric]
    let familyBreakdown: [WorkspaceMetric]
    let healthScoreBasisPoints: Int?
    let statusBreakdown: [WorkspaceMetric]
    let safetyBreakdown: [WorkspaceMetric]
    let conflicts: Int?
    let bytesToUpdate: Int64?
}

public final class WorkspaceAnalyticsDatabase: @unchecked Sendable {
    public let databaseURL: URL

    private let fileManager: FileManager
    private let maxSnapshots: Int
    private let lock = NSLock()

    public init(databaseURL: URL, fileManager: FileManager = .default, maxSnapshots: Int = 80) {
        self.databaseURL = databaseURL
        self.fileManager = fileManager
        self.maxSnapshots = maxSnapshots
    }

    public static func makeDefault(fileManager: FileManager = .default) throws -> WorkspaceAnalyticsDatabase {
        let root = try defaultDatabaseDirectory(fileManager: fileManager)
        return WorkspaceAnalyticsDatabase(
            databaseURL: root.appendingPathComponent("workspace-analytics.json", isDirectory: false),
            fileManager: fileManager
        )
    }

    public static func defaultDatabaseDirectory(fileManager: FileManager = .default) throws -> URL {
        guard let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw CocoaError(.fileNoSuchFile)
        }
        return support
            .appendingPathComponent("ARGO MDVx", isDirectory: true)
            .appendingPathComponent("Analytics", isDirectory: true)
    }

    public func loadReport() throws -> WorkspaceAnalysisReport {
        lock.lock()
        defer { lock.unlock() }
        let document = try loadDocumentLocked()
        return WorkspaceAnalysisReport.make(snapshots: document.snapshots, databaseURL: databaseURL)
    }

    public func clear() throws -> WorkspaceAnalysisReport {
        lock.lock()
        defer { lock.unlock() }
        let document = WorkspaceAnalyticsDocument.empty
        try saveDocumentLocked(document)
        return WorkspaceAnalysisReport.make(snapshots: [], databaseURL: databaseURL)
    }

    public func compactWithBackup() throws -> WorkspaceAnalyticsCompactionOutcome {
        lock.lock()
        defer { lock.unlock() }

        let beforeBytes = fileSize(databaseURL)
        let backupURL = try makeBackupLocked()
        let document = try loadDocumentLocked()
        let snapshotsBefore = document.snapshots.count
        let prepared = try prepareSnapshotsForStorageLocked(document.snapshots)
        let compactDocument = WorkspaceAnalyticsDocument(
            schemaVersion: WorkspaceAnalyticsDocument.currentSchemaVersion,
            snapshots: prepared.snapshots
        )
        try saveDocumentLocked(compactDocument)

        let afterBytes = fileSize(databaseURL)
        let result = WorkspaceAnalyticsCompactionResult(
            backupURL: backupURL,
            beforeBytes: beforeBytes,
            afterBytes: afterBytes,
            snapshotsBefore: snapshotsBefore,
            snapshotsAfter: compactDocument.snapshots.count,
            duplicatesRemoved: max(0, snapshotsBefore - compactDocument.snapshots.count),
            detailFilesWritten: prepared.detailFilesWritten
        )
        return WorkspaceAnalyticsCompactionOutcome(
            report: WorkspaceAnalysisReport.make(snapshots: compactDocument.snapshots, databaseURL: databaseURL),
            result: result
        )
    }

    public func recordInventoryScan(
        roots: [URL],
        records: [MediaRecord],
        summary: ScanSummary
    ) throws -> WorkspaceAnalysisReport {
        let rootPaths = roots.map { $0.standardizedFileURL.path }
        let snapshot = WorkspaceAnalyticsSnapshot(
            kind: .inventory,
            title: makeTitle(prefix: "Inventory", roots: rootPaths),
            roots: rootPaths,
            mediaDigest: WorkspaceMediaDigest.make(records: records, summary: summary),
            comparisonDigest: nil,
            records: records,
            comparisonItems: [],
            warnings: []
        )
        return try append(snapshot: snapshot)
    }

    public func recordBackupComparison(
        summary: BackupComparisonSummary,
        items: [BackupComparisonItem],
        warnings: [BackupScanWarning],
        backupJobID: BackupJob.ID? = nil,
        backupJobName: String? = nil,
        backupJobSignature: String? = nil
    ) throws -> WorkspaceAnalysisReport {
        let roots = [summary.sourceRoot, summary.backupRoot]
        let snapshot = WorkspaceAnalyticsSnapshot(
            kind: .backupComparison,
            backupJobID: backupJobID,
            backupJobName: backupJobName,
            backupJobSignature: backupJobSignature,
            title: makeTitle(prefix: "Backup Compare", roots: roots),
            roots: roots,
            mediaDigest: WorkspaceMediaDigest.makeComparison(summary: summary, items: items),
            comparisonDigest: WorkspaceComparisonDigest(summary: summary, items: items),
            records: [],
            comparisonItems: items,
            warnings: warnings
        )
        return try append(snapshot: snapshot)
    }

    private func append(snapshot: WorkspaceAnalyticsSnapshot) throws -> WorkspaceAnalysisReport {
        lock.lock()
        defer { lock.unlock() }
        var document = try loadDocumentLocked()
        document.snapshots.append(snapshot)
        let prepared = try prepareSnapshotsForStorageLocked(document.snapshots)
        document = WorkspaceAnalyticsDocument(
            schemaVersion: WorkspaceAnalyticsDocument.currentSchemaVersion,
            snapshots: Array(prepared.snapshots.prefix(maxSnapshots))
        )
        try saveDocumentLocked(document)
        return WorkspaceAnalysisReport.make(snapshots: document.snapshots, databaseURL: databaseURL)
    }

    private func loadDocumentLocked() throws -> WorkspaceAnalyticsDocument {
        guard fileManager.fileExists(atPath: databaseURL.path) else {
            return .empty
        }
        let data = try Data(contentsOf: databaseURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(WorkspaceAnalyticsDocument.self, from: data)
    }

    private func saveDocumentLocked(_ document: WorkspaceAnalyticsDocument) throws {
        try fileManager.createDirectory(
            at: databaseURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(document)
        try data.write(to: databaseURL, options: [.atomic])
    }

    private func prepareSnapshotsForStorageLocked(
        _ snapshots: [WorkspaceAnalyticsSnapshot]
    ) throws -> (snapshots: [WorkspaceAnalyticsSnapshot], detailFilesWritten: Int) {
        struct Candidate {
            let original: WorkspaceAnalyticsSnapshot
            var light: WorkspaceAnalyticsSnapshot
        }

        let lightSnapshots = snapshots.map {
            Candidate(
                original: $0,
                light: makeLightweightSnapshot($0, detailFileName: $0.detailFileName)
            )
        }

        var mergedByFingerprint: [WorkspaceAnalyticsFingerprint: Int] = [:]
        var merged: [Candidate] = []

        for candidate in lightSnapshots.sorted(by: { $0.light.createdAt < $1.light.createdAt }) {
            let fingerprint = makeFingerprint(candidate.light)
            if let index = mergedByFingerprint[fingerprint] {
                merged[index].light = merged[index].light.mergingSeen(candidate.light)
            } else {
                mergedByFingerprint[fingerprint] = merged.count
                merged.append(candidate)
            }
        }

        var detailFilesWritten = 0
        let finalSnapshots = try merged.map { candidate in
            let existingDetailName = candidate.original.detailFileName
            let detailFileName = try writeDetailIfNeededLocked(candidate.original)
            if detailFileName != nil, existingDetailName != detailFileName {
                detailFilesWritten += 1
            }
            return candidate.light.lightened(
                detailFileName: detailFileName,
                largestFolders: candidate.light.largestFolders,
                duplicateCandidates: candidate.light.duplicateCandidates,
                orphanCandidates: candidate.light.orphanCandidates,
                comparisonRisks: candidate.light.comparisonRisks
            )
        }
        .sorted { $0.lastSeenAt > $1.lastSeenAt }

        return (finalSnapshots, detailFilesWritten)
    }

    private func makeLightweightSnapshot(
        _ snapshot: WorkspaceAnalyticsSnapshot,
        detailFileName: String?
    ) -> WorkspaceAnalyticsSnapshot {
        let largestFolders = snapshot.largestFolders.isEmpty && !snapshot.records.isEmpty ?
            WorkspaceAnalyticsSummaries.makeLargestFolders(records: snapshot.records) :
            snapshot.largestFolders
        let duplicateCandidates = snapshot.duplicateCandidates.isEmpty && !snapshot.records.isEmpty ?
            WorkspaceAnalyticsSummaries.makeDuplicateCandidates(records: snapshot.records) :
            snapshot.duplicateCandidates
        let orphanCandidates = snapshot.orphanCandidates.isEmpty && !snapshot.records.isEmpty ?
            WorkspaceAnalyticsSummaries.makeOrphanCandidates(records: snapshot.records) :
            snapshot.orphanCandidates
        let comparisonRisks = snapshot.comparisonRisks.isEmpty && !snapshot.comparisonItems.isEmpty ?
            WorkspaceAnalyticsSummaries.makeComparisonRisks(items: snapshot.comparisonItems) :
            snapshot.comparisonRisks

        return snapshot.lightened(
            detailFileName: detailFileName,
            largestFolders: largestFolders,
            duplicateCandidates: duplicateCandidates,
            orphanCandidates: orphanCandidates,
            comparisonRisks: comparisonRisks
        )
    }

    private func writeDetailIfNeededLocked(_ snapshot: WorkspaceAnalyticsSnapshot) throws -> String? {
        guard !snapshot.records.isEmpty || !snapshot.comparisonItems.isEmpty else {
            return snapshot.detailFileName
        }

        let fileName = snapshot.detailFileName ?? "\(snapshot.id.uuidString).json"
        let detailURL = detailsDirectoryURL().appendingPathComponent(fileName, isDirectory: false)
        if fileManager.fileExists(atPath: detailURL.path) {
            return fileName
        }

        try fileManager.createDirectory(at: detailURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let detail = WorkspaceAnalyticsDetailDocument(
            schemaVersion: WorkspaceAnalyticsDetailDocument.currentSchemaVersion,
            snapshotID: snapshot.id,
            createdAt: snapshot.createdAt,
            kind: snapshot.kind,
            roots: snapshot.roots,
            records: snapshot.records,
            comparisonItems: snapshot.comparisonItems
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(detail)
        try data.write(to: detailURL, options: [.atomic])
        return fileName
    }

    private func detailsDirectoryURL() -> URL {
        databaseURL.deletingLastPathComponent().appendingPathComponent("Details", isDirectory: true)
    }

    private func makeFingerprint(_ snapshot: WorkspaceAnalyticsSnapshot) -> WorkspaceAnalyticsFingerprint {
        let comparison = snapshot.comparisonDigest
        return WorkspaceAnalyticsFingerprint(
            kind: snapshot.kind,
            roots: snapshot.roots.map { URL(fileURLWithPath: $0).standardizedFileURL.path },
            fileCount: snapshot.mediaDigest.fileCount,
            sourceFileCount: comparison?.sourceFiles,
            backupFileCount: comparison?.backupFiles,
            totalBytes: snapshot.mediaDigest.totalBytes,
            kindBreakdown: normalizedMetrics(snapshot.mediaDigest.kindBreakdown),
            familyBreakdown: normalizedMetrics(snapshot.mediaDigest.familyBreakdown),
            healthScoreBasisPoints: comparison.map { Int(($0.healthScore * 100).rounded()) },
            statusBreakdown: normalizedMetrics(comparison?.statusBreakdown ?? []),
            safetyBreakdown: normalizedMetrics(comparison?.safetyBreakdown ?? []),
            conflicts: comparison?.conflicts,
            bytesToUpdate: comparison?.bytesToUpdate
        )
    }

    private func normalizedMetrics(_ metrics: [WorkspaceMetric]) -> [WorkspaceMetric] {
        metrics.sorted { lhs, rhs in
            lhs.label.localizedStandardCompare(rhs.label) == .orderedAscending
        }
    }

    private func makeBackupLocked() throws -> URL {
        guard fileManager.fileExists(atPath: databaseURL.path) else {
            try fileManager.createDirectory(
                at: databaseURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let emptyURL = databaseURL.deletingLastPathComponent()
                .appendingPathComponent("workspace-analytics-empty-backup-\(backupTimestamp()).json", isDirectory: false)
            try Data("{}".utf8).write(to: emptyURL, options: [.atomic])
            return emptyURL
        }

        let backupURL = databaseURL.deletingLastPathComponent()
            .appendingPathComponent("workspace-analytics-backup-\(backupTimestamp()).json", isDirectory: false)
        try fileManager.copyItem(at: databaseURL, to: backupURL)
        return backupURL
    }

    private func backupTimestamp() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "/", with: "-")
    }

    private func fileSize(_ url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]) else { return 0 }
        return Int64(values.fileSize ?? 0)
    }

    private func makeTitle(prefix: String, roots: [String]) -> String {
        guard let first = roots.first else { return prefix }
        let firstName = URL(fileURLWithPath: first).lastPathComponent
        if roots.count == 1 {
            return "\(prefix): \(firstName)"
        }
        return "\(prefix): \(firstName) +\(roots.count - 1)"
    }
}
