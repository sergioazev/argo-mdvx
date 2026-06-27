import ClipSearchCore
import SwiftUI

struct BackupCompareView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(spacing: 0) {
            CompareHeaderView(store: store)
            if let updateResult = store.backupUpdateResult {
                Divider()
                BackupUpdateResultView(store: store, result: updateResult)
            }
            Divider()
            CompareStatusBar(store: store)
            if !store.comparisonWarnings.isEmpty {
                Divider()
                CompareWarningsView(warnings: store.comparisonWarnings)
            }
            Divider()
            CompareTableView(store: store)
        }
        .searchable(text: $store.comparisonSearchText, placement: .toolbar, prompt: "Search relative path or status")
        .sheet(isPresented: $store.isConflictResolverPresented) {
            ConflictResolverView(store: store)
                .frame(minWidth: 880, minHeight: 520)
        }
    }
}

private struct CompareHeaderView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                FolderPickerCard(
                    title: "Source",
                    subtitle: "Current Avid MediaFiles/MXF folder",
                    path: store.compareSourceRoot?.path,
                    normalizedPath: store.comparisonSummary?.sourceRoot,
                    systemImage: "externaldrive.fill",
                    action: store.selectCompareSourceFolder
                )

                FolderPickerCard(
                    title: "Backup",
                    subtitle: "Backup folder to update",
                    path: store.compareBackupRoot?.path,
                    normalizedPath: store.comparisonSummary?.backupRoot,
                    systemImage: "externaldrive.badge.checkmark",
                    action: store.selectCompareBackupFolder
                )
            }

            HStack {
                Button {
                    store.runBackupComparison()
                } label: {
                    Label("Compare", systemImage: "arrow.left.arrow.right")
                }
                .disabled(store.compareSourceRoot == nil || store.compareBackupRoot == nil || store.isComparing)

                Button {
                    store.exportBackupComparisonCSV()
                } label: {
                    Label("Export Plan CSV", systemImage: "square.and.arrow.down")
                }
                .disabled(store.filteredComparisonItems.isEmpty)

                Button {
                    store.copySafeBackupItems()
                } label: {
                    Label("Copy Safe Items", systemImage: "doc.on.doc")
                }
                .disabled(store.safeBackupUpdateItems.isEmpty || store.isComparing || store.isUpdatingBackup)

                Button {
                    store.resumeInterruptedCopy()
                } label: {
                    Label("Resume Copy", systemImage: "arrow.clockwise")
                }
                .disabled(store.safeBackupUpdateItems.isEmpty || store.isComparing || store.isUpdatingBackup)

                Button {
                    store.isConflictResolverPresented = true
                } label: {
                    Label("Resolve Conflicts", systemImage: "exclamationmark.triangle")
                }
                .disabled(store.conflictItems.isEmpty)

                Picker("Verify", selection: $store.checksumVerificationMode) {
                    ForEach(ChecksumVerificationMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 150)

                Spacer()

                if store.isUpdatingBackup {
                    ProgressView()
                        .controlSize(.small)
                    Text("Copying safe items")
                        .foregroundStyle(.secondary)
                } else if store.isComparing {
                    ProgressView()
                        .controlSize(.small)
                    Text("Comparing")
                        .foregroundStyle(.secondary)
                } else if let summary = store.comparisonSummary {
                    Text("\(summary.items) compared")
                    Text(ByteCountFormatter.clipSearch.string(fromByteCount: summary.bytesToUpdate))
                        .foregroundStyle(.secondary)
                    Text("safe update")
                        .foregroundStyle(.secondary)
                    if summary.conflicts > 0 {
                        Text("\(summary.conflicts) conflicts")
                            .foregroundStyle(.red)
                    }
                    if summary.warningCount > 0 {
                        Text("\(summary.warningCount) warnings")
                            .foregroundStyle(.orange)
                    }
                    Text("Health \(Int(summary.healthScore))%")
                        .foregroundStyle(healthColor(summary.healthScore))
                }
            }

            if store.isUpdatingBackup, let progress = store.backupUpdateProgress {
                BackupCopyProgressView(progress: progress)
            }

            if let summary = store.comparisonSummary {
                HStack(spacing: 14) {
                    SummaryPill(title: "Safe Copy", value: summary.safeToCopy, color: .blue)
                    SummaryPill(title: "Safe Refresh", value: summary.safeToRefresh, color: .orange)
                    SummaryPill(title: "Conflicts", value: summary.conflicts, color: .red)
                    SummaryPill(title: "Review", value: summary.manualReview, color: .secondary)
                    SummaryPill(title: "Verified", value: summary.verified, color: .green)
                    SummaryPill(title: "DB", value: summary.sourceDatabaseFiles, color: .secondary)
                    SummaryPill(title: "AVB/AAF", value: summary.sourceBinFiles, color: .secondary)
                    SummaryPill(title: "AMA", value: summary.sourceAMAItems, color: .secondary)
                    Spacer()
                    Text("Source \(summary.sourceFiles) files / Backup \(summary.backupFiles) files")
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
            }
        }
        .padding(14)
    }

    private func healthColor(_ score: Double) -> Color {
        if score >= 98 { return .green }
        if score >= 85 { return .orange }
        return .red
    }
}

private struct BackupCopyProgressView: View {
    let progress: BackupUpdateProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ProgressView(value: progress.fractionCompleted)
                .progressViewStyle(.linear)

            HStack {
                Text("\(progress.completedItems) of \(progress.totalItems) files")
                Text(ByteCountFormatter.clipSearch.string(fromByteCount: progress.completedBytes))
                Text("of")
                    .foregroundStyle(.secondary)
                Text(ByteCountFormatter.clipSearch.string(fromByteCount: progress.totalBytes))
                Spacer()
                Text("\(Int(progress.fractionCompleted * 100))%")
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let current = progress.currentRelativePath {
                Text(current)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.top, 2)
    }
}

private struct BackupUpdateResultView: View {
    @ObservedObject var store: ScannerStore
    let result: BackupUpdateResult

    var body: some View {
        HStack(spacing: 14) {
            Label("Last copy", systemImage: result.summary.failed > 0 ? "exclamationmark.triangle" : "checkmark.circle")
                .foregroundStyle(result.summary.failed > 0 ? .orange : .green)
            Text("Copied \(result.summary.copied)")
            Text("Refreshed \(result.summary.refreshed)")
            Text("Failed \(result.summary.failed)")
                .foregroundStyle(result.summary.failed > 0 ? .red : .secondary)
            Text(ByteCountFormatter.clipSearch.string(fromByteCount: result.summary.bytesCopied))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                store.exportBackupUpdateCSV()
            } label: {
                Label("Export Copy Log", systemImage: "square.and.arrow.down")
            }
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

private struct SummaryPill: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        Text("\(title): \(value)")
            .foregroundStyle(color)
    }
}

private struct FolderPickerCard: View {
    let title: String
    let subtitle: String
    let path: String?
    let normalizedPath: String?
    let systemImage: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                Spacer()
                Button("Choose", action: action)
            }
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(path ?? "No folder selected")
                .font(.system(.caption, design: .monospaced))
                .lineLimit(2)
                .textSelection(.enabled)
                .foregroundStyle(path == nil ? .tertiary : .primary)
            if let normalizedPath, normalizedPath != path {
                Text("Using: \(normalizedPath)")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct CompareWarningsView: View {
    let warnings: [BackupScanWarning]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("\(warnings.count) scan warning\(warnings.count == 1 ? "" : "s")", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Spacer()
            }
            ForEach(warnings.prefix(4)) { warning in
                Text("\(warning.side.rawValue): \(warning.message)\(warning.path.map { " - \($0)" } ?? "")")
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(warning.severity == .error ? .red : .secondary)
            }
            if warnings.count > 4 {
                Text("Export the plan CSV or inspect roots for the remaining warnings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

private struct CompareStatusBar: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(BackupComparisonStatus.allCases, id: \.self) { status in
                    Toggle(isOn: Binding(
                        get: { store.enabledComparisonStatuses.contains(status) },
                        set: { isOn in
                            if isOn {
                                store.enabledComparisonStatuses.insert(status)
                            } else {
                                store.enabledComparisonStatuses.remove(status)
                            }
                        }
                    )) {
                        Text("\(status.rawValue) \(count(for: status))")
                    }
                    .toggleStyle(.button)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)

            HStack(spacing: 10) {
                ForEach(BackupFileFamily.allCases, id: \.self) { family in
                    Toggle(isOn: Binding(
                        get: { store.enabledFileFamilies.contains(family) },
                        set: { isOn in
                            if isOn {
                                store.enabledFileFamilies.insert(family)
                            } else {
                                store.enabledFileFamilies.remove(family)
                            }
                        }
                    )) {
                        Text("\(family.rawValue) \(count(for: family))")
                    }
                    .toggleStyle(.button)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
    }

    private func count(for status: BackupComparisonStatus) -> Int {
        store.comparisonItems.filter { $0.status == status }.count
    }

    private func count(for family: BackupFileFamily) -> Int {
        store.comparisonItems.filter {
            BackupFileFamily.infer(
                relativePath: $0.relativePath,
                absolutePath: $0.source?.path ?? $0.backup?.path
            ) == family
        }.count
    }
}

private struct CompareTableView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        if store.comparisonItems.isEmpty && !store.isComparing {
            ContentUnavailableView {
                Label("No Backup Comparison", systemImage: "externaldrive.badge.questionmark")
            } description: {
                Text("Choose source and backup folders, then compare. The result is read-only.")
            }
        } else {
            Table(store.filteredComparisonItems) {
                TableColumn("Class") { item in
                    Text(item.safetyClass.rawValue)
                        .foregroundStyle(color(for: item.safetyClass))
                }
                .width(min: 120, ideal: 150)

                TableColumn("Status") { item in
                    Text(item.status.rawValue)
                        .foregroundStyle(color(for: item.safetyClass))
                }
                .width(min: 130, ideal: 160)

                TableColumn("Relative Path") { item in
                    Text(item.relativePath)
                        .lineLimit(1)
                }
                .width(min: 320, ideal: 520)

                TableColumn("Source Size") { item in
                    Text(item.source.map { ByteCountFormatter.clipSearch.string(fromByteCount: $0.sizeBytes) } ?? "-")
                        .monospacedDigit()
                }
                .width(min: 100, ideal: 120)

                TableColumn("Backup Size") { item in
                    Text(item.backup.map { ByteCountFormatter.clipSearch.string(fromByteCount: $0.sizeBytes) } ?? "-")
                        .monospacedDigit()
                }
                .width(min: 100, ideal: 120)

                TableColumn("Source Modified") { item in
                    Text(item.source?.modifiedAt.map(DateFormatter.clipSearch.string(from:)) ?? "-")
                }
                .width(min: 150, ideal: 180)

                TableColumn("Backup Modified") { item in
                    Text(item.backup?.modifiedAt.map(DateFormatter.clipSearch.string(from:)) ?? "-")
                }
                .width(min: 150, ideal: 180)
            }
            .contextMenu(forSelectionType: BackupComparisonItem.ID.self) { ids in
                Button("Reveal Source in Finder") {
                    reveal(ids: ids, preferSource: true)
                }
                Button("Reveal Backup in Finder") {
                    reveal(ids: ids, preferSource: false)
                }
            }
        }
    }

    private func reveal(ids: Set<BackupComparisonItem.ID>, preferSource: Bool) {
        guard let id = ids.first,
              let item = store.comparisonItems.first(where: { $0.id == id }) else {
            return
        }
        store.revealComparisonItem(item, preferSource: preferSource)
    }

    private func color(for safetyClass: BackupSafetyClass) -> Color {
        switch safetyClass {
        case .safeToCopy:
            return .blue
        case .safeToRefresh:
            return .orange
        case .conflict:
            return .red
        case .manualReview:
            return .secondary
        case .verified:
            return .green
        }
    }
}

struct ConflictResolverView: View {
    @ObservedObject var store: ScannerStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Conflict Resolver")
                    .font(.title2)
                    .bold()
                Spacer()
                Button("Close") {
                    dismiss()
                }
            }

            Text("Conflicts are never copied automatically. Review size mismatches and backup-newer files manually, or overwrite the backup with the source.")
                .foregroundStyle(.secondary)

            HStack {
                Button(role: .destructive) {
                    store.overwriteConflictsWithSource()
                } label: {
                    Label("Overwrite All with Source", systemImage: "exclamationmark.triangle")
                }
                .disabled(store.conflictItems.allSatisfy { $0.source == nil })
                Spacer()
                Text("\(store.conflictItems.count) conflict\(store.conflictItems.count == 1 ? "" : "s")")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Table(store.conflictItems) {
                TableColumn("Status") { item in
                    Text(item.status.rawValue)
                        .foregroundStyle(.red)
                }
                .width(min: 130, ideal: 160)

                TableColumn("Relative Path") { item in
                    Text(item.relativePath)
                        .lineLimit(1)
                }
                .width(min: 300, ideal: 480)

                TableColumn("Source") { item in
                    Text(item.source.map { ByteCountFormatter.clipSearch.string(fromByteCount: $0.sizeBytes) } ?? "-")
                        .monospacedDigit()
                }
                .width(min: 100, ideal: 120)

                TableColumn("Backup") { item in
                    Text(item.backup.map { ByteCountFormatter.clipSearch.string(fromByteCount: $0.sizeBytes) } ?? "-")
                        .monospacedDigit()
                }
                .width(min: 100, ideal: 120)

                TableColumn("Actions") { item in
                    HStack {
                        Button("Source") {
                            store.revealComparisonItem(item, preferSource: true)
                        }
                        .disabled(item.source == nil)
                        Button("Backup") {
                            store.revealComparisonItem(item, preferSource: false)
                        }
                        .disabled(item.backup == nil)
                        Button(role: .destructive) {
                            store.overwriteConflictsWithSource([item])
                        } label: {
                            Text("Overwrite")
                        }
                        .disabled(item.source == nil)
                    }
                }
                .width(min: 230, ideal: 270)
            }
        }
        .padding(18)
    }
}
