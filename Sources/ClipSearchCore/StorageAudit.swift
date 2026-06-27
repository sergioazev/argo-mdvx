import Foundation

/// Project-Parking-style storage audit for Avid `MXF` folders.
///
/// For each `Avid MediaFiles/MXF/<bucket>` folder it cross-references the media
/// files physically present on disk against the set the local `msmFMID.pmr`
/// index registers, classifying:
///
/// - **orphans**: media on disk that the database does not reference. Safe-to-
///   review reclaimable storage (the high-value Project Parking use case).
/// - **dangling**: names the `.pmr` references but that are missing on disk
///   (broken media, relinks needed).
/// - **registered**: present on disk *and* in the index (healthy).
///
/// The audit never deletes anything — it reports. Deletion is a separate,
/// double-confirmed action in the UI layer.
public struct StorageAudit {
    private let fileManager: FileManager
    private let parser: PMRParser

    public init(fileManager: FileManager = .default, parser: PMRParser = PMRParser()) {
        self.fileManager = fileManager
        self.parser = parser
    }

    public func audit(roots: [URL]) -> AuditReport {
        let startedAt = Date()
        var folders: [FolderAudit] = []

        for root in roots {
            for mxfFolder in mxfBucketFolders(under: root) {
                if let folderAudit = auditFolder(mxfFolder) {
                    folders.append(folderAudit)
                }
            }
        }

        folders.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        return AuditReport(folders: folders, startedAt: startedAt, finishedAt: Date())
    }

    /// Audits a single `MXF/<bucket>` folder containing media + a `.pmr` index.
    func auditFolder(_ folder: URL) -> FolderAudit? {
        let diskFiles = mediaFiles(in: folder)
        guard !diskFiles.isEmpty || pmrURL(in: folder) != nil else { return nil }

        let registered: Set<String>
        let hasIndex: Bool
        if let pmr = pmrURL(in: folder), let result = try? parser.parse(fileURL: pmr) {
            registered = result.registeredFileNames
            hasIndex = true
        } else {
            registered = []
            hasIndex = false
        }

        let diskNames = Set(diskFiles.keys)
        // Without an index every file looks orphaned, which is misleading — flag
        // the missing index instead and treat all files as unverified.
        let orphanNames = hasIndex ? diskNames.subtracting(registered) : []
        let danglingNames = hasIndex ? registered.subtracting(diskNames) : []
        let registeredOnDisk = diskNames.intersection(registered)

        let orphans = orphanNames
            .compactMap { name in diskFiles[name].map { AuditFile(fileName: name, sizeBytes: $0) } }
            .sorted { $0.fileName.localizedStandardCompare($1.fileName) == .orderedAscending }

        let dangling = danglingNames.sorted { $0.localizedStandardCompare($1) == .orderedAscending }

        let registeredBytes = registeredOnDisk.reduce(Int64(0)) { $0 + (diskFiles[$1] ?? 0) }

        return FolderAudit(
            path: folder.path,
            hasIndex: hasIndex,
            mediaFileCount: diskFiles.count,
            registeredCount: registeredOnDisk.count,
            registeredBytes: registeredBytes,
            orphans: orphans,
            danglingReferences: dangling
        )
    }

    // MARK: - Filesystem helpers

    /// Finds `Avid MediaFiles/MXF/<bucket>` leaf folders under a root. Accepts a
    /// root that is a volume, an `Avid MediaFiles` folder, an `MXF` folder, or a
    /// single bucket folder.
    private func mxfBucketFolders(under root: URL) -> [URL] {
        var buckets: [URL] = []
        let resourceKeys: [URLResourceKey] = [.isDirectoryKey]
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: resourceKeys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            // Root may itself be a bucket folder.
            return containsMedia(root) ? [root] : []
        }

        for case let url as URL in enumerator {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            guard isDir else { continue }
            // A bucket is any directory inside `.../Avid MediaFiles/MXF/`.
            if url.deletingLastPathComponent().lastPathComponent == "MXF",
               url.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent == "Avid MediaFiles" {
                buckets.append(url)
                enumerator.skipDescendants()
            }
        }
        if buckets.isEmpty, containsMedia(root) {
            buckets.append(root)
        }
        return buckets
    }

    private func containsMedia(_ folder: URL) -> Bool {
        !mediaFiles(in: folder).isEmpty || pmrURL(in: folder) != nil
    }

    /// Map of media file name -> size in bytes for one folder (non-recursive).
    private func mediaFiles(in folder: URL) -> [String: Int64] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return [:]
        }
        var result: [String: Int64] = [:]
        for url in entries {
            let ext = url.pathExtension.lowercased()
            guard ext == "mxf" || ext == "omf" else { continue }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            result[url.lastPathComponent] = Int64(values?.fileSize ?? 0)
        }
        return result
    }

    private func pmrURL(in folder: URL) -> URL? {
        let candidate = folder.appendingPathComponent("msmFMID.pmr")
        return fileManager.fileExists(atPath: candidate.path) ? candidate : nil
    }
}
