// CommandCenterView.swift
// PulseSSH — Unified search and quick actions dashboard.

import SwiftUI

struct CommandCenterView: View {
    var profiles: [SSHProfile]
    var onConnect: (SSHProfile) -> Void
    var onNavigateToTool: (SelectedTool, String) -> Void
    var onNavigateToScreen: (AppScreen) -> Void

    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool

    // Action types for the dashboard
    enum QuickAction: String, CaseIterable, Identifiable {
        case connect = "Connect"
        case ping = "Ping"
        case portScan = "Port Scan"
        case dns = "DNS Lookup"
        
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .connect: return "terminal.fill"
            case .ping: return "waveform.path.ecg"
            case .portScan: return "barcode.viewfinder"
            case .dns: return "magnifyingglass.circle.fill"
            }
        }
        var color: Color {
            switch self {
            case .connect: return .blue
            case .ping: return .green
            case .portScan: return .orange
            case .dns: return .purple
            }
        }

        var isPrimary: Bool {
            self == .connect
        }
    }

    var filteredProfiles: [SSHProfile] {
        if searchText.isEmpty { return [] }
        return profiles.filter { p in
            p.displayTitle.localizedCaseInsensitiveContains(searchText) ||
            p.host.localizedCaseInsensitiveContains(searchText) ||
            (p.user?.localizedCaseInsensitiveContains(searchText) ?? false)
        }.prefix(10).map { $0 }
    }

    var body: some View {
        GeometryReader { proxy in
            let isCompact = proxy.size.width < 720

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: isCompact ? 28 : 40) {
                    VStack(alignment: .leading, spacing: isCompact ? 16 : 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("PulseSSH")
                                .font(.system(size: isCompact ? 30 : 34, weight: .black))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.blue, .indigo, .purple],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            Text("Unified Command & Search")
                                .font(.system(size: isCompact ? 15 : 16, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(.top, isCompact ? 8 : 12)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: isCompact ? 18 : 22, weight: .medium))
                                    .foregroundStyle(isSearchFocused ? .primary : .secondary)

                                TextField("Find endpoints, tools, or snippets...", text: $searchText)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: isCompact ? 16 : 20, weight: .regular))
                                    .focused($isSearchFocused)
                                    .onSubmit {
                                        if let first = filteredProfiles.first {
                                            onConnect(first)
                                        }
                                    }

                                if !searchText.isEmpty {
                                    Button { searchText = "" } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(isCompact ? .title3 : .title2)
                                            .foregroundStyle(.tertiary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, isCompact ? 14 : 20)
                            .padding(.vertical, isCompact ? 12 : 16)
                            .background(.ultraThinMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(isSearchFocused ? Color.accentColor.opacity(0.35) : Color.primary.opacity(0.10), lineWidth: isSearchFocused ? 1.5 : 1)
                            )
                            .shadow(color: isSearchFocused ? Color.accentColor.opacity(0.12) : .black.opacity(0.08), radius: isSearchFocused ? 14 : 10, y: 5)

                            HStack(spacing: 8) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.secondary)
                                Text("Try host, tag, tool, or command. Press Return to open the first match.")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 4)
                        }
                    }
                    .padding(.horizontal, isCompact ? 20 : 40)
                    .padding(.top, isCompact ? 20 : 28)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: isCompact ? 22 : 32) {
                        if searchText.isEmpty {
                            // Quick Actions Grid
                            VStack(alignment: .leading, spacing: 16) {
                                SectionHeader(title: "Quick Actions")

                                LazyVGrid(
                                    columns: [GridItem(.adaptive(minimum: isCompact ? 160 : 180, maximum: 240), spacing: 20)],
                                    spacing: 20
                                ) {
                                    ForEach(QuickAction.allCases) { action in
                                        ActionCard(action: action) {
                                            performQuickAction(action)
                                        }
                                    }
                                }
                            }

                            // Recent Section
                            if !profiles.isEmpty {
                                VStack(alignment: .leading, spacing: 16) {
                                    SectionHeader(title: "Recent Endpoints")

                                    VStack(spacing: 1) {
                                        ForEach(profiles.prefix(5)) { p in
                                            EndpointSearchRow(profile: p) { onConnect(p) }
                                        }
                                    }
                                    .background(Color.primary.opacity(0.03))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                                    )
                                }
                            }
                        } else {
                            // Search Results
                            VStack(alignment: .leading, spacing: 16) {
                                SectionHeader(title: "Search Results")

                                if filteredProfiles.isEmpty {
                                    Text("No matches for \"\(searchText)\"")
                                        .font(.body)
                                        .foregroundStyle(.tertiary)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .padding(.vertical, 40)
                                } else {
                                    VStack(spacing: 1) {
                                        ForEach(filteredProfiles) { p in
                                            EndpointSearchRow(profile: p) { onConnect(p) }
                                        }
                                    }
                                    .background(Color.primary.opacity(0.03))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, isCompact ? 20 : 40)
                    .padding(.bottom, 60)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .onAppear {
            isSearchFocused = true
        }
    }

    private func performQuickAction(_ action: QuickAction) {
        switch action {
        case .connect:
            onNavigateToScreen(.endpoints)
        case .ping:
            onNavigateToTool(.ping, "")
        case .portScan:
            onNavigateToTool(.portScanner, "")
        case .dns:
            onNavigateToTool(.dnsLookup, "")
        }
    }
}

// MARK: - Components

private struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .kerning(1.2)
            .foregroundStyle(.secondary)
            .padding(.leading, 4)
    }
}

private struct ActionCard: View {
    let action: CommandCenterView.QuickAction
    let onAction: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onAction) {
            VStack(alignment: .leading, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(action.color.opacity(action.isPrimary ? 0.18 : 0.10))
                        .frame(width: action.isPrimary ? 46 : 42, height: action.isPrimary ? 46 : 42)
                    
                    Image(systemName: action.icon)
                        .font(.system(size: action.isPrimary ? 19 : 18, weight: .semibold))
                        .foregroundStyle(action.color)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(action.rawValue)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                    Text(descriptionForAction(action))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
            .padding(16)
            .background(.ultraThinMaterial.opacity(isHovered ? 0.82 : 0.46))
            .background(action.isPrimary ? action.color.opacity(isHovered ? 0.10 : 0.07) : Color.primary.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(
                        isHovered || action.isPrimary ? action.color.opacity(action.isPrimary ? 0.34 : 0.3) : Color.primary.opacity(0.08),
                        lineWidth: action.isPrimary ? 1.8 : 1.5
                    )
            )
            .shadow(color: isHovered || action.isPrimary ? action.color.opacity(action.isPrimary ? 0.12 : 0.1) : .clear, radius: 10, y: 5)
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
    
    private func descriptionForAction(_ action: CommandCenterView.QuickAction) -> String {
        switch action {
        case .connect: return "Browse and connect to saved endpoints."
        case .ping: return "Check host latency and availability."
        case .portScan: return "Scan remote systems for open ports."
        case .dns: return "Perform DNS lookups and record checks."
        }
    }
}

struct EndpointSearchRow: View {
    let profile: SSHProfile
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(accentBarColor.opacity(0.15))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: "terminal.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(accentBarColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.displayTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(profile.sshTarget)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if let lastUsed = profile.lastUsedAt {
                        Text("Last used \(lastUsed.commandCenterRelative)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                
                Spacer()

                HStack(spacing: 8) {
                    Text("Connect")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isHovered ? .primary : .secondary)

                    Image(systemName: "arrow.right.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.blue.gradient)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(isHovered ? 0.12 : 0.06), in: Capsule())
                .opacity(isHovered ? 1 : 0.92)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isHovered ? Color.primary.opacity(0.045) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isHovered ? Color.primary.opacity(0.08) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeInOut(duration: 0.2), value: isHovered)
    }

    private var accentBarColor: Color {
        guard let name = profile.colorName else { return .blue }
        switch name.lowercased() {
        case "red":    return .red
        case "orange": return .orange
        case "green":  return .green
        case "blue":   return .blue
        case "purple": return .purple
        default:       return .blue
        }
    }
}

private extension Date {
    var commandCenterRelative: String {
        let diff = Date.now.timeIntervalSince(self)
        if diff < 60 { return "just now" }
        if diff < 3600 { return "\(Int(diff / 60)) min ago" }
        if diff < 86400 { return "\(Int(diff / 3600)) hr ago" }
        if diff < 86400 * 7 { return "\(Int(diff / 86400)) d ago" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }
}
