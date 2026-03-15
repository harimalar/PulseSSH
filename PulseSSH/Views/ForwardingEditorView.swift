// ForwardingEditorView.swift
// PulseSSH — Sheet for adding or editing port forwarding entries.

import SwiftUI

struct ForwardingEditorView: View {
    let entry: ForwardingEntry?
    let onSave: (ForwardingEntry) -> Void
    let onCancel: () -> Void
    
    @State private var name: String = ""
    @State private var kind: SSHTunnel.Kind = .local
    @State private var bindAddress: String = "localhost"
    @State private var bindPort: String = ""
    @State private var host: String = ""
    @State private var hostPort: String = ""
    
    @State private var sshHost: String = ""
    @State private var sshUser: String = ""
    @State private var sshPort: String = "22"
    
    init(entry: ForwardingEntry? = nil, onSave: @escaping (ForwardingEntry) -> Void, onCancel: @escaping ( ) -> Void) {
        self.entry = entry
        self.onSave = onSave
        self.onCancel = onCancel
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            Form {
                Section("Basic Info") {
                    TextField("Name", text: $name, prompt: Text("My Database Tunnel"))
                    
                    Picker("Kind", selection: $kind) {
                        Text("Local (LPF)").tag(SSHTunnel.Kind.local)
                        Text("Dynamic (DPF/SOCKS)").tag(SSHTunnel.Kind.dynamic)
                        Text("Remote (RPF)").tag(SSHTunnel.Kind.remote)
                    }
                    .pickerStyle(.segmented)
                }
                
                Section("SSH Server (Remote End)") {
                    TextField("SSH Host", text: $sshHost, prompt: Text("example.com"))
                    HStack {
                        TextField("User", text: $sshUser, prompt: Text("root"))
                        TextField("Port", text: $sshPort, prompt: Text("22"))
                            .frame(width: 80)
                    }
                }
                
                Section("Bind (Local Side)") {
                    TextField("Bind Address", text: $bindAddress, prompt: Text("localhost / 0.0.0.0"))
                    TextField("Bind Port", text: $bindPort, prompt: Text("8080"))
                }
                
                if kind != .dynamic {
                    Section("Destination (Remote Side)") {
                        TextField("Host Address", text: $host, prompt: Text("127.0.0.1 / db-server"))
                        TextField("Host Port", text: $hostPort, prompt: Text("5432"))
                    }
                }
            }
            .formStyle(.grouped)
            
            footer
        }
        .frame(width: 400, height: 500)
        .onAppear {
            if let entry = entry {
                name = entry.name
                kind = entry.tunnel.kind
                bindAddress = entry.tunnel.bindAddress ?? ""
                bindPort = String(entry.tunnel.bindPort)
                host = entry.tunnel.host
                hostPort = String(entry.tunnel.hostPort)
                
                sshHost = entry.sshHost
                sshUser = entry.sshUser
                sshPort = String(entry.sshPort)
            }
        }
    }
    
    private var header: some View {
        HStack {
            Text(entry == nil ? "Add Forwarding" : "Edit Forwarding")
                .font(.headline)
            Spacer()
            Button(action: onCancel) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .font(.title2)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(.ultraThinMaterial)
    }
    
    private var footer: some View {
        HStack {
            Button("Cancel", action: onCancel)
                .keyboardShortcut(.escape, modifiers: [])
            
            Spacer()
            
            Button("Save") {
                save()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: [])
            .disabled(name.isEmpty || bindPort.isEmpty || (kind != .dynamic && (host.isEmpty || hostPort.isEmpty)))
        }
        .padding()
        .background(.ultraThinMaterial)
    }

    private func save() {
        let bPort = Int(bindPort) ?? 0
        let hPort = Int(hostPort) ?? 0
        let sPort = Int(sshPort) ?? 22
        
        let tunnel = SSHTunnel(
            id: entry?.tunnel.id ?? UUID(),
            kind: kind,
            bindAddress: bindAddress.isEmpty ? nil : bindAddress,
            bindPort: bPort,
            host: host,
            hostPort: hPort
        )
        
        let newEntry = ForwardingEntry(
            id: entry?.id ?? UUID(),
            name: name,
            tunnel: tunnel,
            sshHost: sshHost,
            sshUser: sshUser,
            sshPort: sPort,
            isFavorite: entry?.isFavorite ?? false,
            lastUsed: entry?.lastUsed
        )
        
        onSave(newEntry)
    }
}
