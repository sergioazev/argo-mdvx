import ClipSearchCore
import SwiftUI

struct WorkspaceAnalysisView: View {
    @ObservedObject var store: ScannerStore

    private var report: WorkspaceAnalysisReport {
        store.workspaceAnalysisReport
    }

    var body: some View {
        VStack(spacing: 0) {
            WorkspaceAnalysisHeader(store: store)
            Divider()
            if report.snapshots.isEmpty {
                ContentUnavailableView {
                    Label("No Analytics Database", systemImage: "chart.bar.doc.horizontal")
                } description: {
                    Text("Run Inventory or Backup Compare. ARGO MDVx will store snapshots automatically.")
                } actions: {
                    Button("Refresh") {
                        store.refreshWorkspaceAnalysis()
                    }
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        SummaryGrid(report: report)
                        LatestSnapshotSection(report: report)
                        BreakdownsSection(report: report)
                        RiskSection(report: report)
                        HistorySection(report: report)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

private struct WorkspaceAnalysisHeader: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Label("Workspace Analysis", systemImage: "chart.bar.xaxis")
                    .font(.headline)

                if store.isRefreshingWorkspaceAnalysis {
                    ProgressView()
                        .controlSize(.small)
                }

                Spacer()

                Button {
                    store.refreshWorkspaceAnalysis()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }

                Button {
                    store.exportWorkspaceAnalysisCSV()
                } label: {
                    Label("Export CSV", systemImage: "square.and.arrow.down")
                }
                .disabled(store.workspaceAnalysisReport.snapshots.isEmpty)

                Button {
                    store.revealAnalyticsDatabase()
                } label: {
                    Label("Reveal DB", systemImage: "folder")
                }
                .disabled(store.analyticsDatabaseURL == nil)

                Button {
                    store.compactWorkspaceAnalytics()
                } label: {
                    Label("Compact DB", systemImage: "arrow.down.doc")
                }
                .disabled(store.workspaceAnalysisReport.snapshots.isEmpty || store.isRefreshingWorkspaceAnalysis)

                Button(role: .destructive) {
                    store.clearWorkspaceAnalytics()
                } label: {
                    Label("Clear DB", systemImage: "trash")
                }
                .disabled(store.workspaceAnalysisReport.snapshots.isEmpty)
            }

            HStack(spacing: 10) {
                if let databaseURL = store.analyticsDatabaseURL {
                    Text(databaseURL.path)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }

                if let message = store.analyticsStatusMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private struct SummaryGrid: View {
    let report: WorkspaceAnalysisReport

    var body: some View {
        LazyVGrid(columns: [
            GridItem(.adaptive(minimum: 180), spacing: 10, alignment: .leading)
        ], spacing: 10) {
            AnalysisCard(
                title: "Snapshots",
                value: "\(report.snapshots.count)",
                detail: "\(report.observedRootCount) observed root\(report.observedRootCount == 1 ? "" : "s")",
                color: .primary
            )

            AnalysisCard(
                title: "Latest Files",
                value: "\(report.latestFileCount)",
                detail: ByteCountFormatter.clipSearch.string(fromByteCount: report.latestTotalBytes),
                color: .primary
            )

            AnalysisCard(
                title: "Analysis Score",
                value: report.analysisScore.map { "\(Int($0))%" } ?? "-",
                detail: "Derived from latest scan and compare",
                color: scoreColor(report.analysisScore)
            )

            AnalysisCard(
                title: "Backup Health",
                value: latestHealthText,
                detail: latestCompareDetail,
                color: scoreColor(report.latestComparison?.comparisonDigest?.healthScore)
            )

            AnalysisCard(
                title: "Warnings",
                value: "\(report.recentWarnings.count)",
                detail: "Recent scan/comparison warnings",
                color: report.recentWarnings.isEmpty ? .green : .orange
            )

            AnalysisCard(
                title: "Duplicates",
                value: "\(report.duplicateCandidates.count)",
                detail: "Same name and size groups",
                color: report.duplicateCandidates.isEmpty ? Color.secondary : Color.orange
            )
        }
    }

    private var latestHealthText: String {
        guard let score = report.latestComparison?.comparisonDigest?.healthScore else { return "-" }
        return "\(Int(score))%"
    }

    private var latestCompareDetail: String {
        guard let digest = report.latestComparison?.comparisonDigest else {
            return "No backup comparison yet"
        }
        return "\(digest.conflicts) conflicts / \(ByteCountFormatter.clipSearch.string(fromByteCount: digest.bytesToUpdate)) to update"
    }

    private func scoreColor(_ score: Double?) -> Color {
        guard let score else { return .secondary }
        if score >= 95 { return .green }
        if score >= 80 { return .orange }
        return .red
    }
}

private struct AnalysisCard: View {
    let title: String
    let value: String
    let detail: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3)
                .bold()
                .foregroundStyle(color)
                .monospacedDigit()
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct LatestSnapshotSection: View {
    let report: WorkspaceAnalysisReport

    var body: some View {
        AnalysisSection(title: "Latest Snapshots", systemImage: "clock.arrow.circlepath") {
            VStack(alignment: .leading, spacing: 12) {
                if let latestInventory = report.latestInventory {
                    SnapshotDigestView(snapshot: latestInventory)
                } else {
                    EmptyLine(text: "No inventory scan stored yet.")
                }

                if let latestComparison = report.latestComparison {
                    SnapshotDigestView(snapshot: latestComparison)
                } else {
                    EmptyLine(text: "No backup comparison stored yet.")
                }
            }
        }
    }
}

private struct SnapshotDigestView: View {
    let snapshot: WorkspaceAnalyticsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(snapshot.kind.rawValue, systemImage: snapshot.kind == .inventory ? "externaldrive" : "arrow.left.arrow.right")
                    .font(.headline)
                Spacer()
                Text(DateFormatter.clipSearch.string(from: snapshot.lastSeenAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(snapshot.title)
                .foregroundStyle(.secondary)

            HStack(spacing: 14) {
                Text("\(snapshot.mediaDigest.fileCount) files")
                Text(ByteCountFormatter.clipSearch.string(fromByteCount: snapshot.mediaDigest.totalBytes))
                if snapshot.occurrenceCount > 1 {
                    Text("Seen \(snapshot.occurrenceCount)x")
                        .foregroundStyle(.secondary)
                }
                if let comparison = snapshot.comparisonDigest {
                    Text("\(comparison.conflicts) conflicts")
                        .foregroundStyle(comparison.conflicts == 0 ? Color.secondary : Color.red)
                    Text("Health \(Int(comparison.healthScore))%")
                        .foregroundStyle(comparison.healthScore >= 95 ? .green : .orange)
                } else {
                    Text("\(snapshot.mediaDigest.orphanCandidates) orphan candidates")
                    Text("\(snapshot.mediaDigest.databaseFiles) DB files")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            ForEach(snapshot.roots, id: \.self) { root in
                Text(root)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct BreakdownsSection: View {
    let report: WorkspaceAnalysisReport

    var body: some View {
        AnalysisSection(title: "Breakdowns", systemImage: "list.bullet.rectangle") {
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 260), spacing: 14, alignment: .top)
            ], alignment: .leading, spacing: 14) {
                MetricList(title: "Media Kind", metrics: report.kindBreakdown)
                MetricList(title: "File Family", metrics: report.familyBreakdown)
                MetricList(title: "Avid Location", metrics: report.locationBreakdown)
                MetricList(title: "Backup Status", metrics: report.backupStatusBreakdown)
                MetricList(title: "Safety Class", metrics: report.backupSafetyBreakdown)
            }
        }
    }
}

private struct MetricList: View {
    let title: String
    let metrics: [WorkspaceMetric]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            if metrics.isEmpty {
                EmptyLine(text: "No data")
            } else {
                ForEach(metrics) { metric in
                    HStack {
                        Text(metric.label)
                            .lineLimit(1)
                        Spacer()
                        Text("\(metric.count)")
                            .monospacedDigit()
                        Text(ByteCountFormatter.clipSearch.string(fromByteCount: metric.bytes))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .font(.caption)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct RiskSection: View {
    let report: WorkspaceAnalysisReport

    var body: some View {
        AnalysisSection(title: "Operational Risks", systemImage: "exclamationmark.triangle") {
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 360), spacing: 14, alignment: .top)
            ], alignment: .leading, spacing: 14) {
                RecommendationList(recommendations: report.recommendations)
                LargestFoldersList(folders: report.largestFolders)
                DuplicateList(duplicates: report.duplicateCandidates)
                OrphanList(orphans: report.orphanCandidates)
                WarningList(warnings: report.recentWarnings)
            }
        }
    }
}

private struct RecommendationList: View {
    let recommendations: [WorkspaceRecommendation]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recommendations")
                .font(.headline)
            ForEach(recommendations) { recommendation in
                VStack(alignment: .leading, spacing: 3) {
                    Label(recommendation.title, systemImage: icon(for: recommendation.severity))
                        .foregroundStyle(color(for: recommendation.severity))
                    Text(recommendation.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func icon(for severity: WorkspaceRecommendation.Severity) -> String {
        switch severity {
        case .info:
            return "info.circle"
        case .warning:
            return "exclamationmark.triangle"
        case .critical:
            return "xmark.octagon"
        }
    }

    private func color(for severity: WorkspaceRecommendation.Severity) -> Color {
        switch severity {
        case .info:
            return .secondary
        case .warning:
            return .orange
        case .critical:
            return .red
        }
    }
}

private struct LargestFoldersList: View {
    let folders: [WorkspaceFolderStat]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Largest Folders")
                .font(.headline)
            if folders.isEmpty {
                EmptyLine(text: "No inventory folders yet.")
            } else {
                ForEach(folders.prefix(8)) { folder in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(URL(fileURLWithPath: folder.folder).lastPathComponent)
                                .lineLimit(1)
                            Spacer()
                            Text(ByteCountFormatter.clipSearch.string(fromByteCount: folder.bytes))
                                .monospacedDigit()
                        }
                        Text(folder.folder)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    .font(.caption)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct DuplicateList: View {
    let duplicates: [WorkspaceDuplicateCandidate]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Duplicate Candidates")
                .font(.headline)
            if duplicates.isEmpty {
                EmptyLine(text: "No repeated name/size groups.")
            } else {
                ForEach(duplicates.prefix(8)) { duplicate in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(duplicate.fileName)
                                .lineLimit(1)
                            Spacer()
                            Text("\(duplicate.paths.count)x")
                            Text(ByteCountFormatter.clipSearch.string(fromByteCount: duplicate.sizeBytes))
                                .foregroundStyle(.secondary)
                        }
                        Text(duplicate.paths.first ?? "")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    .font(.caption)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct OrphanList: View {
    let orphans: [WorkspacePathStat]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Orphan Candidates")
                .font(.headline)
            if orphans.isEmpty {
                EmptyLine(text: "No MXF outside managed roots.")
            } else {
                ForEach(orphans.prefix(8)) { orphan in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(orphan.fileName)
                                .lineLimit(1)
                            Spacer()
                            Text(ByteCountFormatter.clipSearch.string(fromByteCount: orphan.bytes))
                                .foregroundStyle(.secondary)
                        }
                        Text(orphan.path)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    .font(.caption)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct WarningList: View {
    let warnings: [WorkspaceWarningDigest]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recent Warnings")
                .font(.headline)
            if warnings.isEmpty {
                EmptyLine(text: "No warnings stored.")
            } else {
                ForEach(warnings.prefix(8)) { warning in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(warning.severity.rawValue)
                                .foregroundStyle(warning.severity == .error ? .red : .orange)
                            Text(warning.side.rawValue)
                            Spacer()
                            Text(DateFormatter.clipSearch.string(from: warning.date))
                                .foregroundStyle(.secondary)
                        }
                        Text(warning.message)
                            .lineLimit(2)
                        if let path = warning.path {
                            Text(path)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                        }
                    }
                    .font(.caption)
                }
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct HistorySection: View {
    let report: WorkspaceAnalysisReport

    var body: some View {
        AnalysisSection(title: "History", systemImage: "calendar") {
            VStack(alignment: .leading, spacing: 8) {
                if !report.growthHistory.isEmpty {
                    Text("Inventory Growth")
                        .font(.headline)
                    ForEach(report.growthHistory.suffix(8)) { point in
                        HStack {
                            Text(DateFormatter.clipSearch.string(from: point.date))
                            Text(point.rootSummary)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(point.fileCount) files")
                            Text(ByteCountFormatter.clipSearch.string(fromByteCount: point.bytes))
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                    }
                }

                if !report.backupHealthHistory.isEmpty {
                    Divider()
                    Text("Backup Health")
                        .font(.headline)
                    ForEach(report.backupHealthHistory.suffix(8)) { point in
                        HStack {
                            Text(DateFormatter.clipSearch.string(from: point.date))
                            Spacer()
                            Text("Health \(Int(point.healthScore))%")
                                .foregroundStyle(point.healthScore >= 95 ? .green : .orange)
                            Text("\(point.conflicts) conflicts")
                            Text(ByteCountFormatter.clipSearch.string(fromByteCount: point.bytesToUpdate))
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                    }
                }

                Divider()

                Text("Stored Snapshots")
                    .font(.headline)
                ForEach(report.snapshots.prefix(12)) { snapshot in
                    HStack {
                        Text(DateFormatter.clipSearch.string(from: snapshot.lastSeenAt))
                        Text(snapshot.kind.rawValue)
                            .foregroundStyle(.secondary)
                        Text(snapshot.title)
                            .lineLimit(1)
                        Spacer()
                        Text("\(snapshot.mediaDigest.fileCount)")
                            .monospacedDigit()
                        Text(ByteCountFormatter.clipSearch.string(fromByteCount: snapshot.mediaDigest.totalBytes))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .font(.caption)
                }
            }
            .padding(12)
            .background(.thinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

private struct AnalysisSection<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.title3)
                .bold()
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct EmptyLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
