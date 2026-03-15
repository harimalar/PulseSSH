// SSHKnownHostEntry.swift
// PulseSSH — Read-only known_hosts entry for display and copy fingerprint.

import Foundation

/// A single line from known_hosts (host pattern + key type + fingerprint).
struct SSHKnownHostEntry: Identifiable, Sendable {
    let id: UUID
    let rawLine: String
    let hostPatterns: [String]
    let keyType: String?
    let keyB64: String?
    /// SHA256 fingerprint if we parse it; otherwise nil (can be computed from key).
    let fingerprintSHA256: String?

    init(id: UUID = UUID(), rawLine: String, hostPatterns: [String] = [], keyType: String? = nil, keyB64: String? = nil, fingerprintSHA256: String? = nil) {
        self.id = id
        self.rawLine = rawLine
        self.hostPatterns = hostPatterns
        self.keyType = keyType
        self.keyB64 = keyB64
        self.fingerprintSHA256 = fingerprintSHA256
    }

    /// Display string for "copy fingerprint" (prefer SHA256).
    var fingerprintDisplay: String? {
        fingerprintSHA256 ?? keyB64.map { "\(keyType ?? "unknown"):\($0)" }
    }
}
