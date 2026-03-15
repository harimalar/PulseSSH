// TagChipView.swift
// PulseSSH — Tag chips for filter and display.

import SwiftUI

struct TagChipView: View {
    let tag: String
    var removable: Bool = false
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            Text(tag)
                .font(.caption)
            if removable, let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.accentColor.opacity(0.15))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Color.accentColor.opacity(0.4), lineWidth: 0.75)
        )
    }
}
