// SessionManager.swift
// PulseSSH — Manages multiple active SSH tabs/sessions.

import Foundation
import SwiftUI

class SessionManager: ObservableObject {
    @Published var sessions: [ActiveSession] = []
    @Published var selectedSessionId: UUID?
    
    @MainActor
    func openSession(for profile: SSHProfile) {
        let newSession = ActiveSession(profile: profile)
        sessions.append(newSession)
        selectedSessionId = newSession.id
    }
    
    @MainActor
    func closeSession(id: UUID) {
        if let index = sessions.firstIndex(where: { $0.id == id }) {
            sessions.remove(at: index)
            // Adjust selection logic if the active tab is closed
            if selectedSessionId == id {
                if !sessions.isEmpty {
                    // Select previous or nearest tab
                    let newIndex = max(0, index - 1)
                    selectedSessionId = sessions[newIndex].id
                } else {
                    selectedSessionId = nil
                }
            }
        }
    }
}
