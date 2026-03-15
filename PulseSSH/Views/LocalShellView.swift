// LocalShellView.swift
// PulseSSH — Dedicated Local Shell wrapper.

import SwiftUI

struct LocalShellView: View {
    @EnvironmentObject private var settingsVM: SettingsViewModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                AppContentHeader(title: "Local Shell", systemImage: "terminal", accent: .cyan)
                    .background(Color(NSColor.windowBackgroundColor))

                HStack(spacing: 10) {
                    Label("zsh local session", systemImage: "chevron.left.forwardslash.chevron.right")
                    Spacer()
                    Text("\(Int(max(settingsVM.terminalFontSize, 14))) pt")
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 18)
                .padding(.bottom, 10)
                .background(Color(NSColor.windowBackgroundColor))
            }
            
            TerminalView(
                host: "localhost",
                command: "zsh -f",
                foregroundColor: .systemGreen,
                fontSize: max(settingsVM.terminalFontSize, 14),
                onTerminate: nil
            )
                .background(Color.black)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
