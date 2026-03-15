// BackupStore.swift
// PulseSSH — Service for backing up and restoring all application data.

import Foundation

struct BackupData: Codable {
    let version: Int
    let profiles: [SSHProfile]
    let snippets: [SSHSnippet]
    let notes: [Note]
    let forwardings: [ForwardingEntry]
    let targets: [BookmarkTarget]
    let bookmarks: [BrowserBookmark]
}

@MainActor
final class BackupStore {
    private let container: Container
    
    init(container: Container) {
        self.container = container
    }
    
    func createBackup() throws -> BackupData {
        let profiles = (try? container.profileStore.fetchAll()) ?? []
        let snippets = container.snippetStore.snippets
        let notes = container.notesStore.notes
        let forwardings = container.forwardingStore.forwardings
        let targets = container.targetStore.bookmarks
        let bookmarks = container.browserBookmarkStore.bookmarks
        
        return BackupData(
            version: 1,
            profiles: profiles,
            snippets: snippets,
            notes: notes,
            forwardings: forwardings,
            targets: targets,
            bookmarks: bookmarks
        )
    }
    
    @MainActor
    func restore(from data: BackupData) throws {
        // 1. Restore Profiles
        for profile in data.profiles {
            try? container.profileStore.save(profile)
        }
        
        // 2. Restore Snippets
        for snippet in data.snippets {
            container.snippetStore.add(snippet)
        }
        
        // 3. Restore Notes
        for note in data.notes {
            container.notesStore.addNote(note)
        }
        
        // 4. Restore Forwardings
        for fwd in data.forwardings {
            container.forwardingStore.save(fwd)
        }
        
        // 5. Restore Targets
        for target in data.targets {
            container.targetStore.addBookmark(host: target.host, alias: target.alias)
        }
        
        // 6. Restore Bookmarks
        for bookmark in data.bookmarks {
            container.browserBookmarkStore.add(name: bookmark.name, url: bookmark.url)
        }
    }
}
