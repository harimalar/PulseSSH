// TargetsView.swift
// PulseSSH

import SwiftUI

@MainActor
struct TargetsView: View {
    @EnvironmentObject private var container: Container
    @ObservedObject var targetStore: TargetStore
    var onNavigateToTool: (SelectedTool, String) -> Void
    
    @State private var newTarget: String = ""
    @State private var newAlias: String = ""
    @State private var showAddSheet = false
    
    var body: some View {
        VStack(spacing: 0) {
            AppContentHeader(title: "Targets", systemImage: "scope", accent: .red) {
                Button {
                    showAddSheet = true
                } label: {
                    Label("Add Target", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            
            List {
                if !targetStore.bookmarks.isEmpty {
                    Section {
                        ForEach(targetStore.bookmarks) { bookmark in
                            TargetRow(
                                title: bookmark.displayName,
                                subtitle: bookmark.host,
                                icon: "bookmark.fill",
                                iconColor: .blue,
                                isBookmarked: true,
                                onToggleBookmark: { targetStore.removeBookmark(bookmark) },
                                onAction: { action in
                                    navigateToTool(action, host: bookmark.host)
                                }
                            )
                        }
                    } header: {
                        TargetSectionHeader(title: "Bookmarks", count: targetStore.bookmarks.count)
                    }
                }
                
                if !targetStore.recentTargets.isEmpty {
                    Section {
                        ForEach(targetStore.recentTargets, id: \.self) { host in
                            TargetRow(
                                title: host,
                                subtitle: "Last used recently",
                                icon: "clock.fill",
                                iconColor: .secondary,
                                isBookmarked: targetStore.isBookmarked(host),
                                onToggleBookmark: { targetStore.toggleBookmark(host: host) },
                                onAction: { action in
                                    navigateToTool(action, host: host)
                                }
                            )
                        }
                    } header: {
                        TargetSectionHeader(title: "Recent History", count: targetStore.recentTargets.count)
                    }
                }
                
                if targetStore.bookmarks.isEmpty && targetStore.recentTargets.isEmpty {
                    VStack(spacing: 20) {
                        Spacer()
                        Image(systemName: "scope")
                            .font(.system(size: 48))
                            .foregroundStyle(.tertiary)
                        Text("No targets yet")
                            .font(.headline)
                        Text("Add a target or use any tool to see it here.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.inset)
        }
        .sheet(isPresented: $showAddSheet) {
            AddTargetSheet(
                target: $newTarget,
                alias: $newAlias,
                onAdd: {
                    targetStore.addBookmark(host: newTarget, alias: newAlias)
                    newTarget = ""
                    newAlias = ""
                    showAddSheet = false
                },
                onCancel: {
                    showAddSheet = false
                }
            )
        }
    }
    
    private func navigateToTool(_ action: TargetAction, host: String) {
        targetStore.addRecentTarget(host)
        
        let tool: SelectedTool = {
            switch action {
            case .ping:       return .ping
            case .traceroute: return .traceroute
            case .dns:        return .dnsLookup
            case .ssl:        return .sslInfo
            case .whois:      return .whois
            case .portScan:   return .portScanner
            }
        }()
        
        onNavigateToTool(tool, host)
    }
}

enum TargetAction {
    case ping, traceroute, dns, ssl, whois, portScan
}

struct TargetRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let iconColor: Color
    let isBookmarked: Bool
    let onToggleBookmark: () -> Void
    let onAction: (TargetAction) -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .font(.system(size: 19, weight: .semibold))
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            
            Spacer()
            
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    TargetActionCapsule(
                        title: "Ping",
                        icon: "bolt.fill",
                        style: .primary,
                        action: { onAction(.ping) }
                    )

                    if isHovering {
                        TargetActionCapsule(
                            title: "DNS",
                            icon: "magnifyingglass",
                            style: .secondary,
                            action: { onAction(.dns) }
                        )
                        TargetActionCapsule(
                            title: "Port Scan",
                            icon: "network",
                            style: .secondary,
                            action: { onAction(.portScan) }
                        )
                    }
                }
                HStack(spacing: 8) {
                    Button { onAction(.ping) } label: { Image(systemName: "bolt.fill") }
                    if isHovering {
                        Button { onAction(.dns) } label: { Image(systemName: "magnifyingglass") }
                        Button { onAction(.portScan) } label: { Image(systemName: "network") }
                    }
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .font(.system(size: 12, weight: .semibold))
                Menu {
                    Button { onAction(.ping) } label: { Label("Ping", systemImage: "bolt.fill") }
                    Button { onAction(.dns) } label: { Label("DNS Lookup", systemImage: "magnifyingglass") }
                    Button { onAction(.portScan) } label: { Label("Port Scan", systemImage: "network") }
                } label: {
                    Label("Actions", systemImage: "bolt.fill")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
            }
            
            Menu {
                Button { onAction(.traceroute) } label: { Label("Traceroute", systemImage: "waveform.path") }
                Button { onAction(.ssl) } label: { Label("SSL Info", systemImage: "lock.shield") }
                Button { onAction(.whois) } label: { Label("Whois", systemImage: "person.text.rectangle") }
                Divider()
                Button(role: .destructive) {
                    onToggleBookmark()
                } label: {
                    Label(isBookmarked ? "Remove Bookmark" : "Add Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.leading, 6)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isHovering ? Color.white.opacity(0.035) : Color.clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contextMenu {
            Button { onAction(.ping) } label: { Label("Ping", systemImage: "bolt.fill") }
            Button { onAction(.traceroute) } label: { Label("Traceroute", systemImage: "waveform.path") }
            Button { onAction(.dns) } label: { Label("DNS Lookup", systemImage: "magnifyingglass") }
            Button { onAction(.ssl) } label: { Label("SSL Info", systemImage: "lock.shield") }
            Button { onAction(.whois) } label: { Label("Whois", systemImage: "person.text.rectangle") }
            Button { onAction(.portScan) } label: { Label("Port Scan", systemImage: "network") }
            Divider()
            Button {
                onToggleBookmark()
            } label: {
                Label(isBookmarked ? "Remove Bookmark" : "Add Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark")
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.16)) {
                isHovering = hovering
            }
        }
    }
}

// Custom Capsule Button for Quick Actions
struct TargetActionCapsule: View {
    enum Style {
        case primary
        case secondary
    }

    let title: String
    let icon: String
    let style: Style
    let action: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, style == .primary ? 11 : 10)
            .padding(.vertical, 6)
            .background(backgroundFill)
            .foregroundStyle(foregroundColor)
            .clipShape(Capsule())
            .animation(.easeInOut(duration: 0.15), value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }

    private var backgroundFill: Color {
        switch style {
        case .primary:
            return isHovering ? Color.white.opacity(0.18) : Color.white.opacity(0.10)
        case .secondary:
            return isHovering ? Color.white.opacity(0.12) : Color.white.opacity(0.07)
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary:
            return .primary
        case .secondary:
            return isHovering ? .primary : .secondary
        }
    }
}

private struct TargetSectionHeader: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("\(count)")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.08), in: Capsule())

            Spacer()
        }
        .textCase(nil)
        .padding(.top, 4)
        .padding(.bottom, 4)
    }
}

struct AddTargetSheet: View {
    @Binding var target: String
    @Binding var alias: String
    var onAdd: () -> Void
    var onCancel: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add Bookmark")
                .font(.headline)
            
            VStack(alignment: .leading) {
                Text("Host (IP or Domain)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("e.g. 1.1.1.1 or google.com", text: $target)
                    .textFieldStyle(.roundedBorder)
            }
            
            VStack(alignment: .leading) {
                Text("Alias (Optional)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("e.g. Pi-Hole or Edge Server", text: $alias)
                    .textFieldStyle(.roundedBorder)
            }
            
            HStack {
                Button("Cancel", action: onCancel)
                Spacer()
                Button("Add", action: onAdd)
                    .buttonStyle(.borderedProminent)
                    .disabled(target.isEmpty)
            }
        }
        .padding()
        .frame(width: 300)
    }
}
