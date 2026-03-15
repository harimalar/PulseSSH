// OnboardingViewModel.swift
// PulseSSH — First-run onboarding state.

import Foundation

final class OnboardingViewModel: ObservableObject {
    @Published var hasCompletedOnboarding: Bool
    @Published var currentPage: Int = 0

    private let defaultsKey = "PulseSSH.hasCompletedOnboarding"

    init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: defaultsKey)
    }

    func completeOnboarding() {
        hasCompletedOnboarding = true
        UserDefaults.standard.set(true, forKey: defaultsKey)
    }

    func nextPage() {
        currentPage += 1
    }

    func previousPage() {
        currentPage = max(0, currentPage - 1)
    }
}
