// ProfileListView.swift
// PulseSSH — Sidebar list with search and filters.

import SwiftUI

@MainActor
struct ProfileListView: View {
    @ObservedObject var viewModel: ProfileListViewModel
    var onConnect: (SSHProfile) -> Void
    var onEdit: (SSHProfile) -> Void
    var onImport: () -> Void
    var onAdd: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search endpoints...", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        if let first = viewModel.profiles.first {
                            onConnect(first)
                        }
                    }
                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(.quaternary.opacity(0.3))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            HStack(spacing: 8) {
                Menu {
                    Button("All tags") { viewModel.tagFilter = nil }
                    ForEach(allTags(), id: \.self) { tag in
                        Button(tag) { viewModel.tagFilter = tag }
                    }
                } label: { Label("Tag", systemImage: "tag") }
                    .controlSize(.small)

                Toggle(isOn: $viewModel.favoritesOnly) { Text("Favorites").lineLimit(1) }
                    .toggleStyle(.button)
                    .controlSize(.small)
                Toggle(isOn: $viewModel.recentOnly) { Text("Recent").lineLimit(1) }
                    .toggleStyle(.button)
                    .controlSize(.small)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

            HStack(spacing: 10) {
                Text("\(viewModel.profiles.count) endpoint\(viewModel.profiles.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.tertiary)

                Spacer()

                Button("Import config", action: onImport)
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)

            if viewModel.profiles.isEmpty && !viewModel.isLoading {
                EmptyStateView(
                    icon: "network",
                    title: "No endpoints",
                    message: viewModel.searchText.isEmpty
                        ? "Add an endpoint or import your ~/.ssh/config to get started."
                        : "No endpoints match your search.",
                    actionTitle: "Import config",
                    action: onImport
                )
            } else {
                List(selection: Binding(
                    get: { viewModel.selectedId },
                    set: { viewModel.select($0) }
                )) {
                    ForEach(viewModel.profiles) { p in
                        ProfileRowView(profile: p, isSelected: viewModel.selectedId == p.id)
                            .tag(p.id)
                            .contextMenu {
                                Button("Connect") { onConnect(p) }
                                Button("Edit") { onEdit(p) }
                                Button(p.isFavorite ? "Remove from Favorites" : "Add to Favorites") {
                                    viewModel.toggleFavorite(p)
                                }
                                Divider()
                                Button("Delete", role: .destructive) { viewModel.delete(p) }
                            }
                            .onTapGesture {
                                viewModel.select(p.id)
                            }
                            .onTapGesture(count: 2) {
                                viewModel.select(p.id)
                                onConnect(p)
                            }
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .onAppear { viewModel.reload() }
    }

    private func allTags() -> [String] {
        Set(viewModel.profiles.flatMap(\.tags)).sorted()
    }
}

struct ProfileRowView: View {
    let profile: SSHProfile
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 0) {
            // Left-edge color accent bar
            RoundedRectangle(cornerRadius: 2)
                .fill(accentBarColor)
                .frame(width: 4)
                .padding(.vertical, 4)
                .padding(.trailing, 8)
                .opacity(profile.colorName != nil && !profile.colorName!.isEmpty ? 1 : 0)

            // Main content
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if profile.isFavorite {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption2)
                    }
                    Text(profile.displayTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                }
                Text(profileSubtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            // Last used relative timestamp
            if let lastUsed = profile.lastUsedAt {
                Text(lastUsed.relativeShort)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
        .padding(.vertical, 6)
    }

    private var profileSubtitle: String {
        var parts: [String] = []
        if let u = profile.user, !u.isEmpty {
            parts.append("\(u)@\(profile.host)")
        } else {
            parts.append(profile.host)
        }
        if profile.port != 22 {
            parts.append(":\(profile.port)")
        }
        return parts.joined()
    }

    private var accentBarColor: Color {
        guard let name = profile.colorName else { return .accentColor }
        switch name.lowercased() {
        case "red":    return .red
        case "orange": return .orange
        case "green":  return .green
        case "blue":   return .blue
        case "purple": return .purple
        default:       return .accentColor
        }
    }
}

private extension Date {
    var relativeShort: String {
        let diff = Date.now.timeIntervalSince(self)
        if diff < 60 { return "now" }
        if diff < 3600 { return "\(Int(diff / 60))m" }
        if diff < 86400 { return "\(Int(diff / 3600))h" }
        if diff < 86400 * 7 { return "\(Int(diff / 86400))d" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: self)
    }
}
