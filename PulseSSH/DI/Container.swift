// Container.swift
// PulseSSH — Dependency injection: shared services.

import Foundation

/// Simple DI container for app services. Use one shared instance (e.g. @EnvironmentObject or global).
@MainActor
final class Container: ObservableObject {
    let profileStore: ProfileStoreProtocol
    let keychainService: KeychainServiceProtocol
    let sshConfigParser: SSHConfigParser
    let sshConfigGenerator: SSHConfigGenerator
    let terminalLauncher: TerminalLauncherProtocol
    let importExportService: ImportExportServiceProtocol
    let knownHostsService: KnownHostsServiceProtocol
    let snippetStore: SnippetStore
    let targetStore: TargetStore
    let notesStore: NotesStore
    let forwardingStore: ForwardingStore
    let browserBookmarkStore: BrowserBookmarkStore
    private(set) var backupStore: BackupStore!
    private(set) var cloudSyncService: CloudSyncService!
    @Published var sessionManager = SessionManager()
    @Published var storeManager = StoreManager()

    init(
        profileStore: ProfileStoreProtocol? = nil,
        keychainService: KeychainServiceProtocol? = nil,
        sshConfigParser: SSHConfigParser? = nil,
        sshConfigGenerator: SSHConfigGenerator? = nil,
        terminalLauncher: TerminalLauncherProtocol? = nil,
        importExportService: ImportExportServiceProtocol? = nil,
        knownHostsService: KnownHostsServiceProtocol? = nil
    ) {
        self.profileStore = profileStore ?? ProfileStore()
        self.keychainService = keychainService ?? KeychainService()
        self.sshConfigParser = sshConfigParser ?? SSHConfigParser()
        self.sshConfigGenerator = sshConfigGenerator ?? SSHConfigGenerator()
        self.terminalLauncher = terminalLauncher ?? TerminalLauncher()
        self.importExportService = importExportService ?? ImportExportService()
        self.knownHostsService = knownHostsService ?? KnownHostsService()
        self.snippetStore = SnippetStore()
        self.targetStore = TargetStore()
        self.notesStore = NotesStore()
        self.forwardingStore = ForwardingStore()
        self.browserBookmarkStore = BrowserBookmarkStore()
        self.sessionManager = SessionManager()
        
        // Initialize backupStore after all other properties are set
        self.backupStore = BackupStore(container: self)
        self.cloudSyncService = CloudSyncService(container: self)
    }
}
