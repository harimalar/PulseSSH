// ProfileStore.swift
// PulseSSH — Persistence for SSH profiles using SQLite (no external deps; link libsqlite3).

import Foundation
import SQLite3

/// C macro not exposed to Swift: tell sqlite3_bind_text to copy the string (destructor sentinel).
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: (@convention(c) (UnsafeMutableRawPointer?) -> Void).self)

/// Bind a String to a statement; C API expects UnsafePointer<CChar>, so use withCString.
private func bindText(_ stmt: OpaquePointer?, _ idx: Int32, _ value: String) {
    _ = value.withCString { sqlite3_bind_text(stmt, idx, $0, -1, SQLITE_TRANSIENT) }
}

/// Bind an optional String to a statement.
private func bindOptionalText(_ stmt: OpaquePointer?, _ idx: Int32, _ value: String?) {
    if let value = value {
        bindText(stmt, idx, value)
    } else {
        sqlite3_bind_null(stmt, idx)
    }
}

/// Persistence for SSH profiles. Uses SQLite for 5k+ profiles with indexed search.
protocol ProfileStoreProtocol: Sendable {
    func fetchAll() throws -> [SSHProfile]
    func fetch(id: UUID) throws -> SSHProfile?
    func fetchSearch(query: String, tagFilter: String?, favoritesOnly: Bool, recentOnly: Bool) throws -> [SSHProfile]
    func save(_ profile: SSHProfile) throws
    func delete(id: UUID) throws
    func updateLastUsed(id: UUID, at date: Date) throws
    func replaceAll(_ profiles: [SSHProfile]) throws
}

final class ProfileStore: ProfileStoreProtocol, @unchecked Sendable {
    private let dbPath: String
    private let queue = DispatchQueue(label: "com.pulsessh.profilestore", qos: .userInitiated)

    init(dbPath: String? = nil) {
        self.dbPath = dbPath ?? Self.defaultDBPath()
    }

    private static func defaultDBPath() -> String {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("PulseSSH", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profiles.sqlite").path
    }

    private func withDB<T>(_ block: (OpaquePointer) throws -> T) throws -> T {
        var db: OpaquePointer?
        guard sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK,
              let db else {
            throw StoreError.openFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_close(db) }
        try createSchemaIfNeeded(db)
        return try block(db)
    }

    private func createSchemaIfNeeded(_ db: OpaquePointer) throws {
        let sql = """
        CREATE TABLE IF NOT EXISTS profiles (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL DEFAULT '',
            host TEXT NOT NULL DEFAULT '',
            port INTEGER NOT NULL DEFAULT 22,
            user TEXT,
            auth_method TEXT NOT NULL DEFAULT 'key',
            identity_file TEXT,
            jump_host TEXT,
            proxy_command TEXT,
            known_hosts_behavior TEXT NOT NULL DEFAULT 'ask',
            keep_alive INTEGER NOT NULL DEFAULT 0,
            keep_alive_interval INTEGER,
            forward_agent INTEGER NOT NULL DEFAULT 0,
            local_forwards TEXT,
            remote_forwards TEXT,
            notes TEXT DEFAULT '',
            tags TEXT,
            color_name TEXT,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            last_used_at REAL,
            comment_block TEXT,
            config_order INTEGER NOT NULL DEFAULT 0,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        CREATE INDEX IF NOT EXISTS idx_profiles_name ON profiles(name);
        CREATE INDEX IF NOT EXISTS idx_profiles_host ON profiles(host);
        CREATE INDEX IF NOT EXISTS idx_profiles_favorite ON profiles(is_favorite);
        CREATE INDEX IF NOT EXISTS idx_profiles_last_used ON profiles(last_used_at);
        """
        if sqlite3_exec(db, sql, nil, nil, nil) != SQLITE_OK {
            throw StoreError.schemaFailed(String(cString: sqlite3_errmsg(db)))
        }
    }

    func fetchAll() throws -> [SSHProfile] {
        try queue.sync {
            try withDB { db in
                let sql = "SELECT * FROM profiles ORDER BY config_order, name"
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }
                var list = [SSHProfile]()
                while sqlite3_step(stmt) == SQLITE_ROW {
                    if let p = rowToProfile(stmt) { list.append(p) }
                }
                return list
            }
        }
    }

    func fetch(id: UUID) throws -> SSHProfile? {
        try queue.sync {
            try withDB { db in
                let sql = "SELECT * FROM profiles WHERE id = ?"
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }
                bindText(stmt, 1, id.uuidString)
                if sqlite3_step(stmt) == SQLITE_ROW { return rowToProfile(stmt) }
                return nil
            }
        }
    }

    func fetchSearch(query: String, tagFilter: String?, favoritesOnly: Bool, recentOnly: Bool) throws -> [SSHProfile] {
        try queue.sync {
            try withDB { db in
                var sql = "SELECT * FROM profiles WHERE 1=1"
                var args: [Any] = []
                if !query.isEmpty {
                    sql += " AND (name LIKE ? OR host LIKE ? OR notes LIKE ?)"
                    let q = "%\(query)%"
                    args.append(contentsOf: [q, q, q])
                }
                if let tag = tagFilter, !tag.isEmpty {
                    sql += " AND tags LIKE ?"
                    args.append("%\"\(tag)\"%")
                }
                if favoritesOnly { sql += " AND is_favorite = 1" }
                if recentOnly { sql += " AND last_used_at IS NOT NULL ORDER BY last_used_at DESC" }
                if !recentOnly { sql += " ORDER BY config_order, name" }
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }
                for (i, arg) in args.enumerated() {
                    let idx = Int32(i + 1)
                    if let s = arg as? String {
                        bindText(stmt, idx, s)
                    }
                }
                var list = [SSHProfile]()
                while sqlite3_step(stmt) == SQLITE_ROW {
                    if let p = rowToProfile(stmt) { list.append(p) }
                }
                return list
            }
        }
    }

    func save(_ profile: SSHProfile) throws {
        try queue.sync {
            try withDB { db in
                let now = Date().timeIntervalSince1970
                let localJson = (try? JSONEncoder().encode(profile.localForwards)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
                let remoteJson = (try? JSONEncoder().encode(profile.remoteForwards)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
                let tagsJson = (try? JSONEncoder().encode(profile.tags)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
                let sql = """
                INSERT OR REPLACE INTO profiles (
                    id, name, host, port, user, auth_method, identity_file, jump_host, proxy_command,
                    known_hosts_behavior, keep_alive, keep_alive_interval, forward_agent,
                    local_forwards, remote_forwards, notes, tags, color_name, is_favorite,
                    last_used_at, comment_block, config_order, created_at, updated_at
                ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                """
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }
                bindText(stmt, 1, profile.id.uuidString)
                bindText(stmt, 2, profile.name)
                bindText(stmt, 3, profile.host)
                sqlite3_bind_int(stmt, 4, Int32(profile.port))
                bindOptionalText(stmt, 5, profile.user)
                bindText(stmt, 6, profile.authMethod.rawValue)
                bindOptionalText(stmt, 7, profile.identityFile)
                bindOptionalText(stmt, 8, profile.jumpHost)
                bindOptionalText(stmt, 9, profile.proxyCommand)
                bindText(stmt, 10, profile.knownHostsBehavior.rawValue)
                sqlite3_bind_int(stmt, 11, profile.keepAlive ? 1 : 0)
                if let k = profile.keepAliveInterval { sqlite3_bind_int(stmt, 12, Int32(k)); } else { sqlite3_bind_null(stmt, 12) }
                sqlite3_bind_int(stmt, 13, profile.forwardAgent ? 1 : 0)
                bindText(stmt, 14, localJson)
                bindText(stmt, 15, remoteJson)
                bindText(stmt, 16, profile.notes)
                bindText(stmt, 17, tagsJson)
                bindOptionalText(stmt, 18, profile.colorName)
                sqlite3_bind_int(stmt, 19, profile.isFavorite ? 1 : 0)
                if let t = profile.lastUsedAt { sqlite3_bind_double(stmt, 20, t.timeIntervalSince1970); } else { sqlite3_bind_null(stmt, 20) }
                bindOptionalText(stmt, 21, profile.commentBlock)
                sqlite3_bind_int(stmt, 22, Int32(profile.configOrder))
                sqlite3_bind_double(stmt, 23, now)
                sqlite3_bind_double(stmt, 24, now)
                if sqlite3_step(stmt) != SQLITE_DONE { throw StoreError.saveFailed }
                Self.postSyncNotification()
                return ()
            }
        }
    }

    func delete(id: UUID) throws {
        try queue.sync {
            try withDB { db in
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, "DELETE FROM profiles WHERE id = ?", -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }
                bindText(stmt, 1, id.uuidString)
                if sqlite3_step(stmt) != SQLITE_DONE { throw StoreError.deleteFailed }
                Self.postSyncNotification()
                return ()
            }
        }
    }

    func updateLastUsed(id: UUID, at date: Date) throws {
        try queue.sync {
            try withDB { db in
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, "UPDATE profiles SET last_used_at = ?, updated_at = ? WHERE id = ?", -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_double(stmt, 1, date.timeIntervalSince1970)
                sqlite3_bind_double(stmt, 2, date.timeIntervalSince1970)
                bindText(stmt, 3, id.uuidString)
                sqlite3_step(stmt)
                Self.postSyncNotification()
                return ()
            }
        }
    }

    func replaceAll(_ profiles: [SSHProfile]) throws {
        try queue.sync {
            try withDB { db in
                if sqlite3_exec(db, "DELETE FROM profiles", nil, nil, nil) != SQLITE_OK {
                    throw StoreError.deleteFailed
                }

                let now = Date().timeIntervalSince1970
                let sql = """
                INSERT INTO profiles (
                    id, name, host, port, user, auth_method, identity_file, jump_host, proxy_command,
                    known_hosts_behavior, keep_alive, keep_alive_interval, forward_agent,
                    local_forwards, remote_forwards, notes, tags, color_name, is_favorite,
                    last_used_at, comment_block, config_order, created_at, updated_at
                ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                """

                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                    throw StoreError.queryFailed
                }
                defer { sqlite3_finalize(stmt) }

                for profile in profiles {
                    sqlite3_reset(stmt)
                    sqlite3_clear_bindings(stmt)

                    let localJson = (try? JSONEncoder().encode(profile.localForwards)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
                    let remoteJson = (try? JSONEncoder().encode(profile.remoteForwards)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
                    let tagsJson = (try? JSONEncoder().encode(profile.tags)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"

                    bindText(stmt, 1, profile.id.uuidString)
                    bindText(stmt, 2, profile.name)
                    bindText(stmt, 3, profile.host)
                    sqlite3_bind_int(stmt, 4, Int32(profile.port))
                    bindOptionalText(stmt, 5, profile.user)
                    bindText(stmt, 6, profile.authMethod.rawValue)
                    bindOptionalText(stmt, 7, profile.identityFile)
                    bindOptionalText(stmt, 8, profile.jumpHost)
                    bindOptionalText(stmt, 9, profile.proxyCommand)
                    bindText(stmt, 10, profile.knownHostsBehavior.rawValue)
                    sqlite3_bind_int(stmt, 11, profile.keepAlive ? 1 : 0)
                    if let k = profile.keepAliveInterval { sqlite3_bind_int(stmt, 12, Int32(k)) } else { sqlite3_bind_null(stmt, 12) }
                    sqlite3_bind_int(stmt, 13, profile.forwardAgent ? 1 : 0)
                    bindText(stmt, 14, localJson)
                    bindText(stmt, 15, remoteJson)
                    bindText(stmt, 16, profile.notes)
                    bindText(stmt, 17, tagsJson)
                    bindOptionalText(stmt, 18, profile.colorName)
                    sqlite3_bind_int(stmt, 19, profile.isFavorite ? 1 : 0)
                    if let t = profile.lastUsedAt { sqlite3_bind_double(stmt, 20, t.timeIntervalSince1970) } else { sqlite3_bind_null(stmt, 20) }
                    bindOptionalText(stmt, 21, profile.commentBlock)
                    sqlite3_bind_int(stmt, 22, Int32(profile.configOrder))
                    sqlite3_bind_double(stmt, 23, now)
                    sqlite3_bind_double(stmt, 24, now)

                    if sqlite3_step(stmt) != SQLITE_DONE {
                        throw StoreError.saveFailed
                    }
                }

                Self.postSyncNotification()
                return ()
            }
        }
    }

    private static func postSyncNotification() {
        NotificationCenter.default.post(name: .pulseDataDidChange, object: "profiles")
    }

    private func bindOptionalText(_ stmt: OpaquePointer?, _ idx: Int32, _ value: String?) {
        if let v = value { bindText(stmt, idx, v) }
        else { sqlite3_bind_null(stmt, idx) }
    }

    private func rowToProfile(_ stmt: OpaquePointer?) -> SSHProfile? {
        guard let stmt else { return nil }
        guard let idStr = columnText(stmt, 0),
              let id = UUID(uuidString: idStr) else { return nil }
        let localForwards: [SSHTunnel] = (columnText(stmt, 13).flatMap { Data($0.utf8) }).flatMap { try? JSONDecoder().decode([SSHTunnel].self, from: $0) } ?? []
        let remoteForwards: [SSHTunnel] = (columnText(stmt, 14).flatMap { Data($0.utf8) }).flatMap { try? JSONDecoder().decode([SSHTunnel].self, from: $0) } ?? []
        let tags: [String] = (columnText(stmt, 16).flatMap { Data($0.utf8) }).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        let authRaw = columnText(stmt, 5) ?? "key"
        let auth = SSHAuthMethod(rawValue: authRaw) ?? .key
        let knownRaw = columnText(stmt, 9) ?? "ask"
        let known = KnownHostsBehavior(rawValue: knownRaw) ?? .ask
        return SSHProfile(
            id: id,
            name: columnText(stmt, 1) ?? "",
            host: columnText(stmt, 2) ?? "",
            port: Int(sqlite3_column_int(stmt, 3)),
            user: columnText(stmt, 4),
            authMethod: auth,
            identityFile: columnText(stmt, 6),
            jumpHost: columnText(stmt, 7),
            proxyCommand: columnText(stmt, 8),
            knownHostsBehavior: known,
            keepAlive: sqlite3_column_int(stmt, 10) != 0,
            keepAliveInterval: sqlite3_column_type(stmt, 11) == SQLITE_NULL ? nil : Int(sqlite3_column_int(stmt, 11)),
            forwardAgent: sqlite3_column_int(stmt, 12) != 0,
            localForwards: localForwards,
            remoteForwards: remoteForwards,
            notes: columnText(stmt, 15) ?? "",
            tags: tags,
            colorName: columnText(stmt, 17),
            isFavorite: sqlite3_column_int(stmt, 18) != 0,
            lastUsedAt: sqlite3_column_type(stmt, 19) == SQLITE_NULL ? nil : Date(timeIntervalSince1970: sqlite3_column_double(stmt, 19)),
            commentBlock: columnText(stmt, 20),
            configOrder: Int(sqlite3_column_int(stmt, 21))
        )
    }

    private func columnText(_ stmt: OpaquePointer?, _ col: Int32) -> String? {
        guard let stmt, sqlite3_column_type(stmt, col) != SQLITE_NULL else { return nil }
        guard let ptr = sqlite3_column_text(stmt, col) else { return nil }
        return String(cString: UnsafePointer<CChar>(OpaquePointer(ptr)))
    }
}

extension Notification.Name {
    static let pulseDataDidChange = Notification.Name("PulseSSH.DataDidChange")
}

enum StoreError: Error, LocalizedError {
    case openFailed(String)
    case schemaFailed(String)
    case queryFailed
    case saveFailed
    case deleteFailed
    var errorDescription: String? {
        switch self {
        case .openFailed(let s): return "Open DB: \(s)"
        case .schemaFailed(let s): return "Schema: \(s)"
        case .queryFailed: return "Query failed"
        case .saveFailed: return "Save failed"
        case .deleteFailed: return "Delete failed"
        }
    }
}
