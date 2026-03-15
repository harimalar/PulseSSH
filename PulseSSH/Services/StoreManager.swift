// StoreManager.swift
// PulseSSH — Manages StoreKit 2 subscriptions and lifetime purchases.

import Foundation
import StoreKit

@MainActor
class StoreManager: ObservableObject {
    let proProductID = "com.hari.PulseSSH.pro"
    private let debugUnlockEnabled = {
#if DEBUG
        true
#else
        false
#endif
    }()
    
    @Published var isProEnabled: Bool = false
    @Published var products: [Product] = []
    @Published var errorMessage: String? = nil

    var hasProAccess: Bool {
        debugUnlockEnabled || isProEnabled
    }
    
    private var updateListenerTask: Task<Void, Error>?

    init() {
        if debugUnlockEnabled {
            isProEnabled = true
            return
        }

        updateListenerTask = listenForTransactions()
        
        Task {
            await fetchProducts()
            await updateCustomerProductStatus()
        }
    }
    
    deinit {
        updateListenerTask?.cancel()
    }
    
    func fetchProducts() async {
        if debugUnlockEnabled {
            products = []
            errorMessage = nil
            return
        }

        errorMessage = nil
        do {
            let storeProducts = try await Product.products(for: [proProductID])
            self.products = storeProducts
            if storeProducts.isEmpty {
                errorMessage = "No products found. Please check your internet or StoreKit configuration."
            }
        } catch {
            errorMessage = "Store error: \(error.localizedDescription)"
            print("Failed product request from the App Store server: \(error)")
        }
    }
    
    func purchase(_ product: Product) async throws {
        if debugUnlockEnabled {
            isProEnabled = true
            return
        }

        let result = try await product.purchase()
        
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await updateCustomerProductStatus()
            await transaction.finish()
        case .userCancelled, .pending:
            break
        @unknown default:
            break
        }
    }
    
    func restorePurchases() async throws {
        if debugUnlockEnabled {
            isProEnabled = true
            return
        }

        try await AppStore.sync()
        await updateCustomerProductStatus()
    }
    
    @MainActor
    private func updateCustomerProductStatus() async {
        if debugUnlockEnabled {
            isProEnabled = true
            return
        }

        var isPro = false
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(result) else { continue }
            if transaction.productID == proProductID {
                isPro = true
            }
        }
        self.isProEnabled = isPro
    }

    private func listenForTransactions() -> Task<Void, Error> {
        return Task.detached {
            for await result in Transaction.updates {
                do {
                    let transaction = try self.checkVerified(result)
                    await self.updateCustomerProductStatus()
                    await transaction.finish()
                } catch {
                    print("Transaction failed verification")
                }
            }
        }
    }

    nonisolated private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw IAPStoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }
}

enum IAPStoreError: Error {
    case failedVerification
}
