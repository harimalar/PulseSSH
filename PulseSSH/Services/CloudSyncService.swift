// CloudSyncService.swift
// PulseSSH — CloudKit sync for app data only. Secrets remain in Keychain.

import CloudKit
import Combine
import Foundation

struct CloudSyncSnapshot: Codable {
    let version: Int
    let profiles: [SSHProfile]
    let snippets: [SSHSnippet]
    let notes: [Note]
    let forwardings: [ForwardingEntry]
    let targets: [BookmarkTarget]
    let recentTargets: [String]
}

@MainActor
final class CloudSyncService: ObservableObject {
    @Published private(set) var isEnabled: Bool
    @Published private(set) var isSyncing = false
    @Published private(set) var statusText = "Sync off"
    @Published private(set) var lastSyncAt: Date?

    private let appContainer: Container
    private let defaults: UserDefaults
    private let cloudContainer: CKContainer
    private let database: CKDatabase
    private let recordID = CKRecord.ID(recordName: "app-data")
    private var cancellables = Set<AnyCancellable>()
    private var isApplyingRemote = false
    private var pendingSync = false

    private static let containerIdentifier = "iCloud.com.harirajagopalan.pulsessh"
    private static let recordType = "AppSyncSnapshot"
    private static let enabledKey = "pulsessh.icloudsync.enabled"
    private static let localModifiedKey = "pulsessh.icloudsync.localModifiedAt"
    private static let lastSyncKey = "pulsessh.icloudsync.lastSyncAt"

    init(container: Container, defaults: UserDefaults = .standard) {
        self.appContainer = container
        self.defaults = defaults
        self.cloudContainer = CKContainer(identifier: Self.containerIdentifier)
        self.database = cloudContainer.privateCloudDatabase
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)
        self.lastSyncAt = defaults.object(forKey: Self.lastSyncKey) as? Date
        self.statusText = self.isEnabled ? "Preparing iCloud sync…" : "Sync off"

        observeLocalChanges()

        if isEnabled {
            prepareInitialLocalModifiedDateIfNeeded()
            Task { await syncNow() }
        }
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)

        if enabled {
            prepareInitialLocalModifiedDateIfNeeded()
            statusText = "Preparing iCloud sync…"
            Task { await syncNow() }
        } else {
            statusText = "Sync off"
        }
    }

    func syncNow() async {
        guard isEnabled else {
            statusText = "Sync off"
            return
        }

        if isSyncing {
            pendingSync = true
            return
        }

        isSyncing = true
        statusText = "Checking iCloud account…"

        defer {
            isSyncing = false
            if pendingSync {
                pendingSync = false
                Task { await self.syncNow() }
            }
        }

        do {
            let accountStatus = try await cloudContainer.accountStatus()
            guard accountStatus == .available else {
                statusText = Self.message(for: accountStatus)
                return
            }

            let localSnapshot = try makeSnapshot()
            let localModifiedAt = defaults.object(forKey: Self.localModifiedKey) as? Date
            let remoteRecord = try await fetchRemoteRecord()

            guard let remoteRecord else {
                if hasMeaningfulData(localSnapshot) {
                    statusText = "Uploading local data…"
                    try await upload(snapshot: localSnapshot, into: nil)
                    statusText = "iCloud sync is on"
                } else {
                    statusText = "iCloud sync is ready"
                }
                return
            }

            let remoteModifiedAt = remoteRecord.modificationDate ?? Date.distantPast
            let remoteSnapshot = try snapshot(from: remoteRecord)

            if let localModifiedAt, localModifiedAt > remoteModifiedAt.addingTimeInterval(1) {
                statusText = "Uploading local changes…"
                try await upload(snapshot: localSnapshot, into: remoteRecord)
                statusText = "iCloud sync is on"
            } else if localModifiedAt == nil && !hasMeaningfulData(localSnapshot) {
                statusText = "Downloading iCloud data…"
                try apply(snapshot: remoteSnapshot, modifiedAt: remoteModifiedAt)
                statusText = "Synced from iCloud"
            } else if remoteModifiedAt > (localModifiedAt ?? Date.distantPast).addingTimeInterval(1) {
                statusText = "Downloading iCloud data…"
                try apply(snapshot: remoteSnapshot, modifiedAt: remoteModifiedAt)
                statusText = "Synced from iCloud"
            } else {
                lastSyncAt = Date()
                defaults.set(lastSyncAt, forKey: Self.lastSyncKey)
                statusText = "iCloud sync is up to date"
            }
        } catch {
            statusText = Self.message(for: error)
        }
    }

    private func observeLocalChanges() {
        NotificationCenter.default.publisher(for: .pulseDataDidChange)
            .debounce(for: .seconds(1.2), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                guard self.isEnabled, !self.isApplyingRemote else { return }
                self.defaults.set(Date(), forKey: Self.localModifiedKey)
                Task { await self.syncNow() }
            }
            .store(in: &cancellables)
    }

    private func prepareInitialLocalModifiedDateIfNeeded() {
        guard defaults.object(forKey: Self.localModifiedKey) == nil else { return }
        guard hasLocalData() else { return }
        defaults.set(Date(), forKey: Self.localModifiedKey)
    }

    private func hasLocalData() -> Bool {
        do {
            if try !appContainer.profileStore.fetchAll().isEmpty { return true }
        } catch {
            // Ignore fetch failures here and continue checking lightweight stores.
        }

        return !appContainer.snippetStore.snippets.isEmpty ||
            !appContainer.notesStore.notes.isEmpty ||
            !appContainer.forwardingStore.forwardings.isEmpty ||
            !appContainer.targetStore.bookmarks.isEmpty ||
            !appContainer.targetStore.recentTargets.isEmpty
    }

    private func hasMeaningfulData(_ snapshot: CloudSyncSnapshot) -> Bool {
        !snapshot.profiles.isEmpty ||
            !snapshot.snippets.isEmpty ||
            !snapshot.notes.isEmpty ||
            !snapshot.forwardings.isEmpty ||
            !snapshot.targets.isEmpty ||
            !snapshot.recentTargets.isEmpty
    }

    private func makeSnapshot() throws -> CloudSyncSnapshot {
        CloudSyncSnapshot(
            version: 1,
            profiles: try appContainer.profileStore.fetchAll(),
            snippets: appContainer.snippetStore.snippets,
            notes: appContainer.notesStore.notes,
            forwardings: appContainer.forwardingStore.forwardings,
            targets: appContainer.targetStore.bookmarks,
            recentTargets: appContainer.targetStore.recentTargets
        )
    }

    private func fetchRemoteRecord() async throws -> CKRecord? {
        do {
            return try await database.record(for: recordID)
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    private func snapshot(from record: CKRecord) throws -> CloudSyncSnapshot {
        guard let data = record["snapshotData"] as? Data else {
            throw CloudSyncError.missingSnapshotData
        }
        return try JSONDecoder().decode(CloudSyncSnapshot.self, from: data)
    }

    private func upload(snapshot: CloudSyncSnapshot, into existingRecord: CKRecord?) async throws {
        let record = existingRecord ?? CKRecord(recordType: Self.recordType, recordID: recordID)
        let data = try JSONEncoder().encode(snapshot)
        record["snapshotData"] = data as NSData
        record["version"] = snapshot.version as NSNumber
        record["updatedAt"] = Date() as NSDate

        let savedRecord = try await database.save(record)
        let savedDate = savedRecord.modificationDate ?? Date()
        defaults.set(savedDate, forKey: Self.localModifiedKey)
        defaults.set(savedDate, forKey: Self.lastSyncKey)
        lastSyncAt = savedDate
    }

    private func apply(snapshot: CloudSyncSnapshot, modifiedAt: Date) throws {
        isApplyingRemote = true
        defer { isApplyingRemote = false }

        try appContainer.profileStore.replaceAll(snapshot.profiles)
        appContainer.snippetStore.replaceAll(snapshot.snippets)
        appContainer.notesStore.replaceAll(snapshot.notes)
        appContainer.forwardingStore.replaceAll(snapshot.forwardings)
        appContainer.targetStore.replaceAll(bookmarks: snapshot.targets, recents: snapshot.recentTargets)

        defaults.set(modifiedAt, forKey: Self.localModifiedKey)
        defaults.set(Date(), forKey: Self.lastSyncKey)
        lastSyncAt = Date()
    }

    private static func message(for accountStatus: CKAccountStatus) -> String {
        switch accountStatus {
        case .available:
            return "iCloud sync is on"
        case .noAccount:
            return "Sign in to iCloud to sync"
        case .restricted:
            return "iCloud sync is restricted"
        case .couldNotDetermine:
            return "Unable to determine iCloud status"
        case .temporarilyUnavailable:
            return "iCloud is temporarily unavailable"
        @unknown default:
            return "iCloud status is unavailable"
        }
    }

    private static func message(for error: Error) -> String {
        if let cloudError = error as? CloudSyncError {
            return cloudError.localizedDescription
        }

        if let ckError = error as? CKError {
            switch ckError.code {
            case .notAuthenticated:
                return "Sign in to iCloud to sync"
            case .networkUnavailable, .networkFailure:
                return "Network unavailable for iCloud sync"
            case .serviceUnavailable, .requestRateLimited, .zoneBusy:
                return "iCloud sync is temporarily unavailable"
            case .permissionFailure:
                return "CloudKit permission failure"
            default:
                return ckError.localizedDescription
            }
        }

        return error.localizedDescription
    }
}

private enum CloudSyncError: LocalizedError {
    case missingSnapshotData

    var errorDescription: String? {
        switch self {
        case .missingSnapshotData:
            return "Cloud snapshot data is missing"
        }
    }
}
