import Foundation

public enum BackupComparisonStatus: String, CaseIterable, Codable, Sendable {
    case missingInBackup = "Missing in Backup"
    case sourceNewer = "Source Newer"
    case sizeMismatch = "Size Mismatch"
    case newerInBackup = "Backup Newer"
    case identical = "Identical"
    case extraInBackup = "Extra in Backup"

    public var needsBackupUpdate: Bool {
        switch self {
        case .missingInBackup, .sourceNewer:
            return true
        case .sizeMismatch, .newerInBackup, .identical, .extraInBackup:
            return false
        }
    }

    public var safetyClass: BackupSafetyClass {
        switch self {
        case .missingInBackup:
            return .safeToCopy
        case .sourceNewer:
            return .safeToRefresh
        case .sizeMismatch, .newerInBackup:
            return .conflict
        case .extraInBackup:
            return .manualReview
        case .identical:
            return .verified
        }
    }
}

public enum BackupSafetyClass: String, CaseIterable, Codable, Sendable {
    case safeToCopy = "Safe to Copy"
    case safeToRefresh = "Safe to Refresh"
    case conflict = "Conflict"
    case manualReview = "Manual Review"
    case verified = "Verified"
}

public struct BackupFileEntry: Hashable, Codable, Sendable {
    public let relativePath: String
    public let path: String
    public let sizeBytes: Int64
    public let modifiedAt: Date?

    public init(relativePath: String, path: String, sizeBytes: Int64, modifiedAt: Date?) {
        self.relativePath = relativePath
        self.path = path
        self.sizeBytes = sizeBytes
        self.modifiedAt = modifiedAt
    }
}

public struct BackupComparisonItem: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let relativePath: String
    public let source: BackupFileEntry?
    public let backup: BackupFileEntry?
    public let status: BackupComparisonStatus

    public init(
        relativePath: String,
        source: BackupFileEntry?,
        backup: BackupFileEntry?,
        status: BackupComparisonStatus
    ) {
        self.id = "\(status.rawValue)::\(relativePath)"
        self.relativePath = relativePath
        self.source = source
        self.backup = backup
        self.status = status
    }

    public var updateBytes: Int64 {
        status.needsBackupUpdate ? source?.sizeBytes ?? 0 : 0
    }

    public var safetyClass: BackupSafetyClass {
        status.safetyClass
    }
}

public struct BackupComparisonSummary: Equatable, Sendable {
    public let selectedSourceRoot: String
    public let selectedBackupRoot: String
    public let sourceRoot: String
    public let backupRoot: String
    public let sourceFiles: Int
    public let backupFiles: Int
    public let items: Int
    public let missingInBackup: Int
    public let sourceNewer: Int
    public let sizeMismatch: Int
    public let newerInBackup: Int
    public let extraInBackup: Int
    public let identical: Int
    public let bytesToUpdate: Int64
    public let safeToCopy: Int
    public let safeToRefresh: Int
    public let conflicts: Int
    public let manualReview: Int
    public let verified: Int
    public let warningCount: Int
    public let sourceDatabaseFiles: Int
    public let backupDatabaseFiles: Int
    public let sourceBinFiles: Int
    public let backupBinFiles: Int
    public let sourceAMAItems: Int
    public let backupAMAItems: Int
    public let healthScore: Double

    public init(
        selectedSourceRoot: String,
        selectedBackupRoot: String,
        sourceRoot: String,
        backupRoot: String,
        sourceFiles: Int,
        backupFiles: Int,
        items: [BackupComparisonItem],
        warningCount: Int,
        sourceDatabaseFiles: Int,
        backupDatabaseFiles: Int,
        sourceBinFiles: Int,
        backupBinFiles: Int,
        sourceAMAItems: Int,
        backupAMAItems: Int
    ) {
        self.selectedSourceRoot = selectedSourceRoot
        self.selectedBackupRoot = selectedBackupRoot
        self.sourceRoot = sourceRoot
        self.backupRoot = backupRoot
        self.sourceFiles = sourceFiles
        self.backupFiles = backupFiles
        self.items = items.count
        self.missingInBackup = items.filter { $0.status == .missingInBackup }.count
        self.sourceNewer = items.filter { $0.status == .sourceNewer }.count
        self.sizeMismatch = items.filter { $0.status == .sizeMismatch }.count
        self.newerInBackup = items.filter { $0.status == .newerInBackup }.count
        self.extraInBackup = items.filter { $0.status == .extraInBackup }.count
        self.identical = items.filter { $0.status == .identical }.count
        self.bytesToUpdate = items.reduce(Int64(0)) { $0 + $1.updateBytes }
        self.safeToCopy = items.filter { $0.safetyClass == .safeToCopy }.count
        self.safeToRefresh = items.filter { $0.safetyClass == .safeToRefresh }.count
        self.conflicts = items.filter { $0.safetyClass == .conflict }.count
        self.manualReview = items.filter { $0.safetyClass == .manualReview }.count
        self.verified = items.filter { $0.safetyClass == .verified }.count
        self.warningCount = warningCount
        self.sourceDatabaseFiles = sourceDatabaseFiles
        self.backupDatabaseFiles = backupDatabaseFiles
        self.sourceBinFiles = sourceBinFiles
        self.backupBinFiles = backupBinFiles
        self.sourceAMAItems = sourceAMAItems
        self.backupAMAItems = backupAMAItems
        self.healthScore = sourceFiles == 0 ? 0 : min(100, max(0, (Double(self.verified) / Double(sourceFiles)) * 100))
    }
}

public enum BackupSide: String, Codable, Sendable {
    case source = "Source"
    case backup = "Backup"
    case comparison = "Comparison"
}

public enum BackupScanWarningSeverity: String, Codable, Sendable {
    case info = "Info"
    case warning = "Warning"
    case error = "Error"
}

public struct BackupScanWarning: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let side: BackupSide
    public let severity: BackupScanWarningSeverity
    public let message: String
    public let path: String?

    public init(side: BackupSide, severity: BackupScanWarningSeverity, message: String, path: String? = nil) {
        self.id = "\(side.rawValue)::\(severity.rawValue)::\(path ?? "")::\(message)"
        self.side = side
        self.severity = severity
        self.message = message
        self.path = path
    }
}

public enum BackupFileFamily: String, CaseIterable, Codable, Sendable {
    case mxf = "MXF"
    case database = "Database"
    case bin = "AVB/AAF"
    case ama = "AMA"
    case other = "Other"

    public static func infer(relativePath: String, absolutePath: String? = nil) -> BackupFileFamily {
        if absolutePath?.contains("/AMA Management/") == true || relativePath.contains("/AMA Management/") {
            return .ama
        }

        switch URL(fileURLWithPath: relativePath).pathExtension.lowercased() {
        case "mxf":
            return .mxf
        case "pmr", "mdb":
            return .database
        case "avb", "aaf":
            return .bin
        default:
            return .other
        }
    }
}
