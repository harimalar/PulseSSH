// TerminalLauncher.swift
// PulseSSH — Launch SSH in Apple Terminal or iTerm2 via NSWorkspace .command files (Sandbox safe).

import Foundation
import AppKit

/// Preferred terminal app and window behavior.
enum TerminalApp: String, CaseIterable, Sendable {
    case terminal = "com.apple.Terminal"
    case iTerm2 = "com.googlecode.iterm2"

    var displayName: String {
        switch self {
        case .terminal: return "Terminal"
        case .iTerm2: return "iTerm2"
        }
    }
}

enum TerminalWindowBehavior: String, CaseIterable, Sendable {
    case newWindow = "newWindow"
    case newTab = "newTab"
    case reuseWindow = "reuseWindow"

    var displayName: String {
        switch self {
        case .newWindow: return "New window"
        case .newTab: return "New tab"
        case .reuseWindow: return "Reuse window"
        }
    }
}

protocol TerminalLauncherProtocol: Sendable {
    func connect(profile: SSHProfile, sshCommand: String) throws
    func launchCommand(_ command: String, title: String, id: String) throws
}

/// Builds the full ssh command string (e.g. "ssh -p 22 user@host -o ProxyJump=...").
func buildSSHCommand(profile: SSHProfile) -> String {
    var args: [String] = ["ssh"]
    if profile.port != 22 { args += ["-p", "\(profile.port)"] }
    if let j = profile.jumpHost, !j.isEmpty { args += ["-J", j] }
    if let id = profile.identityFile, !id.isEmpty { args += ["-i", id] }
    
    switch profile.knownHostsBehavior {
    case .add, .ask:
        args += ["-o", "StrictHostKeyChecking=accept-new"]
    case .off:
        args += ["-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null"]
    }
    
    args.append(profile.sshTarget)
    return args.joined(separator: " ")
}

final class TerminalLauncher: TerminalLauncherProtocol, @unchecked Sendable {
    private let terminalApp: TerminalApp
    // behavior is unused in this implementation since double-clicks open in the terminal's default new behavior
    private let behavior: TerminalWindowBehavior

    init(terminalApp: TerminalApp = .terminal, behavior: TerminalWindowBehavior = .newTab) {
        self.terminalApp = terminalApp
        self.behavior = behavior
    }

    func connect(profile: SSHProfile, sshCommand: String) throws {
        let cmd = sshCommand.isEmpty ? buildSSHCommand(profile: profile) : sshCommand
        try launchCommand(cmd, title: profile.displayTitle, id: profile.id.uuidString)
    }
    
    func launchCommand(_ command: String, title: String, id: String) throws {
        let tempDir = FileManager.default.temporaryDirectory
        let scriptPath = tempDir.appendingPathComponent("pulse_\(id).command")
        
        let scriptContent = """
        #!/bin/sh
        clear
        echo "Running: \(title)..."
        \(command)
        """
        
        try scriptContent.write(to: scriptPath, atomically: true, encoding: .utf8)
        
        var attributes = try FileManager.default.attributesOfItem(atPath: scriptPath.path)
        attributes[.posixPermissions] = 0o700
        try FileManager.default.setAttributes(attributes, ofItemAtPath: scriptPath.path)
        
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: terminalApp.rawValue) else {
            NSWorkspace.shared.open(scriptPath)
            return
        }
        
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = false
        
        NSWorkspace.shared.open([scriptPath], withApplicationAt: appURL, configuration: config) { app, error in
            if let error = error {
                print("Terminal open failed: \(error)")
            }
        }
    }
}

enum TerminalLaunchError: Error, LocalizedError {
    case scriptCompileFailed
    case scriptFailed(String)
    var errorDescription: String? {
        switch self {
        case .scriptCompileFailed: return "Failed to compile script"
        case .scriptFailed(let s): return s
        }
    }
}
