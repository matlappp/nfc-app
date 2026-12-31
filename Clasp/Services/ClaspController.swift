import DeviceActivity
import FamilyControls
import Foundation
import Observation
import SwiftData

/// What a lock-in from the friends hub is for, beyond the mode: a group you start, or one you join.
struct LockInContext: Equatable {
    var title: String?
    var category: SessionCategory?
    var joinedFriendName: String?
    var groupID: UUID?
    var groupName: String?
    /// True only for a room started before groups existed.
    var isRoom = false
}

/// Locks in and unlocks. Checks the card, applies shields, runs schedules and records each session.
///
/// Sessions come two ways: from the card on Home (`activeSession`), and from schedules
/// (`scheduledSessions`), which the ClaspSchedule extension starts and ends while Clasp is closed.
@Observable
final class ClaspController {
    let screenTime: ScreenTimeService

    /// The session started with the card on Home, or nil.
    private(set) var activeSession: FocusSession?
    /// Sessions that schedules are running now.
    private(set) var scheduledSessions: [FocusSession] = []
    /// True while the card scan sheet is up.
    private(set) var isScanning = false
    private(set) var emergencyReleasesLeft = AppConfig.emergencyReleasesPerMonth
    /// Why schedules can't run, for the Schedules screen. Nil when they're fine.
    private(set) var scheduleProblem: ClaspError?
    /// A problem to show the person, as an alert over the screen on top (`claspErrorAlert()`).
    var presentedError: ClaspError?
    /// The screens that can present that alert, the one on top last.
    var alertHosts: [UUID] = []
    /// A session that just ended, to describe and post. RootView presents it as a sheet.
    var sessionToReview: FocusSession?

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

    /// True while a session started on Home is running.
    var isClasped: Bool { activeSession != nil }

    /// True while anything is locked, from Home or a schedule.
    var isLockedIn: Bool { activeSession != nil || !scheduledSessions.isEmpty }

    // MARK: - Lock in and unlock

    /// Scans a paired card, then shields the mode's apps. Pass a context to lock in with a group.
    /// Returns true when the apps locked.
    @discardableResult
    func clasp(with mode: BlockMode, for lockIn: LockInContext? = nil) async -> Bool {
        guard !isClasped, !isScanning else { return false }
        do {
            // Practice mode can start a session before Screen Time or a real card exists.
            // Shields still apply when both are ready, so a practice lock can be a real one.
            if !isPracticing {
                guard screenTime.isAuthorized else { throw ClaspError.screenTimeNotAllowed }
                guard !mode.selection.isEmpty || screenTime.isSimulated else { throw ClaspError.noAppsChosen }
            }
            #if DEBUG
            if isPracticing { ensurePracticeCard() }
            #endif
            let cards = pairedCardIDs()
            guard !cards.isEmpty else { throw ClaspError.noCardPaired }

            try await scanCard(for: .clasp, accepting: cards)

            if screenTime.isAuthorized, !mode.selection.isEmpty {
                screenTime.shield(mode.selection, preventAppRemoval: isStrict)
            }
            let session = FocusSession(
                modeID: mode.id,
                modeName: mode.name,
                category: lockIn?.category,
                title: lockIn?.title,
                joinedFriendName: lockIn?.joinedFriendName,
                isRoom: lockIn?.isRoom,
                groupID: lockIn?.groupID,
                groupName: lockIn?.groupName
            )
            context.insert(session)
            save()
            activeSession = session
            return true
        } catch {
            present(error)
            return false
        }
    }

    /// Scans a card, then unlocks the session on Home, or else the schedule that's running.
    func release() async {
        guard let session = activeSession ?? scheduledSessions.first else { return }
        await unlock(session)
    }

    /// Scans a card, then unlocks `session`. A schedule stays unlocked until its next run.
    func unlock(_ session: FocusSession) async {
        guard session.isActive, !isScanning else { return }
        do {
            // The UI keeps the last card while locked. If none is paired anyway, any Clasp card unlocks.
            let cards = pairedCardIDs()
            try await scanCard(for: .release, accepting: cards.isEmpty ? nil : cards)
            end(session, emergency: false)
        } catch {
            present(error)
        }
    }

    /// Unlocks without a card. Limited each month.
    func emergencyUnlock(_ session: FocusSession) {
        guard session.isActive else { return }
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

    #if DEBUG
    /// True when scans stand in for a card that isn't here yet. Release builds leave this false.
    var isPracticing: Bool {
        defaults.bool(forKey: AppStorageKey.practiceCard)
    }

    /// Turns practice on or off. Off is refused while locked in, so a practice lock can still be unlocked.
    /// Returns false when the change was refused.
    @discardableResult
    func setPracticeCard(_ enabled: Bool) -> Bool {
        if !enabled, isLockedIn { return false }
        defaults.set(enabled, forKey: AppStorageKey.practiceCard)
        if enabled {
            ensurePracticeCard()
        } else {
            removePracticeCard()
        }
        return true
    }
    #else
    var isPracticing: Bool { false }
    #endif

    /// While locked in, the last card can't be removed: it's the way back in.
    func canRemove(_ card: PairedCard) -> Bool {
        !isLockedIn || pairedCardIDs().count > 1
    }

    func remove(_ card: PairedCard) {
        guard canRemove(card) else { return }
        context.delete(card)
        save()
    }

    // MARK: - Schedules

    func addSchedule(_ schedule: FocusSchedule) {
        context.insert(schedule)
        schedulesDidChange()
    }

    /// Call after editing a schedule. Saves it and passes it on to iOS and the extension.
    func schedulesDidChange() {
        save()
        syncSchedules()
    }

    /// A schedule that's locking now can't be changed, turned off or deleted. That would be a way around it.
    func canEdit(_ schedule: FocusSchedule) -> Bool {
        !schedule.isLocking()
    }

    func setEnabled(_ isEnabled: Bool, for schedule: FocusSchedule) {
        guard canEdit(schedule) else { return }
        schedule.isEnabled = isEnabled
        schedulesDidChange()
    }

    func delete(_ schedule: FocusSchedule) {
        guard canEdit(schedule) else { return }
        screenTime.unlockSchedule(schedule.id)
        context.delete(schedule)
        schedulesDidChange()
    }

    /// The schedule a scheduled session belongs to, if it still exists.
    func schedule(for session: FocusSession) -> FocusSchedule? {
        guard let id = session.scheduleID else { return nil }
        return fetch(FetchDescriptor<FocusSchedule>(predicate: #Predicate { $0.id == id })).first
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
        if screenTime.isAuthorized {
            syncSchedules()
        }
        return screenTime.isAuthorized
    }

    // MARK: - Upkeep

    /// Syncs with saved state. Call at launch and whenever the app comes back to the foreground.
    func refresh() {
        screenTime.refresh()
        activeSession = fetch(FetchDescriptor<FocusSession>(predicate: #Predicate {
            $0.endedAt == nil && $0.scheduleID == nil
        })).first
        if let activeSession {
            // Shields outlive the app. Re-apply them so settings changed since, like strict mode, take effect.
            if screenTime.isAuthorized, let mode = mode(withID: activeSession.modeID) {
                screenTime.shield(mode.selection, preventAppRemoval: isStrict)
            }
        } else {
            screenTime.removeShields()
        }
        syncSchedules()
        emergencyReleasesLeft = countEmergencyReleasesLeft()
    }

    /// Deletes sessions, cards, modes, schedules, challenges, groups and preferences. Not available while locked in.
    func eraseAllData() {
        guard !isLockedIn else { return }
        screenTime.removeShields()
        for schedule in fetch(FetchDescriptor<FocusSchedule>()) {
            screenTime.unlockSchedule(schedule.id)
        }
        if !screenTime.isSimulated {
            ScheduleMonitoring.stopAll()
            ScheduleStorage.removeAll()
        }
        do {
            try context.delete(model: FocusSession.self)
            try context.delete(model: PairedCard.self)
            try context.delete(model: BlockMode.self)
            try context.delete(model: FocusSchedule.self)
            try context.delete(model: FocusChallenge.self)
            try context.delete(model: FocusGroup.self)
        } catch {
            assertionFailure("Couldn't erase data: \(error)")
        }
        save()
        ReminderService.cancel()
        AppStorageKey.all.forEach(defaults.removeObject(forKey:))
        refresh()
    }

    // MARK: - Private: sessions

    private var isStrict: Bool {
        defaults.bool(forKey: AppStorageKey.strictMode)
    }

    @discardableResult
    private func scanCard(for purpose: CardScanPurpose, accepting accepted: Set<String>?) async throws -> String {
        isScanning = true
        defer { isScanning = false }
        #if DEBUG
        if isPracticing {
            return try await SimulatedCardReader().scan(for: purpose, accepting: accepted)
        }
        #endif
        return try await cardReader.scan(for: purpose, accepting: accepted)
    }

    #if DEBUG
    private func ensurePracticeCard() {
        let cardID = SimulatedCardReader.cardID
        let existing = fetch(FetchDescriptor<PairedCard>(predicate: #Predicate { $0.cardID == cardID }))
        guard existing.isEmpty else { return }
        context.insert(PairedCard(cardID: cardID, name: String(localized: "Practice card")))
        save()
    }

    private func removePracticeCard() {
        let cardID = SimulatedCardReader.cardID
        for card in fetch(FetchDescriptor<PairedCard>(predicate: #Predicate { $0.cardID == cardID })) {
            context.delete(card)
        }
        save()
    }
    #endif

    private func end(_ session: FocusSession, emergency: Bool, now: Date = .now) {
        if let schedule = schedule(for: session) {
            // Unlocked for the rest of this run. The next run locks as usual.
            schedule.skippedUntil = schedule.window.occurrence(containing: now, calendar: .current)?.end ?? now
        }
        if let scheduleID = session.scheduleID {
            screenTime.unlockSchedule(scheduleID)
        } else {
            screenTime.removeShields()
        }
        session.endedAt = now
        session.endedWithEmergency = emergency
        save()
        if session.isScheduled {
            // Shares the skip with the extension, so it doesn't lock again at midnight.
            syncSchedules(now: now)
        } else {
            activeSession = nil
        }
        emergencyReleasesLeft = countEmergencyReleasesLeft()
        sessionToReview = session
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

    // MARK: - Private: schedules

    /// Hands the enabled schedules to iOS and the extension, and notes whether iOS took them.
    private func updateMonitoring(_ schedules: [FocusSchedule]) {
        let rules = schedules.filter { $0.isEnabled && $0.window.isValid }.map(\.rule)
        do {
            try ScheduleMonitoring.update(ScheduleSnapshot(rules: rules, preventAppRemoval: isStrict))
            scheduleProblem = nil
        } catch DeviceActivityCenter.MonitoringError.excessiveActivities {
            scheduleProblem = .tooManySchedules
        } catch DeviceActivityCenter.MonitoringError.unauthorized {
            // Schedules shows its own prompt for Screen Time access.
            scheduleProblem = nil
        } catch {
            scheduleProblem = .schedulesNotRunning
        }
    }

    /// Shares schedules with iOS and the extension, records what the extension logged, then makes
    /// shields and sessions match the clock. Matching the clock covers whatever the extension
    /// missed: a phone that was off at a start or end, or the simulator, where it never runs.
    private func syncSchedules(now: Date = .now) {
        let schedules = fetch(FetchDescriptor<FocusSchedule>())
        let schedulesByID = Dictionary(schedules.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Previews and the demo keep away from the real schedules in iOS and the App Group.
        if !screenTime.isSimulated {
            record(ScheduleStorage.takeEvents(), schedules: schedulesByID)
            updateMonitoring(schedules)
        }

        var open = openScheduledSessions()
        for schedule in schedules {
            if schedule.isLocking(at: now) {
                // Without access, leave things be: the status loads late at launch.
                guard screenTime.isAuthorized else { continue }
                screenTime.lock(schedule.rule, preventAppRemoval: isStrict)
                if let session = open[schedule.id], closeIfFinished(session, schedule: schedule, before: now) {
                    open[schedule.id] = nil
                }
                if open[schedule.id] == nil {
                    open[schedule.id] = startScheduledSession(for: schedule, at: now)
                }
            } else {
                screenTime.unlockSchedule(schedule.id)
                if let session = open[schedule.id] {
                    session.endedAt = runEnd(of: session, schedule: schedule, notAfter: now)
                    open[schedule.id] = nil
                }
            }
        }
        // Sessions whose schedule was deleted.
        for (id, session) in open where schedulesByID[id] == nil {
            session.endedAt = now
            open[id] = nil
        }
        save()
        scheduledSessions = open.values.sorted { $0.startedAt < $1.startedAt }
    }

    /// Turns the extension's log into sessions, so scheduled time counts in Stats.
    private func record(_ events: [ScheduleEvent], schedules: [UUID: FocusSchedule]) {
        guard !events.isEmpty else { return }
        var open = openScheduledSessions()
        for event in events {
            let schedule = schedules[event.scheduleID]
            switch event.kind {
            case .started:
                if let session = open[event.scheduleID], closeIfFinished(session, schedule: schedule, before: event.date) {
                    open[event.scheduleID] = nil
                }
                guard open[event.scheduleID] == nil else { continue }
                let session = FocusSession(
                    startedAt: event.date,
                    modeName: event.name ?? schedule?.name ?? String(localized: "Schedule"),
                    scheduleID: event.scheduleID,
                    category: SessionCategory(stored: event.categoryRawValue)
                )
                context.insert(session)
                open[event.scheduleID] = session
            case .ended:
                guard let session = open[event.scheduleID] else { continue }
                session.endedAt = max(session.startedAt, event.date)
                open[event.scheduleID] = nil
            }
        }
        save()
    }

    /// Ends a session left open from an earlier run, at that run's end. Returns true when it ended it.
    private func closeIfFinished(_ session: FocusSession, schedule: FocusSchedule?, before date: Date) -> Bool {
        let end = runEnd(of: session, schedule: schedule, notAfter: date)
        guard end < date else { return false }
        session.endedAt = end
        return true
    }

    /// When the run a session belongs to ends, capped at `limit`.
    private func runEnd(of session: FocusSession, schedule: FocusSchedule?, notAfter limit: Date) -> Date {
        let end = schedule?.window.occurrence(containing: session.startedAt, calendar: .current)?.end ?? limit
        return max(session.startedAt, min(end, limit))
    }

    private func startScheduledSession(for schedule: FocusSchedule, at date: Date) -> FocusSession {
        let session = FocusSession(
            startedAt: date,
            modeName: schedule.name,
            scheduleID: schedule.id,
            category: schedule.category
        )
        context.insert(session)
        return session
    }

    /// Open scheduled sessions by schedule. Closes any extra open session for the same schedule.
    private func openScheduledSessions() -> [UUID: FocusSession] {
        let sessions = fetch(FetchDescriptor<FocusSession>(
            predicate: #Predicate { $0.endedAt == nil && $0.scheduleID != nil },
            sortBy: [SortDescriptor(\.startedAt)]
        ))
        var open: [UUID: FocusSession] = [:]
        for session in sessions {
            guard let id = session.scheduleID else { continue }
            if let earlier = open[id] {
                earlier.endedAt = session.startedAt
            }
            open[id] = session
        }
        return open
    }

    // MARK: - Private: storage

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
