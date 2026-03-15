// CommandPaletteView.swift
// PulseSSH — ⌘K command palette with live search and keyboard navigation.

import SwiftUI

struct CommandPaletteView: View {
    @Binding var isPresented: Bool
    var profiles: [SSHProfile]
    var selectedProfile: SSHProfile?
    var onConnect: (SSHProfile) -> Void
    var onCopyCommand: () -> Void
    var onExportSnippet: () -> Void
    var onOpenConfig: () -> Void

    @State private var query = ""
    @State private var highlightedIndex: Int = 0

    enum PaletteItem: Identifiable {
        case connectProfile(SSHProfile)
        case copyCommand
        case exportSnippet
        case openConfig

        var id: String {
            switch self {
            case .connectProfile(let p): return "connect-\(p.id)"
            case .copyCommand: return "copy"
            case .exportSnippet: return "export"
            case .openConfig: return "config"
            }
        }

        var icon: String {
            switch self {
            case .connectProfile: return "terminal"
            case .copyCommand: return "doc.on.doc"
            case .exportSnippet: return "square.and.arrow.up"
            case .openConfig: return "doc.text"
            }
        }

        var label: String {
            switch self {
            case .connectProfile(let p): return "Connect — \(p.displayTitle)"
            case .copyCommand: return "Copy SSH command"
            case .exportSnippet: return "Export snippet"
            case .openConfig: return "Open config"
            }
        }

        var subtitle: String? {
            switch self {
            case .connectProfile(let p): return p.sshTarget
            default: return nil
            }
        }
    }

    private var items: [PaletteItem] {
        var result: [PaletteItem] = []
        let q = query.lowercased()

        // Endpoint connect items
        let matchingProfiles = profiles.filter { p in
            q.isEmpty || p.displayTitle.lowercased().contains(q) || p.host.lowercased().contains(q)
        }
        result += matchingProfiles.map { .connectProfile($0) }

        // Commands (shown when query matches or is empty)
        if q.isEmpty || "copy ssh command".contains(q) {
            result.append(.copyCommand)
        }
        if q.isEmpty || "export snippet".contains(q) {
            result.append(.exportSnippet)
        }
        if q.isEmpty || "open config".contains(q) {
            result.append(.openConfig)
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Search field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search or run command…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.title3)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // Results list
            if items.isEmpty {
                Text("No results")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 32)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            PaletteRowView(
                                item: item,
                                isHighlighted: index == highlightedIndex
                            )
                            .onTapGesture { activate(item) }
                            .onHover { if $0 { highlightedIndex = index } }
                        }
                    }
                }
                .frame(maxHeight: 240)
            }

            Divider()

            // Hint bar
            HStack(spacing: 16) {
                Label("↵ to select", systemImage: "return")
                Label("ESC to close", systemImage: "escape")
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThickMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .frame(width: 480)
        .onChange(of: query) { _, _ in highlightedIndex = 0 }
        .onKeyPress(.upArrow) {
            highlightedIndex = max(0, highlightedIndex - 1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            highlightedIndex = min(items.count - 1, highlightedIndex + 1)
            return .handled
        }
        .onKeyPress(.return) {
            if highlightedIndex < items.count { activate(items[highlightedIndex]) }
            return .handled
        }
        .onKeyPress(.escape) {
            isPresented = false
            return .handled
        }
    }

    private func activate(_ item: PaletteItem) {
        switch item {
        case .connectProfile(let p): onConnect(p)
        case .copyCommand: onCopyCommand(); isPresented = false
        case .exportSnippet: onExportSnippet(); isPresented = false
        case .openConfig: onOpenConfig(); isPresented = false
        }
    }
}

private struct PaletteRowView: View {
    let item: CommandPaletteView.PaletteItem
    let isHighlighted: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.icon)
                .frame(width: 20)
                .foregroundStyle(isHighlighted ? .white : .secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.label)
                    .font(.body)
                    .foregroundStyle(isHighlighted ? .white : .primary)
                if let sub = item.subtitle {
                    Text(sub)
                        .font(.caption)
                        .foregroundStyle(isHighlighted ? .white.opacity(0.7) : .secondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(isHighlighted ? Color.accentColor : Color.clear)
        .contentShape(Rectangle())
    }
}
