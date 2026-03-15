// TabbedWorkspaceView.swift
// PulseSSH — Unified workspace with tabs for active SSH sessions.

import SwiftUI

struct TabbedWorkspaceView: View {
    @EnvironmentObject var sessionManager: SessionManager
    
    // Dependencies needed for ProfileDetailView
    let profile: SSHProfile?
    @Binding var connectedProfile: SSHProfile?
    let onConnect: () -> Void
    let onEdit: () -> Void
    let onExportSnippet: () -> Void
    let onCopyCommand: () -> Void
    let endpointCount: Int
    let onAddEndpoint: () -> Void
    let onImportConfig: () -> Void
    
    // Internal state to track if we're viewing the "Overview/Home" tab
    @State private var viewingHome = true
    
    var body: some View {
        VStack(spacing: 0) {
            // -- Custom Tab Bar --
            if !sessionManager.sessions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        // Home Tab
                        WorkspaceTab(
                            title: "Overview",
                            icon: "house.fill",
                            isSelected: sessionManager.selectedSessionId == nil,
                            onSelect: { sessionManager.selectedSessionId = nil },
                            onClose: nil
                        )
                        
                        Divider().frame(height: 16)
                        
                        // Active Sessions
                        ForEach(sessionManager.sessions) { session in
                            WorkspaceTab(
                                title: session.profile.displayTitle,
                                icon: "terminal",
                                isSelected: sessionManager.selectedSessionId == session.id,
                                onSelect: { sessionManager.selectedSessionId = session.id },
                                onClose: { sessionManager.closeSession(id: session.id) }
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .background(.regularMaterial)
                
                Divider()
            }
            
            // -- Content Area --
            ZStack {
                // Background ProfileDetailView (for browsing while connections are active)
                ProfileDetailView(
                    profile: profile,
                    connectedProfile: .constant(nil), // decouple inline
                    onConnect: onConnect,
                    onEdit: onEdit,
                    onExportSnippet: onExportSnippet,
                    onCopyCommand: onCopyCommand,
                    endpointCount: endpointCount,
                    onAddEndpoint: onAddEndpoint,
                    onImportConfig: onImportConfig
                )
                .opacity(sessionManager.selectedSessionId == nil ? 1 : 0)
                
                // Terminal Container
                // We must use a ZStack with opacity to Keep Terminals alive!
                // SwiftUI TabView would destroy the SwiftTerm process when switching tabs.
                ForEach(sessionManager.sessions) { session in
                    TerminalView(
                        host: session.profile.host,
                        command: session.profile.sshCommandString,
                        foregroundColor: .systemGreen,
                        onTerminate: {
                            sessionManager.closeSession(id: session.id)
                        }
                    )
                    .background(Color.black)
                    .opacity(sessionManager.selectedSessionId == session.id ? 1 : 0)
                    .allowsHitTesting(sessionManager.selectedSessionId == session.id)
                }
            }
        }
    }
}

private struct WorkspaceTab: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: (() -> Void)?
    
    @State private var hover = false
    @State private var closeHover = false
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? Color.primary : .secondary)
                    .lineLimit(1)
                
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .padding(4)
                            .background(closeHover ? Color.black.opacity(0.1) : Color.clear)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .onHover { closeHover = $0 }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color(NSColor.controlBackgroundColor) : (hover ? Color(NSColor.controlBackgroundColor).opacity(0.5) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? Color.primary.opacity(0.1) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
