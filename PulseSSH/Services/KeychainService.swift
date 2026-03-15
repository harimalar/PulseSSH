// KeychainService.swift
// PulseSSH — Secure storage for passwords and passphrases; never plain text.

import Foundation
import Security
import LocalAuthentication

/// Keychain account keys: one per profile for password, one for passphrase.
enum KeychainAccountKind: String {
    case password = "password"
    case passphrase = "passphrase"
}

protocol KeychainServiceProtocol: Sendable {
    func getPassword(profileId: UUID) throws -> String?
    func setPassword(_ password: String, profileId: UUID) throws
    func deletePassword(profileId: UUID) throws
    func getPassphrase(profileId: UUID) throws -> String?
    func setPassphrase(_ passphrase: String, profileId: UUID) throws
    func deletePassphrase(profileId: UUID) throws
}

final class KeychainService: KeychainServiceProtocol, @unchecked Sendable {
    private let serviceName: String
    private let queue = DispatchQueue(label: "com.pulsessh.keychain", qos: .userInitiated)

    init(serviceName: String = "com.pulsessh.app") {
        self.serviceName = serviceName
    }

    private func account(profileId: UUID, kind: KeychainAccountKind) -> String {
        "\(profileId.uuidString).\(kind.rawValue)"
    }

    func getPassword(profileId: UUID) throws -> String? {
        try queue.sync { try getGenericPassword(account: account(profileId: profileId, kind: .password)) }
    }

    func setPassword(_ password: String, profileId: UUID) throws {
        let account = account(profileId: profileId, kind: .password)
        try queue.sync {
            try deleteGenericPassword(account: account)
            try addGenericPassword(account: account, password: password)
        }
    }

    func deletePassword(profileId: UUID) throws {
        try queue.sync { try deleteGenericPassword(account: account(profileId: profileId, kind: .password)) }
    }

    func getPassphrase(profileId: UUID) throws -> String? {
        try queue.sync { try getGenericPassword(account: account(profileId: profileId, kind: .passphrase)) }
    }

    func setPassphrase(_ passphrase: String, profileId: UUID) throws {
        let account = account(profileId: profileId, kind: .passphrase)
        try queue.sync {
            try deleteGenericPassword(account: account)
            try addGenericPassword(account: account, password: passphrase)
        }
    }

    func deletePassphrase(profileId: UUID) throws {
        try queue.sync { try deleteGenericPassword(account: account(profileId: profileId, kind: .passphrase)) }
    }

    private func getGenericPassword(account: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.from(status) }
        guard let data = item as? Data, let s = String(data: data, encoding: .utf8) else { return nil }
        return s
    }

    private func addGenericPassword(account: String, password: String) throws {
        guard let data = password.data(using: .utf8) else { throw KeychainError.encodeFailed }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account,
            kSecValueData as String: data
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError.from(status) }
    }

    private func deleteGenericPassword(account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecItemNotFound { return }
        guard status == errSecSuccess else { throw KeychainError.from(status) }
    }
}

extension KeychainService {
    /// Reveal password only after local auth (biometric or device password).
    func getPasswordWithAuth(profileId: UUID, reason: String = "Reveal stored password") async throws -> String? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) ||
              context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return try getPassword(profileId: profileId)
        }
        return try await withCheckedThrowingContinuation { cont in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
                if success {
                    do {
                        cont.resume(returning: try self.getPassword(profileId: profileId))
                    } catch {
                        cont.resume(throwing: error)
                    }
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }
}

enum KeychainError: Error, LocalizedError {
    case notFound
    case encodeFailed
    case osStatus(OSStatus)
    static func from(_ status: OSStatus) -> KeychainError {
        if status == errSecItemNotFound { return .notFound }
        return .osStatus(status)
    }
    var errorDescription: String? {
        switch self {
        case .notFound: return "Item not found"
        case .encodeFailed: return "Encode failed"
        case .osStatus(let s): return "Keychain error: \(s)"
        }
    }
}
