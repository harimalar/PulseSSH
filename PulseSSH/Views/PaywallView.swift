// PaywallView.swift
// PulseSSH — Paywall UI for locking free plan features.

import SwiftUI
import StoreKit

@MainActor
struct PaywallView: View {
    @EnvironmentObject var storeManager: StoreManager
    @Environment(\.dismiss) var dismiss
    
    @State private var isPurchasing = false
    @State private var purchaseError: String? = nil
    @State private var isRestoring = false
    
    var body: some View {
        VStack(spacing: 0) {
            
            // Header
            VStack(spacing: 16) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.blue.gradient)
                    .padding(.top, 40)
                
                Text("Upgrade to PulseSSH Pro")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Unleash the full power of your terminal workspace with a single, one-time lifetime purchase.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.bottom, 32)
            
            // Features List
            VStack(alignment: .leading, spacing: 20) {
                FeatureRow(icon: "server.rack", color: .green, title: "Unlimited Endpoints", description: "Save and manage as many SSH connections as you need. No more 1-profile limit.")
                FeatureRow(icon: "text.alignleft", color: .orange, title: "Unlimited Snippets", description: "Store your entire playbook of commands for instant access across all your servers.")
                FeatureRow(icon: "network", color: .purple, title: "Advanced Network Tools", description: "Unlock DNS queries, precise Port Scanning, Traceroutes, and Whois lookups.")
                FeatureRow(icon: "square.fill.on.square.fill", color: .blue, title: "Multi-Tab Connections", description: "Juggle multiple live server connections simultaneously with the built-in macOS tab manager.")
            }
            .padding(.horizontal, 40)
            
            Spacer()
            
            // Purchase Section
            VStack(spacing: 16) {
                if let error = purchaseError ?? storeManager.errorMessage {
                    VStack(spacing: 8) {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                        
                        if storeManager.products.isEmpty {
                            Button("Try Again") {
                                Task { await storeManager.fetchProducts() }
                            }
                            .buttonStyle(.link)
                        }
                    }
                }
                
                if let product = storeManager.products.first {
                    Button {
                        Task { await purchase(product) }
                    } label: {
                        HStack {
                            if isPurchasing {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Text("Unlock Lifetime Pro for \(product.displayPrice)")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isPurchasing || storeManager.hasProAccess)
                } else if storeManager.errorMessage == nil {
                    ProgressView("Loading Store...")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                
                HStack(spacing: 12) {
                    Button(action: { Task { await restore() } }) {
                        if isRestoring {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Restore Purchases")
                        }
                    }
                    .buttonStyle(.link)
                    .disabled(isRestoring || isPurchasing)
                    
                    Text("•")
                        .foregroundStyle(.secondary)
                    
                    Button("Dismiss") {
                        dismiss()
                    }
                    .buttonStyle(.link)
                }
                .font(.footnote)
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
        .frame(width: 600, height: 650)
        .onChange(of: storeManager.hasProAccess) { _, enabled in
            if enabled {
                dismiss()
            }
        }
    }
    
    private func purchase(_ product: Product) async {
        isPurchasing = true
        purchaseError = nil
        do {
            try await storeManager.purchase(product)
        } catch {
            purchaseError = error.localizedDescription
        }
        isPurchasing = false
    }
    
    private func restore() async {
        isRestoring = true
        purchaseError = nil
        do {
            try await storeManager.restorePurchases()
        } catch {
            purchaseError = error.localizedDescription
        }
        isRestoring = false
    }
}

private struct FeatureRow: View {
    let icon: String
    let color: Color
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    PaywallView()
        .environmentObject(StoreManager())
}
