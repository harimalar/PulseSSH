# PulseSSH — Project File Tree

```
PulseSSH/
├── ARCHITECTURE.md
├── FILE_TREE.md
├── PulseSSH.entitlements
├── PulseSSH/
│   ├── App/
│   │   ├── PulseSSHApp.swift
│   │   └── AppDelegate.swift
│   ├── Models/
│   │   ├── SSHProfile.swift
│   │   ├── SSHAuthMethod.swift
│   │   ├── SSHTunnel.swift
│   │   └── SSHKnownHostEntry.swift
│   ├── Services/
│   │   ├── ProfileStore.swift
│   │   ├── KeychainService.swift
│   │   ├── SSHConfigParser.swift
│   │   ├── SSHConfigGenerator.swift
│   │   ├── TerminalLauncher.swift
│   │   ├── ImportExportService.swift
│   │   └── KnownHostsService.swift
│   ├── ViewModels/
│   │   ├── ProfileListViewModel.swift
│   │   ├── ProfileEditorViewModel.swift
│   │   ├── SettingsViewModel.swift
│   │   └── OnboardingViewModel.swift
│   ├── Views/
│   │   ├── OnboardingView.swift
│   │   ├── MainSplitView.swift
│   │   ├── ProfileListView.swift
│   │   ├── ProfileDetailView.swift
│   │   ├── ProfileEditorView.swift
│   │   ├── SettingsView.swift
│   │   ├── KnownHostsView.swift
│   │   ├── CommandPaletteView.swift
│   │   └── Components/
│   │       ├── EmptyStateView.swift
│   │       ├── ValidationMessageView.swift
│   │       └── TagChipView.swift
│   ├── DI/
│   │   └── Container.swift
│   └── Resources/
│       └── Info.plist
├── PulseSSHTests/
│   ├── SSHConfigParserTests.swift
│   └── SSHConfigGeneratorTests.swift
└── Package.swift                    # SPM for GRDB; app target in Xcode
```

## Xcode project

Create a new **macOS App** in Xcode, set minimum deployment 14.0, add the above `PulseSSH/` and `PulseSSHTests/` folders to the app and test targets. Add **GRDB** via SPM: `https://github.com/groue/GRDB.swift`. Apply `PulseSSH.entitlements` to the app target.
