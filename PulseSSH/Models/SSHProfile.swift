// SSHProfile.swift
// PulseSSH — Core model for an SSH host profile.

import Foundation

/// Known hosts behavior: add automatically, ask, or never add.
enum KnownHostsBehavior: String, Codable, CaseIterable, Sendable {
    case add = "add"
    case ask = "ask"
    case off = "off"

    var configValue: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .add: return "Add automatically"
        case .ask: return "Ask"
        case .off: return "Don't add"
        }
    }
}

/// Full SSH profile (host block) with all supported options.
struct SSHProfile: Identifiable, Equatable, Hashable, Codable, Sendable {
    var id: UUID
    var name: String
    var host: String
    var port: Int
    var user: String?
    var authMethod: SSHAuthMethod
    /// Path to identity file; nil for password/agent.
    var identityFile: String?
    /// Jump host (ProxyJump): "user@jumphost" or "jumphost".
    var jumpHost: String?
    /// ProxyCommand full string if used instead of ProxyJump.
    var proxyCommand: String?
    var knownHostsBehavior: KnownHostsBehavior
    var keepAlive: Bool
    var keepAliveInterval: Int?
    var forwardAgent: Bool
    var localForwards: [SSHTunnel]
    var remoteForwards: [SSHTunnel]
    var notes: String
    var tags: [String]
    /// Optional color name for UI (e.g. "red", "blue", "green").
    var colorName: String?
    var isFavorite: Bool
    var lastUsedAt: Date?
    /// Preserved comment lines above this block (from import).
    var commentBlock: String?
    /// Original config order index for export ordering.
    var configOrder: Int

    init(
        id: UUID = UUID(),
        name: String = "",
        host: String = "",
        port: Int = 22,
        user: String? = nil,
        authMethod: SSHAuthMethod = .key,
        identityFile: String? = nil,
        jumpHost: String? = nil,
        proxyCommand: String? = nil,
        knownHostsBehavior: KnownHostsBehavior = .ask,
        keepAlive: Bool = false,
        keepAliveInterval: Int? = nil,
        forwardAgent: Bool = false,
        localForwards: [SSHTunnel] = [],
        remoteForwards: [SSHTunnel] = [],
        notes: String = "",
        tags: [String] = [],
        colorName: String? = nil,
        isFavorite: Bool = false,
        lastUsedAt: Date? = nil,
        commentBlock: String? = nil,
        configOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.user = user
        self.authMethod = authMethod
        self.identityFile = identityFile
        self.jumpHost = jumpHost
        self.proxyCommand = proxyCommand
        self.knownHostsBehavior = knownHostsBehavior
        self.keepAlive = keepAlive
        self.keepAliveInterval = keepAliveInterval
        self.forwardAgent = forwardAgent
        self.localForwards = localForwards
        self.remoteForwards = remoteForwards
        self.notes = notes
        self.tags = tags
        self.colorName = colorName
        self.isFavorite = isFavorite
        self.lastUsedAt = lastUsedAt
        self.commentBlock = commentBlock
        self.configOrder = configOrder
    }

    /// Display title: name if non-empty, else "Host"
    var displayTitle: String {
        name.isEmpty ? "Host" : name
    }

    /// SSH command args (host part): user@host or host
    var sshTarget: String {
        guard let u = user, !u.isEmpty else { return host }
        return "\(u)@\(host)"
    }
    
    /// Full generated SSH command string for UI preview or launch arguments
    var sshCommandString: String {
        var parts = ["ssh"]
        if port != 22 { parts += ["-p", "\(port)"] }
        if let id = identityFile, !id.isEmpty { parts += ["-i", id] }
        if forwardAgent { parts.append("-A") }
        if let j = jumpHost, !j.isEmpty { parts += ["-J", j] }
        
        switch knownHostsBehavior {
        case .add, .ask:
            parts += ["-o", "StrictHostKeyChecking=accept-new"]
        case .off:
            parts += ["-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null"]
        }
        
        parts.append(sshTarget)
        return parts.joined(separator: " ")
    }
}
