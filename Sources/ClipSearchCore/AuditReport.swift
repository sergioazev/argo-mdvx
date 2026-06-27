import Foundation

/// A media file flagged by the storage audit.
public struct AuditFile: Identifiable, Hashable, Codable, Sendable {
    public var id: String { fileName }
    public let fileName: String
    public let sizeBytes: Int64

    public init(fileName: String, sizeBytes: Int64) {
        self.fileName = fileName
        self.sizeBytes = sizeBytes
    }
}

/// Audit result for one `Avid MediaFiles/MXF/<bucket>` folder.
public struct FolderAudit: Identifiable, Hashable, Codable, Sendable {
    public var id: String { path }
    public let path: String
    /// Whether a readable `msmFMID.pmr` index was found. When false, orphans and
    /// dangling refs are left empty — files are unverified, not condemned.
    public let hasIndex: Bool
    public let mediaFileCount: Int
    public let registeredCount: Int
    public let registeredBytes: Int64
    /// Media on disk not referenced by the index — reclaimable after review.
    public let orphans: [AuditFile]
    /// Names referenced by the index but missing on disk — broken media.
    public let danglingReferences: [String]

    public init(
        path: String,
        hasIndex: Bool,
        mediaFileCount: Int,
        registeredCount: Int,
        registeredBytes: Int64,
        orphans: [AuditFile],
        danglingReferences: [String]
    ) {
        self.path = path
        self.hasIndex = hasIndex
        self.mediaFileCount = mediaFileCount
        self.registeredCount = registeredCount
        self.registeredBytes = registeredBytes
        self.orphans = orphans
        self.danglingReferences = danglingReferences
    }

    public var orphanBytes: Int64 { orphans.reduce(0) { $0 + $1.sizeBytes } }
    public var orphanCount: Int { orphans.count }
    public var danglingCount: Int { danglingReferences.count }
    public var isClean: Bool { hasIndex && orphans.isEmpty && danglingReferences.isEmpty }
}

/// Aggregate audit across all scanned folders.
public struct AuditReport: Sendable {
    public let folders: [FolderAudit]
    public let startedAt: Date
    public let finishedAt: Date

    public init(folders: [FolderAudit], startedAt: Date, finishedAt: Date) {
        self.folders = folders
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }

    /// Total reclaimable bytes across all orphaned media — the headline number.
    public var reclaimableBytes: Int64 { folders.reduce(0) { $0 + $1.orphanBytes } }
    public var totalOrphans: Int { folders.reduce(0) { $0 + $1.orphanCount } }
    public var totalDangling: Int { folders.reduce(0) { $0 + $1.danglingCount } }
    public var foldersWithoutIndex: [FolderAudit] { folders.filter { !$0.hasIndex } }
    public var elapsed: TimeInterval { finishedAt.timeIntervalSince(startedAt) }
}
