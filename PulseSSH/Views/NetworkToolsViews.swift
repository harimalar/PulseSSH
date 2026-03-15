// NetworkToolsViews.swift
// PulseSSH — Detailed UI views for the built-in network utilities.

import SwiftUI
import Foundation
import AppKit
import UniformTypeIdentifiers

// MARK: - Shared Tool Header
struct ToolHeaderView: View {
    let title: String
    var onBack: (() -> Void)? = nil
    var isExecuting: Bool = false
    let onRun: () -> Void
    var onStop: (() -> Void)? = nil
    
    var body: some View {
        HStack {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
            }
            
            Spacer()
            
            Text(title)
                .font(.headline)
            
            Spacer()
            
            HStack(spacing: 16) {
                if isExecuting, let onStop {
                    Button(action: onStop) {
                        Image(systemName: "stop.fill")
                            .font(.title2)
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Stop & Clear Terminal")
                    .keyboardShortcut(".", modifiers: .command) // Command+Period is standard for "Stop"
                } else {
                    Button(action: onRun) {
                        Image(systemName: "play.fill")
                            .font(.title2)
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .help("Run Tool")
                    .keyboardShortcut(.return, modifiers: []) // Make Enter run the tool
                }
            }
        }
        .padding()
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Shared Tool Input Field
struct ToolInputView: View {
    @EnvironmentObject private var container: Container
    
    @Binding var text: String
    let placeholder: String
    let icon: String
    var showHistory: Bool = false
    let onSubmit: () -> Void
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
            
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .onSubmit(onSubmit)
            
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
            
            if showHistory && (!container.targetStore.recentTargets.isEmpty || !container.targetStore.bookmarks.isEmpty) {
                Menu {
                    if !container.targetStore.bookmarks.isEmpty {
                        Section("Bookmarks") {
                            ForEach(container.targetStore.bookmarks) { bookmark in
                                Button {
                                    text = bookmark.host
                                } label: {
                                    Label(bookmark.displayName, systemImage: "bookmark.fill")
                                }
                            }
                        }
                    }
                    
                    if !container.targetStore.recentTargets.isEmpty {
                        Section("Recent History") {
                            ForEach(container.targetStore.recentTargets, id: \.self) { target in
                                Button(target) {
                                    text = target
                                }
                            }
                        }
                        
                        Divider()
                        Button(role: .destructive) {
                            container.targetStore.clearHistory()
                        } label: {
                            Label("Clear History", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "clock")
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.accentColor, lineWidth: 1.5)
                .background(Color(NSColor.controlBackgroundColor).cornerRadius(8))
        )
        .padding(.horizontal)
    }
}

// MARK: - Addresses Tool
struct AddressesView: View {
    @State private var publicIP: String = "Fetching..."
    
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "Device Info", onBack: {}, onRun: fetchPublicIP)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    AddressSection(title: "Private IPv4", value: getLocalIPAddress(for: "IPv4") ?? "Unavailable")
                    AddressSection(title: "Private IPv6", value: getLocalIPAddress(for: "IPv6") ?? "Unavailable")
                    AddressSection(title: "Public IP", value: publicIP)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task {
            fetchPublicIP()
        }
    }
    
    private func fetchPublicIP() {
        publicIP = "Fetching..."
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: URL(string: "https://api.ipify.org")!)
                if let ipString = String(data: data, encoding: .utf8) {
                    await MainActor.run {
                        self.publicIP = ipString
                    }
                }
            } catch {
                await MainActor.run {
                    self.publicIP = "Unavailable"
                }
            }
        }
    }
    
    // Quick helper to fetch local IPs
    private func getLocalIPAddress(for type: String) -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddr) == 0 {
            var ptr = ifaddr
            while ptr != nil {
                defer { ptr = ptr?.pointee.ifa_next }
                
                let interface = ptr?.pointee
                let addrFamily = interface?.ifa_addr.pointee.sa_family
                
                guard let name = interface?.ifa_name else { continue }
                let ifName = String(cString: name)
                
                if ifName == "en0" || ifName == "en1" {
                    if type == "IPv4" && addrFamily == UInt8(AF_INET) {
                        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                        if let ifa_addr = interface?.ifa_addr {
                            getnameinfo(ifa_addr, socklen_t(ifa_addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, socklen_t(0), NI_NUMERICHOST)
                            address = String(cString: hostname)
                        }
                    } else if type == "IPv6" && addrFamily == UInt8(AF_INET6) {
                        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                        if let ifa_addr = interface?.ifa_addr {
                            getnameinfo(ifa_addr, socklen_t(ifa_addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, socklen_t(0), NI_NUMERICHOST)
                            let ipString = String(cString: hostname)
                            address = ipString.components(separatedBy: "%").first ?? ipString // Clean up the %en0 scope ID
                        }
                    }
                }
            }
            freeifaddrs(ifaddr)
        }
        return address
    }
}

private struct AddressSection: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            
            Text(value)
                .font(.body)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Capsule()
                        .fill(Color(NSColor.controlBackgroundColor))
                )
        }
    }
}

// MARK: - DNS Lookup Tool
struct DNSLookupView: View {
    @EnvironmentObject private var container: Container
    @State private var query = ""
    @State private var selectedType = "A"
    @State private var isExecuting = false
    @State private var currentCommand = ""
    let recordTypes = ["A", "AAAA", "MX", "NS", "PTR", "SOA", "SRV", "TXT"]
    
    var initialHost: String? = nil
    
    var body: some View {
        VStack(spacing: 16) {
            ToolHeaderView(title: "DNS Lookup", onBack: {}, isExecuting: isExecuting, onRun: runQuery, onStop: { isExecuting = false })
            
            ToolInputView(text: $query, placeholder: "example.com / example.com@dns-server", icon: "globe", showHistory: true, onSubmit: runQuery)
                .onAppear {
                    if let initialHost, query.isEmpty {
                        query = initialHost
                        runQuery()
                    }
                }
            
            Picker("Record Type", selection: $selectedType) {
                ForEach(recordTypes, id: \.self) { type in
                    Text(type).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .onChange(of: selectedType) { _, _ in
                if !query.isEmpty { runQuery() }
            }
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
                .padding(.top, 8)
            } else {
                Spacer()
            }
        }
    }
    
    private func runQuery() {
        guard !query.isEmpty else { return }
        container.targetStore.addRecentTarget(query)
        // Simple heuristic for dig arguments
        let args = query.split(separator: "@")
        let domain = String(args[0]).trimmingCharacters(in: .whitespacesAndNewlines)
        let server = args.count > 1 ? "@\(String(args[1]).trimmingCharacters(in: .whitespacesAndNewlines))" : ""
        
        currentCommand = "/usr/bin/dig \(domain) \(selectedType) \(server) +short"
        isExecuting = false // Reset to trigger view update
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - Ping Tool
struct PingView: View {
    @EnvironmentObject private var container: Container
    @EnvironmentObject private var settingsVM: SettingsViewModel
    @State private var query = ""
    @State private var ipVersion = "Auto"
    @State private var isExecuting = false
    @State private var currentCommand = ""
    let versions = ["Auto", "IPv4", "IPv6"]
    
    // Advanced Options
    @State private var showAdvanced = false
    @State private var packetSize = ""
    @State private var pingCount = "4"
    @State private var dontFragment = false
    
    var initialHost: String? = nil
    
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "Ping", onBack: {}, isExecuting: isExecuting, onRun: runQuery, onStop: { isExecuting = false })
                .padding(.bottom, 8)
            
            ScrollView {
                VStack(spacing: 16) {
                    ToolInputView(text: $query, placeholder: "example.com", icon: "globe", showHistory: true, onSubmit: runQuery)
                        .onAppear {
                            ipVersion = settingsVM.ipStrategy.displayName
                            if let initialHost, query.isEmpty {
                                query = initialHost
                                runQuery()
                            }
                        }
                    
                    Picker("IP Version", selection: $ipVersion) {
                        ForEach(versions, id: \.self) { v in
                            Text(v).tag(v)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 300)
                    .onChange(of: ipVersion) { _, _ in
                        if !query.isEmpty { runQuery() }
                    }
                    
                    DisclosureGroup("Advanced Options", isExpanded: $showAdvanced) {
                        VStack(spacing: 12) {
                            HStack {
                                Text("Packet Size (bytes):")
                                    .foregroundStyle(.secondary)
                                TextField("e.g. 1400", text: $packetSize, prompt: Text("1400"))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 100)
                                    .onSubmit { if !query.isEmpty { runQuery() } }
                                
                                Spacer()
                            }
                            
                            HStack {
                                Text("Ping Count:")
                                    .foregroundStyle(.secondary)
                                TextField("4", text: $pingCount, prompt: Text("4"))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 80)
                                    .onSubmit { if !query.isEmpty { runQuery() } }
                                
                                Spacer()
                            }
                            
                            HStack {
                                Toggle("Don't Fragment (DF bit)", isOn: $dontFragment)
                                    .tint(.accentColor)
                                    .disabled(ipVersion == "IPv6") // ping6 doesn't support -D
                                    .onChange(of: dontFragment) { _, _ in if !query.isEmpty { runQuery() } }
                                Spacer()
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .background(Color(NSColor.controlBackgroundColor))
                        .cornerRadius(8)
                    }
                    .padding(.horizontal)
                    .tint(.secondary)
                }
                .padding(.bottom, 8)
            }
            .frame(maxHeight: showAdvanced ? 260 : 120) // Give layout flexibility to stop the bleeding
            
            Divider()
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
            } else {
                Spacer()
            }
        }
    }
    
    private func runQuery() {
        guard !query.isEmpty else { return }
        container.targetStore.addRecentTarget(query)
        let target = query.trimmingCharacters(in: .whitespacesAndNewlines)
        
        var args = [String]()
        // Ping Count
        let count = Int(pingCount) ?? 4
        args.append("-c \(count)")
        
        // Packet Size
        if !packetSize.isEmpty, let size = Int(packetSize) {
            args.append("-s \(size)")
        }
        
        // Determine if we should use IPv6 Logic
        let useIPv6 = (ipVersion == "IPv6") || (ipVersion == "Auto" && target.contains(":"))
        
        if useIPv6 {
            let argsString = args.joined(separator: " ")
            currentCommand = "/sbin/ping6 \(argsString) \(target)"
        } else {
            // macOS ping supports -D for Don't Fragment
            if dontFragment {
                args.append("-D")
            }
            let argsString = args.joined(separator: " ")
            currentCommand = "/sbin/ping \(argsString) \(target)"
        }
        
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - Traceroute Tool
struct TracerouteView: View {
    @EnvironmentObject private var container: Container
    @EnvironmentObject private var settingsVM: SettingsViewModel
    @State private var query = ""
    @State private var ipVersion = "Auto"
    @State private var isExecuting = false
    @State private var currentCommand = ""
    let versions = ["Auto", "IPv4", "IPv6"]
    
    var initialHost: String? = nil
    
    var body: some View {
        VStack(spacing: 16) {
            ToolHeaderView(title: "Traceroute", onBack: {}, isExecuting: isExecuting, onRun: runQuery, onStop: { isExecuting = false })
            
            ToolInputView(text: $query, placeholder: "example.com", icon: "globe", showHistory: true, onSubmit: runQuery)
                .onAppear {
                    ipVersion = settingsVM.ipStrategy.displayName
                    if let initialHost, query.isEmpty {
                        query = initialHost
                        runQuery()
                    }
                }
            
            Picker("IP Version", selection: $ipVersion) {
                ForEach(versions, id: \.self) { v in
                    Text(v).tag(v)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 300)
            .onChange(of: ipVersion) { _, _ in
                if !query.isEmpty { runQuery() }
            }
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
                .padding(.top, 8)
            } else {
                Spacer()
            }
        }
    }
    
    private func runQuery() {
        guard !query.isEmpty else { return }
        container.targetStore.addRecentTarget(query)
        let target = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // Determine if we should use IPv6 Logic
        let useIPv6 = (ipVersion == "IPv6") || (ipVersion == "Auto" && target.contains(":"))
        
        if useIPv6 {
            currentCommand = "/usr/sbin/traceroute6 \(target)"
        } else {
            currentCommand = "/usr/sbin/traceroute \(target)"
        }
        
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - Packet Capture Tool
struct PacketCaptureView: View {
    @StateObject private var controller = PacketCaptureController()

    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(
                title: "Packet Capture",
                onBack: nil,
                isExecuting: controller.isCapturing,
                onRun: controller.startCapture,
                onStop: { controller.stopCapture() }
            )

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Picker("Interface", selection: $controller.selectedInterface) {
                        if controller.interfaces.isEmpty {
                            Text("No interfaces found").tag("")
                        } else {
                            ForEach(controller.interfaces, id: \.self) { interface in
                                Text(interface).tag(interface)
                            }
                        }
                    }
                    .frame(width: 220)
                    .disabled(controller.isCapturing)

                    Button {
                        controller.loadInterfaces()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .disabled(controller.isCapturing)
                    .help("Refresh interfaces")

                    Spacer()
                }

                ToolInputView(
                    text: $controller.captureFilter,
                    placeholder: "Optional tcpdump filter, e.g. host 10.0.0.5 and port 443",
                    icon: "line.3.horizontal.decrease.circle",
                    onSubmit: controller.startCapture
                )
                .disabled(controller.isCapturing)

                HStack(spacing: 12) {
                    Label(
                        controller.saveURL?.lastPathComponent ?? "Live preview only",
                        systemImage: controller.saveURL == nil ? "dot.radiowaves.left.and.right" : "externaldrive.badge.plus"
                    )
                    .font(.caption)
                    .foregroundStyle(controller.saveURL == nil ? .secondary : .primary)
                    .lineLimit(1)

                    Spacer()

                    if controller.saveURL != nil {
                        Button("Clear Save") {
                            controller.clearSaveLocation()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(controller.isCapturing)
                    }

                    Button("Choose Save…") {
                        controller.chooseSaveLocation()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(controller.isCapturing)

                    Button("Open pcap") {
                        controller.openSavedCapture()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!controller.canOpenSavedCapture)
                }
                .padding(.horizontal)

                Text("Uses tcpdump under the hood. Live capture may require admin or BPF access on macOS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
            }
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            if controller.output.isEmpty && !controller.isCapturing {
                EmptyStateView(
                    icon: "waveform.path.ecg.rectangle",
                    title: "Ready to Capture",
                    message: "Choose an interface, add an optional filter, and start capture.\nSelect a save path if you want a .pcap you can open in Wireshark.",
                    actionTitle: "Start Capture",
                    action: controller.startCapture
                )
            } else {
                TextEditor(text: .constant(controller.output))
                    .font(.system(.body, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .background(Color.black)
                    .foregroundStyle(Color.green)
                    .textSelection(.enabled)
            }
        }
        .onAppear {
            controller.loadInterfaces()
        }
        .onDisappear {
            controller.stopCapture(force: true)
        }
    }
}

@MainActor
final class PacketCaptureController: ObservableObject {
    @Published var interfaces: [String] = []
    @Published var selectedInterface: String = ""
    @Published var captureFilter: String = ""
    @Published var saveURL: URL?
    @Published private(set) var output: String = ""
    @Published private(set) var isCapturing = false

    var canOpenSavedCapture: Bool {
        guard let saveURL else { return false }
        return FileManager.default.fileExists(atPath: saveURL.path)
    }

    private var captureProcess: Process?
    private var teeProcess: Process?
    private var decodeProcess: Process?
    private var activePipes: [Pipe] = []

    func loadInterfaces() {
        DispatchQueue.global(qos: .userInitiated).async {
            let discovered = Self.discoverInterfaces()
            DispatchQueue.main.async {
                self.interfaces = discovered
                if !discovered.contains(self.selectedInterface) {
                    self.selectedInterface = Self.defaultInterface(from: discovered)
                }
            }
        }
    }

    func chooseSaveLocation() {
        let panel = NSSavePanel()
        panel.title = "Save Packet Capture"
        panel.canCreateDirectories = true
        panel.allowedContentTypes = [UTType(filenameExtension: "pcap") ?? .data]
        panel.nameFieldStringValue = "capture-\(Self.timestampString()).pcap"
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)

        if panel.runModal() == .OK {
            saveURL = panel.url
        }
    }

    func clearSaveLocation() {
        guard !isCapturing else { return }
        saveURL = nil
    }

    func openSavedCapture() {
        guard let saveURL, FileManager.default.fileExists(atPath: saveURL.path) else {
            appendOutput("No saved capture file is available to open.\n")
            return
        }
        NSWorkspace.shared.open(saveURL)
    }

    func startCapture() {
        guard !isCapturing else { return }
        guard !selectedInterface.isEmpty else {
            appendOutput("Select an interface before starting capture.\n")
            return
        }

        resetOutput()
        appendOutput("Starting packet capture on \(selectedInterface)...\n")

        if let saveURL {
            appendOutput("Saving packets to \(saveURL.path)\n")
        } else {
            appendOutput("Live preview only. Choose a save path to keep a .pcap file.\n")
        }

        let trimmedFilter = captureFilter.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedFilter.isEmpty {
            appendOutput("Filter: \(trimmedFilter)\n")
        }
        appendOutput("\n")

        do {
            isCapturing = true
            try launchProcesses(filter: trimmedFilter)
        } catch {
            isCapturing = false
            cleanupProcesses()
            appendOutput("Failed to start tcpdump: \(error.localizedDescription)\n")
        }
    }

    func stopCapture(force: Bool = false) {
        guard let captureProcess else { return }

        if !force {
            appendOutput("\nStopping capture...\n")
        }

        if captureProcess.isRunning {
            captureProcess.interrupt()
        }

        let teeProcess = teeProcess
        let decodeProcess = decodeProcess

        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) {
            if captureProcess.isRunning {
                captureProcess.terminate()
            }
            if let teeProcess, teeProcess.isRunning {
                teeProcess.terminate()
            }
            if let decodeProcess, decodeProcess.isRunning {
                decodeProcess.terminate()
            }
        }
    }

    private func launchProcesses(filter: String) throws {
        cleanupProcesses()

        if let saveURL {
            try launchSavingCapture(filter: filter, saveURL: saveURL)
        } else {
            try launchLiveCapture(filter: filter)
        }
    }

    private func launchLiveCapture(filter: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/tcpdump")
        process.arguments = makeTextArguments(filter: filter)

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        activePipes = [outputPipe, errorPipe]
        captureProcess = process

        attachReader(to: outputPipe, prefix: nil)
        attachReader(to: errorPipe, prefix: nil)
        setTerminationHandler(for: process)

        try process.run()
    }

    private func launchSavingCapture(filter: String, saveURL: URL) throws {
        let capture = Process()
        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/tcpdump")
        capture.arguments = makeBinaryArguments(filter: filter)

        let tee = Process()
        tee.executableURL = URL(fileURLWithPath: "/usr/bin/tee")
        tee.arguments = [saveURL.path]

        let decode = Process()
        decode.executableURL = URL(fileURLWithPath: "/usr/sbin/tcpdump")
        decode.arguments = ["-n", "-l", "-r", "-"]

        let captureOutput = Pipe()
        let captureError = Pipe()
        let teeOutput = Pipe()
        let teeError = Pipe()
        let decodedOutput = Pipe()

        capture.standardOutput = captureOutput
        capture.standardError = captureError
        tee.standardInput = captureOutput
        tee.standardOutput = teeOutput
        tee.standardError = teeError
        decode.standardInput = teeOutput
        decode.standardOutput = decodedOutput
        decode.standardError = decodedOutput

        activePipes = [captureOutput, captureError, teeOutput, teeError, decodedOutput]
        captureProcess = capture
        teeProcess = tee
        decodeProcess = decode

        attachReader(to: captureError, prefix: nil)
        attachReader(to: teeError, prefix: nil)
        attachReader(to: decodedOutput, prefix: nil)
        setTerminationHandler(for: capture)

        try decode.run()
        try tee.run()
        try capture.run()
    }

    private func makeTextArguments(filter: String) -> [String] {
        var arguments = ["-i", selectedInterface, "-nn", "-l", "-s", "0"]
        if !filter.isEmpty {
            arguments.append(filter)
        }
        return arguments
    }

    private func makeBinaryArguments(filter: String) -> [String] {
        var arguments = ["-i", selectedInterface, "-nn", "-U", "-s", "0", "-w", "-"]
        if !filter.isEmpty {
            arguments.append(filter)
        }
        return arguments
    }

    private func attachReader(to pipe: Pipe, prefix: String?) {
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            guard let text = String(data: data, encoding: .utf8), !text.isEmpty else { return }
            DispatchQueue.main.async {
                if let prefix {
                    self?.appendOutput("\(prefix)\(text)")
                } else {
                    self?.appendOutput(text)
                }
            }
        }
    }

    private func setTerminationHandler(for process: Process) {
        process.terminationHandler = { [weak self] process in
            DispatchQueue.main.async {
                self?.finishCapture(exitCode: process.terminationStatus)
            }
        }
    }

    private func finishCapture(exitCode: Int32) {
        for pipe in activePipes {
            pipe.fileHandleForReading.readabilityHandler = nil
        }

        let hadSaveURL = saveURL
        cleanupProcesses()
        isCapturing = false

        if exitCode == 0 || exitCode == SIGINT {
            appendOutput("\nCapture stopped.\n")
        } else {
            appendOutput("\nCapture exited with status \(exitCode).\n")
        }

        if let hadSaveURL, FileManager.default.fileExists(atPath: hadSaveURL.path) {
            appendOutput("Saved capture: \(hadSaveURL.path)\n")
        }
    }

    private func cleanupProcesses() {
        captureProcess = nil
        teeProcess = nil
        decodeProcess = nil
        activePipes.removeAll()
    }

    private func resetOutput() {
        output = ""
    }

    private func appendOutput(_ text: String) {
        output.append(text)

        let maxCharacters = 120_000
        if output.count > maxCharacters {
            output = String(output.suffix(maxCharacters))
        }
    }

    nonisolated private static func discoverInterfaces() -> [String] {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/sbin/ifconfig")
        process.arguments = ["-l"]
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            let raw = text
                .split(whereSeparator: \.isWhitespace)
                .map(String.init)
                .filter { !$0.isEmpty }
            return raw.sorted { lhs, rhs in
                let leftPriority = interfacePriority(lhs)
                let rightPriority = interfacePriority(rhs)
                if leftPriority == rightPriority {
                    return lhs < rhs
                }
                return leftPriority < rightPriority
            }
        } catch {
            return []
        }
    }

    nonisolated private static func defaultInterface(from interfaces: [String]) -> String {
        interfaces.first(where: { $0 == "en0" || $0 == "en1" })
            ?? interfaces.first(where: { $0 != "lo0" })
            ?? interfaces.first
            ?? ""
    }

    nonisolated private static func interfacePriority(_ name: String) -> Int {
        switch name {
        case "en0": return 0
        case "en1": return 1
        case "awdl0": return 90
        case "lo0": return 99
        default: return 10
        }
    }

    nonisolated private static func timestampString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}

// MARK: - Whois Tool
struct WhoisView: View {
    @EnvironmentObject private var container: Container
    @State private var query = ""
    @State private var isExecuting = false
    @State private var currentCommand = ""
    var initialHost: String? = nil
    
    var body: some View {
        VStack(spacing: 16) {
            ToolHeaderView(title: "Whois", onBack: {}, isExecuting: isExecuting, onRun: runQuery, onStop: { isExecuting = false })
            
            ToolInputView(text: $query, placeholder: "example.com / IP Address", icon: "globe", showHistory: true, onSubmit: runQuery)
                .onAppear {
                    if let initialHost, query.isEmpty {
                        query = initialHost
                        runQuery()
                    }
                }
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
                .padding(.top, 8)
            } else {
                Spacer()
            }
        }
    }
    
    private func runQuery() {
        guard !query.isEmpty else { return }
        container.targetStore.addRecentTarget(query)
        let target = query.trimmingCharacters(in: .whitespacesAndNewlines)
        
        currentCommand = "/usr/bin/whois \(target)"
        
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - Other Tools Implementations

/// Local Terminal provides a full-size shell tab within the tools section.
struct LocalTerminalView: View {
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "Local Terminal", onBack: nil, onRun: {})
            
            TerminalView(host: "localhost", command: "zsh -f", foregroundColor: .systemGreen, onTerminate: nil)
                .background(Color.black)
        }
    }
}

/// Serial Console provides a direct hardware connection using `screen` under the hood.
struct SerialConsoleView: View {
    @State private var availablePorts: [String] = []
    @State private var selectedPort: String = ""
    @State private var baudRate: String = "115200"
    
    @State private var isConnected = false
    @State private var terminalCommand: String = ""
    
    let baudRates = [
        "9600", "14400", "19200", "38400", "57600", "115200", "128000", "256000"
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Control Bar
            HStack(spacing: 16) {
                Picker("Port:", selection: $selectedPort) {
                    if availablePorts.isEmpty {
                        Text("No ports found").tag("")
                    } else {
                        ForEach(availablePorts, id: \.self) { port in
                            Text(port).tag(port)
                        }
                    }
                }
                .frame(width: 250)
                
                Button(action: scanPorts) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(.plain)
                .help("Rescan Ports")
                
                Picker("Baud:", selection: $baudRate) {
                    ForEach(baudRates, id: \.self) { rate in
                        Text(rate).tag(rate)
                    }
                }
                .frame(width: 120)
                
                Spacer()
                
                Button(action: toggleConnection) {
                    Text(isConnected ? "Disconnect" : "Connect")
                }
                .buttonStyle(.borderedProminent)
                .tint(isConnected ? .red : .accentColor)
                .disabled(selectedPort.isEmpty)
            }
            .padding()
            .background(Color(NSColor.windowBackgroundColor))
            
            Divider()
            
            // Terminal Area
            if isConnected {
                TerminalView(host: "localhost", command: terminalCommand, foregroundColor: .systemGreen, onTerminate: {
                    isConnected = false
                })
                .background(Color.black)
            } else {
                EmptyStateView(
                    icon: "cable.connector",
                    title: "Ready to Connect",
                    message: "Select a serial port and baud rate, then click Connect.\n(Connection utilizes 'screen' under the hood)"
                )
            }
        }
        .onAppear {
            scanPorts()
        }
    }
    
    private func scanPorts() {
        var ports: [String] = []
        let fileManager = FileManager.default
        let devPath = "/dev"
        
        do {
            let files = try fileManager.contentsOfDirectory(atPath: devPath)
            for file in files {
                if file.hasPrefix("cu.") || file.hasPrefix("tty.") {
                    // Filter out standard Bluetooth noise if desired, but here we include all
                    ports.append("\(devPath)/\(file)")
                }
            }
            availablePorts = ports.sorted()
            if let first = availablePorts.first, selectedPort.isEmpty || !availablePorts.contains(selectedPort) {
                selectedPort = first
            }
        } catch {
            print("Failed to scan /dev for serial ports: \(error)")
        }
    }
    
    private func toggleConnection() {
        if isConnected {
            isConnected = false
        } else {
            terminalCommand = "/usr/bin/screen \(selectedPort) \(baudRate)"
            
            isConnected = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isConnected = true
            }
        }
    }
}

/// Port Scanner provides an interface for running `nc` natively.
struct PortScannerView: View {
    @EnvironmentObject private var container: Container
    @State private var targetHost: String = ""
    @State private var targetPorts: String = ""
    @State private var currentCommand: String = ""
    @State private var isExecuting = false
    var initialHost: String? = nil
    
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "Port Scanner", onBack: nil, onRun: runScan)
            
            VStack(spacing: 12) {
                ToolInputView(text: $targetHost, placeholder: "e.g., 10.0.0.1 or example.com", icon: "network", showHistory: true, onSubmit: runScan)
                    .onAppear {
                        if let initialHost, targetHost.isEmpty {
                            targetHost = initialHost
                            runScan()
                        }
                    }
                
                ToolInputView(text: $targetPorts, placeholder: "e.g., 22 80 443, or 1-1000", icon: "number", onSubmit: runScan)
                
                HStack(spacing: 8) {
                    Text("Quick Picks:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    ForEach(["80", "443", "3389", "587", "22"], id: \.self) { port in
                        Button(port) {
                            targetPorts = port
                            if !targetHost.isEmpty {
                                runScan()
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
            }
            .padding(.bottom, 12)
            .background(Color(NSColor.windowBackgroundColor))
            
            Divider()
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen, onTerminate: {
                    // Manual stop via header button or re-run will clear this
                })
                .background(Color.black)
            } else {
                Spacer()
                EmptyStateView(
                    icon: "network.badge.shield.half.filled",
                    title: "Ready to Scan",
                    message: "Enter a target host and port range, then click Run.\n(Scan utilizes 'nc -z -v -w 1' under the hood)"
                )
                Spacer()
            }
        }
    }
    
    private func runScan() {
        guard !targetHost.isEmpty, !targetPorts.isEmpty else { return }
        container.targetStore.addRecentTarget(targetHost)
        
        let host = targetHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let ports = targetPorts.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Execute Netcat natively
        currentCommand = "/usr/bin/nc -z -v -w 1 \(host) \(ports)"
        
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - Speed Test Tool
struct SpeedTestView: View {
    @State private var isExecuting = false
    @State private var currentCommand = ""
    
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "Speed Test", onBack: nil, isExecuting: isExecuting, onRun: runTest, onStop: { isExecuting = false })
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
            } else {
                EmptyStateView(
                    icon: "gauge.with.dots.needle.bottom.100percent",
                    title: "Ready to Test",
                    message: "Measure your network quality natively.\n(Requires macOS 12+)",
                    actionTitle: "Run Speed Test",
                    action: runTest
                )
            }
        }
    }
    
    private func runTest() {
        currentCommand = "/usr/bin/networkQuality -v"
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - LAN Scanner Tool
struct LANScannerView: View {
    @State private var isExecuting = false
    @State private var currentCommand = ""
    
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "LAN Scanner", onBack: nil, isExecuting: isExecuting, onRun: runScan, onStop: { isExecuting = false })
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
            } else {
                EmptyStateView(
                    icon: "magnifyingglass.circle",
                    title: "Ready to Scan",
                    message: "List devices in your local ARP table.",
                    actionTitle: "Start LAN Scan",
                    action: runScan
                )
            }
        }
    }
    
    private func runScan() {
        currentCommand = "/usr/sbin/arp -a"
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - Active Connections Tool
struct ConnectionsView: View {
    @State private var isExecuting = false
    @State private var currentCommand = ""
    
    var body: some View {
        VStack(spacing: 0) {
            ToolHeaderView(title: "Active Connections", onBack: nil, isExecuting: isExecuting, onRun: runCheck, onStop: { isExecuting = false })
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
            } else {
                EmptyStateView(
                    icon: "arrow.up.arrow.down.circle",
                    title: "Network Monitor",
                    message: "Monitor active TCP/IP connections.",
                    actionTitle: "Monitor Connections",
                    action: runCheck
                )
            }
        }
    }
    
    private func runCheck() {
        currentCommand = "/usr/sbin/netstat -n -P tcp"
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}

// MARK: - SSL Inspector Tool
struct SSLInspectorView: View {
    @EnvironmentObject private var container: Container
    @State private var query = ""
    @State private var isExecuting = false
    @State private var currentCommand = ""
    var initialHost: String? = nil
    
    var body: some View {
        VStack(spacing: 16) {
            ToolHeaderView(title: "SSL Info", onBack: {}, isExecuting: isExecuting, onRun: runQuery, onStop: { isExecuting = false })
            
            ToolInputView(text: $query, placeholder: "example.com", icon: "lock.shield", showHistory: true, onSubmit: runQuery)
                .onAppear {
                    if let initialHost, query.isEmpty {
                        query = initialHost
                        runQuery()
                    }
                }
            
            if isExecuting {
                TerminalView(host: "localhost", command: currentCommand, foregroundColor: .systemGreen) {
                    // Manual stop via header button or re-run will clear this
                }
                .background(Color.black)
                .padding(.top, 8)
            } else {
                Spacer()
            }
        }
    }
    
    private func runQuery() {
        guard !query.isEmpty else { return }
        container.targetStore.addRecentTarget(query)
        let target = query.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Use a simpler approach now that TerminalView wraps in zsh -c
        currentCommand = "echo | openssl s_client -connect \(target):443 -showcerts 2>/dev/null | openssl x509 -text -noout"
        
        isExecuting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isExecuting = true
        }
    }
}
