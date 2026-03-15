// ProfileDetailView.swift
// PulseSSH — Detail panel: summary and quick actions.

import SwiftUI
import AppKit

struct ProfileDetailView: View {
    let profile: SSHProfile?
    @Binding var connectedProfile: SSHProfile?
    let onConnect: () -> Void
    let onEdit: () -> Void
    let onExportSnippet: () -> Void
    let onCopyCommand: () -> Void
    let endpointCount: Int
    let onAddEndpoint: () -> Void
    let onImportConfig: () -> Void

    @State private var copied = false
    
    var body: some View {
        if let profile {
            // — Detail View —
            ScrollView {
                    VStack(alignment: .leading, spacing: 20) {

                        // — Header row —
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(profile.displayTitle)
                                    .font(.title2.weight(.semibold))
                                Text(profile.sshTarget)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if let lastUsed = profile.lastUsedAt {
                                    Text("Last connected \(lastUsed.relativeFormatted)")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            Spacer()
                            HStack(spacing: 8) {
                                // Edit button moved to header
                                Button(action: onEdit) {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .buttonStyle(.bordered)
                                
                                Button(action: onConnect) {
                                    Label("Connect", systemImage: "terminal")
                                }
                                .buttonStyle(.borderedProminent)
                                .keyboardShortcut(.return, modifiers: .command)
                            }
                        }

                        // — Notes —
                        if !profile.notes.isEmpty {
                            Text(profile.notes)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }

                        // — Tags —
                        if !profile.tags.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(profile.tags, id: \.self) { tag in
                                    TagChipView(tag: tag)
                                }
                            }
                        }

                        // — SSH Command code block —
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SSH Command")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                            ZStack(alignment: .topTrailing) {
                                Text(profile.sshCommandString)
                                    .font(.system(.footnote, design: .monospaced))
                                    .padding()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(NSColor.windowBackgroundColor))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                
                                Button {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(profile.sshCommandString, forType: .string)
                                    withAnimation { copied = true }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                        withAnimation { copied = false }
                                    }
                                } label: {
                                    Label(copied ? "Copied!" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .tint(copied ? .green : .accentColor)
                            }
                            .padding(10)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                            )
                        }

                        Divider()

                        // — Connection info grid —
                        VStack(alignment: .leading, spacing: 0) {
                            InfoRow(label: "Host", value: profile.host)
                            InfoRow(label: "Port", value: "\(profile.port)")
                            if let u = profile.user { InfoRow(label: "User", value: u) }
                            InfoRow(label: "Auth", value: profile.authMethod.displayName)
                            if let j = profile.jumpHost { InfoRow(label: "Jump host", value: j) }
                        }
                        .padding(.vertical, 8)
                        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                        )
                        
                        // Menu for Export moved to the top right of Info Grid or dropped, but let's just use a top trailing toolbar item for export or let it live in the main toolbar. Wait, we can put it below the grid.
                        HStack {
                            Menu {
                                Button("Export config snippet…", action: onExportSnippet)
                            } label: {
                                Label("Export Options", systemImage: "ellipsis.circle")
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(24)
                }
                .frame(minWidth: 300)
        } else {
            VStack(spacing: 18) {
                Image(systemName: endpointCount == 0 ? "server.rack" : "chevron.left")
                    .font(.system(size: 42, weight: .medium))
                    .foregroundStyle(.blue.opacity(0.85))

                VStack(spacing: 8) {
                    Text(endpointCount == 0 ? "No endpoints yet" : "Select an endpoint")
                        .font(.system(size: 20, weight: .semibold))
                    Text(
                        endpointCount == 0
                        ? "Add your first SSH endpoint or import your existing ~/.ssh/config."
                        : "Choose an endpoint from the left pane to view details, edit config, or connect."
                    )
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                    if endpointCount > 0 {
                        Text("\(endpointCount) endpoint\(endpointCount == 1 ? "" : "s") available")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }

                HStack(spacing: 10) {
                    Button(action: onAddEndpoint) {
                        Label("Add Endpoint", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Button(action: onImportConfig) {
                        Label("Import Config", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(32)
        }
    }

// Empty, removed the redundant function
}


private struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .trailing)
            Text(value)
                .font(.subheadline)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

private extension Date {
    var relativeFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: .now)
    }
}
