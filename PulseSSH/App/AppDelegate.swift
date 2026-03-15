// AppDelegate.swift
// PulseSSH — Optional: store security-scoped bookmarks for ~/.ssh access (sandbox).

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {

    /// Keys for UserDefaults where we store bookmarks for ~/.ssh and selected key files.
    static let sshDirectoryBookmarkKey = "PulseSSH.sshDirectoryBookmark"
    static let identityFileBookmarksKey = "PulseSSH.identityFileBookmarks"

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Optional: resolve bookmarks on launch to restore access (sandbox).
        // restoreSecurityScopedAccess()
    }

    /// Call after user selects ~/.ssh via NSOpenPanel; store the bookmark.
    static func saveBookmark(for url: URL) {
        do {
            let data = try url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            if url.path.hasSuffix(".ssh") || url.lastPathComponent == ".ssh" {
                UserDefaults.standard.set(data, forKey: sshDirectoryBookmarkKey)
            }
        } catch {
            // Log non-sensitive error
        }
    }

    /// Resolve bookmark and start accessing the resource (call when importing/exporting).
    static func startAccessingSecurityScopedResource(for key: String) -> URL? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &isStale) else { return nil }
        if isStale { return nil }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }
}
