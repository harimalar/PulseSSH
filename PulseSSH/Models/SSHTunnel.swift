// SSHTunnel.swift
// PulseSSH — Local and remote port forwards for a profile.

import Foundation

/// A single local or remote forward (port forwarding).
struct SSHTunnel: Codable, Equatable, Hashable, Sendable, Identifiable {
    var id: UUID
    var kind: Kind
    var bindAddress: String?
    var bindPort: Int
    var host: String
    var hostPort: Int

    enum Kind: String, Codable, Hashable, Sendable {
        case local
        case remote
        case dynamic
    }

    init(id: UUID = UUID(), kind: Kind, bindAddress: String? = nil, bindPort: Int, host: String = "", hostPort: Int = 0) {
        self.id = id
        self.kind = kind
        self.bindAddress = bindAddress
        self.bindPort = bindPort
        self.host = host
        self.hostPort = hostPort
    }

    /// SSH config style: LocalForward 8080 localhost:80
    var configLine: String {
        let bind = bindAddress.map { "\($0):" } ?? ""
        switch kind {
        case .local:
            return "LocalForward \(bind)\(bindPort) \(host):\(hostPort)"
        case .remote:
            return "RemoteForward \(bind)\(bindPort) \(host):\(hostPort)"
        case .dynamic:
            return "DynamicForward \(bind)\(bindPort)"
        }
    }

    /// Command line arguments: -L 8080:localhost:80
    var commandArgs: [String] {
        let bind = bindAddress.map { "\($0):" } ?? ""
        switch kind {
        case .local:
            return ["-L", "\(bind)\(bindPort):\(host):\(hostPort)"]
        case .remote:
            return ["-R", "\(bind)\(bindPort):\(host):\(hostPort)"]
        case .dynamic:
            return ["-D", "\(bind)\(bindPort)"]
        }
    }
}
