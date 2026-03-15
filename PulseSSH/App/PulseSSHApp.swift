// PulseSSHApp.swift
// PulseSSH — App entry point.

import SwiftUI

struct TerminalSessionData: Identifiable, Hashable, Codable {
    let id: UUID
    let profile: SSHProfile
    let sshCommand: String
}

@main
struct PulseSSHApp: App {
    @StateObject private var container = Container()

    var body: some Scene {
        WindowGroup {
            MainSplitView(store: container.profileStore)
                .environmentObject(container)
                .environmentObject(container.sessionManager)
                .environmentObject(container.storeManager)
                .environmentObject(container.cloudSyncService)
                .frame(minWidth: 800, minHeight: 500)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Profile") {
                Button("New Profile") { /* handled in MainSplitView */ }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Import Config…") { /* handled in MainSplitView */ }
                    .keyboardShortcut("i", modifiers: .command)
            }
        }

        // New Window for in-app Terminal sessions
        WindowGroup(for: TerminalSessionData.self) { $session in
            if let session = session {
                TerminalSessionView(profile: session.profile, sshCommand: session.sshCommand)
            }
        }
    }
}
