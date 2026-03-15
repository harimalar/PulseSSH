// NotesStore.swift
// PulseSSH

import Foundation

/// Manages a persistent collection of user Notes.
final class NotesStore: ObservableObject {
    @Published private(set) var notes: [Note] = []
    
    // Using a dedicated directory/file for notes
    private var notesFileURL: URL {
        let paths = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        let appDir = paths[0].appendingPathComponent("PulseSSH", isDirectory: true)
        if !FileManager.default.fileExists(atPath: appDir.path) {
            try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)
        }
        return appDir.appendingPathComponent("notes.json")
    }
    
    init() {
        loadNotes()
    }
    
    func addNote(_ note: Note) {
        notes.insert(note, at: 0)
        saveNotes()
    }
    
    func updateNote(_ note: Note) {
        if let index = notes.firstIndex(where: { $0.id == note.id }) {
            var updatedNote = note
            updatedNote.lastModifiedAt = Date()
            notes[index] = updatedNote
            
            // Re-sort so newest modified is on top (optional, but good for notes)
            notes.sort { $0.lastModifiedAt > $1.lastModifiedAt }
            saveNotes()
        }
    }
    
    func deleteNotes(at offsets: IndexSet) {
        notes.remove(atOffsets: offsets)
        saveNotes()
    }
    
    func deleteNote(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        saveNotes()
    }

    func replaceAll(_ notes: [Note]) {
        self.notes = notes.sorted { $0.lastModifiedAt > $1.lastModifiedAt }
        saveNotes()
    }
    
    private func loadNotes() {
        guard let data = try? Data(contentsOf: notesFileURL) else { return }
        do {
            let decoder = JSONDecoder()
            let loadedNotes = try decoder.decode([Note].self, from: data)
            self.notes = loadedNotes.sorted { $0.lastModifiedAt > $1.lastModifiedAt }
        } catch {
            print("Failed to decode notes: \(error)")
        }
    }
    
    private func saveNotes() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(notes)
            try data.write(to: notesFileURL, options: .atomic)
            NotificationCenter.default.post(name: .pulseDataDidChange, object: "notes")
        } catch {
            print("Failed to save notes: \(error)")
        }
    }
}
