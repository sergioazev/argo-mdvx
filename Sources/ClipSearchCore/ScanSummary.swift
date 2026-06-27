import Foundation

public struct ScanSummary: Equatable, Codable, Sendable {
    public let scannedFiles: Int
    public let matchedFiles: Int
    public let totalBytes: Int64
    public let startedAt: Date
    public let finishedAt: Date

    public init(
        scannedFiles: Int,
        matchedFiles: Int,
        totalBytes: Int64,
        startedAt: Date,
        finishedAt: Date
    ) {
        self.scannedFiles = scannedFiles
        self.matchedFiles = matchedFiles
        self.totalBytes = totalBytes
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }
}
