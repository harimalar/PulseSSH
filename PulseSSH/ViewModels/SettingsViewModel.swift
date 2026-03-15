// SettingsViewModel.swift
// PulseSSH — Terminal preference and app settings.

import SwiftUI

enum IPStrategy: Int, CaseIterable, Identifiable {
    case auto = 0
    case ipv4 = 1
    case ipv6 = 2
    
    var id: Int { rawValue }
    var displayName: String {
        switch self {
        case .auto: return "Automatic"
        case .ipv4: return "IPv4 Only"
        case .ipv6: return "IPv6 Only"
        }
    }
}

final class SettingsViewModel: ObservableObject {
    // Keys
    private let terminalKey = "PulseSSH.terminalApp"
    private let behaviorKey = "PulseSSH.terminalWindowBehavior"
    private let clipboardClearSecondsKey = "PulseSSH.clipboardClearSeconds"
    private let appearanceKey = "PulseSSH.appearance"
    private let timeoutKey = "PulseSSH.connectionTimeout"
    private let hideSidebarKey = "PulseSSH.hideSidebarAfterConnect"
    private let cursorStyleKey = "PulseSSH.cursorStyle"
    private let fontSizeKey = "PulseSSH.fontSize"
    private let touchIDKey = "PulseSSH.enableTouchID"
    private let ipStrategyKey = "PulseSSH.ipStrategy"

    @Published var terminalApp: TerminalApp {
        didSet { UserDefaults.standard.set(terminalApp.rawValue, forKey: terminalKey) }
    }
    @Published var terminalWindowBehavior: TerminalWindowBehavior {
        didSet { UserDefaults.standard.set(terminalWindowBehavior.rawValue, forKey: behaviorKey) }
    }
    @Published var clipboardClearSeconds: Int {
        didSet { UserDefaults.standard.set(clipboardClearSeconds, forKey: clipboardClearSecondsKey) }
    }
    @Published var appearance: Int { // 0: System, 1: Light, 2: Dark
        didSet { UserDefaults.standard.set(appearance, forKey: appearanceKey) }
    }
    @Published var connectionTimeout: Int {
        didSet { UserDefaults.standard.set(connectionTimeout, forKey: timeoutKey) }
    }
    @Published var hideSidebarAfterConnect: Bool {
        didSet { UserDefaults.standard.set(hideSidebarAfterConnect, forKey: hideSidebarKey) }
    }
    @Published var cursorStyle: Int { // 0: Block, 1: Underline, 2: Beam
        didSet { UserDefaults.standard.set(cursorStyle, forKey: cursorStyleKey) }
    }
    @Published var terminalFontSize: Double {
        didSet { UserDefaults.standard.set(terminalFontSize, forKey: fontSizeKey) }
    }
    @Published var enableTouchID: Bool {
        didSet { UserDefaults.standard.set(enableTouchID, forKey: touchIDKey) }
    }
    @Published var ipStrategy: IPStrategy {
        didSet { UserDefaults.standard.set(ipStrategy.rawValue, forKey: ipStrategyKey) }
    }

    init() {
        let defaults = UserDefaults.standard
        
        let rawTerminal = defaults.string(forKey: terminalKey) ?? TerminalApp.terminal.rawValue
        terminalApp = TerminalApp(rawValue: rawTerminal) ?? .terminal
        
        let rawBehavior = defaults.string(forKey: behaviorKey) ?? TerminalWindowBehavior.newTab.rawValue
        terminalWindowBehavior = TerminalWindowBehavior(rawValue: rawBehavior) ?? .newTab
        
        clipboardClearSeconds = defaults.object(forKey: clipboardClearSecondsKey) as? Int ?? 30
        appearance = defaults.object(forKey: appearanceKey) as? Int ?? 0
        connectionTimeout = defaults.object(forKey: timeoutKey) as? Int ?? 15
        hideSidebarAfterConnect = defaults.bool(forKey: hideSidebarKey)
        cursorStyle = defaults.object(forKey: cursorStyleKey) as? Int ?? 0
        terminalFontSize = defaults.double(forKey: fontSizeKey) == 0 ? 12.0 : defaults.double(forKey: fontSizeKey)
        enableTouchID = defaults.bool(forKey: touchIDKey)
        let strategyRaw = defaults.object(forKey: ipStrategyKey) as? Int ?? 0
        ipStrategy = IPStrategy(rawValue: strategyRaw) ?? .auto
    }

    func terminalLauncher() -> TerminalLauncher {
        TerminalLauncher(terminalApp: terminalApp, behavior: terminalWindowBehavior)
    }
}
