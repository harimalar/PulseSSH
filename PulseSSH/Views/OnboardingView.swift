// OnboardingView.swift
// PulseSSH — First-run: file access and Keychain explanation.

import SwiftUI

@MainActor
struct OnboardingView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    let onComplete: () -> Void

    private let pages: [(icon: String, title: String, body: String)] = [
        ("lock.shield.fill",
         "Welcome to PulseSSH",
         "Manage SSH endpoints in one place. Connect with one click, keep secrets in Keychain, and export config snippets when you need them."),
        ("folder.badge.gearshape",
         "File Access",
         "To import your existing ~/.ssh/config or use identity files, you'll be asked to grant access to your SSH directory. We only read or write when you choose Import or Export."),
        ("key.fill",
         "Keychain",
         "Passwords and key passphrases are stored in your macOS Keychain. They are never saved in plain text. You can reveal them with Touch ID or your password.")
    ]

    var body: some View {
        let pageIndex = min(max(viewModel.currentPage, 0), pages.count - 1)

        VStack(spacing: 0) {
            // Page content with slide transition
            ZStack {
                ForEach(0..<pages.count, id: \.self) { i in
                    if i == pageIndex {
                        PageContentView(page: pages[i])
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.4, dampingFraction: 0.82), value: viewModel.currentPage)

            // Page dots
            HStack(spacing: 8) {
                ForEach(0..<pages.count, id: \.self) { i in
                    Capsule()
                        .fill(i == pageIndex ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: i == pageIndex ? 20 : 7, height: 7)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: viewModel.currentPage)
                }
            }
            .padding(.bottom, 8)

            // Navigation buttons
            HStack {
                if viewModel.currentPage > 0 {
                    Button("Back") { viewModel.previousPage() }
                        .keyboardShortcut(.escape, modifiers: [])
                }
                Spacer()
                if viewModel.currentPage < pages.count - 1 {
                    Button("Next") { viewModel.nextPage() }
                        .keyboardShortcut(.return, modifiers: [])
                } else {
                    Button("Get Started") {
                        viewModel.completeOnboarding()
                        onComplete()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: [])
                }
            }
            .padding(24)
        }
        .frame(width: 500, height: 440)
    }
}

private struct PageContentView: View {
    let page: (icon: String, title: String, body: String)
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 28) {
            // Icon with rounded-square gradient background
            ZStack {
                RoundedRectangle(cornerRadius: 24)
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.25), Color.accentColor.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.accentColor.opacity(0.2), lineWidth: 1)
                    )
                Image(systemName: page.icon)
                    .font(.system(size: 44))
                    .foregroundStyle(Color.accentColor)
            }
            .scaleEffect(appeared ? 1 : 0.7)
            .opacity(appeared ? 1 : 0)
            .animation(.spring(response: 0.45, dampingFraction: 0.65).delay(0.05), value: appeared)

            VStack(spacing: 12) {
                Text(page.title)
                    .font(.title.weight(.semibold))

                Text(page.body)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 10)
            .animation(.easeOut(duration: 0.3).delay(0.1), value: appeared)
        }
        .padding(.top, 40)
        .onAppear { appeared = true }
        .onDisappear { appeared = false }
    }
}
