import Foundation

public struct BackupPreflightResult: Equatable, Sendable {
    public let backupRoot: String
    public let requiredBytes: Int64
    public let availableBytes: Int64
    public let safetyMarginBytes: Int64

    public var hasEnoughSpace: Bool {
        availableBytes >= requiredBytes + safetyMarginBytes
    }
}

public struct BackupPreflight {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func evaluate(backupRoot: URL, requiredBytes: Int64) throws -> BackupPreflightResult {
        let attributes = try fileManager.attributesOfFileSystem(forPath: backupRoot.path)
        let available = (attributes[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        let margin = requiredBytes == 0 ? 0 : max(Int64(Double(requiredBytes) * 0.05), 50 * 1_000_000_000)
        return BackupPreflightResult(
            backupRoot: backupRoot.path,
            requiredBytes: requiredBytes,
            availableBytes: available,
            safetyMarginBytes: margin
        )
    }
}
