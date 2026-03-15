// ToolsView.swift
// PulseSSH — Sidebar list for built-in network and utility tools.

import SwiftUI

struct ToolsView: View {
    @Binding var selectedTool: SelectedTool?

    var body: some View {
        VStack(spacing: 0) {
            AppContentHeader(title: "Tools", systemImage: "hammer", accent: .orange)

            List(selection: $selectedTool) {
                Section {
                    ToolRowView(tool: .addresses)
                    ToolRowView(tool: .dnsLookup)
                    ToolRowView(tool: .ping)
                    ToolRowView(tool: .traceroute)
                    ToolRowView(tool: .packetCapture)
                    ToolRowView(tool: .whois)
                } header: {
                    AppSectionHeader(title: "Network Tools")
                }
                
                Section {
                    ToolRowView(tool: .speedTest)
                    ToolRowView(tool: .lanScanner)
                    ToolRowView(tool: .connections)
                    ToolRowView(tool: .sslInfo)
                } header: {
                    AppSectionHeader(title: "Sysadmin Tools")
                }
                
                Section {
                    ToolRowView(tool: .localTerminal)
                    ToolRowView(tool: .serialConsole)
                    ToolRowView(tool: .portScanner)
                } header: {
                    AppSectionHeader(title: "Other Tools")
                }
            }
            .listStyle(.inset)
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
}

private struct ToolRowView: View {
    let tool: SelectedTool

    var body: some View {
        Label {
            Text(tool.rawValue)
                .font(.title3)
        } icon: {
            Image(systemName: tool.icon)
                .foregroundStyle(tool.color.gradient)
                .frame(width: 20)
        }
        .tag(tool)
        .padding(.vertical, 4)
    }
}
