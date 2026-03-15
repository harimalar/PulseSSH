// ProfileEditorViewModel.swift
// PulseSSH — Edit form state, validation, test connection, save.

import Foundation
import Combine

final class ProfileEditorViewModel: ObservableObject {
    @Published var profile: SSHProfile
    @Published var password: String = ""
    @Published var passphrase: String = ""
    @Published var validationErrors: [String] = []
    @Published var isTesting: Bool = false
    @Published var testResult: String?
    @Published var saveSuccess: Bool = false

    private let store: ProfileStoreProtocol
    private let keychain: KeychainServiceProtocol

    init(profile: SSHProfile, store: ProfileStoreProtocol, keychain: KeychainServiceProtocol) {
        self.profile = profile
        self.store = store
        self.keychain = keychain
    }

    func validate() -> Bool {
        var errs: [String] = []
        if profile.host.isEmpty { errs.append("Host is required.") }
        if profile.port < 1 || profile.port > 65535 { errs.append("Port must be 1–65535.") }
        if profile.authMethod == .password && password.isEmpty {
            if let _ = try? keychain.getPassword(profileId: profile.id) { /* already stored */ }
            else { errs.append("Password is required for password auth.") }
        }
        validationErrors = errs
        return errs.isEmpty
    }

    func save() {
        guard validate() else { return }
        if profile.authMethod == .password, !password.isEmpty {
            try? keychain.setPassword(password, profileId: profile.id)
        }
        if profile.authMethod == .key, !passphrase.isEmpty {
            try? keychain.setPassphrase(passphrase, profileId: profile.id)
        }
        do {
            try store.save(profile)
            saveSuccess = true
        } catch {
            validationErrors = [error.localizedDescription]
        }
    }

    func testConnection() {
        isTesting = true
        testResult = nil
        let profile = self.profile
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var args = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "-o", "StrictHostKeyChecking=accept-new"]
            if profile.port != 22 { args += ["-p", "\(profile.port)"] }
            if let j = profile.jumpHost, !j.isEmpty { args += ["-J", j] }
            if let id = profile.identityFile, !id.isEmpty { args += ["-i", id] }
            args.append(profile.sshTarget)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            process.arguments = args
            let pipe = Pipe()
            process.standardError = pipe
            process.standardOutput = pipe
            do {
                try process.run()
                process.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let out = String(data: data, encoding: .utf8) ?? ""
                DispatchQueue.main.async {
                    self.isTesting = false
                    self.testResult = process.terminationStatus == 0 ? "Connection successful." : out.isEmpty ? "Connection failed (exit \(process.terminationStatus))." : out
                }
            } catch {
                DispatchQueue.main.async {
                    self.isTesting = false
                    self.testResult = "Error: \(error.localizedDescription)"
                }
            }
        }
    }

    func loadStoredSecrets() {
        if let p = try? keychain.getPassword(profileId: profile.id) { password = p }
        if let ph = try? keychain.getPassphrase(profileId: profile.id) { passphrase = ph }
    }
}
