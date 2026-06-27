import Foundation

public enum BackupJobIdentity {
    public static func signature(sourceRoot: String, backupRoot: String) -> String {
        "\(normalizedPath(sourceRoot)) -> \(normalizedPath(backupRoot))"
    }

    public static func candidateSignatures(sourceRoot: String, backupRoot: String) -> Set<String> {
        let sourceCandidates = rootCandidates(sourceRoot)
        let backupCandidates = rootCandidates(backupRoot)
        var signatures: Set<String> = []
        for source in sourceCandidates {
            for backup in backupCandidates {
                signatures.insert(signature(sourceRoot: source, backupRoot: backup))
            }
        }
        return signatures
    }

    public static func normalizedPath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    private static func rootCandidates(_ path: String) -> Set<String> {
        let normalized = normalizedPath(path)
        var candidates: Set<String> = [normalized]
        let url = URL(fileURLWithPath: normalized)

        if url.lastPathComponent == "Avid MediaFiles" {
            candidates.insert(url.appendingPathComponent("MXF", isDirectory: true).standardizedFileURL.path)
        }

        if url.lastPathComponent == "MXF",
           url.deletingLastPathComponent().lastPathComponent == "Avid MediaFiles" {
            candidates.insert(url.deletingLastPathComponent().standardizedFileURL.path)
        }

        return candidates
    }
}

public struct BackupJobRunDigest: Codable, Hashable, Sendable {
    public let ranAt: Date
    public let healthScore: Double
    public let sourceFiles: Int
    public let backupFiles: Int
    public let bytesToUpdate: Int64
    public let safeToCopy: Int
    public let safeToRefresh: Int
    public let conflicts: Int
    public let manualReview: Int
    public let verified: Int
    public let warnings: Int

    public init(
        ranAt: Date = Date(),
        healthScore: Double,
        sourceFiles: Int,
        backupFiles: Int,
        bytesToUpdate: Int64,
        safeToCopy: Int,
        safeToRefresh: Int,
        conflicts: Int,
        manualReview: Int,
        verified: Int,
        warnings: Int
    ) {
        self.ranAt = ranAt
        self.healthScore = healthScore
        self.sourceFiles = sourceFiles
        self.backupFiles = backupFiles
        self.bytesToUpdate = bytesToUpdate
        self.safeToCopy = safeToCopy
        self.safeToRefresh = safeToRefresh
        self.conflicts = conflicts
        self.manualReview = manualReview
        self.verified = verified
        self.warnings = warnings
    }

    public init(summary: BackupComparisonSummary, warningCount: Int) {
        self.init(
            healthScore: summary.healthScore,
            sourceFiles: summary.sourceFiles,
            backupFiles: summary.backupFiles,
            bytesToUpdate: summary.bytesToUpdate,
            safeToCopy: summary.safeToCopy,
            safeToRefresh: summary.safeToRefresh,
            conflicts: summary.conflicts,
            manualReview: summary.manualReview,
            verified: summary.verified,
            warnings: warningCount
        )
    }
}

public enum BackupJobHealthBand: String, Codable, Sendable {
    case notRun = "Not Run"
    case healthy = "Healthy"
    case attention = "Attention"
    case critical = "Critical"
}

public struct BackupJob: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let sourceRoot: String
    public let backupRoot: String
    public let createdAt: Date
    public let updatedAt: Date
    public let lastRun: BackupJobRunDigest?
    public let lastError: String?

    public init(
        id: UUID = UUID(),
        name: String,
        sourceRoot: String,
        backupRoot: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        lastRun: BackupJobRunDigest? = nil,
        lastError: String? = nil
    ) {
        self.id = id
        self.name = name
        self.sourceRoot = sourceRoot
        self.backupRoot = backupRoot
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastRun = lastRun
        self.lastError = lastError
    }

    public var healthBand: BackupJobHealthBand {
        if lastError != nil {
            return .critical
        }
        guard let lastRun else {
            return .notRun
        }
        if lastRun.conflicts > 0 || lastRun.healthScore < 80 {
            return .critical
        }
        if lastRun.warnings > 0 || lastRun.bytesToUpdate > 0 || lastRun.healthScore < 98 {
            return .attention
        }
        return .healthy
    }

    public var pendingSafeItems: Int {
        guard let lastRun else { return 0 }
        return lastRun.safeToCopy + lastRun.safeToRefresh
    }

    public var analyticsSignature: String {
        BackupJobIdentity.signature(sourceRoot: sourceRoot, backupRoot: backupRoot)
    }

    public var analyticsCandidateSignatures: Set<String> {
        BackupJobIdentity.candidateSignatures(sourceRoot: sourceRoot, backupRoot: backupRoot)
    }

    public func renamed(_ name: String) -> BackupJob {
        BackupJob(
            id: id,
            name: name,
            sourceRoot: sourceRoot,
            backupRoot: backupRoot,
            createdAt: createdAt,
            updatedAt: Date(),
            lastRun: lastRun,
            lastError: lastError
        )
    }

    public func recording(summary: BackupComparisonSummary, warningCount: Int) -> BackupJob {
        BackupJob(
            id: id,
            name: name,
            sourceRoot: sourceRoot,
            backupRoot: backupRoot,
            createdAt: createdAt,
            updatedAt: Date(),
            lastRun: BackupJobRunDigest(summary: summary, warningCount: warningCount),
            lastError: nil
        )
    }

    public func recording(error: String) -> BackupJob {
        BackupJob(
            id: id,
            name: name,
            sourceRoot: sourceRoot,
            backupRoot: backupRoot,
            createdAt: createdAt,
            updatedAt: Date(),
            lastRun: lastRun,
            lastError: error
        )
    }
}

private struct BackupJobsDocument: Codable, Sendable {
    let schemaVersion: Int
    var jobs: [BackupJob]

    static let currentSchemaVersion = 1

    static var empty: BackupJobsDocument {
        BackupJobsDocument(schemaVersion: currentSchemaVersion, jobs: [])
    }
}

public final class BackupJobsDatabase: @unchecked Sendable {
    public let databaseURL: URL

    private let fileManager: FileManager
    private let lock = NSLock()

    public init(databaseURL: URL, fileManager: FileManager = .default) {
        self.databaseURL = databaseURL
        self.fileManager = fileManager
    }

    public static func makeDefault(fileManager: FileManager = .default) throws -> BackupJobsDatabase {
        let directory = try defaultDatabaseDirectory(fileManager: fileManager)
        return BackupJobsDatabase(
            databaseURL: directory.appendingPathComponent("backup-jobs.json", isDirectory: false),
            fileManager: fileManager
        )
    }

    public static func defaultDatabaseDirectory(fileManager: FileManager = .default) throws -> URL {
        guard let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw CocoaError(.fileNoSuchFile)
        }
        return support
            .appendingPathComponent("ARGO MDVx", isDirectory: true)
            .appendingPathComponent("Jobs", isDirectory: true)
    }

    public func loadJobs() throws -> [BackupJob] {
        lock.lock()
        defer { lock.unlock() }
        return try loadDocumentLocked().jobs.sorted(by: sortJobs)
    }

    public func upsert(_ job: BackupJob) throws -> [BackupJob] {
        lock.lock()
        defer { lock.unlock() }
        var document = try loadDocumentLocked()
        if let index = document.jobs.firstIndex(where: { $0.id == job.id }) {
            document.jobs[index] = job
        } else {
            document.jobs.append(job)
        }
        document.jobs.sort(by: sortJobs)
        try saveDocumentLocked(document)
        return document.jobs
    }

    public func delete(id: BackupJob.ID) throws -> [BackupJob] {
        lock.lock()
        defer { lock.unlock() }
        var document = try loadDocumentLocked()
        document.jobs.removeAll { $0.id == id }
        document.jobs.sort(by: sortJobs)
        try saveDocumentLocked(document)
        return document.jobs
    }

    public func recordRun(jobID: BackupJob.ID, summary: BackupComparisonSummary, warningCount: Int) throws -> [BackupJob] {
        lock.lock()
        defer { lock.unlock() }
        var document = try loadDocumentLocked()
        guard let index = document.jobs.firstIndex(where: { $0.id == jobID }) else {
            return document.jobs.sorted(by: sortJobs)
        }
        document.jobs[index] = document.jobs[index].recording(summary: summary, warningCount: warningCount)
        document.jobs.sort(by: sortJobs)
        try saveDocumentLocked(document)
        return document.jobs
    }

    public func recordError(jobID: BackupJob.ID, message: String) throws -> [BackupJob] {
        lock.lock()
        defer { lock.unlock() }
        var document = try loadDocumentLocked()
        guard let index = document.jobs.firstIndex(where: { $0.id == jobID }) else {
            return document.jobs.sorted(by: sortJobs)
        }
        document.jobs[index] = document.jobs[index].recording(error: message)
        document.jobs.sort(by: sortJobs)
        try saveDocumentLocked(document)
        return document.jobs
    }

    private func loadDocumentLocked() throws -> BackupJobsDocument {
        guard fileManager.fileExists(atPath: databaseURL.path) else {
            return .empty
        }
        let data = try Data(contentsOf: databaseURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BackupJobsDocument.self, from: data)
    }

    private func saveDocumentLocked(_ document: BackupJobsDocument) throws {
        try fileManager.createDirectory(
            at: databaseURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(document)
        try data.write(to: databaseURL, options: [.atomic])
    }

    private func sortJobs(_ lhs: BackupJob, _ rhs: BackupJob) -> Bool {
        let lhsBand = bandRank(lhs.healthBand)
        let rhsBand = bandRank(rhs.healthBand)
        if lhsBand == rhsBand {
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        return lhsBand < rhsBand
    }

    private func bandRank(_ band: BackupJobHealthBand) -> Int {
        switch band {
        case .critical:
            return 0
        case .attention:
            return 1
        case .notRun:
            return 2
        case .healthy:
            return 3
        }
    }
}
