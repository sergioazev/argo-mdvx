import Foundation

public struct AvidMediaScanner {
    public struct Result: Sendable {
        public let records: [MediaRecord]
        public let summary: ScanSummary
    }

    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func scan(roots: [URL]) throws -> Result {
        let startedAt = Date()
        var scannedFiles = 0
        var records: [MediaRecord] = []

        for root in roots {
            let reachable = try root.checkResourceIsReachable()
            guard reachable else { continue }
            let urls = candidateURLs(under: root)
            for url in urls {
                scannedFiles += 1
                guard let record = makeRecord(for: url) else { continue }
                records.append(record)
            }
        }

        records.sort {
            if $0.kind.rawValue == $1.kind.rawValue {
                return $0.path.localizedStandardCompare($1.path) == .orderedAscending
            }
            return $0.kind.rawValue < $1.kind.rawValue
        }

        let totalBytes = records.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let summary = ScanSummary(
            scannedFiles: scannedFiles,
            matchedFiles: records.count,
            totalBytes: totalBytes,
            startedAt: startedAt,
            finishedAt: Date()
        )
        return Result(records: records, summary: summary)
    }

    private func candidateURLs(under root: URL) -> [URL] {
        let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .isPackageKey]
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsPackageDescendants, .skipsHiddenFiles]
        ) else {
            return []
        }

        var urls: [URL] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: resourceKeys)
            if values?.isDirectory == true, values?.isPackage == true {
                enumerator.skipDescendants()
                continue
            }
            guard values?.isRegularFile == true else { continue }
            urls.append(url)
        }
        return urls
    }

    private func makeRecord(for url: URL) -> MediaRecord? {
        let kind = MediaKind.infer(from: url)
        guard kind != .unknown else { return nil }

        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let path = url.path
        let flags = inferFlags(path: path, kind: kind)
        let location = inferLocation(path: path)

        return MediaRecord(
            path: path,
            fileName: url.lastPathComponent,
            folder: url.deletingLastPathComponent().path,
            kind: kind,
            sizeBytes: Int64(values?.fileSize ?? 0),
            modifiedAt: values?.contentModificationDate,
            avidLocation: location,
            flags: flags
        )
    }

    private func inferLocation(path: String) -> AvidLocation {
        if path.contains("/Users/Shared/AvidMediaComposer/") {
            return .usersSharedAvid
        }
        if path.contains("/AMA Management/") {
            return .amaManagement
        }
        if path.contains("/Avid MediaFiles/") {
            return .avidMediaFiles
        }
        if path.contains("/OMFI MediaFiles/") {
            return .omfiMediaFiles
        }
        return .arbitraryFolder
    }

    private func inferFlags(path: String, kind: MediaKind) -> Set<MediaFlag> {
        var flags: Set<MediaFlag> = []
        if path.contains("/Avid MediaFiles/") || path.contains("/OMFI MediaFiles/") {
            flags.insert(.managedAvidMedia)
        }
        if path.contains("/Users/Shared/AvidMediaComposer/") {
            flags.insert(.sharedAvidMedia)
        }
        if path.contains("/AMA Management/") {
            flags.insert(.amaManagement)
        }
        if kind == .avidDatabase {
            flags.insert(.databaseSidecar)
        }
        if path.localizedCaseInsensitiveContains("precompute") ||
            path.localizedCaseInsensitiveContains("render") ||
            path.localizedCaseInsensitiveContains("effect") {
            flags.insert(.possiblePrecompute)
        }
        if kind == .mxf && !path.contains("/Avid MediaFiles/") && !path.contains("/Users/Shared/AvidMediaComposer/") {
            flags.insert(.orphanCandidate)
        }
        return flags
    }
}
