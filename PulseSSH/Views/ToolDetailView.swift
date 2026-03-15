// ToolDetailView.swift
// PulseSSH — Placeholder for individual built-in tools.

import SwiftUI

struct ToolDetailView: View {
    let tool: SelectedTool?
    var host: String? = nil

    var body: some View {
        if let tool {
            switch tool {
            case .addresses:
                AddressesView()
            case .dnsLookup:
                DNSLookupView(initialHost: host)
            case .ping:
                PingView(initialHost: host)
            case .traceroute:
                TracerouteView(initialHost: host)
            case .packetCapture:
                PacketCaptureView()
            case .whois:
                WhoisView(initialHost: host)
            case .localTerminal:
                LocalTerminalView()
            case .serialConsole:
                SerialConsoleView()
            case .portScanner:
                PortScannerView(initialHost: host)
            case .speedTest:
                SpeedTestView()
            case .lanScanner:
                LANScannerView()
            case .connections:
                ConnectionsView()
            case .sslInfo:
                SSLInspectorView(initialHost: host)
            }
        } else {
            EmptyStateView(
                icon: "hammer",
                title: "Select a tool",
                message: "Choose a utility from the sidebar."
            )
        }
    }
}
