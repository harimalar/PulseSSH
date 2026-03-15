// TerminalSessionView.swift
// PulseSSH — A window/tab hosting an SSH session using the embedded TerminalView.

import SwiftUI

struct TerminalSessionView: View {
    let profile: SSHProfile
    let sshCommand: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Optional custom titlebar for the embedded terminal
            HStack {
                Text(profile.displayTitle)
                    .font(.headline)
                Spacer()
                Text(profile.sshTarget)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial)
            
            Divider()

            #if os(macOS)
            TerminalView(host: profile.host, command: sshCommand, foregroundColor: .systemGreen, onTerminate: {
                // Auto-close when the SSH session ends
                dismiss()
            })
            #else
            Text("TerminalView only available on macOS")
            #endif
        }
        .frame(minWidth: 600, minHeight: 400)
    }
}
