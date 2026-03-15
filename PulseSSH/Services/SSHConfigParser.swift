// SSHConfigParser.swift
// PulseSSH — Parse ~/.ssh/config into SSHProfile list; preserve comments and ordering.

import Foundation

/// Parses OpenSSH config format into profiles. Handles Host, Match (ignored safely), Include, and common options.
final class SSHConfigParser: @unchecked Sendable {

    /// Result of parsing: profiles and any top-level comments for the next block.
    struct ParseResult: Sendable {
        var profiles: [SSHProfile]
        var errors: [String]
    }

    private let fileManager: FileManager
    private let expandTilde: (String) -> String

    init(fileManager: FileManager = .default, expandTilde: @escaping (String) -> String = { $0.replacingOccurrences(of: "~", with: FileManager.default.homeDirectoryForCurrentUser.path) }) {
        self.fileManager = fileManager
        self.expandTilde = expandTilde
    }

    /// Parse full config content (e.g. from a file or paste). Include directives are resolved when basePath and allowedBasePath are provided.
    func parse(
        _ content: String,
        basePath: String? = nil,
        allowedBasePath: String? = nil
    ) -> ParseResult {
        var profiles: [SSHProfile] = []
        var errors: [String] = []
        let lines = content.components(separatedBy: .newlines)
        var i = 0
        var configOrder = 0
        var pendingComments: [String] = []

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            i += 1

            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") {
                pendingComments.append(line)
                continue
            }

            let lower = trimmed.lowercased()
            if lower.hasPrefix("include ") {
                let path = String(trimmed.dropFirst("include ".count)).trimmingCharacters(in: .whitespaces)
                if let base = basePath, let allowed = allowedBasePath {
                    let resolved = resolvePath(path, base: base)
                    if resolved.hasPrefix(allowed) {
                        if let subContent = try? String(contentsOf: URL(fileURLWithPath: resolved), encoding: .utf8) {
                            let subResult = parse(subContent, basePath: (resolved as NSString).deletingLastPathComponent, allowedBasePath: allowed)
                            for p in subResult.profiles {
                                var copy = p
                                copy.configOrder = configOrder
                                configOrder += 1
                                profiles.append(copy)
                            }
                            errors.append(contentsOf: subResult.errors)
                        }
                    }
                }
                pendingComments.removeAll()
                continue
            }

            if lower.hasPrefix("match ") {
                // Consume until next Host/Match/Include or EOF; do not corrupt. Preserve as comment if we want to re-export.
                while i < lines.count {
                    let next = lines[i]
                    let t = next.trimmingCharacters(in: .whitespaces)
                    if t.isEmpty || t.hasPrefix("#") { i += 1; continue }
                    if t.lowercased().hasPrefix("host ") || t.lowercased().hasPrefix("match ") || t.lowercased().hasPrefix("include ") {
                        break
                    }
                    i += 1
                }
                pendingComments.removeAll()
                continue
            }

            if lower.hasPrefix("host ") {
                let patternStr = String(trimmed.dropFirst("host ".count)).trimmingCharacters(in: .whitespaces)
                let patterns = patternStr.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
                var blockPairs: [(key: String, value: String)] = []
                var blockComments: [String] = []
                while i < lines.count {
                    let next = lines[i]
                    let t = next.trimmingCharacters(in: .whitespaces)
                    if t.isEmpty { i += 1; continue }
                    if t.hasPrefix("#") {
                        blockComments.append(next)
                        i += 1
                        continue
                    }
                    if t.lowercased().hasPrefix("host ") || t.lowercased().hasPrefix("match ") || t.lowercased().hasPrefix("include ") {
                        break
                    }
                    if let eq = t.firstIndex(of: " ") ?? t.firstIndex(of: "\t") {
                        let key = String(t[..<eq]).trimmingCharacters(in: .whitespaces).lowercased()
                        let value = String(t[t.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                        if !key.isEmpty { blockPairs.append((key: key, value: value)) }
                    }
                    i += 1
                }
                let commentBlock = (pendingComments + blockComments).joined(separator: "\n")
                pendingComments.removeAll()
                if let firstPattern = patterns.first, firstPattern != "*" {
                    let profile = blockToProfile(blockPairs, hostPattern: firstPattern, commentBlock: commentBlock.isEmpty ? nil : commentBlock, configOrder: configOrder)
                    configOrder += 1
                    profiles.append(profile)
                }
                continue
            }

            pendingComments.removeAll()
        }

        return ParseResult(profiles: profiles, errors: errors)
    }

    private func resolvePath(_ path: String, base: String) -> String {
        let expanded = expandTilde(path)
        if (expanded as NSString).isAbsolutePath { return expanded }
        return (base as NSString).appendingPathComponent(expanded)
    }

    private func blockToProfile(_ blockPairs: [(key: String, value: String)], hostPattern: String, commentBlock: String?, configOrder: Int) -> SSHProfile {
        let block: [String: String] = Dictionary(blockPairs.map { ($0.key, $0.value) }, uniquingKeysWith: { _, last in last })
        func s(_ key: String) -> String? { block[key] }
        func all(_ key: String) -> [String] { blockPairs.filter { $0.key == key }.map { $0.value } }
        func i(_ key: String, default d: Int = 0) -> Int { Int(s(key) ?? "") ?? d }
        func b(_ key: String) -> Bool {
            let v = (s(key) ?? "").lowercased()
            return v == "yes" || v == "true" || v == "1"
        }

        let port = i("port", default: 22)
        let identityFileValues = all("identityfile")
        let identityFile = identityFileValues.first.map { expandTilde($0) }
        var authMethod: SSHAuthMethod = .key
        if identityFile == nil && s("passwordauthentication")?.lowercased() == "yes" { authMethod = .password }
        if s("identityagent") != nil || b("forwardagent") { authMethod = .agent }

        var localForwards: [SSHTunnel] = []
        for v in all("localforward") {
            if let t = parseForward(v, kind: .local) { localForwards.append(t) }
        }
        var remoteForwards: [SSHTunnel] = []
        for v in all("remoteforward") {
            if let t = parseForward(v, kind: .remote) { remoteForwards.append(t) }
        }

        let strictHostKeyCheck = (s("stricthostkeychecking") ?? "ask").lowercased()
        var knownHostsBehavior: KnownHostsBehavior = .ask
        if strictHostKeyCheck == "yes" || strictHostKeyCheck == "true" { knownHostsBehavior = .ask }
        else if strictHostKeyCheck == "no" || strictHostKeyCheck == "false" { knownHostsBehavior = .add }
        else if strictHostKeyCheck == "accept-new" { knownHostsBehavior = .add }
        else { knownHostsBehavior = .ask }

        return SSHProfile(
            id: UUID(),
            name: hostPattern,
            host: s("hostname") ?? hostPattern,
            port: port,
            user: s("user"),
            authMethod: authMethod,
            identityFile: identityFile,
            jumpHost: s("proxyjump"),
            proxyCommand: s("proxycommand"),
            knownHostsBehavior: knownHostsBehavior,
            keepAlive: b("serveraliveinterval") && (i("serveraliveinterval") > 0) || b("serveralivecountmax"),
            keepAliveInterval: i("serveraliveinterval") > 0 ? i("serveraliveinterval") : nil,
            forwardAgent: b("forwardagent"),
            localForwards: localForwards,
            remoteForwards: remoteForwards,
            notes: "",
            tags: [],
            colorName: nil,
            isFavorite: false,
            lastUsedAt: nil,
            commentBlock: commentBlock,
            configOrder: configOrder
        )
    }

    /// Parse "bindPort host:hostPort" or "bindAddress bindPort host hostPort" style.
    private func parseForward(_ value: String, kind: SSHTunnel.Kind) -> SSHTunnel? {
        let parts = value.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        if parts.count == 2 {
            // bindPort host:hostPort
            let bindPort = Int(parts[0]) ?? 0
            let hostHostPort = parts[1].split(separator: ":")
            let host = hostHostPort.first.map(String.init) ?? ""
            let hostPort = hostHostPort.count > 1 ? (Int(hostHostPort[1]) ?? 0) : 0
            if bindPort > 0, hostPort > 0 { return SSHTunnel(kind: kind, bindPort: bindPort, host: host, hostPort: hostPort) }
        } else if parts.count >= 4 {
            let bindAddress = parts[0]
            let bindPort = Int(parts[1]) ?? 0
            let host = parts[2]
            let hostPort = Int(parts[3]) ?? 0
            if bindPort > 0, hostPort > 0 { return SSHTunnel(kind: kind, bindAddress: bindAddress, bindPort: bindPort, host: host, hostPort: hostPort) }
        }
        return nil
    }
}
