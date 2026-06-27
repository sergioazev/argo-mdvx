import SwiftUI

private enum WorkspaceMode: String, CaseIterable, Identifiable {
    case inventory = "Inventory"
    case backupCompare = "Backup Compare"
    case backupJobs = "Backup Jobs"
    case workspaceAnalysis = "Workspace Analysis"

    var id: String { rawValue }
}

struct ContentView: View {
    @ObservedObject var store: ScannerStore
    @State private var mode: WorkspaceMode = .inventory

    var body: some View {
        VStack(spacing: 0) {
            Picker("Mode", selection: $mode) {
                ForEach(WorkspaceMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 680)
            .padding(.vertical, 8)

            Divider()

            switch mode {
            case .inventory:
                InventoryWorkspaceView(store: store)
            case .backupCompare:
                BackupCompareView(store: store)
            case .backupJobs:
                BackupJobsView(store: store)
            case .workspaceAnalysis:
                WorkspaceAnalysisView(store: store)
            }
        }
        .alert("Scan Error", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}

private struct InventoryWorkspaceView: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        NavigationSplitView {
            SidebarView(store: store)
        } detail: {
            VStack(spacing: 0) {
                ToolbarStrip(store: store)
                Divider()
                MediaTableView(store: store)
            }
        }
        .inspector(isPresented: .constant(true)) {
            InspectorView(store: store)
                .inspectorColumnWidth(min: 280, ideal: 340, max: 460)
        }
    }
}

private struct ToolbarStrip: View {
    @ObservedObject var store: ScannerStore

    var body: some View {
        HStack(spacing: 12) {
            Button {
                store.selectAndScanFolder()
            } label: {
                Label("Scan Folder", systemImage: "externaldrive.badge.magnifyingglass")
            }

            Button {
                store.exportCSV()
            } label: {
                Label("Export CSV", systemImage: "square.and.arrow.down")
            }
            .disabled(store.filteredRecords.isEmpty)

            Spacer()

            if store.isScanning {
                ProgressView()
                    .controlSize(.small)
                Text("Scanning")
                    .foregroundStyle(.secondary)
            } else if let summary = store.summary {
                Text("\(summary.matchedFiles) matches")
                    .font(.callout)
                Text(ByteCountFormatter.clipSearch.string(fromByteCount: summary.totalBytes))
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
