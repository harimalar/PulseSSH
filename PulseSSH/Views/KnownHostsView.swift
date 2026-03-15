// KnownHostsView.swift
// PulseSSH — Read-only known_hosts list with copy fingerprint.

import SwiftUI
import AppKit

struct KnownHostsView: View {
    let entries: [SSHKnownHostEntry]
    var onCopyFingerprint: (SSHKnownHostEntry) -> Void

    var body: some View {
        Group {
            if entries.isEmpty {
                EmptyStateView(icon: "key", title: "No known hosts", message: "Open a known_hosts file to view entries.")
            } else {
                List(entries) { e in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.hostPatterns.joined(separator: ", "))
                            .font(.headline)
                        if let k = e.keyType {
                            Text(k)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if e.fingerprintDisplay != nil {
                            Button("Copy fingerprint") {
                                onCopyFingerprint(e)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}
