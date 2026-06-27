import ClipSearchCore
import SwiftUI

struct MediaTableView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        VStack(spacing: 0) {
            if store.records.isEmpty && !store.isScanning {
                ContentUnavailableView {
                    Label("No Media Scanned", systemImage: "film.stack")
                } description: {
                    Text("Choose a volume or folder containing Avid media.")
                } actions: {
                    Button("Scan Folder") {
                        store.selectAndScanFolder()
                    }
                }
            } else {
                Table(store.filteredRecords, selection: $store.selectedRecordID) {
                    TableColumn("Kind") { record in
                        Text(record.kind.rawValue)
                    }
                    .width(min: 90, ideal: 120)

                    TableColumn("Name") { record in
                        Text(record.fileName)
                            .lineLimit(1)
                    }
                    .width(min: 220, ideal: 320)

                    TableColumn("Location") { record in
                        Text(record.avidLocation.rawValue)
                    }
                    .width(min: 150, ideal: 190)

                    TableColumn("Size") { record in
                        Text(ByteCountFormatter.clipSearch.string(fromByteCount: record.sizeBytes))
                            .monospacedDigit()
                    }
                    .width(min: 90, ideal: 110)

                    TableColumn("Flags") { record in
                        Text(record.flags.map(\.rawValue).sorted().joined(separator: ", "))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 160, ideal: 220)

                    TableColumn("Path") { record in
                        Text(record.path)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 320, ideal: 480)
                }
                .contextMenu(forSelectionType: MediaRecord.ID.self) { ids in
                    Button("Reveal in Finder") {
                        if let id = ids.first, let record = store.records.first(where: { $0.id == id }) {
                            store.revealInFinder(record)
                        }
                    }
                }
            }
        }
        .searchable(text: $store.searchText, placement: .toolbar, prompt: "Search name, path, or kind")
    }
}
