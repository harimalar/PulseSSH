// ActiveSession.swift
// PulseSSH — Represents an active, live SSH terminal session.

import Foundation

struct ActiveSession: Identifiable, Hashable {
    let id: UUID
    let profile: SSHProfile
    let startTime: Date
    
    init(profile: SSHProfile) {
        self.id = UUID()
        self.profile = profile
        self.startTime = Date()
    }
}
