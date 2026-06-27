import CryptoKit
import Foundation

public enum BackupUpdateAction: String, Codable, Sendable {
    case copied = "Copied"
    case refreshed = "Refreshed"
    case overwritten = "Overwritten"
    case skipped = "Skipped"
    case failed = "Failed"
}

public struct BackupUpdateItemResult: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let relativePath: String
    public let sourcePath: String?
    public let targetPath: String?
    public let action: BackupUpdateAction
    public let bytes: Int64
    public let message: String

    public init(
        relativePath: String,
        sourcePath: String?,
        targetPath: String?,
        action: BackupUpdateAction,
        bytes: Int64,
        message: String
    ) {
        self.id = "\(action.rawValue)::\(relativePath)::\(targetPath ?? "")"
        self.relativePath = relativePath
        self.sourcePath = sourcePath
        self.targetPath = targetPath
        self.action = action
        self.bytes = bytes
        self.message = message
    }
}

public struct BackupUpdateSummary: Equatable, Sendable {
    public let attempted: Int
    public let copied: Int
    public let refreshed: Int
    public let overwritten: Int
    public let skipped: Int
    public let failed: Int
    public let bytesCopied: Int64
    public let startedAt: Date
    public let finishedAt: Date

    public init(results: [BackupUpdateItemResult], startedAt: Date, finishedAt: Date) {
        self.attempted = results.count
        self.copied = results.filter { $0.action == .copied }.count
        self.refreshed = results.filter { $0.action == .refreshed }.count
        self.overwritten = results.filter { $0.action == .overwritten }.count
        self.skipped = results.filter { $0.action == .skipped }.count
        self.failed = results.filter { $0.action == .failed }.count
        self.bytesCopied = results.reduce(Int64(0)) {
            ($1.action == .copied || $1.action == .refreshed || $1.action == .overwritten) ? $0 + $1.bytes : $0
        }
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }
}

public struct BackupUpdateResult: Sendable {
    public let results: [BackupUpdateItemResult]
    public let summary: BackupUpdateSummary
}

public enum ChecksumVerificationMode: String, CaseIterable, Codable, Sendable {
    case sizeOnly = "Size Only"
    case partialSHA256 = "Partial SHA-256"
    case fullSHA256 = "Full SHA-256"
}

public struct BackupUpdateProgress: Equatable, Sendable {
    public let completedItems: Int
    public let totalItems: Int
    public let completedBytes: Int64
    public let totalBytes: Int64
    public let currentRelativePath: String?

    public init(
        completedItems: Int,
        totalItems: Int,
        completedBytes: Int64,
        totalBytes: Int64,
        currentRelativePath: String?
    ) {
        self.completedItems = completedItems
        self.totalItems = totalItems
        self.completedBytes = completedBytes
        self.totalBytes = totalBytes
        self.currentRelativePath = currentRelativePath
    }

    public var fractionCompleted: Double {
        guard totalItems > 0 else { return 0 }
        return Double(completedItems) / Double(totalItems)
    }
}

public struct BackupUpdater {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func updateSafeItems(
        items: [BackupComparisonItem],
        backupRoot: URL,
        verificationMode: ChecksumVerificationMode = .sizeOnly,
        progressHandler: (@Sendable (BackupUpdateProgress) -> Void)? = nil
    ) -> BackupUpdateResult {
        let safeItems = items.filter { $0.status.needsBackupUpdate }
        return perform(
            items: safeItems,
            backupRoot: backupRoot,
            verificationMode: verificationMode,
            forced: false,
            progressHandler: progressHandler
        )
    }

    /// Forcibly overwrites the backup copy with the source for conflict items
    /// (size mismatch / backup-newer) that the safe path intentionally skips.
    /// Destructive: the existing backup file is replaced by the source. Only
    /// items that actually carry a source entry are acted on; the rest are
    /// reported as failures so nothing is silently dropped. The caller is
    /// responsible for user confirmation before invoking this.
    public func overwriteItems(
        items: [BackupComparisonItem],
        backupRoot: URL,
        verificationMode: ChecksumVerificationMode = .sizeOnly,
        progressHandler: (@Sendable (BackupUpdateProgress) -> Void)? = nil
    ) -> BackupUpdateResult {
        return perform(
            items: items,
            backupRoot: backupRoot,
            verificationMode: verificationMode,
            forced: true,
            progressHandler: progressHandler
        )
    }

    private func perform(
        items: [BackupComparisonItem],
        backupRoot: URL,
        verificationMode: ChecksumVerificationMode,
        forced: Bool,
        progressHandler: (@Sendable (BackupUpdateProgress) -> Void)?
    ) -> BackupUpdateResult {
        let startedAt = Date()
        let totalBytes = items.reduce(Int64(0)) { $0 + ($1.source?.sizeBytes ?? 0) }
        var completedBytes: Int64 = 0
        var results: [BackupUpdateItemResult] = []

        progressHandler?(BackupUpdateProgress(
            completedItems: 0,
            totalItems: items.count,
            completedBytes: 0,
            totalBytes: totalBytes,
            currentRelativePath: items.first?.relativePath
        ))

        for item in items {
            progressHandler?(BackupUpdateProgress(
                completedItems: results.count,
                totalItems: items.count,
                completedBytes: completedBytes,
                totalBytes: totalBytes,
                currentRelativePath: item.relativePath
            ))
            let result = update(item: item, backupRoot: backupRoot, verificationMode: verificationMode, forced: forced)
            results.append(result)
            if result.action == .copied || result.action == .refreshed || result.action == .overwritten {
                completedBytes += result.bytes
            }
            progressHandler?(BackupUpdateProgress(
                completedItems: results.count,
                totalItems: items.count,
                completedBytes: completedBytes,
                totalBytes: totalBytes,
                currentRelativePath: item.relativePath
            ))
        }

        let finishedAt = Date()
        return BackupUpdateResult(
            results: results,
            summary: BackupUpdateSummary(results: results, startedAt: startedAt, finishedAt: finishedAt)
        )
    }

    private func update(
        item: BackupComparisonItem,
        backupRoot: URL,
        verificationMode: ChecksumVerificationMode,
        forced: Bool
    ) -> BackupUpdateItemResult {
        if !forced {
            guard item.status == .missingInBackup || item.status == .sourceNewer else {
                return BackupUpdateItemResult(
                    relativePath: item.relativePath,
                    sourcePath: item.source?.path,
                    targetPath: item.backup?.path,
                    action: .skipped,
                    bytes: 0,
                    message: "Item is not classified as safe to copy."
                )
            }
        }

        guard let source = item.source else {
            return BackupUpdateItemResult(
                relativePath: item.relativePath,
                sourcePath: nil,
                targetPath: item.backup?.path,
                action: .failed,
                bytes: 0,
                message: "Missing source file entry."
            )
        }

        let sourceURL = URL(fileURLWithPath: source.path)
        let targetURL = item.backup.map { URL(fileURLWithPath: $0.path) } ??
            backupRoot.appendingPathComponent(item.relativePath, isDirectory: false)
        let action: BackupUpdateAction
        if forced {
            action = .overwritten
        } else {
            action = item.status == .sourceNewer ? .refreshed : .copied
        }

        do {
            let sourceReachable = try sourceURL.checkResourceIsReachable()
            guard sourceReachable else {
                return failure(item: item, source: source, targetURL: targetURL, message: "Source file is not reachable.")
            }

            try fileManager.createDirectory(
                at: targetURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )

            let stagingDir = targetURL.deletingLastPathComponent().appendingPathComponent(".argo_staging", isDirectory: true)
            try fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
            removeStalePartials(in: stagingDir)
            let stagingURL = stagingDir.appendingPathComponent("\(UUID().uuidString)-\(targetURL.lastPathComponent).partial")

            try fileManager.copyItem(at: sourceURL, to: stagingURL)
            let stagedSize = try fileSize(at: stagingURL)
            guard stagedSize == source.sizeBytes else {
                try? fileManager.removeItem(at: stagingURL)
                return failure(
                    item: item,
                    source: source,
                    targetURL: targetURL,
                    message: "Staged copy size mismatch. Expected \(source.sizeBytes), got \(stagedSize)."
                )
            }

            if fileManager.fileExists(atPath: targetURL.path) {
                _ = try fileManager.replaceItemAt(targetURL, withItemAt: stagingURL)
            } else {
                try fileManager.moveItem(at: stagingURL, to: targetURL)
            }

            let finalSize = try fileSize(at: targetURL)
            guard finalSize == source.sizeBytes else {
                return failure(
                    item: item,
                    source: source,
                    targetURL: targetURL,
                    message: "Final backup file size mismatch. Expected \(source.sizeBytes), got \(finalSize)."
                )
            }

            if verificationMode != .sizeOnly {
                let sourceDigest = try digest(for: sourceURL, mode: verificationMode, expectedSize: source.sizeBytes)
                let targetDigest = try digest(for: targetURL, mode: verificationMode, expectedSize: source.sizeBytes)
                guard sourceDigest == targetDigest else {
                    return failure(
                        item: item,
                        source: source,
                        targetURL: targetURL,
                        message: "\(verificationMode.rawValue) verification failed."
                    )
                }
            }

            removeStagingDirIfEmpty(stagingDir)

            return BackupUpdateItemResult(
                relativePath: item.relativePath,
                sourcePath: source.path,
                targetPath: targetURL.path,
                action: action,
                bytes: source.sizeBytes,
                message: successMessage(for: action)
            )
        } catch {
            return failure(item: item, source: source, targetURL: targetURL, message: error.localizedDescription)
        }
    }

    private func successMessage(for action: BackupUpdateAction) -> String {
        switch action {
        case .copied: return "Copied missing file."
        case .refreshed: return "Refreshed stale backup file."
        case .overwritten: return "Overwrote backup with source (conflict resolved)."
        case .skipped, .failed: return ""
        }
    }

    private func fileSize(at url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values.fileSize ?? 0)
    }

    private func failure(item: BackupComparisonItem, source: BackupFileEntry, targetURL: URL, message: String) -> BackupUpdateItemResult {
        BackupUpdateItemResult(
            relativePath: item.relativePath,
            sourcePath: source.path,
            targetPath: targetURL.path,
            action: .failed,
            bytes: 0,
            message: message
        )
    }

    private func removeStagingDirIfEmpty(_ url: URL) {
        guard let contents = try? fileManager.contentsOfDirectory(atPath: url.path), contents.isEmpty else {
            return
        }
        try? fileManager.removeItem(at: url)
    }

    private func removeStalePartials(in stagingDir: URL) {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: stagingDir,
            includingPropertiesForKeys: nil
        ) else {
            return
        }
        for url in contents where url.pathExtension == "partial" {
            try? fileManager.removeItem(at: url)
        }
    }

    private func digest(for url: URL, mode: ChecksumVerificationMode, expectedSize: Int64) throws -> String {
        switch mode {
        case .sizeOnly:
            return "\(expectedSize)"
        case .partialSHA256:
            return try partialSHA256(for: url, expectedSize: expectedSize)
        case .fullSHA256:
            return try fullSHA256(for: url, expectedSize: expectedSize)
        }
    }

    private func partialSHA256(for url: URL, expectedSize: Int64) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        hasher.update(data: Data("\(expectedSize)".utf8))

        let sampleSize = UInt64(64 * 1_024 * 1_024)
        let fileSize = UInt64(max(expectedSize, 0))
        let offsets: [UInt64]
        if fileSize <= sampleSize * 3 {
            offsets = [0]
        } else {
            offsets = [
                0,
                max(0, (fileSize / 2) - (sampleSize / 2)),
                max(0, fileSize - sampleSize)
            ]
        }

        for offset in offsets {
            try handle.seek(toOffset: offset)
            let length = Int(min(sampleSize, fileSize - offset))
            hasher.update(data: handle.readData(ofLength: length))
        }

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func fullSHA256(for url: URL, expectedSize: Int64) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        hasher.update(data: Data("\(expectedSize)".utf8))
        while autoreleasepool(invoking: {
            let data = handle.readData(ofLength: 8 * 1_024 * 1_024)
            guard !data.isEmpty else { return false }
            hasher.update(data: data)
            return true
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
