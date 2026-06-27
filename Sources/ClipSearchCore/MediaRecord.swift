import Foundation

public struct MediaRecord: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let path: String
    public let fileName: String
    public let folder: String
    public let kind: MediaKind
    public let sizeBytes: Int64
    public let modifiedAt: Date?
    public let avidLocation: AvidLocation
    public let flags: Set<MediaFlag>

    public init(
        path: String,
        fileName: String,
        folder: String,
        kind: MediaKind,
        sizeBytes: Int64,
        modifiedAt: Date?,
        avidLocation: AvidLocation,
        flags: Set<MediaFlag>
    ) {
        self.id = path
        self.path = path
        self.fileName = fileName
        self.folder = folder
        self.kind = kind
        self.sizeBytes = sizeBytes
        self.modifiedAt = modifiedAt
        self.avidLocation = avidLocation
        self.flags = flags
    }
}

public enum MediaFlag: String, CaseIterable, Codable, Sendable {
    case managedAvidMedia = "Managed"
    case sharedAvidMedia = "Shared"
    case databaseSidecar = "Database"
    case possiblePrecompute = "Precompute?"
    case orphanCandidate = "Orphan?"
    case amaManagement = "AMA"
}

public enum AvidLocation: String, Codable, Sendable {
    case avidMediaFiles = "Avid MediaFiles"
    case omfiMediaFiles = "OMFI MediaFiles"
    case usersSharedAvid = "Users/Shared/AvidMediaComposer"
    case amaManagement = "AMA Management"
    case arbitraryFolder = "Selected Folder"
}
