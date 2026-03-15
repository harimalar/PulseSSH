// SettingsView.swift
// PulseSSH — Redesigned settings with a tabbed interface.

import SwiftUI

@MainActor
struct SettingsView: View {
    @EnvironmentObject var container: Container
    @EnvironmentObject var storeManager: StoreManager
    @EnvironmentObject var cloudSyncService: CloudSyncService
    @ObservedObject var viewModel: SettingsViewModel
    var onImport: () -> Void
    var onExport: () -> Void
    var onBackup: () -> Void
    var onRestore: () -> Void
    
    @State private var selectedTab: SettingsTab = .general
    @State private var showingPaywall = false

    private let privacyPolicyURL = URL(string: "https://github.com/harimalar/PulseSSH/blob/main/docs/legal/privacy-policy.md")!
    private let termsURL = URL(string: "https://github.com/harimalar/PulseSSH/blob/main/docs/legal/terms-and-conditions.md")!
    private let supportURL = URL(string: "https://github.com/harimalar/PulseSSH/blob/main/docs/legal/support-policy.md")!

    var body: some View {
        VStack(spacing: 0) {
            // — Tab Picker —
            HStack(spacing: 20) {
                ForEach(SettingsTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 20))
                            Text(tab.rawValue)
                                .font(.caption2)
                        }
                        .foregroundStyle(selectedTab == tab ? Color.accentColor : .secondary)
                        .frame(width: 60)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedTab == tab ? Color.accentColor.opacity(0.1) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 16)
            .padding(.bottom, 8)
            
            Divider()

            // — Tab Content —
            ScrollView {
                VStack(spacing: 24) {
                    switch selectedTab {
                    case .general:
                        generalPane
                    case .ssh:
                        sshPane
                    case .terminal:
                        terminalPane
                    case .security:
                        securityPane
                    case .data:
                        dataPane
                    case .about:
                        aboutPane
                    }
                }
                .padding(24)
            }
        }
        .frame(width: 500, height: 450)
        .sheet(isPresented: $showingPaywall) {
            PaywallView()
        }
    }

    // MARK: - Panes

    private var generalPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "App Settings")
            
            SettingsGroupBox {
                SettingsPicker(label: "Color Theme", selection: $viewModel.appearance) {
                    Text("Follow System").tag(0)
                    Text("Light").tag(1)
                    Text("Dark").tag(2)
                }
                
                SettingsPicker(label: "Connection Timeout", selection: $viewModel.connectionTimeout) {
                    Text("15 seconds").tag(15)
                    Text("30 seconds").tag(30)
                    Text("60 seconds").tag(60)
                }
                
                SettingsPicker(label: "Internet Protocol", selection: $viewModel.ipStrategy) {
                    ForEach(IPStrategy.allCases) { strategy in
                        Text(strategy.displayName).tag(strategy)
                    }
                }
            }
            
            SettingsGroupBox {
                Toggle("Hide Sidebar after connection", isOn: $viewModel.hideSidebarAfterConnect)
                    .toggleStyle(.switch)
            }
        }
    }

    private var sshPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "SSH Options")
            
            SettingsGroupBox {
                SettingsPicker(label: "Cursor Style", selection: $viewModel.cursorStyle) {
                    Text("Block").tag(0)
                    Text("Underline").tag(1)
                    Text("Beam").tag(2)
                }
                
                HStack {
                    Text("Terminal Font Size")
                    Spacer()
                    Stepper("\(Int(viewModel.terminalFontSize)) pt", value: $viewModel.terminalFontSize, in: 9...24)
                }
            }
        }
    }

    private var terminalPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "External Terminal")
            
            SettingsGroupBox {
                SettingsPicker(label: "Terminal app", selection: $viewModel.terminalApp) {
                    ForEach(TerminalApp.allCases, id: \.self) { app in
                        Text(app.displayName).tag(app)
                    }
                }
                
                SettingsPicker(label: "New connection", selection: $viewModel.terminalWindowBehavior) {
                    ForEach(TerminalWindowBehavior.allCases, id: \.self) { b in
                        Text(b.displayName).tag(b)
                    }
                }
            }
            
            Text("These settings apply when using an external terminal instance.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var securityPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "Security")
            
            SettingsGroupBox {
                Toggle("Enable Touch ID authentication", isOn: $viewModel.enableTouchID)
                    .toggleStyle(.switch)
                
                Divider()
                
                HStack {
                    Text("Clear clipboard after")
                    Spacer()
                    Stepper("\(viewModel.clipboardClearSeconds) sec", value: $viewModel.clipboardClearSeconds, in: 10...120, step: 10)
                }
            }
        }
    }

    private var dataPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "Data Management")

            SettingsGroupBox {
                Toggle("Enable iCloud Sync", isOn: Binding(
                    get: { cloudSyncService.isEnabled },
                    set: { cloudSyncService.setEnabled($0) }
                ))
                .toggleStyle(.switch)

                Divider()

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Status")
                            .foregroundStyle(.secondary)
                        Text(cloudSyncService.statusText)
                            .font(.subheadline.weight(.semibold))
                        if let lastSyncAt = cloudSyncService.lastSyncAt {
                            Text("Last synced \(lastSyncAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button("Sync Now") {
                        Task { await cloudSyncService.syncNow() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!cloudSyncService.isEnabled || cloudSyncService.isSyncing)
                }

                Text("Endpoints, snippets, notes, targets, forwarding definitions, tags, favorites, and recents sync through iCloud. Passwords, private keys, and passphrases stay in Keychain and are not part of CloudKit sync.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            SettingsGroupBox {
                Button(action: onImport) {
                    HStack {
                        Label("Import SSH Config", systemImage: "square.and.arrow.down")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
                
                Divider()
                
                Button(action: onExport) {
                    HStack {
                        Label("Export PulseSSH Config", systemImage: "square.and.arrow.up")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
                
                Divider()
                
                Button(action: onBackup) {
                    HStack {
                        Label("Backup Database", systemImage: "archivebox")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
                
                Divider()
                
                Button(action: onRestore) {
                    HStack {
                        Label("Restore Database", systemImage: "arrow.counterclockwise.icloud")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
            }
            
            SettingsGroupBox {
                Button(role: .destructive) {
                    container.targetStore.clearHistory()
                } label: {
                    HStack {
                        Label("Clear Recent Targets", systemImage: "trash")
                            .foregroundStyle(.red)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var aboutPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "About PulseSSH")
            
            SettingsGroupBox {
                HStack {
                    Image(systemName: "terminal.fill")
                        .font(.title)
                        .foregroundStyle(.blue.gradient)
                    VStack(alignment: .leading) {
                        Text("PulseSSH")
                            .font(.headline)
                        Text(storeManager.hasProAccess ? "Pro Lifetime Edition" : "Free Edition")
                            .font(.subheadline)
                            .foregroundStyle(storeManager.hasProAccess ? Color.green : Color.secondary)
                    }
                    Spacer()
                    if !storeManager.hasProAccess {
                        Button("Upgrade to Pro") {
                            showingPaywall = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                    }
                }
                .padding(.vertical, 4)
            }
            
            SectionHeader(title: "Legal & Support")
            
            SettingsGroupBox {
                Link(destination: privacyPolicyURL) {
                    HStack {
                        Label("Privacy Policy", systemImage: "hand.raised.fill")
                        Spacer()
                        Image(systemName: "arrow.up.right.square")
                            .font(.caption)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                
                Divider()
                
                Link(destination: termsURL) {
                    HStack {
                        Label("Terms & Conditions", systemImage: "doc.text.fill")
                        Spacer()
                        Image(systemName: "arrow.up.right.square")
                            .font(.caption)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                
                Divider()
                
                Link(destination: supportURL) {
                    HStack {
                        Label("Contact Support", systemImage: "envelope.fill")
                        Spacer()
                        Image(systemName: "arrow.up.right.square")
                            .font(.caption)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
        }
    }
}

// MARK: - Components

private struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.caption.bold())
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.leading, 4)
    }
}

private struct SettingsGroupBox<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 12) {
            content
        }
        .padding(12)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}

private struct SettingsPicker<T: Hashable, Content: View>: View {
    let label: String
    @Binding var selection: T
    @ViewBuilder let content: Content
    
    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Picker("", selection: $selection) {
                content
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 150)
        }
    }
}
