// ProfileListViewModel.swift
// PulseSSH — List filtering, search, and selection.

import Foundation
import Combine

final class ProfileListViewModel: ObservableObject {
    @Published var profiles: [SSHProfile] = []
    @Published var selectedId: UUID?
    @Published var searchText: String = ""
    @Published var tagFilter: String?
    @Published var favoritesOnly: Bool = false
    @Published var recentOnly: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private let store: ProfileStoreProtocol
    private var cancellables = Set<AnyCancellable>()

    var selectedProfile: SSHProfile? {
        guard let id = selectedId else { return nil }
        return profiles.first { $0.id == id }
    }

    init(store: ProfileStoreProtocol) {
        self.store = store
        $searchText.combineLatest($tagFilter, $favoritesOnly, $recentOnly)
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)
    }

    func reload() {
        isLoading = true
        errorMessage = nil
        do {
            profiles = try store.fetchSearch(query: searchText, tagFilter: tagFilter, favoritesOnly: favoritesOnly, recentOnly: recentOnly)
            if selectedId != nil, !profiles.contains(where: { $0.id == selectedId }) {
                selectedId = profiles.first?.id
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func select(_ id: UUID?) {
        if selectedId != id {
            selectedId = id
        }
    }

    func toggleFavorite(_ profile: SSHProfile) {
        var p = profile
        p.isFavorite.toggle()
        try? store.save(p)
        reload()
    }

    func delete(_ profile: SSHProfile) {
        try? store.delete(id: profile.id)
        if selectedId == profile.id { selectedId = profiles.first(where: { $0.id != profile.id })?.id }
        reload()
    }
}
