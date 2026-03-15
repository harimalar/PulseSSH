// BrowserBookmark.swift
// PulseSSH — Model for browser bookmarks.

import Foundation

struct BrowserBookmark: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var url: String
    var dateAdded: Date = Date()
}
