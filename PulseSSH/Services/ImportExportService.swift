// ImportExportService.swift
// PulseSSH — Import from ~/.ssh/config and export snippet or full config.

import Foundation
import AppKit

protocol ImportExportServiceProtocol: Sendable {
    func importFromURL(_ url: URL, parser: SSHConfigParser) throws -> [SSHProfile]
    func exportSnippet(profile: SSHProfile, generator: SSHConfigGenerator) -> String
    func exportFullConfig(profiles: [SSHProfile], generator: SSHConfigGenerator) -> String
    func writeConfigToURL(_ content: String, url: URL) throws
}

final class ImportExportService: ImportExportServiceProtocol, @unchecked Sendable {
    func importFromURL(_ url: URL, parser: SSHConfigParser) throws -> [SSHProfile] {
        let data = try Data(contentsOf: url)
        guard let content = String(data: data, encoding: .utf8) else { throw ImportExportError.encoding }
        let base = (url.path as NSString).deletingLastPathComponent
        let result = parser.parse(content, basePath: base, allowedBasePath: base)
        return result.profiles
    }

    func exportSnippet(profile: SSHProfile, generator: SSHConfigGenerator) -> String {
        generator.generateSnippet(for: profile)
    }

    func exportFullConfig(profiles: [SSHProfile], generator: SSHConfigGenerator) -> String {
        generator.generateConfig(profiles: profiles)
    }

    func writeConfigToURL(_ content: String, url: URL) throws {
        guard let data = content.data(using: .utf8) else { throw ImportExportError.encoding }
        try data.write(to: url)
    }
}

enum ImportExportError: Error, LocalizedError {
    case encoding
    case fileAccess
    var errorDescription: String? {
        switch self {
        case .encoding: return "Could not encode or decode text."
        case .fileAccess: return "File access denied."
        }
    }
}
