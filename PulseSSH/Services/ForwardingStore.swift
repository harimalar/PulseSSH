// ForwardingStore.swift
// PulseSSH — Persistent store for standalone port forwardings.

import Foundation
import Combine

struct ForwardingEntry: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var tunnel: SSHTunnel
    var sshHost: String
    var sshUser: String
    var sshPort: Int
    var isFavorite: Bool
    var lastUsed: Date?
    
    init(id: UUID = UUID(), name: String, tunnel: SSHTunnel, sshHost: String = "", sshUser: String = "", sshPort: Int = 22, isFavorite: Bool = false, lastUsed: Date? = nil) {
        self.id = id
        self.name = name
        self.tunnel = tunnel
        self.sshHost = sshHost
        self.sshUser = sshUser
        self.sshPort = sshPort
        self.isFavorite = isFavorite
        self.lastUsed = lastUsed
    }
}

final class ForwardingStore: ObservableObject {
    @Published private(set) var forwardings: [ForwardingEntry] = []
    
    private let storageKey = "pulsesh_forwarding_entries"
    
    init() {
        load()
    }
    
    func save(_ entry: ForwardingEntry) {
        if let index = forwardings.firstIndex(where: { $0.id == entry.id }) {
            forwardings[index] = entry
        } else {
            forwardings.append(entry)
        }
        persist()
    }
    
    func remove(_ id: UUID) {
        forwardings.removeAll { $0.id == id }
        persist()
    }
    
    func toggleFavorite(_ id: UUID) {
        if let index = forwardings.firstIndex(where: { $0.id == id }) {
            forwardings[index].isFavorite.toggle()
            persist()
        }
    }
    
    func updateLastUsed(_ id: UUID) {
        if let index = forwardings.firstIndex(where: { $0.id == id }) {
            forwardings[index].lastUsed = Date()
            persist()
        }
    }

    func replaceAll(_ entries: [ForwardingEntry]) {
        forwardings = entries
        persist()
    }
    
    private func load() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([ForwardingEntry].self, from: data) {
            forwardings = decoded
        }
    }
    
    private func persist() {
        if let encoded = try? JSONEncoder().encode(forwardings) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
            NotificationCenter.default.post(name: .pulseDataDidChange, object: "forwardings")
        }
    }
}
