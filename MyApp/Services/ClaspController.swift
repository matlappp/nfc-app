import FamilyControls
import Foundation
import Observation
import SwiftData

/// Clasps and releases. Checks the card, applies shields and records each session.
@Observable
final class ClaspController {
    let screenTime: ScreenTimeService

    /// The session in progress, or nil when nothing is shielded.
    private(set) var activeSession: FocusSession?
    /// True while the card scan sheet is up.
    private(set) var isScanning = false
    private(set) var emergencyReleasesLeft = AppConfig.emergencyReleasesPerMonth
    /// A problem to show the person. RootView presents it as an alert.
    var presentedError: ClaspError?

    @ObservationIgnored private let cardReader: any CardReading
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let defaults: UserDefaults

    init(
        context: ModelContext,
        screenTime: ScreenTimeService = ScreenTimeService(),
        cardReader: (any CardReading)? = nil,
        defaults: UserDefaults = .standard
    ) {
        self.context = context
        self.screenTime = screenTime
        self.cardReader = cardReader ?? CardReaders.makeDefault()
        self.defaults = defaults
        refresh()
    }

    var isClasped: Bool { activeSession != nil }

    // MARK: - Clasp and release

    /// Scans a paired card, then shields the mode's apps.
    func clasp(with mode: BlockMode) async {
        guard !isClasped, !isScanning else { return }
        do {
            guard screenTime.isAuthorized else { throw ClaspError.screenTimeNotAllowed }
            let selection = mode.selection
            guard !selection.isEmpty else { throw ClaspError.noAppsChosen }
            let cards = pairedCardIDs()
            guard !cards.isEmpty else { throw ClaspError.noCardPaired }

            try await scanCard(for: .clasp, accepting: cards)

            screenTime.shield(selection, preventAppRemoval: isStrict)
            let session = FocusSession(modeID: mode.id, modeName: mode.name)
            context.insert(session)
            save()
            activeSession = session
        } catch {
            present(error)
        }
    }

    /// Scans a paired card, then lifts the shields.
    func release() async {
        guard let session = activeSession, !isScanning else { return }
        do {
            // The UI keeps the last card while clasped. If none is paired anyway, any Clasp card releases.
            let cards = pairedCardIDs()
            try await scanCard(for: .release, accepting: cards.isEmpty ? nil : cards)
            end(session, emergency: false)
        } catch {
            present(error)
        }
    }

    /// Lifts the shields without a card. Limited each month.
    func emergencyRelease() {
        guard let session = activeSession else { return }
        guard emergencyReleasesLeft > 0 else {
            presentedError = .noEmergencyReleasesLeft
            return
        }
        end(session, emergency: true)
    }

    // MARK: - Cards

    /// Scans a card and pairs it. Returns false when the scan is cancelled or fails.
    /// Pairing a card that's already paired succeeds without adding it twice.
    @discardableResult
    func pairCard() async -> Bool {
        guard !isScanning else { return false }
        do {
            let cardID = try await scanCard(for: .pair, accepting: nil)
            let existing = fetch(FetchDescriptor<PairedCard>(predicate: #Predicate { $0.cardID == cardID }))
            guard existing.isEmpty else { return true }

            let count = (try? context.fetchCount(FetchDescriptor<PairedCard>())) ?? 0
            let name = count == 0 ? String(localized: "Clasp card") : String(localized: "Clasp card \(count + 1)")
            context.insert(PairedCard(cardID: cardID, name: name))
            save()
            return true
        } catch {
            present(error)
            return false
        }
    }

    /// While clasped, the last card can't be removed: it's the way back in.
    func canRemove(_ card: PairedCard) -> Bool {
        !isClasped || pairedCardIDs().count > 1
    }

    func remove(_ card: PairedCard) {
        guard canRemove(card) else { return }
        context.delete(card)
        save()
    }

    // MARK: - Screen Time

    /// Shows Apple's Screen Time prompt. Returns true when access is allowed.
    @discardableResult
    func requestScreenTimeAccess() async -> Bool {
        do {
            try await screenTime.requestAuthorization()
        } catch let error as FamilyControlsError {
            if case .authorizationCanceled = error { return screenTime.isAuthorized }
            presentedError = .screenTimeNotAllowed
        } catch {
            presentedError = .screenTimeNotAllowed
        }
        return screenTime.isAuthorized
    }

    // MARK: - Upkeep

    /// Syncs with saved state. Call at launch and whenever the app comes back to the foreground.
    func refresh() {
        screenTime.refresh()
        activeSession = fetch(FetchDescriptor<FocusSession>(predicate: #Predicate { $0.endedAt == nil })).first
        if let activeSession {
            // Shields outlive the app. Re-apply them so settings changed since, like strict mode, take effect.
            if screenTime.isAuthorized, let mode = mode(withID: activeSession.modeID) {
                screenTime.shield(mode.selection, preventAppRemoval: isStrict)
            }
        } else {
            screenTime.removeShields()
        }
        emergencyReleasesLeft = countEmergencyReleasesLeft()
    }

    /// Deletes sessions, cards, modes and preferences. Not available while clasped.
    func eraseAllData() {
        guard !isClasped else { return }
        screenTime.removeShields()
        do {
            try context.delete(model: FocusSession.self)
            try context.delete(model: PairedCard.self)
            try context.delete(model: BlockMode.self)
        } catch {
            assertionFailure("Couldn't erase data: \(error)")
        }
        save()
        ReminderService.cancel()
        AppStorageKey.all.forEach(defaults.removeObject(forKey:))
        refresh()
    }

    // MARK: - Private

    private var isStrict: Bool {
        defaults.bool(forKey: AppStorageKey.strictMode)
    }

    @discardableResult
    private func scanCard(for purpose: CardScanPurpose, accepting accepted: Set<String>?) async throws -> String {
        isScanning = true
        defer { isScanning = false }
        return try await cardReader.scan(for: purpose, accepting: accepted)
    }

    private func end(_ session: FocusSession, emergency: Bool) {
        screenTime.removeShields()
        session.endedAt = .now
        session.endedWithEmergency = emergency
        save()
        activeSession = nil
        emergencyReleasesLeft = countEmergencyReleasesLeft()
    }

    private func present(_ error: any Error) {
        switch error {
        case is CancellationError:
            return
        case let error as ClaspError:
            if error.needsAlert { presentedError = error }
        default:
            presentedError = .scanFailed
        }
    }

    private func countEmergencyReleasesLeft(now: Date = .now) -> Int {
        let monthStart = Calendar.current.dateInterval(of: .month, for: now)?.start ?? now
        let used = fetch(FetchDescriptor<FocusSession>(predicate: #Predicate { $0.endedWithEmergency == true }))
            .filter { ($0.endedAt ?? .distantPast) >= monthStart }
            .count
        return max(0, AppConfig.emergencyReleasesPerMonth - used)
    }

    private func mode(withID id: UUID?) -> BlockMode? {
        guard let id else { return nil }
        return fetch(FetchDescriptor<BlockMode>(predicate: #Predicate { $0.id == id })).first
    }

    private func pairedCardIDs() -> Set<String> {
        Set(fetch(FetchDescriptor<PairedCard>()).map(\.cardID))
    }

    private func fetch<Model: PersistentModel>(_ descriptor: FetchDescriptor<Model>) -> [Model] {
        do {
            return try context.fetch(descriptor)
        } catch {
            assertionFailure("Fetch failed: \(error)")
            return []
        }
    }

    private func save() {
        do {
            try context.save()
        } catch {
            assertionFailure("Save failed: \(error)")
        }
    }
}
