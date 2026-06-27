import ClipSearchCore
import SwiftUI

struct SidebarView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        List {
            Section("Sources") {
                if store.selectedRoots.isEmpty {
                    Label("No folder selected", systemImage: "folder")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.selectedRoots, id: \.path) { url in
                        VStack(alignment: .leading, spacing: 2) {
                            Label(url.lastPathComponent, systemImage: "externaldrive")
                            Text(url.path)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Section("Kinds") {
                ForEach(MediaKind.allCases, id: \.self) { kind in
                    Toggle(kind.rawValue, isOn: Binding(
                        get: { store.enabledKinds.contains(kind) },
                        set: { isOn in
                            if isOn {
                                store.enabledKinds.insert(kind)
                            } else {
                                store.enabledKinds.remove(kind)
                            }
                        }
                    ))
                }
            }

            Section("Flags") {
                Toggle("Managed Avid only", isOn: $store.showOnlyAvidManaged)
                Toggle("Orphan candidates", isOn: $store.showOnlyOrphanCandidates)
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("ARGO MDVx")
    }
}
