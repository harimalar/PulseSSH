# PulseSSH — Architecture Overview

## Summary

PulseSSH is a native macOS SSH profile manager built with SwiftUI and a clear MVVM + Services architecture. Data is persisted in SQLite via GRDB for performance (5k+ profiles), flexibility (JSON for forwards/tags), and explicit schema control. Secrets live only in Keychain; the app is designed to run sandboxed with user-selected file access for `~/.ssh` and identity files.

## Tech Choices

| Layer | Choice | Rationale |
|-------|--------|-----------|
| UI | SwiftUI + AppKit bridges | Native feel, list/detail, toolbars, native controls |
| Data | SQLite (GRDB) | 5k+ profiles, indexed search, JSON columns for forwards/tags, no Core Data overhead |
| Secrets | Keychain (Security.framework) | Passwords/passphrases by profile ID; no plain text |
| Sandbox | Enabled | Network client + user-selected bookmarks for `~/.ssh` and keys |
| Terminal | AppleScript (Terminal + iTerm2) | No Accessibility; scriptable apps only |

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│  SwiftUI Views (Onboarding, MainSplit, ProfileEditor, Settings) │
└───────────────────────────────┬─────────────────────────────────┘
                                │
┌───────────────────────────────▼─────────────────────────────────┐
│  ViewModels (ProfileListVM, ProfileEditorVM, SettingsVM, …)      │
└───────────────────────────────┬─────────────────────────────────┘
                                │
┌───────────────────────────────▼─────────────────────────────────┐
│  Services (injected)                                             │
│  • ProfileStore (GRDB)   • KeychainService   • SSHConfigParser   │
│  • SSHConfigGenerator    • TerminalLauncher  • ImportExportService│
└───────────────────────────────┬─────────────────────────────────┘
                                │
┌───────────────────────────────▼─────────────────────────────────┐
│  Models: SSHProfile, SSHAuthMethod, SSHTunnel, SSHKnownHostEntry  │
└─────────────────────────────────────────────────────────────────┘
```

- **Single source of truth**: `ProfileStore` (GRDB) holds all profile data; Keychain holds only secrets keyed by profile ID.
- **Parser/Generator**: Stateless; `SSHConfigParser` reads `~/.ssh/config` (or imported text) into `[SSHProfile]`; `SSHConfigGenerator` produces config snippets or full config from profiles.
- **Terminal**: `TerminalLauncher` uses AppleScript to open Terminal or iTerm2 and run `ssh …`; no Accessibility required.

## Sandbox & File Access

- **Network**: Outgoing connections allowed (client).
- **Files**: No read/write to arbitrary paths. Use **Security-Scoped Bookmarks** for:
  - `~/.ssh` directory (import config, read keys, write exported config).
  - Per-profile identity file paths (optional).
- User grants access via Open panel; bookmarks stored in defaults/GRDB. On import/export, resolve bookmark and use only for that operation.

## Keychain

- **Service name**: e.g. `com.pulsessh.app`
- **Account**: profile UUID string (e.g. `profile-<uuid>`)
- **Password/passphrase**: stored as Keychain item; never logged or written to disk.
- **Reveal**: Gated by LocalAuthentication (biometric/password) or at least confirmation dialog.
- **Clipboard**: If password copied, clear after N seconds (e.g. 30).

## Performance (5k+ profiles)

- GRDB with FTS5 or indexed columns for name/host/tags.
- Lazy loading in list (e.g. `LazyVStack` / table with windowing if needed).
- Search and tag filter in DB; avoid loading all profiles into memory at once for display.

## Phase 2 Scaffolding

- **Built-in terminal**: Placeholder view + service interface; if implemented later with libssh2, document key handling and host key verification.
- **SFTP browser**: Placeholder view.
- **iCloud sync**: Profiles only (no secrets); sync engine interface only.
- **Audit**: Service that scans generated config for weak/deprecated options (informational).
- **Command palette**: ⌘K with actions (Connect, Copy Command, Export Snippet, etc.).
