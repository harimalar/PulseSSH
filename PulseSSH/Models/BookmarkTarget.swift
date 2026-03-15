// BookmarkTarget.swift
// PulseSSH

import Foundation

struct BookmarkTarget: Identifiable, Codable, Hashable {
    let id: UUID
    var host: String
    var alias: String?
    let dateAdded: Date
    
    init(id: UUID = UUID(), host: String, alias: String? = nil, dateAdded: Date = Date()) {
        self.id = id
        self.host = host
        self.alias = alias
        self.dateAdded = dateAdded
    }
    
    var displayName: String {
        if let alias = alias, !alias.isEmpty {
            return alias
        }
        return host
    }
}
