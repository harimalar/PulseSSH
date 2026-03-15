// SelectedTool.swift
// PulseSSH — Tools navigation model.

import SwiftUI

enum SelectedTool: String, CaseIterable, Identifiable {
    case addresses = "Device Info"
    case dnsLookup = "DNS Lookup"
    case ping = "Ping"
    case traceroute = "Traceroute"
    case packetCapture = "Packet Capture"
    case whois = "Whois"
    case localTerminal = "Local Terminal"
    case serialConsole = "Serial Console"
    case portScanner = "Port Scanner"
    case speedTest = "Speed Test"
    case lanScanner = "LAN Scanner"
    case connections = "Connections"
    case sslInfo = "SSL Info"

    var id: String { self.rawValue }

    var icon: String {
        switch self {
        case .addresses: return "network"
        case .dnsLookup: return "globe"
        case .ping: return "dot.radiowaves.right"
        case .traceroute: return "point.topleft.down.curvedto.point.bottomright.up"
        case .packetCapture: return "waveform.path.ecg.rectangle"
        case .whois: return "text.justify.left"
        case .localTerminal: return "terminal"
        case .serialConsole: return "cable.connector"
        case .portScanner: return "network.badge.shield.half.filled"
        case .speedTest: return "gauge.with.dots.needle.bottom.100percent"
        case .lanScanner: return "magnifyingglass.circle"
        case .connections: return "arrow.up.arrow.down.circle"
        case .sslInfo: return "lock.shield"
        }
    }

    var color: Color {
        switch self {
        case .addresses: return .blue
        case .dnsLookup: return .cyan
        case .ping: return .green
        case .traceroute: return .orange
        case .packetCapture: return .mint
        case .whois: return .purple
        case .localTerminal: return .teal
        case .serialConsole: return .indigo
        case .portScanner: return .red
        case .speedTest: return .pink
        case .lanScanner: return .yellow
        case .connections: return .mint
        case .sslInfo: return .blue
        }
    }
}
