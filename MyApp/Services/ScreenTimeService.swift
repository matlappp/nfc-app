import Combine
import FamilyControls
import Foundation
import ManagedSettings
import Observation

extension ManagedSettingsStore.Name {
    static let clasp = Self("clasp")
}

/// Wraps Apple's Screen Time APIs: permission to manage apps, and the shields themselves.
@Observable
final class ScreenTimeService {
    private(set) var status: AuthorizationStatus

    @ObservationIgnored private let store = ManagedSettingsStore(named: .clasp)
    @ObservationIgnored private var statusUpdates: AnyCancellable?

    init() {
        let center = AuthorizationCenter.shared
        status = center.authorizationStatus
        // The status can change outside Clasp, in Settings, and loads late at launch.
        statusUpdates = center.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                MainActor.assumeIsolated { self?.status = status }
            }
    }

    var isAuthorized: Bool {
        status == .approved || status == .approvedWithDataAccess
    }

    func refresh() {
        status = AuthorizationCenter.shared.authorizationStatus
    }

    /// Shows Apple's prompt asking to let Clasp manage apps on this iPhone.
    func requestAuthorization() async throws {
        defer { refresh() }
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
    }

    /// Shields everything in `selection`. Shields stay on even if Clasp quits.
    func shield(_ selection: FamilyActivitySelection, preventAppRemoval: Bool) {
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        store.shield.webDomainCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.application.denyAppRemoval = preventAppRemoval ? true : nil
    }

    func removeShields() {
        store.clearAllSettings()
    }
}
