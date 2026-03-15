// SnippetStore.swift
// PulseSSH — Storage manager for SSH snippets.

import Foundation
import SwiftUI

/// Manages loading, saving, and holding the active list of snippets.
final class SnippetStore: ObservableObject {
    @Published private(set) var snippets: [SSHSnippet] = []
    
    private static let ubuntuNetworkPackInstalledKey = "didInstallUbuntuNetworkPackV1"
    private let fileURL: URL
    
    init(directory: FileManager.SearchPathDirectory = .applicationSupportDirectory,
         domainMask: FileManager.SearchPathDomainMask = .userDomainMask) {
        let urls = FileManager.default.urls(for: directory, in: domainMask)
        let appSupportDir = urls.first!.appendingPathComponent("PulseSSH", isDirectory: true)
        
        // Ensure directory exists
        if !FileManager.default.fileExists(atPath: appSupportDir.path) {
            try? FileManager.default.createDirectory(at: appSupportDir, withIntermediateDirectories: true, attributes: nil)
        }
        
        self.fileURL = appSupportDir.appendingPathComponent("snippets.json")
        load()
        installUbuntuNetworkPackIfNeeded()
    }
    
    /// Loads snippets from the JSON file.
    func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            // First run or missing file, maybe add some defaults?
            snippets = []
            return
        }
        
        do {
            let decoder = JSONDecoder()
            snippets = try decoder.decode([SSHSnippet].self, from: data)
        } catch {
            print("Failed to decode snippets: \(error)")
            snippets = []
        }
    }
    
    /// Saves snippets to the JSON file.
    func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(snippets)
            try data.write(to: fileURL, options: .atomic)
            Self.postSyncNotification()
        } catch {
            print("Failed to encode/save snippets: \(error)")
        }
    }
    
    /// Adds a new snippet and saves.
    func add(_ snippet: SSHSnippet) {
        snippets.append(snippet)
        save()
    }

    /// Adds any snippets whose names do not already exist.
    func addMissing(_ candidates: [SSHSnippet]) {
        let existingNames = Set(snippets.map { normalizedName($0.name) })
        let missing = candidates.filter { !existingNames.contains(normalizedName($0.name)) }
        guard !missing.isEmpty else { return }
        snippets.append(contentsOf: missing)
        save()
    }
    
    /// Updates an existing snippet and saves.
    func update(_ snippet: SSHSnippet) {
        if let index = snippets.firstIndex(where: { $0.id == snippet.id }) {
            snippets[index] = snippet
            save()
        }
    }
    
    /// Deletes a snippet by ID and saves.
    func delete(id: UUID) {
        snippets.removeAll { $0.id == id }
        save()
    }

    func markUsed(id: UUID) {
        guard let index = snippets.firstIndex(where: { $0.id == id }) else { return }
        snippets[index].lastUsedAt = Date()
        save()
    }

    func replaceAll(_ snippets: [SSHSnippet]) {
        self.snippets = snippets
        save()
    }

    private func installUbuntuNetworkPackIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.ubuntuNetworkPackInstalledKey) else { return }
        addMissing(Self.ubuntuNetworkPack)
        defaults.set(true, forKey: Self.ubuntuNetworkPackInstalledKey)
    }

    private func normalizedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func postSyncNotification() {
        NotificationCenter.default.post(name: .pulseDataDidChange, object: "snippets")
    }
}

private extension SnippetStore {
    static var ubuntuNetworkPack: [SSHSnippet] {
        [
            SSHSnippet(name: "Show IP Addresses", content: "ip addr show", icon: "network", tags: ["ubuntu", "network", "interfaces"]),
            SSHSnippet(name: "Show Routes", content: "ip route show", icon: "point.topleft.down.curvedto.point.bottomright.up", tags: ["ubuntu", "network", "routing"]),
            SSHSnippet(name: "Default Gateway", content: "ip route | grep default", icon: "arrow.triangle.branch", tags: ["ubuntu", "network", "routing"]),
            SSHSnippet(name: "Interface Statistics", content: "ip -s link", icon: "chart.line.uptrend.xyaxis", tags: ["ubuntu", "network", "interfaces"]),
            SSHSnippet(name: "Active Listeners", content: "sudo ss -tulpn", icon: "dot.radiowaves.left.and.right", tags: ["ubuntu", "network", "ports"]),
            SSHSnippet(name: "Established TCP Connections", content: "ss -tpn state established", icon: "arrow.up.arrow.down.circle", tags: ["ubuntu", "network", "connections"]),
            SSHSnippet(name: "DNS Lookup Short", content: "dig example.com +short", icon: "globe", tags: ["ubuntu", "network", "dns"]),
            SSHSnippet(name: "Trace DNS Delegation", content: "dig +trace example.com", icon: "point.topleft.down.curvedto.point.bottomright.up", tags: ["ubuntu", "network", "dns"]),
            SSHSnippet(name: "Resolver Status", content: "resolvectl status", icon: "server.rack", tags: ["ubuntu", "network", "dns"]),
            SSHSnippet(name: "Ping 4 Packets", content: "ping -c 4 8.8.8.8", icon: "waveform.path.ecg", tags: ["ubuntu", "network", "icmp"]),
            SSHSnippet(name: "Trace Path", content: "tracepath example.com", icon: "map", tags: ["ubuntu", "network", "path"]),
            SSHSnippet(name: "Check TCP Port", content: "nc -vz example.com 443", icon: "network.badge.shield.half.filled", tags: ["ubuntu", "network", "ports"]),
            SSHSnippet(name: "TCPDump Host Capture", content: "sudo tcpdump -i any host 10.0.0.10", icon: "waveform.path.ecg.rectangle", tags: ["ubuntu", "network", "capture"]),
            SSHSnippet(name: "TCPDump Port 443", content: "sudo tcpdump -i any port 443", icon: "waveform.path.ecg.rectangle", tags: ["ubuntu", "network", "capture"]),
            SSHSnippet(name: "UFW Status Verbose", content: "sudo ufw status verbose", icon: "shield", tags: ["ubuntu", "network", "firewall"]),
            SSHSnippet(name: "Allow HTTPS", content: "sudo ufw allow 443/tcp", icon: "lock.open", tags: ["ubuntu", "network", "firewall"]),
            SSHSnippet(name: "NetworkManager Devices", content: "nmcli device status", icon: "list.bullet.rectangle", tags: ["ubuntu", "network", "nmcli"]),
            SSHSnippet(name: "Network Connections", content: "nmcli connection show", icon: "list.bullet.rectangle.portrait", tags: ["ubuntu", "network", "nmcli"]),
            SSHSnippet(name: "HTTP Headers", content: "curl -I https://example.com", icon: "arrow.left.arrow.right.square", tags: ["ubuntu", "network", "http"]),
            SSHSnippet(name: "TLS Certificate Inspect", content: "openssl s_client -connect example.com:443 -servername example.com </dev/null", icon: "lock.shield", tags: ["ubuntu", "network", "tls"])
        ]
    }
}
