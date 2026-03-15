// TargetStore.swift
// PulseSSH

import SwiftUI
import Combine

/// Manages a persistent list of recently used and bookmarked IP addresses and hostnames.
final class TargetStore: ObservableObject {
    @Published private(set) var recentTargets: [String] = []
    @Published private(set) var bookmarks: [BookmarkTarget] = []
    
    private let maxHistoryCount = 10
    private let recentKey = "pulsesh_recent_targets"
    private let bookmarksKey = "pulsesh_bookmarked_targets"
    
    init() {
        loadData()
    }
    
    // MARK: - Recents
    
    func addRecentTarget(_ target: String) {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        // Remove if it exists to bring it to the front
        var current = recentTargets
        current.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        
        current.insert(trimmed, at: 0)
        
        // Cap the history
        if current.count > maxHistoryCount {
            current = Array(current.prefix(maxHistoryCount))
        }
        
        recentTargets = current
        saveRecents()
    }
    
    func removeRecentTarget(_ target: String) {
        recentTargets.removeAll { $0 == target }
        saveRecents()
    }
    
    func clearHistory() {
        recentTargets.removeAll()
        saveRecents()
    }
    
    // MARK: - Bookmarks
    
    func addBookmark(host: String, alias: String? = nil) {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        // Avoid duplicates by host
        if !bookmarks.contains(where: { $0.host.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            let newBookmark = BookmarkTarget(host: trimmed, alias: alias)
            bookmarks.append(newBookmark)
            saveBookmarks()
        }
    }
    
    func removeBookmark(_ bookmark: BookmarkTarget) {
        bookmarks.removeAll { $0.id == bookmark.id }
        saveBookmarks()
    }
    
    func toggleBookmark(host: String) {
        if let existing = bookmarks.first(where: { $0.host.caseInsensitiveCompare(host) == .orderedSame }) {
            removeBookmark(existing)
        } else {
            addBookmark(host: host)
        }
    }
    
    func isBookmarked(_ host: String) -> Bool {
        bookmarks.contains { $0.host.caseInsensitiveCompare(host) == .orderedSame }
    }

    func replaceAll(bookmarks: [BookmarkTarget], recents: [String]) {
        self.bookmarks = bookmarks
        self.recentTargets = Array(recents.prefix(maxHistoryCount))
        saveBookmarks()
        saveRecents()
    }
    
    // MARK: - Persistence
    
    private func loadData() {
        // Load Recents
        if let savedRecents = UserDefaults.standard.stringArray(forKey: recentKey) {
            recentTargets = savedRecents
        }
        
        // Load Bookmarks
        if let data = UserDefaults.standard.data(forKey: bookmarksKey),
           let decoded = try? JSONDecoder().decode([BookmarkTarget].self, from: data) {
            bookmarks = decoded
        }
    }
    
    private func saveRecents() {
        UserDefaults.standard.set(recentTargets, forKey: recentKey)
        NotificationCenter.default.post(name: .pulseDataDidChange, object: "targets.recents")
    }

    private func saveBookmarks() {
        if let encoded = try? JSONEncoder().encode(bookmarks) {
            UserDefaults.standard.set(encoded, forKey: bookmarksKey)
            NotificationCenter.default.post(name: .pulseDataDidChange, object: "targets.bookmarks")
        }
    }
}
