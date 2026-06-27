import AppKit
import SwiftUI

@main
struct ARGOClipSearchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = ScannerStore()

    var body: some Scene {
        WindowGroup("ARGO MDVx") {
            ContentView(store: store)
                .frame(minWidth: 1120, minHeight: 680)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Scan Folder...") {
                    store.selectAndScanFolder()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Export CSV...") {
                    store.exportCSV()
                }
                .keyboardShortcut("e", modifiers: [.command])
                .disabled(store.filteredRecords.isEmpty)

                Button("Compare Backup Folders...") {
                    store.selectCompareSourceFolder()
                    store.selectCompareBackupFolder()
                    store.runBackupComparison()
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Button("New Backup Job...") {
                    store.createBackupJobInteractive()
                }
                .keyboardShortcut("j", modifiers: [.command, .shift])

                Button("Run Selected Backup Job") {
                    store.runSelectedBackupJob()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(store.selectedBackupJob == nil || store.isComparing || store.isUpdatingBackup)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
