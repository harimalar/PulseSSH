// SSHSnippet.swift
// PulseSSH — Core model for a saved shell snippet.

import Foundation

/// A reusable shell command snippet.
struct SSHSnippet: Identifiable, Equatable, Hashable, Codable, Sendable {
    var id: UUID
    var name: String
    var content: String
    var icon: String // SFSymbol name
    var tags: [String]
    var createdAt: Date
    var lastUsedAt: Date?
    
    init(
        id: UUID = UUID(),
        name: String = "",
        content: String = "",
        icon: String = "terminal",
        tags: [String] = [],
        createdAt: Date = Date(),
        lastUsedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.content = content
        self.icon = icon
        self.tags = tags
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
    }
}
