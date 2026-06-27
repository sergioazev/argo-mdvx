import Foundation

public enum MediaKind: String, CaseIterable, Codable, Sendable {
    case mxf = "MXF"
    case omf = "OMF"
    case audio = "Audio"
    case amaMetadata = "AMA Metadata"
    case avidDatabase = "Avid Database"
    case avidBin = "Avid Bin"
    case aaf = "AAF"
    case unknown = "Unknown"

    public static func infer(from url: URL) -> MediaKind {
        if url.path.contains("/AMA Management/") {
            return .amaMetadata
        }

        switch url.pathExtension.lowercased() {
        case "mxf":
            return .mxf
        case "omf":
            return .omf
        case "wav", "aif", "aiff", "bwf":
            return .audio
        case "pmr", "mdb":
            return .avidDatabase
        case "avb":
            return .avidBin
        case "aaf":
            return .aaf
        default:
            return .unknown
        }
    }
}
