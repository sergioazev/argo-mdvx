import Foundation

public enum CSVExporter {
    public static func makeCSV(records: [MediaRecord]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let header = [
            "Kind",
            "Name",
            "Project",
            "Location",
            "SizeBytes",
            "Modified",
            "Flags",
            "Path"
        ]
        let rows = records.map { record in
            [
                record.kind.rawValue,
                record.fileName,
                "",
                record.avidLocation.rawValue,
                String(record.sizeBytes),
                record.modifiedAt.map(formatter.string(from:)) ?? "",
                record.flags.map(\.rawValue).sorted().joined(separator: "|"),
                record.path
            ]
        }
        return ([header] + rows)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    public static func makeBackupComparisonCSV(items: [BackupComparisonItem]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let header = [
            "Class",
            "Status",
            "Family",
            "RelativePath",
            "SourceSizeBytes",
            "BackupSizeBytes",
            "SourceModified",
            "BackupModified",
            "SourcePath",
            "BackupPath",
            "RecommendedAction"
        ]
        let rows = items.map { item in
            [
                item.safetyClass.rawValue,
                item.status.rawValue,
                BackupFileFamily.infer(
                    relativePath: item.relativePath,
                    absolutePath: item.source?.path ?? item.backup?.path
                ).rawValue,
                item.relativePath,
                item.source.map { String($0.sizeBytes) } ?? "",
                item.backup.map { String($0.sizeBytes) } ?? "",
                item.source?.modifiedAt.map(formatter.string(from:)) ?? "",
                item.backup?.modifiedAt.map(formatter.string(from:)) ?? "",
                item.source?.path ?? "",
                item.backup?.path ?? "",
                recommendedAction(for: item.status)
            ]
        }
        return ([header] + rows)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    public static func makeBackupUpdateCSV(results: [BackupUpdateItemResult]) -> String {
        let header = [
            "Action",
            "RelativePath",
            "Bytes",
            "Message",
            "SourcePath",
            "TargetPath"
        ]
        let rows = results.map { result in
            [
                result.action.rawValue,
                result.relativePath,
                String(result.bytes),
                result.message,
                result.sourcePath ?? "",
                result.targetPath ?? ""
            ]
        }
        return ([header] + rows)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    public static func makeWorkspaceAnalysisCSV(report: WorkspaceAnalysisReport) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let header = [
            "Section",
            "Name",
            "Count",
            "Bytes",
            "Date",
            "Path",
            "Notes"
        ]
        var rows: [[String]] = []

        rows.append([
            "Summary",
            "Snapshots",
            String(report.snapshots.count),
            "",
            formatter.string(from: report.generatedAt),
            report.databaseURL?.path ?? "",
            "Observed roots: \(report.observedRootCount)"
        ])

        if let score = report.analysisScore {
            rows.append([
                "Summary",
                "Analysis Score",
                String(Int(score)),
                "",
                formatter.string(from: report.generatedAt),
                "",
                "Score is derived from latest backup health, conflicts, warnings, and inventory hygiene."
            ])
        }

        for snapshot in report.snapshots {
            rows.append([
                "Snapshot",
                snapshot.kind.rawValue,
                String(snapshot.mediaDigest.fileCount),
                String(snapshot.mediaDigest.totalBytes),
                formatter.string(from: snapshot.lastSeenAt),
                snapshot.roots.joined(separator: " | "),
                "\(snapshot.title); seen \(snapshot.occurrenceCount)x"
            ])
        }

        appendMetrics(report.kindBreakdown, section: "Media Kind", rows: &rows)
        appendMetrics(report.familyBreakdown, section: "File Family", rows: &rows)
        appendMetrics(report.locationBreakdown, section: "Avid Location", rows: &rows)
        appendMetrics(report.backupStatusBreakdown, section: "Backup Status", rows: &rows)
        appendMetrics(report.backupSafetyBreakdown, section: "Backup Safety", rows: &rows)

        for folder in report.largestFolders {
            rows.append([
                "Largest Folder",
                URL(fileURLWithPath: folder.folder).lastPathComponent,
                String(folder.count),
                String(folder.bytes),
                "",
                folder.folder,
                ""
            ])
        }

        for duplicate in report.duplicateCandidates {
            rows.append([
                "Duplicate Candidate",
                duplicate.fileName,
                String(duplicate.paths.count),
                String(duplicate.sizeBytes),
                "",
                duplicate.paths.joined(separator: " | "),
                "Same file name and size; verify before deleting anything."
            ])
        }

        for orphan in report.orphanCandidates {
            rows.append([
                "Orphan Candidate",
                orphan.fileName,
                "1",
                String(orphan.bytes),
                "",
                orphan.path,
                orphan.kind
            ])
        }

        for warning in report.recentWarnings {
            rows.append([
                "Warning",
                warning.severity.rawValue,
                "1",
                "",
                formatter.string(from: warning.date),
                warning.path ?? "",
                "\(warning.side.rawValue): \(warning.message)"
            ])
        }

        for recommendation in report.recommendations {
            rows.append([
                "Recommendation",
                recommendation.title,
                "",
                "",
                "",
                "",
                "\(recommendation.severity.rawValue): \(recommendation.detail)"
            ])
        }

        return ([header] + rows)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    public static func makeBackupJobsCSV(jobs: [BackupJob]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let header = [
            "Name",
            "HealthBand",
            "LastRun",
            "HealthScore",
            "SourceFiles",
            "BackupFiles",
            "BytesToUpdate",
            "SafeItems",
            "Conflicts",
            "Warnings",
            "LastError",
            "SourceRoot",
            "BackupRoot"
        ]
        let rows: [[String]] = jobs.map { job in
            let lastRun = job.lastRun
            let lastRunDate = lastRun.map { formatter.string(from: $0.ranAt) } ?? ""
            let healthScore = lastRun.map { String(Int($0.healthScore)) } ?? ""
            let sourceFiles = lastRun.map { String($0.sourceFiles) } ?? ""
            let backupFiles = lastRun.map { String($0.backupFiles) } ?? ""
            let bytesToUpdate = lastRun.map { String($0.bytesToUpdate) } ?? ""
            let conflicts = lastRun.map { String($0.conflicts) } ?? ""
            let warnings = lastRun.map { String($0.warnings) } ?? ""

            return [
                job.name,
                job.healthBand.rawValue,
                lastRunDate,
                healthScore,
                sourceFiles,
                backupFiles,
                bytesToUpdate,
                String(job.pendingSafeItems),
                conflicts,
                warnings,
                job.lastError ?? "",
                job.sourceRoot,
                job.backupRoot
            ]
        }
        return ([header] + rows)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    private static func escape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"\(field.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return field
    }

    private static func appendMetrics(
        _ metrics: [WorkspaceMetric],
        section: String,
        rows: inout [[String]]
    ) {
        for metric in metrics {
            rows.append([
                section,
                metric.label,
                String(metric.count),
                String(metric.bytes),
                "",
                "",
                ""
            ])
        }
    }

    private static func recommendedAction(for status: BackupComparisonStatus) -> String {
        switch status {
        case .missingInBackup:
            return "Copy source file to backup"
        case .sourceNewer:
            return "Replace backup file with source file"
        case .sizeMismatch:
            return "Investigate size mismatch before replacing"
        case .newerInBackup:
            return "Review manually; backup is newer"
        case .identical:
            return "No action"
        case .extraInBackup:
            return "Review manually; do not delete automatically"
        }
    }
}
