import Foundation

public enum AvidBackupRootKind: Equatable, Sendable {
    case mxfRoot
    case numberedMXFFolder(String)
    case arbitrary

    var label: String {
        switch self {
        case .mxfRoot:
            return "MXF root"
        case .numberedMXFFolder(let number):
            return "MXF folder \(number)"
        case .arbitrary:
            return "selected folder"
        }
    }
}

public struct NormalizedAvidBackupRoot: Equatable, Sendable {
    public let selectedURL: URL
    public let comparisonURL: URL
    public let kind: AvidBackupRootKind
    public let warnings: [BackupScanWarning]
}

public enum AvidRootNormalizationError: LocalizedError {
    case sameRoot(String)
    case nestedRoots(parent: String, child: String)
    case incompatibleRoots(sourceKind: String, backupKind: String)
    case differentNumberedFolders(source: String, backup: String)

    public var errorDescription: String? {
        switch self {
        case .sameRoot(let path):
            return "Source and backup resolve to the same comparison root: \(path)"
        case .nestedRoots(let parent, let child):
            return "Source and backup roots are nested, which would create a false comparison: \(parent) contains \(child)"
        case .incompatibleRoots(let sourceKind, let backupKind):
            return "Source and backup folders are not comparable: source is \(sourceKind), backup is \(backupKind). Select both MXF roots or both matching numbered MXF folders."
        case .differentNumberedFolders(let source, let backup):
            return "Source and backup numbered MXF folders do not match: \(source) vs \(backup)."
        }
    }
}

public struct AvidRootNormalizer {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func normalize(url: URL, side: BackupSide) -> NormalizedAvidBackupRoot {
        let selected = url.standardizedFileURL
        var warnings: [BackupScanWarning] = []

        if let childMXF = existingChildMXFRoot(in: selected) {
            warnings.append(BackupScanWarning(
                side: side,
                severity: .info,
                message: "Selected folder contains Avid MediaFiles/MXF; comparison normalized to that MXF root.",
                path: selected.path
            ))
            return NormalizedAvidBackupRoot(
                selectedURL: selected,
                comparisonURL: childMXF,
                kind: .mxfRoot,
                warnings: warnings
            )
        }

        if selected.lastPathComponent == "Avid MediaFiles" {
            let mxf = selected.appendingPathComponent("MXF", isDirectory: true)
            if fileManager.fileExists(atPath: mxf.path) {
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .info,
                    message: "Selected Avid MediaFiles folder; comparison normalized to its MXF folder.",
                    path: selected.path
                ))
                return NormalizedAvidBackupRoot(
                    selectedURL: selected,
                    comparisonURL: mxf.standardizedFileURL,
                    kind: .mxfRoot,
                    warnings: warnings
                )
            }
        }

        if selected.lastPathComponent == "MXF" {
            return NormalizedAvidBackupRoot(
                selectedURL: selected,
                comparisonURL: selected,
                kind: .mxfRoot,
                warnings: warnings
            )
        }

        if let numberedKind = numberedMXFFolderKind(for: selected) {
            return NormalizedAvidBackupRoot(
                selectedURL: selected,
                comparisonURL: selected,
                kind: numberedKind,
                warnings: warnings
            )
        }

        warnings.append(BackupScanWarning(
            side: side,
            severity: .warning,
            message: "No Avid MediaFiles/MXF root was detected; comparison will use the selected folder as-is.",
            path: selected.path
        ))
        return NormalizedAvidBackupRoot(
            selectedURL: selected,
            comparisonURL: selected,
            kind: .arbitrary,
            warnings: warnings
        )
    }

    public func validate(source: NormalizedAvidBackupRoot, backup: NormalizedAvidBackupRoot) throws {
        let sourcePath = source.comparisonURL.path
        let backupPath = backup.comparisonURL.path

        if sourcePath == backupPath {
            throw AvidRootNormalizationError.sameRoot(sourcePath)
        }

        if isNested(parent: sourcePath, child: backupPath) {
            throw AvidRootNormalizationError.nestedRoots(parent: sourcePath, child: backupPath)
        }

        if isNested(parent: backupPath, child: sourcePath) {
            throw AvidRootNormalizationError.nestedRoots(parent: backupPath, child: sourcePath)
        }

        switch (source.kind, backup.kind) {
        case (.mxfRoot, .mxfRoot), (.arbitrary, .arbitrary):
            return
        case (.numberedMXFFolder(let sourceNumber), .numberedMXFFolder(let backupNumber)):
            if sourceNumber != backupNumber {
                throw AvidRootNormalizationError.differentNumberedFolders(source: sourceNumber, backup: backupNumber)
            }
        default:
            throw AvidRootNormalizationError.incompatibleRoots(
                sourceKind: source.kind.label,
                backupKind: backup.kind.label
            )
        }
    }

    private func existingChildMXFRoot(in selected: URL) -> URL? {
        let child = selected
            .appendingPathComponent("Avid MediaFiles", isDirectory: true)
            .appendingPathComponent("MXF", isDirectory: true)
            .standardizedFileURL
        guard fileManager.fileExists(atPath: child.path) else { return nil }
        return child
    }

    private func numberedMXFFolderKind(for url: URL) -> AvidBackupRootKind? {
        let folderName = url.lastPathComponent
        guard folderName.rangeOfCharacter(from: CharacterSet.decimalDigits.inverted) == nil else {
            return nil
        }
        guard url.deletingLastPathComponent().lastPathComponent == "MXF" else {
            return nil
        }
        return .numberedMXFFolder(folderName)
    }

    private func isNested(parent: String, child: String) -> Bool {
        let normalizedParent = parent.hasSuffix("/") ? parent : parent + "/"
        return child.hasPrefix(normalizedParent)
    }
}
