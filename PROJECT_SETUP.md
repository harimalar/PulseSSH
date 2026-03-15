# PulseSSH — Xcode project setup

## 1. Create the app

1. In Xcode: **File → New → Project**, choose **macOS → App**.
2. Product Name: **PulseSSH**, Team: your team, Organization Identifier: e.g. `com.yourcompany`.
3. Interface: **SwiftUI**, Language: **Swift**, minimum deployment **macOS 14.0** (or 13.0).
4. Uncheck **Include Tests** (we add tests manually).

## 2. Replace and add files

- Delete the default `ContentView.swift` and the default app file if you prefer.
- Add the `PulseSSH` folder to the project (drag the **PulseSSH** group so it contains App, Models, Services, ViewModels, Views, DI, Resources).
- Add the **PulseSSHTests** folder and add the two test files to the test target.

## 3. Link SQLite

- Select the **PulseSSH** target → **Build Phases** → **Link Binary With Libraries** → **+** → add **libsqlite3.tbd** (or **libsqlite3.dylib**).

## 4. Entitlements and sandbox

- In the project navigator, add the provided **PulseSSH.entitlements** (or create an entitlements file and set **App Sandbox** on, **Network: Outgoing**, **User Selected File: Read/Write**).
- In the app target → **Signing & Capabilities**, set the **Custom macOS Target** entitlements file to `PulseSSH.entitlements`.

## 5. Info.plist

- Either use the provided **Info.plist** in **Resources** or leave the project’s default and set **Custom macOS Target** → **Info** tab so **Main storyboard** is cleared (we use SwiftUI).

## 6. Keychain (optional)

- To share Keychain items with an extension or other app: add **Keychain Sharing** capability and a group, e.g. `$(AppIdentifierPrefix)com.pulsessh.app`. The code uses a single service name; only add a group if you need sharing.

## 7. Run tests

- Ensure the test target has **PulseSSH** as a dependency and that tests import `@testable import PulseSSH`.
- Run tests with **⌘U**.

## Sandbox and file access

- With **App Sandbox** enabled, use **NSOpenPanel** / **NSSavePanel** so the user grants access. Optionally store the returned security-scoped bookmark (see **AppDelegate**) and resolve it when importing/exporting to avoid asking every time.
