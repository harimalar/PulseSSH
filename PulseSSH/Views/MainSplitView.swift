// MainSplitView.swift
// PulseSSH — Sidebar list + detail; toolbar and sheets.

import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum AppScreen: String, Hashable, CaseIterable {
    case search = "Search"
    case endpoints = "Endpoints"
    case localShell = "Local Shell"
    case targets = "Targets"
    case forwarding = "Forwarding"
    case tools = "Tools"
    case learn = "Learn"
    case browser = "Browser"
    case snippets = "Snippets"
    case notes = "Notes"
    
    var title: String { self.rawValue }
    
    var icon: String {
        switch self {
        case .search: return "magnifyingglass"
        case .endpoints: return "server.rack"
        case .localShell: return "terminal"
        case .targets: return "scope"
        case .forwarding: return "bolt.horizontal.fill"
        case .tools: return "hammer"
        case .learn: return "book.closed"
        case .browser: return "globe"
        case .snippets: return "note.text"
        case .notes: return "square.and.pencil"
        }
    }
    
    var color: Color {
        switch self {
        case .search: return .blue
        case .endpoints: return .indigo
        case .localShell: return .teal
        case .targets: return .red
        case .forwarding: return .yellow
        case .tools: return .orange
        case .learn: return .mint
        case .browser: return .blue
        case .snippets: return .orange
        case .notes: return .purple
        }
    }

    static let primarySidebarItems: [AppScreen] = [.search, .endpoints, .localShell]
    static let workspaceSidebarItems: [AppScreen] = [.targets, .forwarding, .tools, .learn, .browser, .snippets, .notes]
}

@MainActor
struct MainSplitView: View {
    @EnvironmentObject var container: Container
    @StateObject private var listVM: ProfileListViewModel
    @StateObject private var settingsVM = SettingsViewModel()
    @State private var showOnboarding = false
    @State private var showEditor = false
    @State private var showSettings = false
    @State private var showImportSheet = false
    @State private var showExportSheet = false
    @State private var showCommandPalette = false
    @State private var profileToEdit: SSHProfile?
    @State private var exportSnippetText = ""
    @State private var exportFullConfigText = ""
    @State private var importURL: URL?
    @State private var showKnownHosts = false
    @State private var editorVM: ProfileEditorViewModel?
    @StateObject private var onboardingVM = OnboardingViewModel()
    @State private var connectedProfile: SSHProfile?
    @State private var showPaywall = false
    @State private var knownHostsEntries: [SSHKnownHostEntry] = []
    
    // Navigation State
    @State private var currentScreen: AppScreen = .search
    @State private var selectedTool: SelectedTool? = nil
    @State private var targetHost: String? = nil
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    
    private var preferredColorScheme: ColorScheme? {
        switch settingsVM.appearance {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }

    init(store: ProfileStoreProtocol) {
        _listVM = StateObject(wrappedValue: ProfileListViewModel(store: store))
    }

    var body: some View {
        contentView
            .environmentObject(settingsVM)
            .preferredColorScheme(preferredColorScheme)
            .sheet(isPresented: $showEditor) { editorSheetContent }
            .onChange(of: showEditor) { _, visible in
                if !visible { editorVM = nil; profileToEdit = nil }
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showKnownHosts) {
                VStack(spacing: 0) {
                    SheetHeader(title: "Known Hosts") { showKnownHosts = false }
                    KnownHostsView(
                        entries: knownHostsEntries,
                        onCopyFingerprint: { copyFingerprint($0) }
                    )
                }
            }
            .onChange(of: showKnownHosts) { _, visible in
                if visible { loadKnownHosts() }
            }
            .sheet(isPresented: $showSettings) { settingsSheetContent }
            .sheet(isPresented: $showImportSheet) { importSheet }
            .sheet(isPresented: Binding(
                get: { !exportSnippetText.isEmpty },
                set: { if !$0 { exportSnippetText = "" } }
            )) { exportSnippetSheet }
            .sheet(isPresented: Binding(
                get: { !exportFullConfigText.isEmpty },
                set: { if !$0 { exportFullConfigText = "" } }
            )) { exportFullConfigSheet }
            .onAppear {
                showOnboarding = !onboardingVM.hasCompletedOnboarding
            }
            .background {
                Button("") { currentScreen = .search }
                    .keyboardShortcut("k", modifiers: .command)
                    .opacity(0)
            }
    }

    @ViewBuilder
    private var contentView: some View {
        if showOnboarding {
            OnboardingView(viewModel: onboardingVM) {
                showOnboarding = false
            }
            .frame(minWidth: 500, minHeight: 440)
        } else {
            NavigationSplitView(columnVisibility: $columnVisibility) {
                sidebar
            } detail: {
                mainDetail
            }
        }
    }

    @ViewBuilder
    private var editorSheetContent: some View {
        if let vm = editorVM {
            ProfileEditorView(
                viewModel: vm,
                onSave: {
                    listVM.reload()
                    showEditor = false
                    profileToEdit = nil
                    editorVM = nil
                },
                onRevealPassword: {
                    Task {
                        if let keychain = container.keychainService as? KeychainService,
                           let p = try? await keychain.getPasswordWithAuth(profileId: vm.profile.id) {
                            await MainActor.run { vm.password = p }
                        }
                    }
                },
                onCancel: {
                    showEditor = false
                    profileToEdit = nil
                    editorVM = nil
                }
            )
            .frame(minWidth: 480, minHeight: 520)
        }
    }

    @ViewBuilder
    private var settingsSheetContent: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Settings") { showSettings = false }
            SettingsView(
                viewModel: settingsVM,
                onImport: {
                    showSettings = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        showImportSheet = true
                    }
                },
                onExport: {
                    showSettings = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        exportFullConfig()
                    }
                },
                onBackup: {
                    showSettings = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        performFullBackup()
                    }
                },
                onRestore: {
                    showSettings = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        performFullRestore()
                    }
                }
            )
        }
    }
    
    private func navigateToTargetTool(_ tool: SelectedTool, host: String) {
        targetHost = host
        selectedTool = tool
        currentScreen = .tools
    }

    // MARK: - Import sheet

    private var importSheet: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Import SSH config") { showImportSheet = false }
            Divider()

            VStack(spacing: 20) {
                Text("Select your ~/.ssh/config file to import hosts as endpoints.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                // Drop zone + file picker button
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.accentColor.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.accentColor.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                    )
                    .overlay(
                        VStack(spacing: 10) {
                            Image(systemName: "doc.badge.plus")
                                .font(.system(size: 32))
                                .foregroundStyle(Color.accentColor.opacity(0.7))
                            Text("Drop config file here")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            Text("or")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                            Button("Choose file…") { openImportPanel() }
                                .buttonStyle(.bordered)
                        }
                    )
                    .frame(height: 160)
                    .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                        guard let provider = providers.first else { return false }
                        _ = provider.loadObject(ofClass: URL.self) { url, _ in
                            guard let url else { return }
                            DispatchQueue.main.async { performImport(from: url) }
                        }
                        return true
                    }
            }
            .padding(24)
        }
        .frame(width: 380)
    }

    // MARK: - Export snippet sheet

    private var exportSnippetSheet: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Config snippet") { exportSnippetText = "" }
            Divider()
            ScrollView {
                Text(exportSnippetText)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 0))
            .frame(minHeight: 200)
            Divider()
            HStack {
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(exportSnippetText, forType: .string)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(width: 520, height: 380)
    }

    // MARK: - Export full config sheet

    private var exportFullConfigSheet: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Full config") { exportFullConfigText = "" }
            Divider()
            ScrollView {
                Text(exportFullConfigText)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 0))
            .frame(minHeight: 200)
            Divider()
            HStack {
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(exportFullConfigText, forType: .string)
                }
                Button("Save to file…") {
                    let panel = NSSavePanel()
                    panel.allowedContentTypes = [.plainText]
                    panel.nameFieldStringValue = "config"
                    panel.begin { resp in
                        if resp == .OK, let url = panel.url {
                            try? container.importExportService.writeConfigToURL(exportFullConfigText, url: url)
                            exportFullConfigText = ""
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(width: 520, height: 380)
    }

    // MARK: - Helpers

    private func openImportPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "config") ?? .plainText]
        panel.begin { resp in
            if resp == .OK, let url = panel.url {
                performImport(from: url)
            }
        }
    }

    private func performImport(from url: URL) {
        do {
            let imported = try container.importExportService.importFromURL(url, parser: container.sshConfigParser)
            for (i, var p) in imported.enumerated() {
                p.configOrder = ((try? container.profileStore.fetchAll())?.count ?? 0) + i
                try? container.profileStore.save(p)
            }
            listVM.reload()
            showImportSheet = false
        } catch {
            // TODO: surface error to UI
        }
    }

    // In-app Terminal properties
    @Environment(\.openWindow) private var openWindow

    private func connect(_ profile: SSHProfile) {
        if !container.storeManager.hasProAccess && container.sessionManager.sessions.count >= 1 && !container.sessionManager.sessions.contains(where: { $0.profile.id == profile.id }) {
            showPaywall = true
            return
        }

        let launchInApp = true // Or a setting from settingsVM
        let cmd = buildSSHCommand(profile: profile)

        if launchInApp {
            withAnimation {
                container.sessionManager.openSession(for: profile)
                listVM.select(profile.id) // Ensure it's selected
            }
            try? container.profileStore.updateLastUsed(id: profile.id, at: Date())
            listVM.reload()
            return
        }

        // Fallback or external setting can go here
        let launcher = settingsVM.terminalLauncher()
        do {
            try launcher.connect(profile: profile, sshCommand: cmd)
            try? container.profileStore.updateLastUsed(id: profile.id, at: Date())
            listVM.reload()
        } catch {
            // show error in UI
        }
    }

    private func exportSnippet() {
        guard let p = listVM.selectedProfile else { return }
        exportSnippetText = container.importExportService.exportSnippet(profile: p, generator: container.sshConfigGenerator)
    }

    private func exportFullConfig() {
        let all = (try? container.profileStore.fetchAll()) ?? []
        exportFullConfigText = container.importExportService.exportFullConfig(profiles: all, generator: container.sshConfigGenerator)
    }
    
    private func performFullBackup() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "pulsessh_backup_\(Int(Date().timeIntervalSince1970)).json"
        panel.begin { resp in
            if resp == .OK, let url = panel.url {
                do {
                    let data = try container.backupStore.createBackup()
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = .prettyPrinted
                    let encoded = try encoder.encode(data)
                    try encoded.write(to: url)
                } catch {
                    // show error
                }
            }
        }
    }
    
    private func performFullRestore() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.begin { resp in
            if resp == .OK, let url = panel.url {
                do {
                    let data = try Data(contentsOf: url)
                    let decoded = try JSONDecoder().decode(BackupData.self, from: data)
                    Task { @MainActor in
                        try container.backupStore.restore(from: decoded)
                        listVM.reload()
                    }
                } catch {
                    // show error
                }
            }
        }
    }

    private func copyCommand() {
        guard let p = listVM.selectedProfile else { return }
        let cmd = buildSSHCommand(profile: p)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(cmd, forType: .string)
    }
    
    private func loadKnownHosts() {
        let path = (NSHomeDirectory() as NSString).appendingPathComponent(".ssh/known_hosts")
        do {
            knownHostsEntries = try container.knownHostsService.loadKnownHosts(from: path)
        } catch {
            knownHostsEntries = []
        }
    }
    
    private func copyFingerprint(_ entry: SSHKnownHostEntry) {
        if let fp = entry.fingerprintSHA256 {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(fp, forType: .string)
        }
    }

    @ViewBuilder
    private var proBlock: some View {
        if !container.storeManager.hasProAccess {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(.yellow.gradient)
                    Text("PulseSSH Pro")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                }
                
                Text("Unlock unlimited endpoints, snippets, and advanced network tools.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                
                Button(action: { showPaywall = true }) {
                    Text("Upgrade Now")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 6))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(Color.accentColor.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.accentColor.opacity(0.15), lineWidth: 1)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private var proBlockCompact: some View {
        if !container.storeManager.hasProAccess {
            Button(action: { showPaywall = true }) {
                HStack(spacing: 8) {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(.yellow.gradient)
                    Text("Upgrade to Pro")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.accentColor.opacity(0.18), lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - View Components

    @ViewBuilder
    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                sidebarSection(title: "Main", screens: AppScreen.primarySidebarItems)
                sidebarSection(title: "Workspace", screens: AppScreen.workspaceSidebarItems)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Divider()

                HStack(spacing: 12) {
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color(red: 0.86, green: 0.24, blue: 0.32))
                            .frame(width: 34, height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(Color(red: 0.86, green: 0.24, blue: 0.32).opacity(0.14))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(Color(red: 0.86, green: 0.24, blue: 0.32).opacity(0.26), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Settings (⌘,)")
                    .keyboardShortcut(",", modifiers: .command)

                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)

                ViewThatFits(in: .vertical) {
                    proBlock
                    proBlockCompact
                    EmptyView()
                }
            }
            .padding(.bottom, 10)
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
    }

    @ViewBuilder
    private func sidebarSection(title: String, screens: [AppScreen]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SidebarSectionHeader(title: title)
                .padding(.horizontal, 10)

            VStack(spacing: 4) {
                ForEach(screens, id: \.self) { screen in
                    SidebarNavRow(
                        screen: screen,
                        isSelected: currentScreen == screen,
                        action: {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                currentScreen = screen
                            }
                        }
                    )
                }
            }
        }
    }


    @ViewBuilder
    private var mainDetail: some View {
        NavigationStack {
            switch currentScreen {
            case .search:
                searchDetail
            case .endpoints:
                endpointsDetail
            case .tools:
                toolsDetail
            case .learn:
                LearnView()
            case .forwarding:
                ForwardingView(store: container.forwardingStore)
            case .localShell:
                LocalShellView()
            case .browser:
                BrowserView()
            case .snippets:
                SnippetsView(store: container.snippetStore)
            case .notes:
                NotesView(store: container.notesStore)
            case .targets:
                targetsDetail
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if currentScreen == .endpoints {
                    Button(action: {
                        profileToEdit = SSHProfile()
                        editorVM = ProfileEditorViewModel(profile: profileToEdit!, store: container.profileStore, keychain: container.keychainService)
                        showEditor = true
                    }) {
                        HStack {
                            Image(systemName: "plus")
                            Text("Add SSH Endpoint")
                        }
                    }
                    .keyboardShortcut("n", modifiers: .command)
                }
            }
        }
    }

    @ViewBuilder
    private var searchDetail: some View {
        CommandCenterView(
            profiles: listVM.profiles,
            onConnect: { p in
                currentScreen = .endpoints
                connect(p)
            },
            onNavigateToTool: { navigateToTargetTool($0, host: $1) },
            onNavigateToScreen: { screen in
                currentScreen = screen
            }
        )
    }

    @ViewBuilder
    private var endpointsDetail: some View {
        HSplitView {
            ProfileListView(
                viewModel: listVM,
                onConnect: { connect($0) },
                onEdit: { p in
                    profileToEdit = p
                    editorVM = ProfileEditorViewModel(profile: p, store: container.profileStore, keychain: container.keychainService)
                    editorVM?.loadStoredSecrets()
                    showEditor = true
                },
                onImport: { showImportSheet = true },
                onAdd: {
                    profileToEdit = SSHProfile()
                    editorVM = ProfileEditorViewModel(profile: profileToEdit!, store: container.profileStore, keychain: container.keychainService)
                    showEditor = true
                }
            )
            .frame(minWidth: 220, idealWidth: 275)

            TabbedWorkspaceView(
                profile: listVM.selectedProfile,
                connectedProfile: $connectedProfile,
                onConnect: { if let p = listVM.selectedProfile { connect(p) } },
                onEdit: {
                    if let p = listVM.selectedProfile {
                        profileToEdit = p
                        editorVM = ProfileEditorViewModel(profile: p, store: container.profileStore, keychain: container.keychainService)
                        editorVM?.loadStoredSecrets()
                        showEditor = true
                    }
                },
                onExportSnippet: { exportSnippet() },
                onCopyCommand: { copyCommand() },
                endpointCount: listVM.profiles.count,
                onAddEndpoint: {
                    profileToEdit = SSHProfile()
                    editorVM = ProfileEditorViewModel(profile: profileToEdit!, store: container.profileStore, keychain: container.keychainService)
                    showEditor = true
                },
                onImportConfig: { showImportSheet = true }
            )
            .frame(minWidth: 420)
        }
    }

    @ViewBuilder
    private var toolsDetail: some View {
        HSplitView {
            ToolsView(selectedTool: $selectedTool)
                .onChange(of: selectedTool) { _, _ in
                    targetHost = nil
                }
                .frame(minWidth: 220, idealWidth: 275)

            ToolDetailView(tool: selectedTool, host: targetHost)
                .frame(minWidth: 420)
        }
    }

    @ViewBuilder
    private var targetsDetail: some View {
        TargetsView(
            targetStore: container.targetStore,
            onNavigateToTool: { tool, host in
                navigateToTargetTool(tool, host: host)
            }
        )
    }
}

private struct SidebarSectionHeader: View {
    let title: String
    @Environment(\.colorScheme) private var colorScheme

    private var textColor: Color {
        colorScheme == .light ? Color.black.opacity(0.50) : Color.white.opacity(0.34)
    }

    private var lineColor: Color {
        colorScheme == .light ? Color.black.opacity(0.10) : Color.white.opacity(0.08)
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(textColor)

            Rectangle()
                .fill(lineColor)
                .frame(height: 1)
        }
        .textCase(.uppercase)
    }
}

private struct SidebarNavRow: View {
    let screen: AppScreen
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering = false

    private var isDarkMode: Bool {
        colorScheme == .dark
    }

    private var iconStyle: some ShapeStyle {
        if isSelected {
            return AnyShapeStyle(screen.color.gradient)
        }

        if isHovering {
            return AnyShapeStyle(screen.color.opacity(isDarkMode ? 0.92 : 0.82))
        }

        return AnyShapeStyle(screen.color.opacity(isDarkMode ? 0.78 : 0.68))
    }

    private var titleColor: Color {
        if isSelected {
            return isDarkMode ? Color.white.opacity(0.92) : Color.primary.opacity(0.92)
        }

        if isHovering {
            return isDarkMode ? Color.white.opacity(0.88) : Color.primary.opacity(0.90)
        }

        return isDarkMode ? Color.white.opacity(0.82) : Color.primary.opacity(0.84)
    }

    private var rowFill: Color {
        if isSelected {
            return isDarkMode ? screen.color.opacity(0.24) : screen.color.opacity(0.18)
        }

        if isHovering {
            return isDarkMode ? Color.white.opacity(0.05) : Color.black.opacity(0.04)
        }

        return .clear
    }

    private var rowStroke: Color {
        if isSelected {
            return isDarkMode ? screen.color.opacity(0.48) : screen.color.opacity(0.30)
        }

        if isHovering {
            return isDarkMode ? Color.white.opacity(0.08) : Color.black.opacity(0.06)
        }

        return .clear
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: screen.icon)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 22)
                    .foregroundStyle(iconStyle)

                Text(screen.title)
                    .font(.system(size: 16, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(titleColor)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(rowFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(rowStroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovering = hovering
            }
        }
    }
}

struct AppContentHeader<Actions: View>: View {
    let title: String
    let systemImage: String
    let accent: Color
    let actions: Actions

    @Environment(\.colorScheme) private var colorScheme

    private var capsuleFill: Color {
        accent.opacity(colorScheme == .dark ? 0.2 : 0.14)
    }

    private var capsuleStroke: Color {
        accent.opacity(colorScheme == .dark ? 0.35 : 0.24)
    }

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(capsuleFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(capsuleStroke, lineWidth: 1)
                    )

                Text(title)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Spacer(minLength: 16)

            actions
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }
}

extension AppContentHeader where Actions == EmptyView {
    init(title: String, systemImage: String, accent: Color) {
        self.title = title
        self.systemImage = systemImage
        self.accent = accent
        self.actions = EmptyView()
    }
}

extension AppContentHeader {
    init(
        title: String,
        systemImage: String,
        accent: Color,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.systemImage = systemImage
        self.accent = accent
        self.actions = actions()
    }
}

struct AppSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
            .textCase(nil)
            .padding(.top, 4)
            .padding(.bottom, 4)
    }
}

// MARK: - Shared sheet header component

private struct SheetHeader: View {
    let title: String
    let onClose: () -> Void

    var body: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            Spacer()
            Text(title)
                .font(.headline)
            Spacer()
            // Balance the close button
            Color.clear.frame(width: 28, height: 28)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

extension MainSplitView {
}

struct LearnView: View {
    private let osiLayers: [LearnLayer] = [
        LearnLayer(number: "7", name: "Application", detail: "HTTP, SSH, DNS. What the app speaks."),
        LearnLayer(number: "6", name: "Presentation", detail: "Format, encoding, encryption, TLS."),
        LearnLayer(number: "5", name: "Session", detail: "Starts, maintains, and closes sessions."),
        LearnLayer(number: "4", name: "Transport", detail: "TCP and UDP. Ports, retries, ordering."),
        LearnLayer(number: "3", name: "Network", detail: "IP addressing and routing between networks."),
        LearnLayer(number: "2", name: "Data Link", detail: "MAC addresses, switches, VLANs, ARP."),
        LearnLayer(number: "1", name: "Physical", detail: "Cable, fiber, radio, signal."),
    ]

    private let cidrRows: [CIDRRow] = [
        CIDRRow(mask: "/32", netmask: "255.255.255.255", addresses: "1", usable: "1", commonUse: "Single host / loopback / ACL target"),
        CIDRRow(mask: "/31", netmask: "255.255.255.254", addresses: "2", usable: "2", commonUse: "Point-to-point links (RFC 3021)"),
        CIDRRow(mask: "/30", netmask: "255.255.255.252", addresses: "4", usable: "2", commonUse: "Point-to-point links"),
        CIDRRow(mask: "/29", netmask: "255.255.255.248", addresses: "8", usable: "6", commonUse: "Tiny infra segment"),
        CIDRRow(mask: "/28", netmask: "255.255.255.240", addresses: "16", usable: "14", commonUse: "Small server subnet"),
        CIDRRow(mask: "/27", netmask: "255.255.255.224", addresses: "32", usable: "30", commonUse: "Small office / lab"),
        CIDRRow(mask: "/26", netmask: "255.255.255.192", addresses: "64", usable: "62", commonUse: "Larger service subnet"),
        CIDRRow(mask: "/25", netmask: "255.255.255.128", addresses: "128", usable: "126", commonUse: "Half of a /24"),
        CIDRRow(mask: "/24", netmask: "255.255.255.0", addresses: "256", usable: "254", commonUse: "Common LAN subnet"),
        CIDRRow(mask: "/23", netmask: "255.255.254.0", addresses: "512", usable: "510", commonUse: "Two /24s combined"),
        CIDRRow(mask: "/22", netmask: "255.255.252.0", addresses: "1024", usable: "1022", commonUse: "Bigger flat network"),
        CIDRRow(mask: "/16", netmask: "255.255.0.0", addresses: "65536", usable: "65534", commonUse: "Large private block"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                AppContentHeader(title: "Learn", systemImage: "book.closed", accent: .mint)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick networking reference")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Short, practical notes for day-to-day ops: layers, TCP/IP flow, subnets, VLANs, and a CIDR cheat sheet.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 18)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 520), spacing: 16)], spacing: 16) {
                    LearnCard(title: "OSI Layers", icon: "square.stack.3d.up", accent: .mint) {
                        VStack(spacing: 8) {
                            ForEach(osiLayers) { layer in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(layer.number)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.mint)
                                        .frame(width: 24, height: 24)
                                        .background(Color.mint.opacity(0.14), in: Capsule())

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(layer.name)
                                            .font(.system(size: 14, weight: .semibold))
                                        Text(layer.detail)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }

                    LearnCard(title: "Packet Flow", icon: "arrow.left.arrow.right", accent: .blue) {
                        VStack(alignment: .leading, spacing: 10) {
                            LearnFlowRow(title: "App", detail: "SSH, HTTP, DNS create the request.")
                            LearnArrow()
                            LearnFlowRow(title: "TCP / UDP", detail: "Adds ports, reliability, or low-latency delivery.")
                            LearnArrow()
                            LearnFlowRow(title: "IP", detail: "Adds source and destination IPs so routers know where to send it.")
                            LearnArrow()
                            LearnFlowRow(title: "Ethernet / VLAN", detail: "Moves inside the local network, usually through a switch.")
                            LearnArrow()
                            LearnFlowRow(title: "Router", detail: "Moves traffic between networks until it reaches the destination.")
                        }
                    }

                    LearnCard(title: "TCP and IP Basics", icon: "shippingbox", accent: .indigo) {
                        VStack(alignment: .leading, spacing: 12) {
                            LearnBullet(title: "TCP", detail: "Connection-oriented, ordered, retries dropped packets, uses ports.")
                            LearnBullet(title: "UDP", detail: "Connectionless, lower overhead, no delivery guarantee.")
                            LearnBullet(title: "IP", detail: "Delivers packets between networks. It does not guarantee arrival by itself.")
                            LearnBullet(title: "Think of it as", detail: "IP chooses the route, TCP keeps the conversation reliable.")
                        }
                    }

                    LearnCard(title: "MAC Address Basics", icon: "memorychip", accent: .pink) {
                        VStack(alignment: .leading, spacing: 12) {
                            LearnBullet(title: "What it is", detail: "A Layer 2 hardware address, usually 48 bits, shown like `00:1A:2B:3C:4D:5E`.")
                            LearnBullet(title: "How switches use it", detail: "Switches learn which MAC lives on which port and forward frames locally.")
                            LearnBullet(title: "How IP finds it", detail: "ARP maps an IPv4 address to a local MAC address before traffic is sent.")
                            LearnBullet(title: "Across routers", detail: "MAC addresses change hop by hop. The IP stays end-to-end, the Ethernet header does not.")
                        }
                    }

                    LearnCard(title: "Subnet and CIDR", icon: "square.split.2x2", accent: .orange) {
                        VStack(alignment: .leading, spacing: 12) {
                            LearnBullet(title: "Subnet", detail: "A smaller network carved out of a larger address block.")
                            LearnBullet(title: "CIDR", detail: "The slash value tells you how many bits are network bits, like /24 or /27.")
                            LearnBullet(title: "More bits", detail: "A larger slash number means fewer host addresses.")
                            LearnBullet(title: "Quick example", detail: "`10.0.4.0/24` usually means network `.0`, gateway somewhere inside, hosts `.1` to `.254`.")
                        }
                    }

                    LearnCard(title: "VLAN Basics", icon: "rectangle.split.3x1", accent: .yellow) {
                        VStack(alignment: .leading, spacing: 12) {
                            LearnBullet(title: "What it is", detail: "A VLAN splits one switch fabric into separate Layer 2 networks.")
                            LearnBullet(title: "Why it matters", detail: "It reduces broadcast scope and separates environments like prod, guest, or storage.")
                            LearnBullet(title: "Access port", detail: "Carries one VLAN to one device.")
                            LearnBullet(title: "Trunk port", detail: "Carries multiple VLANs between switches, hypervisors, or firewalls.")
                            LearnBullet(title: "Routing", detail: "Traffic between VLANs needs a router or Layer 3 switch.")
                        }
                    }
                }
                .padding(.horizontal, 18)

                LearnCard(title: "CIDR Cheat Sheet", icon: "number.square", accent: .green) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        VStack(spacing: 0) {
                            HStack {
                                CIDRHeaderCell(text: "CIDR", width: 54, alignment: .leading)
                                CIDRHeaderCell(text: "Netmask", width: 144, alignment: .leading)
                                CIDRHeaderCell(text: "Total", width: 74, alignment: .trailing)
                                CIDRHeaderCell(text: "Usable", width: 74, alignment: .trailing)
                                CIDRHeaderCell(text: "Typical Use", width: 220, alignment: .leading)
                            }
                            .padding(.bottom, 8)

                            ForEach(cidrRows) { row in
                                HStack(alignment: .top, spacing: 10) {
                                    CIDRValueCell(text: row.mask, width: 54, alignment: .leading, emphasize: true)
                                    CIDRValueCell(text: row.netmask, width: 144, alignment: .leading, emphasize: false)
                                    CIDRValueCell(text: row.addresses, width: 74, alignment: .trailing, emphasize: false)
                                    CIDRValueCell(text: row.usable, width: 74, alignment: .trailing, emphasize: false)
                                    CIDRValueCell(text: row.commonUse, width: 220, alignment: .leading, emphasize: false)
                                }
                                .padding(.vertical, 7)

                                if row.id != cidrRows.last?.id {
                                    Divider()
                                        .overlay(Color.white.opacity(0.05))
                                }
                            }
                        }
                        .frame(minWidth: 640, alignment: .leading)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
    }
}

private struct LearnCard<Content: View>: View {
    let title: String
    let icon: String
    let accent: Color
    let content: Content

    init(title: String, icon: String, accent: Color, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.accent = accent
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 28, height: 28)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                Text(title)
                    .font(.system(size: 17, weight: .semibold))
            }

            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct LearnFlowRow: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: 96, alignment: .leading)

            Text(detail)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)
        }
    }
}

private struct LearnArrow: View {
    var body: some View {
        HStack {
            Image(systemName: "arrow.down")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)
                .padding(.leading, 42)
            Spacer()
        }
    }
}

private struct LearnBullet: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(Color.white.opacity(0.22))
                .frame(width: 6, height: 6)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct CIDRHeaderCell: View {
    let text: String
    let width: CGFloat?
    let alignment: Alignment

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: width == nil ? .infinity : width, alignment: alignment)
    }
}

private struct CIDRValueCell: View {
    let text: String
    let width: CGFloat?
    let alignment: Alignment
    let emphasize: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: emphasize ? .semibold : .medium, design: emphasize ? .monospaced : .default))
            .foregroundStyle(emphasize ? .primary : .secondary)
            .frame(maxWidth: width == nil ? .infinity : width, alignment: alignment)
    }
}

private struct LearnLayer: Identifiable {
    let id = UUID()
    let number: String
    let name: String
    let detail: String
}

private struct CIDRRow: Identifiable {
    let id = UUID()
    let mask: String
    let netmask: String
    let addresses: String
    let usable: String
    let commonUse: String
}

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
