// KnownHostsService.swift
// PulseSSH — Read-only known_hosts parsing and fingerprint copy.

import Foundation
import CryptoKit

protocol KnownHostsServiceProtocol: Sendable {
    func loadKnownHosts(from path: String) throws -> [SSHKnownHostEntry]
}

final class KnownHostsService: KnownHostsServiceProtocol, @unchecked Sendable {
    func loadKnownHosts(from path: String) throws -> [SSHKnownHostEntry] {
        let content = try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
        return parseKnownHosts(content)
    }

    /// Parse known_hosts format: host[,host...] key-type base64-key [comment]
    func parseKnownHosts(_ content: String) -> [SSHKnownHostEntry] {
        var entries: [SSHKnownHostEntry] = []
        for line in content.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let parts = trimmed.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            if parts.count < 3 { continue }
            let hostPart = parts[0]
            let keyType = parts[1]
            let keyB64 = parts[2]
            let hostPatterns = hostPart.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
            let fingerprint = fingerprintFromBase64Key(keyB64)
            entries.append(SSHKnownHostEntry(
                rawLine: line,
                hostPatterns: hostPatterns,
                keyType: keyType,
                keyB64: keyB64,
                fingerprintSHA256: fingerprint
            ))
        }
        return entries
    }

    /// Compute SHA256 fingerprint of key (OpenSSH format: type + blob).
    private func fingerprintFromBase64Key(_ base64: String) -> String? {
        guard let data = Data(base64Encoded: base64) else { return nil }
        let hash = SHA256.hash(data: data)
        return "SHA256:" + hash.map { String(format: "%02x", $0) }.joined(separator: ":")
    }
}
