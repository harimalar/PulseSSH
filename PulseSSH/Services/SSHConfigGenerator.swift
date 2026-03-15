// SSHConfigGenerator.swift
// PulseSSH — Generate SSH config snippet or full file from profiles.

import Foundation

/// Generates OpenSSH config text from profiles. Preserves order and comments.
final class SSHConfigGenerator: Sendable {

    /// Options for export (e.g. expand identity path with ~ for portability).
    struct ExportOptions: Sendable {
        var useTildeForHome: Bool = true
        var homePath: String = FileManager.default.homeDirectoryForCurrentUser.path
    }

    private let options: ExportOptions

    init(options: ExportOptions = .init()) {
        self.options = options
    }

    /// Generate a single Host block for one profile.
    func generateSnippet(for profile: SSHProfile) -> String {
        generateBlocks(for: [profile])
    }

    /// Generate full config from multiple profiles (ordered by configOrder, then name).
    func generateConfig(profiles: [SSHProfile]) -> String {
        let sorted = profiles.sorted { a, b in
            if a.configOrder != b.configOrder { return a.configOrder < b.configOrder }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        return generateBlocks(for: sorted)
    }

    private func generateBlocks(for profiles: [SSHProfile]) -> String {
        var out: [String] = []
        for p in profiles {
            if let comment = p.commentBlock, !comment.isEmpty {
                out.append(comment)
            }
            out.append("Host \(p.name)")
            if let v = p.host.isEmpty ? nil : p.host { out.append("  HostName \(v)") }
            if p.port != 22 { out.append("  Port \(p.port)") }
            if let v = p.user, !v.isEmpty { out.append("  User \(v)") }
            if let v = p.identityFile, !v.isEmpty {
                out.append("  IdentityFile \(expandPath(v))")
            }
            if let v = p.jumpHost, !v.isEmpty { out.append("  ProxyJump \(v)") }
            if let v = p.proxyCommand, !v.isEmpty { out.append("  ProxyCommand \(v)") }
            out.append("  StrictHostKeyChecking \(p.knownHostsBehavior.configValue)")
            if p.keepAlive {
                out.append("  ServerAliveInterval \(p.keepAliveInterval ?? 60)")
                out.append("  ServerAliveCountMax 3")
            }
            if p.forwardAgent { out.append("  ForwardAgent yes") }
            for t in p.localForwards { out.append("  \(t.configLine)") }
            for t in p.remoteForwards { out.append("  \(t.configLine)") }
            out.append("")
        }
        return out.joined(separator: "\n")
    }

    private func expandPath(_ path: String) -> String {
        guard options.useTildeForHome else { return path }
        let home = options.homePath
        if path == home || path.hasPrefix(home + "/") {
            return "~" + String(path.dropFirst(home.count))
        }
        return path
    }
}
