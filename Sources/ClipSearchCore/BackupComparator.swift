import Foundation

public struct BackupComparator {
    public struct Result: Sendable {
        public let items: [BackupComparisonItem]
        public let summary: BackupComparisonSummary
        public let warnings: [BackupScanWarning]
    }

    private struct ScanResult {
        let entries: [BackupFileEntry]
        let warnings: [BackupScanWarning]
    }

    private let fileManager: FileManager
    private let dateTolerance: TimeInterval

    public init(fileManager: FileManager = .default, dateTolerance: TimeInterval = 2) {
        self.fileManager = fileManager
        self.dateTolerance = dateTolerance
    }

    public func compare(sourceRoot: URL, backupRoot: URL) throws -> Result {
        let normalizer = AvidRootNormalizer(fileManager: fileManager)
        let normalizedSource = normalizer.normalize(url: sourceRoot, side: .source)
        let normalizedBackup = normalizer.normalize(url: backupRoot, side: .backup)
        try normalizer.validate(source: normalizedSource, backup: normalizedBackup)

        let sourceScan = scanEntries(root: normalizedSource.comparisonURL, side: .source)
        let backupScan = scanEntries(root: normalizedBackup.comparisonURL, side: .backup)
        let sourceIndex = makeIndex(entries: sourceScan.entries, side: .source)
        let backupIndex = makeIndex(entries: backupScan.entries, side: .backup)
        let sourceByPath = sourceIndex.entriesByRelativePath
        let backupByPath = backupIndex.entriesByRelativePath
        let allPaths = Set(sourceByPath.keys).union(backupByPath.keys).sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
        let warnings = normalizedSource.warnings +
            normalizedBackup.warnings +
            sourceScan.warnings +
            backupScan.warnings +
            sourceIndex.warnings +
            backupIndex.warnings

        let items = allPaths.map { relativePath in
            let source = sourceByPath[relativePath]
            let backup = backupByPath[relativePath]
            return BackupComparisonItem(
                relativePath: relativePath,
                source: source,
                backup: backup,
                status: status(source: source, backup: backup)
            )
        }

        let sortedItems = items.sorted { lhs, rhs in
            let lhsRank = statusRank(lhs.status)
            let rhsRank = statusRank(rhs.status)
            if lhsRank == rhsRank {
                return lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
            }
            return lhsRank < rhsRank
        }

        let summary = BackupComparisonSummary(
            selectedSourceRoot: normalizedSource.selectedURL.path,
            selectedBackupRoot: normalizedBackup.selectedURL.path,
            sourceRoot: normalizedSource.comparisonURL.path,
            backupRoot: normalizedBackup.comparisonURL.path,
            sourceFiles: sourceScan.entries.count,
            backupFiles: backupScan.entries.count,
            items: sortedItems,
            warningCount: warnings.count,
            sourceDatabaseFiles: count(entries: sourceScan.entries, family: .database),
            backupDatabaseFiles: count(entries: backupScan.entries, family: .database),
            sourceBinFiles: count(entries: sourceScan.entries, family: .bin),
            backupBinFiles: count(entries: backupScan.entries, family: .bin),
            sourceAMAItems: count(entries: sourceScan.entries, family: .ama),
            backupAMAItems: count(entries: backupScan.entries, family: .ama)
        )

        return Result(items: sortedItems, summary: summary, warnings: warnings)
    }

    private func scanEntries(root: URL, side: BackupSide) -> ScanResult {
        var warnings: [BackupScanWarning] = []
        do {
            let reachable = try root.checkResourceIsReachable()
            guard reachable else {
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .error,
                    message: "Comparison root is not reachable.",
                    path: root.path
                ))
                return ScanResult(entries: [], warnings: warnings)
            }
        } catch {
            warnings.append(BackupScanWarning(
                side: side,
                severity: .error,
                message: "Comparison root is not reachable: \(error.localizedDescription)",
                path: root.path
            ))
            return ScanResult(entries: [], warnings: warnings)
        }

        let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { url, error in
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .warning,
                    message: "Could not scan item: \(error.localizedDescription)",
                    path: url.path
                ))
                return true
            }
        ) else {
            warnings.append(BackupScanWarning(
                side: side,
                severity: .error,
                message: "Could not create directory enumerator.",
                path: root.path
            ))
            return ScanResult(entries: [], warnings: warnings)
        }

        let rootPath = root.standardizedFileURL.path
        var entries: [BackupFileEntry] = []

        for case let url as URL in enumerator {
            let values: URLResourceValues
            do {
                values = try url.resourceValues(forKeys: resourceKeys)
            } catch {
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .warning,
                    message: "Could not read file metadata: \(error.localizedDescription)",
                    path: url.path
                ))
                continue
            }
            guard values.isRegularFile == true else { continue }
            guard shouldInclude(url: url) else { continue }

            let filePath = url.standardizedFileURL.path
            let relativePath = makeRelativePath(filePath: filePath, rootPath: rootPath)
            let sizeBytes = Int64(values.fileSize ?? 0)
            if url.pathExtension.lowercased() == "mxf", sizeBytes == 0 {
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .warning,
                    message: "Zero-byte MXF file found.",
                    path: filePath
                ))
            }
            entries.append(BackupFileEntry(
                relativePath: relativePath,
                path: filePath,
                sizeBytes: sizeBytes,
                modifiedAt: values.contentModificationDate
            ))
        }

        if entries.contains(where: { URL(fileURLWithPath: $0.path).pathExtension.lowercased() == "mxf" }) {
            let hasDatabase = entries.contains {
                let ext = URL(fileURLWithPath: $0.path).pathExtension.lowercased()
                return ext == "pmr" || ext == "mdb"
            }
            if !hasDatabase {
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .warning,
                    message: "MXF media found, but no .pmr or .mdb database files were found under this comparison root.",
                    path: root.path
                ))
            }
        }

        return ScanResult(entries: entries, warnings: warnings)
    }

    private func shouldInclude(url: URL) -> Bool {
        if url.path.contains("/AMA Management/") {
            return true
        }

        switch url.pathExtension.lowercased() {
        case "mxf", "pmr", "mdb", "avb", "aaf":
            return true
        default:
            return false
        }
    }

    private func makeRelativePath(filePath: String, rootPath: String) -> String {
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        if filePath.hasPrefix(prefix) {
            return String(filePath.dropFirst(prefix.count))
        }
        return URL(fileURLWithPath: filePath).lastPathComponent
    }

    private func status(source: BackupFileEntry?, backup: BackupFileEntry?) -> BackupComparisonStatus {
        switch (source, backup) {
        case (.some(let source), .some(let backup)):
            if source.sizeBytes != backup.sizeBytes {
                return .sizeMismatch
            }
            guard let sourceDate = source.modifiedAt, let backupDate = backup.modifiedAt else {
                return .identical
            }
            if sourceDate.timeIntervalSince(backupDate) > dateTolerance {
                return .sourceNewer
            }
            if backupDate.timeIntervalSince(sourceDate) > dateTolerance {
                return .newerInBackup
            }
            return .identical
        case (.some, .none):
            return .missingInBackup
        case (.none, .some):
            return .extraInBackup
        case (.none, .none):
            return .identical
        }
    }

    private func statusRank(_ status: BackupComparisonStatus) -> Int {
        switch status {
        case .missingInBackup:
            return 0
        case .sourceNewer:
            return 1
        case .sizeMismatch:
            return 2
        case .newerInBackup:
            return 3
        case .extraInBackup:
            return 4
        case .identical:
            return 5
        }
    }

    private func makeIndex(entries: [BackupFileEntry], side: BackupSide) -> (entriesByRelativePath: [String: BackupFileEntry], warnings: [BackupScanWarning]) {
        var entriesByRelativePath: [String: BackupFileEntry] = [:]
        var warnings: [BackupScanWarning] = []

        for entry in entries {
            if let existing = entriesByRelativePath[entry.relativePath] {
                warnings.append(BackupScanWarning(
                    side: side,
                    severity: .warning,
                    message: "Duplicate relative path detected. Keeping the first file for comparison.",
                    path: "\(existing.path) | \(entry.path)"
                ))
                continue
            }
            entriesByRelativePath[entry.relativePath] = entry
        }

        return (entriesByRelativePath, warnings)
    }

    private func count(entries: [BackupFileEntry], family: BackupFileFamily) -> Int {
        entries.filter {
            BackupFileFamily.infer(relativePath: $0.relativePath, absolutePath: $0.path) == family
        }.count
    }
}
