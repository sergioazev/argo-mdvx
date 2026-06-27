import ClipSearchCore
import SwiftUI

struct InspectorView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let record = store.selectedRecord {
                Label(record.kind.rawValue, systemImage: iconName(for: record.kind))
                    .font(.headline)

                InfoRow(title: "Name", value: record.fileName)
                InfoRow(title: "Location", value: record.avidLocation.rawValue)
                InfoRow(title: "Size", value: ByteCountFormatter.clipSearch.string(fromByteCount: record.sizeBytes))
                InfoRow(title: "Modified", value: record.modifiedAt.map(DateFormatter.clipSearch.string(from:)) ?? "Unknown")
                InfoRow(title: "Flags", value: record.flags.map(\.rawValue).sorted().joined(separator: ", "))

                Divider()

                Text("Path")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(record.path)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)

                Button {
                    store.revealInFinder(record)
                } label: {
                    Label("Reveal in Finder", systemImage: "finder")
                }

                Spacer()
            } else {
                ContentUnavailableView("No Selection", systemImage: "sidebar.right")
            }
        }
        .padding(16)
    }

    private func iconName(for kind: MediaKind) -> String {
        switch kind {
        case .mxf, .omf:
            return "film"
        case .audio:
            return "waveform"
        case .amaMetadata:
            return "link"
        case .avidDatabase:
            return "cylinder.split.1x2"
        case .avidBin:
            return "tray.full"
        case .aaf:
            return "doc.richtext"
        case .unknown:
            return "questionmark.square"
        }
    }
}

private struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "None" : value)
                .textSelection(.enabled)
        }
    }
}
