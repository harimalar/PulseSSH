// BrowserBookmarkStore.swift
// PulseSSH — Persistence for browser bookmarks.

import Foundation

class BrowserBookmarkStore: ObservableObject {
    @Published var bookmarks: [BrowserBookmark] = []
    private let key = "PulseSSH.BrowserBookmarks"
    
    init() {
        load()
    }
    
    func add(name: String, url: String) {
        let normalizedURL = normalize(url)
        if let existingIndex = bookmarks.firstIndex(where: { normalize($0.url) == normalizedURL }) {
            bookmarks[existingIndex].name = name
            bookmarks[existingIndex].url = normalizedURL // update to normalized
        } else {
            let new = BrowserBookmark(name: name, url: url) // keep original as per request or normalize? Normalize is safer.
            var normalizedNew = new
            normalizedNew.url = normalizedURL
            bookmarks.append(normalizedNew)
        }
        save()
    }
    
    func remove(id: UUID) {
        bookmarks.removeAll { $0.id == id }
        save()
    }
    
    func toggle(name: String, url: String) {
        let normalizedURL = normalize(url)
        if let existing = bookmarks.first(where: { normalize($0.url) == normalizedURL }) {
            remove(id: existing.id)
        } else {
            add(name: name, url: url)
        }
    }
    
    func isBookmarked(_ url: String) -> Bool {
        let normalizedURL = normalize(url)
        return bookmarks.contains { normalize($0.url) == normalizedURL }
    }
    
    private func normalize(_ url: String) -> String {
        var str = url.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if str.hasSuffix("/") {
            str.removeLast()
        }
        return str
    }
    
    private func save() {
        if let encoded = try? JSONEncoder().encode(bookmarks) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }
    
    private func load() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([BrowserBookmark].self, from: data) {
            bookmarks = decoded
        }
    }
}
