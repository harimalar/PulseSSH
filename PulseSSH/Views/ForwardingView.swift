// ForwardingView.swift
// PulseSSH — Main view for managing port forwardings.

import SwiftUI

@MainActor
struct ForwardingView: View {
    @EnvironmentObject var container: Container
    @ObservedObject var store: ForwardingStore
    @State private var searchText = ""
    @State private var selectedFilter: ForwardingFilter = .all
    @State private var showEditor = false
    @State private var entryToEdit: ForwardingEntry?
    
    enum ForwardingFilter: String, CaseIterable, Identifiable {
        case favorites = "Favorite"
        case history = "History"
        case all = "All"
        case lpf = "LPF"
        case dpf = "DPF"
        
        var id: String { rawValue }
    }
    
    var filteredEntries: [ForwardingEntry] {
        store.forwardings.filter { entry in
            let matchesSearch = searchText.isEmpty || 
                               entry.name.localizedCaseInsensitiveContains(searchText) ||
                               entry.tunnel.host.localizedCaseInsensitiveContains(searchText)
            
            let matchesFilter: Bool
            switch selectedFilter {
            case .all: matchesFilter = true
            case .favorites: matchesFilter = entry.isFavorite
            case .history: matchesFilter = entry.lastUsed != nil
            case .lpf: matchesFilter = entry.tunnel.kind == .local
            case .dpf: matchesFilter = entry.tunnel.kind == .dynamic
            }
            
            return matchesSearch && matchesFilter
        }.sorted { (a, b) -> Bool in
            if a.isFavorite != b.isFavorite { return a.isFavorite }
            return (a.lastUsed ?? .distantPast) > (b.lastUsed ?? .distantPast)
        }
    }

    private let sampleEntries: [ForwardingEntry] = [
        ForwardingEntry(
            name: "Postgres via Bastion",
            tunnel: SSHTunnel(
                kind: .local,
                bindAddress: "localhost",
                bindPort: 5433,
                host: "db.internal",
                hostPort: 5432
            ),
            sshHost: "bastion.example.com",
            sshUser: "ubuntu"
        ),
        ForwardingEntry(
            name: "Internal HTTPS Admin",
            tunnel: SSHTunnel(
                kind: .local,
                bindAddress: "localhost",
                bindPort: 8443,
                host: "127.0.0.1",
                hostPort: 443
            ),
            sshHost: "web01.internal",
            sshUser: "ops"
        ),
        ForwardingEntry(
            name: "SOCKS Proxy",
            tunnel: SSHTunnel(
                kind: .dynamic,
                bindAddress: "localhost",
                bindPort: 1080
            ),
            sshHost: "jumpbox.example.com",
            sshUser: "dev"
        )
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Header & Search
            headerSection
            
            // Filter Chips
            filterSection
            
            // Content
            if filteredEntries.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(filteredEntries) { entry in
                        ForwardingRow(entry: entry, onEdit: {
                            entryToEdit = entry
                            showEditor = true
                        }, onToggleFavorite: {
                            store.toggleFavorite(entry.id)
                        }, onDelete: {
                            store.remove(entry.id)
                        }, onConnect: {
                            connectForwarding(entry: entry)
                        })
                    }
                }
                .listStyle(.inset)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            addButton
        }
        .sheet(isPresented: $showEditor) {
            ForwardingEditorView(entry: entryToEdit) { newEntry in
                store.save(newEntry)
                showEditor = false
            } onCancel: {
                showEditor = false
            }
        }
    }
    
    private func connectForwarding(entry: ForwardingEntry) {
        let tunnelArgs = entry.tunnel.commandArgs.joined(separator: " ")
        let sshTarget = entry.sshUser.isEmpty ? entry.sshHost : "\(entry.sshUser)@\(entry.sshHost)"
        let portArg = entry.sshPort == 22 ? "" : "-p \(entry.sshPort)"
        
        let fullCommand = "ssh -N \(tunnelArgs) \(portArg) \(sshTarget)"
        
        do {
            try container.terminalLauncher.launchCommand(fullCommand, title: "Forwarding: \(entry.name)", id: entry.id.uuidString)
            store.updateLastUsed(entry.id)
        } catch {
            print("Failed to launch forwarding: \(error)")
        }
    }
    
    private func handleQuickConnect() {
        guard searchText.contains("://") else { return }
        let parts = searchText.components(separatedBy: "://")
        guard parts.count == 2 else { return }
        
        let proto = parts[0].lowercased()
        let rest = parts[1]
        
        let kind: SSHTunnel.Kind
        switch proto {
        case "lpf": kind = .local
        case "dpf", "socks": kind = .dynamic
        case "rpf": kind = .remote
        default: return
        }
        
        entryToEdit = ForwardingEntry(
            name: "Quick \(proto.uppercased())",
            tunnel: SSHTunnel(kind: kind, bindPort: 8080),
            sshHost: rest.contains("@") ? String(rest.split(separator: "@").last ?? "") : rest
        )
        showEditor = true
    }

    private func openSample(_ sample: ForwardingEntry) {
        entryToEdit = sample
        showEditor = true
    }
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            AppContentHeader(title: "Forwardings", systemImage: "arrow.triangle.branch", accent: .yellow) {
                HStack(spacing: 8) {
                    Button {
                        entryToEdit = nil
                        showEditor = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    
                    Button {
                        // TODO: Open in new window
                    } label: {
                        Image(systemName: "plus.rectangle.on.rectangle")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }
            
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search → protocol://user@host:port", text: $searchText)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        handleQuickConnect()
                    }
                
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(Color.primary.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
            )
            .padding(.horizontal, 18)
        }
        .padding(.bottom, 8)
    }
    
    private var filterSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ForwardingFilter.allCases) { filter in
                    Button {
                        selectedFilter = filter
                    } label: {
                        HStack(spacing: 4) {
                            if filter == .favorites {
                                Image(systemName: "star.fill")
                            } else if filter == .history {
                                Image(systemName: "clock.arrow.circlepath")
                            }
                            Text(filter.rawValue)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background(selectedFilter == filter ? Color.accentColor : Color.primary.opacity(0.05))
                        .foregroundStyle(selectedFilter == filter ? .white : .primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
    
    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: "bolt.horizontal")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(.yellow)
                            .frame(width: 48, height: 48)
                            .background(Color.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("No forwardings yet")
                                .font(.system(size: 22, weight: .bold))
                            Text("Start with a working example, then adjust ports, hostnames, and SSH user for your environment.")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 10) {
                        Button("Create from Scratch") {
                            entryToEdit = nil
                            showEditor = true
                        }
                        .buttonStyle(.borderedProminent)

                        Text("Quick input supports `lpf://`, `dpf://`, and `rpf://`")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Working Examples")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 270, maximum: 360), spacing: 14)], spacing: 14) {
                        ForEach(sampleEntries) { sample in
                            Button {
                                openSample(sample)
                            } label: {
                                SampleForwardingCard(sample: sample)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("How it works")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("LPF exposes a remote service on a local port, like `localhost:5433 -> db.internal:5432`.", systemImage: "arrow.right.circle")
                        Label("DPF creates a SOCKS proxy, useful for browser traffic and ad-hoc tooling.", systemImage: "circle.grid.cross")
                        Label("After saving, one click launches the SSH tunnel in a terminal session.", systemImage: "terminal")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
            }
            .frame(maxWidth: 980, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 110)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    
    private var addButton: some View {
        Button {
            entryToEdit = nil
            showEditor = true
        } label: {
            Image(systemName: "plus")
                .font(.title2.bold())
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.accentColor)
                .clipShape(Circle())
                .shadow(radius: 4)
        }
        .buttonStyle(.plain)
        .padding(24)
    }
}

private struct SampleForwardingCard: View {
    let sample: ForwardingEntry

    private var kindLabel: String {
        switch sample.tunnel.kind {
        case .local: "LPF"
        case .dynamic: "DPF / SOCKS"
        case .remote: "RPF"
        }
    }

    private var routeLabel: String {
        switch sample.tunnel.kind {
        case .dynamic:
            return "\(sample.tunnel.bindAddress ?? "localhost"):\(sample.tunnel.bindPort)"
        case .local, .remote:
            return "\(sample.tunnel.bindAddress ?? "localhost"):\(sample.tunnel.bindPort) → \(sample.tunnel.host):\(sample.tunnel.hostPort)"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(sample.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)

                    Text("\(sample.sshUser.isEmpty ? "user" : sample.sshUser)@\(sample.sshHost)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                Text(kindLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.yellow.opacity(0.12), in: Capsule())
            }

            Text(routeLabel)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 8) {
                Label("Prefilled", systemImage: "wand.and.stars")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Text("Use Sample")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)

                Image(systemName: "arrow.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 172, alignment: .topLeading)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.09), lineWidth: 1)
        )
    }
}

struct ForwardingRow: View {
    let entry: ForwardingEntry
    let onEdit: () -> Void
    let onToggleFavorite: () -> Void
    let onDelete: () -> Void
    let onConnect: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.name)
                        .font(.headline)
                    if entry.isFavorite {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption)
                    }
                    
                    Text(entry.tunnel.kind.rawValue.uppercased())
                        .font(.caption2.bold())
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(entry.tunnel.kind == .dynamic ? Color.purple.opacity(0.2) : Color.blue.opacity(0.2))
                        .foregroundStyle(entry.tunnel.kind == .dynamic ? .purple : .blue)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                
                Text(entry.tunnel.kind == .dynamic ? 
                     "Port: \(entry.tunnel.bindPort)" : 
                     "\(entry.tunnel.bindPort) → \(entry.tunnel.host):\(entry.tunnel.hostPort)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            HStack(spacing: 16) {
                Button(action: onConnect) {
                    Image(systemName: "play.fill")
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
                .help("Start Forwarding")
                
                Menu {
                    Button(action: onEdit) {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button(action: onToggleFavorite) {
                        Label(entry.isFavorite ? "Remove Favorite" : "Add Favorite", systemImage: entry.isFavorite ? "star.slash" : "star")
                    }
                    Divider()
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
        }
        .padding(.vertical, 8)
    }
}
