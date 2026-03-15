// SnippetEditorSheet.swift
// PulseSSH — Sheet for creating or editing an SSH snippet.

import SwiftUI

struct SnippetEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var container: Container
    
    // Pass a snippet to edit, or nil to create a new one.
    let snippetToEdit: SSHSnippet?
    
    @State private var name: String = ""
    @State private var content: String = ""
    @State private var icon: String = "terminal"
    @State private var tagsString: String = ""
    
    let commonIcons = [
        "terminal", "server.rack", "globe", "network",
        "doc.text", "folder", "play", "arrow.clockwise",
        "lock", "key", "shield", "checkmark.seal"
    ]
    
    var suggestedTags: [String] {
        let allUsedTags = container.snippetStore.snippets.flatMap { $0.tags }
        return Array(Set(allUsedTags)).sorted()
    }
    
    private func isTagSelected(_ tag: String) -> Bool {
        let currentTags = tagsString
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        return currentTags.contains(tag.lowercased())
    }
    
    private func toggleTag(_ tag: String) {
        var currentTags = tagsString
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        
        if let index = currentTags.firstIndex(where: { $0.lowercased() == tag.lowercased() }) {
            currentTags.remove(at: index)
        } else {
            currentTags.append(tag)
        }
        
        tagsString = currentTags.joined(separator: ", ")
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            Form {
                Section {
                    TextField("Snippet Name", text: $name)
                    
                    Picker("Icon", selection: $icon) {
                        ForEach(commonIcons, id: \.self) { iconName in
                            HStack {
                                Image(systemName: iconName)
                                Text(iconName)
                            }.tag(iconName)
                        }
                    }
                    
                    TextField("Tags (comma separated)", text: $tagsString)
                    
                    if !suggestedTags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(suggestedTags, id: \.self) { tag in
                                    Button {
                                        toggleTag(tag)
                                    } label: {
                                        Text(tag)
                                            .font(.caption2)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(isTagSelected(tag) ? Color.accentColor : Color.secondary.opacity(0.1))
                                            .foregroundStyle(isTagSelected(tag) ? .white : .primary)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Metadata")
                }
                
                Section {
                    TextEditor(text: $content)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 120)
                } header: {
                    Text("Shell Command / Content")
                }
            }
            .formStyle(.grouped)
            .padding()
            
            Spacer(minLength: 0)
        }
        .frame(minWidth: 400, minHeight: 450)
        .onAppear {
            loadSnippetData()
        }
    }
    
    private func loadSnippetData() {
        if let snippet = snippetToEdit {
            name = snippet.name
            content = snippet.content
            icon = snippet.icon
            tagsString = snippet.tags.joined(separator: ", ")
        } else {
            name = ""
            content = ""
            icon = "terminal"
            tagsString = ""
        }
    }
    
    private var header: some View {
        HStack {
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.escape, modifiers: [])
            
            Spacer()
            
            Text(snippetToEdit == nil ? "New Snippet" : "Edit Snippet")
                .font(.headline)
            
            Spacer()
            
            Button("Save") {
                save()
            }
            .buttonStyle(.borderedProminent)
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || content.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding()
        .background(Color(NSColor.windowBackgroundColor))
        .overlay(Divider(), alignment: .bottom)
    }
    
    private func save() {
        let tagArray = tagsString
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            
        if let snippet = snippetToEdit {
            var updated = snippet
            updated.name = name.trimmingCharacters(in: .whitespaces)
            updated.content = content.trimmingCharacters(in: .whitespaces)
            updated.icon = icon
            updated.tags = tagArray
            container.snippetStore.update(updated)
        } else {
            let newSnippet = SSHSnippet(
                name: name.trimmingCharacters(in: .whitespaces),
                content: content.trimmingCharacters(in: .whitespaces),
                icon: icon,
                tags: tagArray
            )
            container.snippetStore.add(newSnippet)
        }
        dismiss()
    }
}
