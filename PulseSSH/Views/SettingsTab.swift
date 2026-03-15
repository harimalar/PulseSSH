import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case ssh = "SSH"
    case terminal = "Terminal"
    case security = "Security"
    case data = "Data"
    case about = "About"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .ssh: return "network"
        case .terminal: return "terminal"
        case .security: return "lock.shield"
        case .data: return "externaldrive"
        case .about: return "info.circle"
        }
    }
}
