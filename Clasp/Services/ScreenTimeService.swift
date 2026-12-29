import Combine
import FamilyControls
import Foundation
import ManagedSettings
import Observation

/// Wraps Apple's Screen Time APIs: permission to manage apps, and the shields themselves.
@Observable
final class ScreenTimeService {
    private(set) var status: AuthorizationStatus
    /// True in previews and the debug demo (`-ClaspDemo`), where Screen Time can't be used.
    /// Access then counts as allowed, and a mode without apps can still lock in.
    let isSimulated: Bool

    @ObservationIgnored private let store = ManagedSettingsStore(named: .clasp)
    @ObservationIgnored private var statusUpdates: AnyCancellable?

    init(simulated: Bool = false) {
        isSimulated = simulated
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
        isSimulated || status == .approved || status == .approvedWithDataAccess
    }

    func refresh() {
        status = AuthorizationCenter.shared.authorizationStatus
    }

    /// Shows Apple's prompt asking to let Clasp manage apps on this iPhone.
    func requestAuthorization() async throws {
        defer { refresh() }
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
    }

    /// Shields everything in `selection` for a session started on Home. Shields stay on even if Clasp quits.
    func shield(_ selection: FamilyActivitySelection, preventAppRemoval: Bool) {
        guard !isSimulated else { return }
        Shields.apply(selection, to: store, preventAppRemoval: preventAppRemoval)
    }

    /// Lifts the shields from Home. Schedules keep their own.
    func removeShields() {
        guard !isSimulated else { return }
        store.clearAllSettings()
    }

    /// Shields a schedule's apps, in that schedule's own store.
    func lock(_ rule: ScheduleRule, preventAppRemoval: Bool) {
        guard !isSimulated else { return }
        Shields.lock(rule, preventAppRemoval: preventAppRemoval)
    }

    /// Lifts one schedule's shields.
    func unlockSchedule(_ id: UUID) {
        guard !isSimulated else { return }
        Shields.unlockSchedule(id)
    }
}
