// SnippetsView.swift
// PulseSSH — Snippets manager placeholder.

import SwiftUI

@MainActor
struct SnippetsView: View {
    @EnvironmentObject var container: Container
    @EnvironmentObject var storeManager: StoreManager
    @ObservedObject var store: SnippetStore
    @State private var searchText = ""
    @State private var selectedTag: String?
    @State private var editorItem: SnippetEditorItem?
    @State private var showingPaywall = false
    
    struct SnippetEditorItem: Identifiable {
        let id = UUID()
        let snippet: SSHSnippet?
    }
    
    var filteredSnippets: [SSHSnippet] {
        let filtered = store.snippets.filter { snippet in
            let matchesSearch = searchText.isEmpty ||
                snippet.name.localizedCaseInsensitiveContains(searchText) ||
                snippet.content.localizedCaseInsensitiveContains(searchText) ||
                snippet.tags.contains(where: { $0.localizedCaseInsensitiveContains(searchText) })

            let matchesTag = selectedTag == nil ||
                snippet.tags.contains(where: { $0.caseInsensitiveCompare(selectedTag ?? "") == .orderedSame })

            return matchesSearch && matchesTag
        }

        return filtered.sorted { lhs, rhs in
            let leftDate = lhs.lastUsedAt ?? lhs.createdAt
            let rightDate = rhs.lastUsedAt ?? rhs.createdAt
            if leftDate != rightDate {
                return leftDate > rightDate
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    var allTags: [String] {
        Array(Set(store.snippets.flatMap(\.tags))).sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
    }
    
    let columns = [
        GridItem(.adaptive(minimum: 280, maximum: 360), spacing: 16)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            AppContentHeader(title: "Snippets", systemImage: "rectangle.and.text.magnifyingglass", accent: .orange) {
                Button(action: {
                    if !storeManager.hasProAccess && store.snippets.count >= 3 {
                        showingPaywall = true
                    } else {
                        editorItem = SnippetEditorItem(snippet: nil)
                    }
                }) {
                    Label("Add Snippet", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }

            NavigationStack {
                Group {
                    if store.snippets.isEmpty {
                        EmptyStateView(
                            icon: "note.text.badge.plus",
                            title: "No Snippets",
                            message: "Create your first command snippet or use the bundled Ubuntu networking pack."
                        )
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 18) {
                                if !allTags.isEmpty {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 8) {
                                            TagFilterChip(
                                                title: "All",
                                                isSelected: selectedTag == nil,
                                                action: { selectedTag = nil }
                                            )

                                            ForEach(allTags, id: \.self) { tag in
                                                TagFilterChip(
                                                    title: tag,
                                                    isSelected: selectedTag == tag,
                                                    action: { selectedTag = tag }
                                                )
                                            }
                                        }
                                        .padding(.horizontal, 24)
                                    }
                                }

                                LazyVGrid(columns: columns, spacing: 16) {
                                    ForEach(filteredSnippets) { snippet in
                                        SnippetCard(
                                            snippet: snippet,
                                            onRun: { runSnippet(snippet) },
                                            onEdit: {
                                                editorItem = SnippetEditorItem(snippet: snippet)
                                            },
                                            onCopy: {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(snippet.content, forType: .string)
                                                store.markUsed(id: snippet.id)
                                            },
                                            onDelete: {
                                                store.delete(id: snippet.id)
                                            }
                                        )
                                    }
                                }
                            }
                            .padding(24)
                        }
                    }
                }
                .navigationTitle("")
                .searchable(text: $searchText, prompt: "Search snippets or tags...")
                .onChange(of: searchText) { _, _ in
                    if !searchText.isEmpty, let selectedTag, !allTags.contains(selectedTag) {
                        self.selectedTag = nil
                    }
                }
                .sheet(item: $editorItem) { item in
                    SnippetEditorSheet(snippetToEdit: item.snippet)
                }
                .sheet(isPresented: $showingPaywall) {
                    PaywallView()
                }
            }
        }
    }

    private func runSnippet(_ snippet: SSHSnippet) {
        do {
            try container.terminalLauncher.launchCommand(snippet.content, title: snippet.name, id: snippet.id.uuidString)
            store.markUsed(id: snippet.id)
        } catch {
            NSSound.beep()
            print("Failed to launch snippet: \(error)")
        }
    }
}

// MARK: - Snippet Card View
private struct SnippetCard: View {
    let snippet: SSHSnippet
    let onRun: () -> Void
    let onEdit: () -> Void
    let onCopy: () -> Void
    let onDelete: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: snippet.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34)
                    .background(Color.accentColor.opacity(0.11), in: RoundedRectangle(cornerRadius: 9))
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(snippet.name)
                        .font(.headline)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        if let lastUsedAt = snippet.lastUsedAt {
                            Label(lastUsedAt.relativeSnippetStamp, systemImage: "clock")
                        } else {
                            Label("New", systemImage: "sparkles")
                        }

                        Text("Ubuntu")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                HStack(spacing: 6) {
                    Button(action: onRun) {
                        Image(systemName: "play.fill")
                    }
                    .buttonStyle(.plain)
                    .help("Run in Terminal")

                    Button(action: onCopy) {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.plain)
                    .help("Copy to clipboard")

                    if isHovering {
                        Button(action: onEdit) {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.plain)
                        .help("Edit")
                        
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                        .help("Delete Snippet")
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .transition(.opacity)
            }
            
            Text(snippet.content)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(4)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
            
            Spacer(minLength: 0)
            
            if !snippet.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(snippet.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.2), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(Color(NSColor.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
        )
        .frame(minHeight: 190)
        .onHover { hover in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHovering = hover
            }
        }
    }
}

private struct TagFilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.12), in: Capsule())
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

private extension Date {
    var relativeSnippetStamp: String {
        let diff = Date().timeIntervalSince(self)
        if diff < 3600 {
            return "\(max(1, Int(diff / 60)))m"
        }
        if diff < 86400 {
            return "\(Int(diff / 3600))h"
        }
        if diff < 86400 * 7 {
            return "\(Int(diff / 86400))d"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }
}
