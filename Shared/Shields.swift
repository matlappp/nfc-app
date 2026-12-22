import FamilyControls
import Foundation
import ManagedSettings

extension ManagedSettingsStore.Name {
    /// Shields from locking in with a card on Home.
    nonisolated static let clasp = Self("clasp")

    /// Shields from one schedule. Each schedule has its own store, so schedules start and end independently.
    nonisolated static func schedule(_ id: UUID) -> Self {
        Self("schedule-\(id.uuidString)")
    }
}

/// Applies and lifts shields. Shields stay on after Clasp quits, until something clears them.
nonisolated enum Shields {
    static func apply(_ selection: FamilyActivitySelection, to store: ManagedSettingsStore, preventAppRemoval: Bool) {
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        store.shield.webDomainCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.application.denyAppRemoval = preventAppRemoval ? true : nil
    }

    static func lock(_ rule: ScheduleRule, preventAppRemoval: Bool) {
        apply(
            FamilyActivitySelection(data: rule.selectionData),
            to: ManagedSettingsStore(named: .schedule(rule.id)),
            preventAppRemoval: preventAppRemoval
        )
    }

    static func unlockSchedule(_ id: UUID) {
        ManagedSettingsStore(named: .schedule(id)).clearAllSettings()
    }
}

extension FamilyActivitySelection {
    /// Decodes a selection saved with `data`. Bad data gives an empty selection.
    nonisolated init(data: Data) {
        self = (try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)) ?? FamilyActivitySelection()
    }

    /// The selection as JSON, for saving. Apple keeps the actual apps private: the data holds opaque tokens.
    nonisolated var data: Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }
}
