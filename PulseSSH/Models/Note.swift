// Note.swift
// PulseSSH

import Foundation

/// Data model for a simple user note.
struct Note: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var content: String
    let createdAt: Date
    var lastModifiedAt: Date
    
    init(id: UUID = UUID(), title: String = "", content: String = "", createdAt: Date = Date(), lastModifiedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.content = content
        self.createdAt = createdAt
        self.lastModifiedAt = lastModifiedAt
    }
}
