// ProfileEditorView.swift
// PulseSSH — Full profile edit form with validation, color picker, and test connection.

import SwiftUI

@MainActor
struct ProfileEditorView: View {
    @ObservedObject var viewModel: ProfileEditorViewModel
    let onSave: () -> Void
    let onRevealPassword: () -> Void
    var onCancel: (() -> Void)?

    private static let colorOptions: [(name: String, color: Color)] = [
        ("red",    .red),
        ("orange", .orange),
        ("green",  .green),
        ("blue",   .blue),
        ("purple", .purple),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // — Toolbar header —
            HStack {
                Button("Cancel") {
                    onCancel?()
                }
                .keyboardShortcut(.escape, modifiers: [])

                Spacer()

                Text(viewModel.profile.name.isEmpty ? "New Endpoint" : viewModel.profile.name)
                    .font(.headline)

                Spacer()

                Button("Save") {
                    viewModel.save()
                    if viewModel.saveSuccess {
                        onSave()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.validationErrors.isEmpty && viewModel.profile.host.isEmpty)
                .keyboardShortcut("s", modifiers: .command)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)

            Divider()

            // — Form body —
            Form {
                Section("Identity") {
                    TextField("Name", text: $viewModel.profile.name)
                        .onSubmit(submitForm)
                    TextField("Host", text: $viewModel.profile.host)
                        .onSubmit(submitForm)
                    TextField("Port", value: $viewModel.profile.port, format: .number)
                        .onSubmit(submitForm)
                    TextField("User", text: Binding(
                        get: { viewModel.profile.user ?? "" },
                        set: { viewModel.profile.user = $0.isEmpty ? nil : $0 }
                    ))
                    .onSubmit(submitForm)
                }

                Section("Authentication") {
                    Picker("Auth", selection: $viewModel.profile.authMethod) {
                        ForEach(SSHAuthMethod.allCases, id: \.self) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    .pickerStyle(.menu)
                    if viewModel.profile.authMethod == .key {
                        HStack {
                            TextField("Identity file", text: Binding(
                                get: { viewModel.profile.identityFile ?? "" },
                                set: { viewModel.profile.identityFile = $0.isEmpty ? nil : $0 }
                            ))
                            Button {
                                let panel = NSOpenPanel()
                                panel.allowsMultipleSelection = false
                                panel.canChooseDirectories = false
                                panel.canChooseFiles = true
                                panel.showsHiddenFiles = true
                                panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh")
                                panel.begin { response in
                                    if response == .OK, let url = panel.url {
                                        viewModel.profile.identityFile = url.path
                                    }
                                }
                            } label: {
                                Image(systemName: "folder")
                            }
                        }
                        SecureField("Passphrase (optional)", text: $viewModel.passphrase)
                    }
                    if viewModel.profile.authMethod == .password {
                        SecureField("Password", text: $viewModel.password)
                        Button("Reveal password", action: onRevealPassword)
                    }
                }

                Section("Proxy") {
                    TextField("Jump host (ProxyJump)", text: Binding(
                        get: { viewModel.profile.jumpHost ?? "" },
                        set: { viewModel.profile.jumpHost = $0.isEmpty ? nil : $0 }
                    ))
                    TextField("ProxyCommand", text: Binding(
                        get: { viewModel.profile.proxyCommand ?? "" },
                        set: { viewModel.profile.proxyCommand = $0.isEmpty ? nil : $0 }
                    ))
                }

                Section("Options") {
                    Picker("Known hosts", selection: $viewModel.profile.knownHostsBehavior) {
                        ForEach(KnownHostsBehavior.allCases, id: \.self) { b in
                            Text(b.displayName).tag(b)
                        }
                    }
                    Toggle("Keep alive", isOn: $viewModel.profile.keepAlive)
                    if viewModel.profile.keepAlive {
                        TextField("Interval (sec)", value: Binding(
                            get: { viewModel.profile.keepAliveInterval ?? 60 },
                            set: { viewModel.profile.keepAliveInterval = $0 }
                        ), format: .number)
                    }
                    Toggle("Forward agent", isOn: $viewModel.profile.forwardAgent)
                }

                Section("Notes & tags") {
                    ZStack(alignment: .bottomTrailing) {
                        TextField("Notes", text: $viewModel.profile.notes, axis: .vertical)
                            .lineLimit(3...6)
                        Text("\(viewModel.profile.notes.count)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .padding([.bottom, .trailing], 4)
                    }
                    TextField("Tags (comma-separated)", text: Binding(
                        get: { viewModel.profile.tags.joined(separator: ", ") },
                        set: {
                            viewModel.profile.tags = $0
                                .split(separator: ",")
                                .map { String($0).trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                        }
                    ))

                    // Color picker
                    HStack(spacing: 10) {
                        Text("Color")
                            .foregroundStyle(.secondary)
                        Spacer()
                        // "None" option
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.3), lineWidth: 1)
                            .frame(width: 20, height: 20)
                            .overlay(
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.secondary)
                            )
                            .onTapGesture { viewModel.profile.colorName = nil }
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.primary, lineWidth: 2)
                                    .frame(width: 24, height: 24)
                                    .opacity(viewModel.profile.colorName == nil ? 1 : 0)
                            )

                        ForEach(Self.colorOptions, id: \.name) { opt in
                            Circle()
                                .fill(opt.color)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.primary, lineWidth: 2)
                                        .frame(width: 24, height: 24)
                                        .opacity(viewModel.profile.colorName == opt.name ? 1 : 0)
                                )
                                .onTapGesture { viewModel.profile.colorName = opt.name }
                        }
                    }
                }

                if !viewModel.validationErrors.isEmpty {
                    Section {
                        ValidationMessageView(messages: viewModel.validationErrors)
                    }
                }

                Section {
                    Button(viewModel.isTesting ? "Testing…" : "Test connection") {
                        viewModel.testConnection()
                    }
                    .disabled(viewModel.isTesting)
                    if let result = viewModel.testResult {
                        Text(result)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
        }
    }

    private func submitForm() {
        // Only save if basic validation passes (host not empty)
        guard !viewModel.profile.host.isEmpty else { return }
        viewModel.save()
        if viewModel.saveSuccess {
            onSave()
        }
    }
}
