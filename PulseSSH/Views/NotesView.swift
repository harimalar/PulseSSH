// NotesView.swift
// PulseSSH

import SwiftUI

@MainActor
struct NotesView: View {
    @ObservedObject var store: NotesStore
    @State private var selectedNoteID: UUID?
    @State private var editorNoteID: UUID?

    private let columns = [
        GridItem(.adaptive(minimum: 220, maximum: 280), spacing: 18)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            AppContentHeader(title: "Notes", systemImage: "square.and.pencil", accent: .purple) {
                HStack(spacing: 8) {
                    Button(action: deleteSelectedNote) {
                        Image(systemName: "trash")
                    }
                    .disabled(selectedNoteID == nil || editorNoteID != nil)
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .help("Delete Note")

                    Button(action: createNewNote) {
                        Label("New Note", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .help("New Note")
                }
            }

            if store.notes.isEmpty {
                EmptyStateView(
                    icon: "square.and.pencil",
                    title: "No Notes Yet",
                    message: "Create a quick sticky note for host reminders, runbook scraps, or deployment context.",
                    actionTitle: "New Note",
                    action: createNewNote
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(store.notes) { note in
                            StickyNoteCard(
                                note: note,
                                isSelected: selectedNoteID == note.id,
                                onOpen: {
                                    selectedNoteID = note.id
                                    editorNoteID = note.id
                                },
                                onSelect: {
                                    selectedNoteID = note.id
                                },
                                onDelete: {
                                    delete(note)
                                }
                            )
                        }
                    }
                    .padding(24)
                }
            }
        }
        .sheet(item: editorBindingItem) { note in
            NoteEditorSheet(
                note: note,
                onSave: { store.updateNote($0) },
                onDelete: {
                    delete(note)
                },
                onClose: {
                    editorNoteID = nil
                }
            )
        }
    }
    
    private func createNewNote() {
        let newNote = Note(title: "New Note", content: "")
        store.addNote(newNote)
        selectedNoteID = newNote.id
        editorNoteID = newNote.id
    }
    
    private func deleteSelectedNote() {
        if let selectedID = selectedNoteID,
           let index = store.notes.firstIndex(where: { $0.id == selectedID }) {
            store.deleteNotes(at: IndexSet(integer: index))
            selectedNoteID = nil
            if editorNoteID == selectedID {
                editorNoteID = nil
            }
        }
    }

    private func delete(_ note: Note) {
        store.deleteNote(note)
        if selectedNoteID == note.id {
            selectedNoteID = store.notes.first?.id
        }
        if editorNoteID == note.id {
            editorNoteID = nil
        }
    }

    private var editorBindingItem: Binding<Note?> {
        Binding<Note?>(
            get: {
                guard let editorNoteID else { return nil }
                return store.notes.first(where: { $0.id == editorNoteID })
            },
            set: { newValue in
                editorNoteID = newValue?.id
            }
        )
    }
}

private struct StickyNoteCard: View {
    let note: Note
    let isSelected: Bool
    let onOpen: () -> Void
    let onSelect: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(note.title.isEmpty ? "New Note" : note.title)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)

                        Text(note.lastModifiedAt.relativeNoteStamp)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary.opacity(isHovering ? 1 : 0.55))
                }

                Text(note.contentPreview)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.88))
                    .lineSpacing(2)
                    .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
            .background(noteBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(noteBorder, lineWidth: isSelected ? 1.8 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: noteShadow, radius: isHovering ? 16 : 8, y: isHovering ? 10 : 5)
            .rotationEffect(.degrees(noteTilt))
            .scaleEffect(isHovering ? 1.015 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded(onSelect))
        .contextMenu {
            Button("Open") { onOpen() }
            Button("Delete Note", role: .destructive) { onDelete() }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.16)) {
                isHovering = hovering
            }
        }
    }

    private var noteBackground: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(noteFill)
    }

    private var noteFill: LinearGradient {
        let palette = StickyPalette(for: note.id)
        return LinearGradient(
            colors: [palette.top, palette.bottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var noteBorder: Color {
        let palette = StickyPalette(for: note.id)
        return isSelected ? palette.accent.opacity(0.9) : Color.white.opacity(0.10)
    }

    private var noteShadow: Color {
        let palette = StickyPalette(for: note.id)
        return palette.accent.opacity(isSelected ? 0.20 : 0.08)
    }

    private var noteTilt: Double {
        let hash = abs(note.id.uuidString.hashValue % 5)
        return Double(hash - 2) * 0.45
    }
}

private struct StickyPalette {
    let top: Color
    let bottom: Color
    let accent: Color

    init(for id: UUID) {
        switch abs(id.uuidString.hashValue) % 5 {
        case 0:
            top = Color(red: 0.24, green: 0.18, blue: 0.08)
            bottom = Color(red: 0.18, green: 0.13, blue: 0.06)
            accent = .orange
        case 1:
            top = Color(red: 0.15, green: 0.17, blue: 0.08)
            bottom = Color(red: 0.12, green: 0.13, blue: 0.06)
            accent = .yellow
        case 2:
            top = Color(red: 0.13, green: 0.15, blue: 0.20)
            bottom = Color(red: 0.09, green: 0.11, blue: 0.16)
            accent = .blue
        case 3:
            top = Color(red: 0.20, green: 0.13, blue: 0.18)
            bottom = Color(red: 0.15, green: 0.10, blue: 0.14)
            accent = .purple
        default:
            top = Color(red: 0.12, green: 0.18, blue: 0.15)
            bottom = Color(red: 0.09, green: 0.14, blue: 0.11)
            accent = .mint
        }
    }
}

private struct NoteEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var note: Note
    let onSave: (Note) -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Close") {
                    onClose()
                    dismiss()
                }
                .keyboardShortcut(.escape, modifiers: [])

                Spacer()

                Button(role: .destructive) {
                    onDelete()
                    dismiss()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .buttonStyle(.bordered)

                Button("Save") {
                    onSave(note)
                    onClose()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            NoteDetailView(note: $note)
        }
        .frame(minWidth: 560, minHeight: 420)
        .onDisappear {
            onClose()
        }
    }
}

struct NoteDetailView: View {
    @Binding var note: Note
    
    var body: some View {
        VStack(spacing: 0) {
            TextField("Title", text: $note.title)
                .font(.title)
                .textFieldStyle(.plain)
                .padding()
                .background(Color(NSColor.windowBackgroundColor))
            
            Divider()
            
            TextEditor(text: $note.content)
                .padding()
                .font(.body)
                .scrollContentBackground(.hidden)
                .background(Color(NSColor.textBackgroundColor))
        }
        // Small delay to ensure smooth typing before persisting to disk
        .onChange(of: note.title) { _, _ in note.lastModifiedAt = Date() }
        .onChange(of: note.content) { _, _ in note.lastModifiedAt = Date() }
    }
}

private extension Note {
    var contentPreview: String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Add deployment context, DNS notes, host reminders, or quick runbook steps." : trimmed
    }
}

private extension Date {
    var relativeNoteStamp: String {
        let diff = Date().timeIntervalSince(self)
        if diff < 3600 {
            return "\(max(1, Int(diff / 60)))m ago"
        }
        if diff < 86400 {
            return "\(Int(diff / 3600))h ago"
        }
        if diff < 86400 * 7 {
            return "\(Int(diff / 86400))d ago"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }
}
