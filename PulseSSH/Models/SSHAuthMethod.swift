// SSHAuthMethod.swift
// PulseSSH — Auth method for SSH profiles (key, password, agent).

import Foundation

/// How the profile authenticates: key file, password, or agent.
enum SSHAuthMethod: String, Codable, CaseIterable, Sendable {
    case key = "key"
    case password = "password"
    case agent = "agent"

    var displayName: String {
        switch self {
        case .key: return "Identity key"
        case .password: return "Password"
        case .agent: return "SSH agent"
        }
    }
}
