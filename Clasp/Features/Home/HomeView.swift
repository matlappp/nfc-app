import SwiftData
import SwiftUI

/// The card, big. Tap Scan, hold your Clasp card near your iPhone, and your apps lock.
struct HomeView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.modelContext) private var context
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @Query private var cards: [PairedCard]
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]
    @Query(sort: \FocusSchedule.createdAt) private var schedules: [FocusSchedule]
    @Query(sort: \FocusChallenge.createdAt, order: .reverse) private var challenges: [FocusChallenge]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    @AppStorage(AppStorageKey.dailyGoalMinutes) private var goalMinutes = AppDefaults.dailyGoalMinutes
    @AppStorage(AppStorageKey.answeredInvites) private var answeredInvites = ""
    #if DEBUG
    @AppStorage(AppStorageKey.practiceCard) private var practiceCard = false
    #endif
    @State private var showsEmergencyConfirmation = false
    @State private var showsSettings = false
    @State private var showsChallenges = false
    @State private var editingMode: BlockMode?
    @State private var invites: [ChallengeInvite] = []
    private let social: any SocialService = SampleSocialService()

    var body: some View {
        let state = state
        VStack(spacing: 0) {
            header
            Spacer(minLength: Spacing.m)
            card(state)
            status(state)
                .padding(.top, Spacing.xl)
            challengeRow
                .padding(.top, Spacing.l)
            Spacer(minLength: Spacing.m)
            actions(state)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.s)
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .animation(.smooth, value: state)
        .confirmationDialog("Unlock without your card?", isPresented: $showsEmergencyConfirmation, titleVisibility: .visible) {
            Button("Use an emergency unlock", role: .destructive) {
                if let shownSession {
                    clasp.emergencyUnlock(shownSession)
                }
            }
        } message: {
            Text("You have \(clasp.emergencyReleasesLeft) of \(AppConfig.emergencyReleasesPerMonth) left this month.")
        }
        .sheet(item: $editingMode) { mode in
            NavigationStack {
                ModeEditorView(mode: mode, showsDoneButton: true)
            }
            .claspSheet()
        }
        .sheet(isPresented: $showsSettings) {
            SettingsView()
                .claspSheet()
        }
        .sheet(isPresented: $showsChallenges, onDismiss: { Task { await loadInvites() } }) {
            ChallengesView()
                .claspSheet()
        }
        .task { await loadInvites() }
    }

    // MARK: - Sections

    private var header: some View {
        HStack {
            Wordmark()
            Spacer()
            Button {
                showsSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, Spacing.xs)
    }

    private func card(_ state: HomeState) -> some View {
        Button(action: performPrimaryAction) {
            ClaspCard(
                isClosed: state.isLocked,
                symbol: state.isLocked ? "lock.fill" : "wave.3.right",
                isPulsing: clasp.isScanning
            ) {
                EmptyView()
            }
            .frame(maxWidth: 380)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(clasp.isScanning)
        .accessibilityLabel(state.buttonTitle)
        .accessibilityValue(cardAccessibilityValue(state))
        .accessibilityHint(state.actionHint)
        .accessibilityIdentifier("home.card")
    }

    /// The challenge in progress, or the newest one. Opens the challenge list.
    private var challengeRow: some View {
        Button {
            showsChallenges = true
        } label: {
            HStack(spacing: Spacing.s) {
                Image(systemName: "trophy")
                    .font(.body)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    challengeTitle
                        .appText(.callout)
                        .lineLimit(1)
                    challengeDetail
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: Spacing.s)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.s)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .cardSurface(cornerRadius: Radius.button)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.challenges")
    }

    private var challengeTitle: Text {
        if let featuredChallenge {
            return Text(featuredChallenge.title)
        }
        if let invite = pendingInvite {
            return Text("Invitation from \(invite.senderName)")
        }
        return Text("Start a challenge")
    }

    private var challengeDetail: Text {
        if let featuredChallenge {
            let progress = featuredChallenge.progress(from: sessions)
            return Text("\(DurationFormat.short(progress)) of \(DurationFormat.short(featuredChallenge.goalSeconds))")
        }
        if let pendingInvite {
            return Text(pendingInvite.title)
        }
        return Text("Set a locked-time goal with friends.")
    }

    /// Newest challenge that still has time left, otherwise the newest one.
    private var featuredChallenge: FocusChallenge? {
        challenges.first { $0.progress(from: sessions) < $0.goalSeconds } ?? challenges.first
    }

    /// The first invitation that hasn't been answered. Sample data until Clasp has accounts.
    private var pendingInvite: ChallengeInvite? {
        let answered = Set(answeredInvites.split(separator: ",").map(String.init))
        return invites.first { !answered.contains($0.id.uuidString) }
    }

    private func loadInvites() async {
        invites = (try? await social.challengeInvites()) ?? []
    }

    private func status(_ state: HomeState) -> some View {
        VStack(spacing: Spacing.xs) {
            state.title
                .appText(.title)
            detail(state)
                .appText(.callout)
                .foregroundStyle(Color.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func detail(_ state: HomeState) -> some View {
        switch state {
        case .lockedIn:
            #if DEBUG
            if practiceCard, !practiceShields {
                Text("Practice lock. Your apps stay available.")
            } else if let session = clasp.activeSession {
                lockedDetail(session)
            }
            #else
            if let session = clasp.activeSession {
                lockedDetail(session)
            }
            #endif
        case .scheduled:
            if let session = shownSession, let end = scheduledEnd {
                Text("\(session.modeName) schedule · until \(end, format: .dateTime.hour().minute())")
            }
        case .needsScreenTime:
            Text("Clasp needs Screen Time access to lock apps.")
        case .needsCard:
            Text("Your Clasp card locks and unlocks your apps.")
        case .needsApps:
            Text("Pick the apps \(currentMode?.name ?? String(localized: "Focus")) locks.")
        case .ready:
            #if DEBUG
            if practiceCard {
                Text("Tap Scan. It stands in for your card.")
            } else {
                Text("Tap Scan, then hold your card near your iPhone.")
            }
            #else
            Text("Tap Scan, then hold your card near your iPhone.")
            #endif
        }
    }

    private func lockedDetail(_ session: FocusSession) -> Text {
        if let friend = session.joinedFriendName {
            return Text("\(session.modeName) with \(friend) · since \(session.startedAt, format: .dateTime.hour().minute())")
        }
        return Text("\(session.modeName) · since \(session.startedAt, format: .dateTime.hour().minute())")
    }

    private func actions(_ state: HomeState) -> some View {
        VStack(spacing: Spacing.s) {
            if state == .ready || state == .needsApps, let currentMode {
                ModeMenu(
                    modes: modes,
                    current: currentMode,
                    onSelect: { selectedModeID = $0.id.uuidString },
                    onEdit: { editingMode = $0 },
                    onNew: { editingMode = addMode() }
                )
                .padding(.bottom, Spacing.s)
            }
            Button(action: performPrimaryAction) {
                Label {
                    state.buttonTitle
                } icon: {
                    Image(systemName: state.buttonSymbol)
                }
            }
            .buttonStyle(.claspPrimary)
            .disabled(clasp.isScanning)
            .accessibilityHint(state.actionHint)
            .accessibilityIdentifier("home.primary")

            #if DEBUG
            if !practiceCard, state == .needsScreenTime || state == .needsCard {
                Button("Try without a card") {
                    clasp.setPracticeCard(true)
                }
                .buttonStyle(.claspSecondary)
                .accessibilityIdentifier("home.practiceCard")
            }
            #endif

            footer(state)
                .frame(minHeight: 44)
        }
    }

    @ViewBuilder
    private func footer(_ state: HomeState) -> some View {
        switch state {
        case .lockedIn, .scheduled:
            Button {
                showsEmergencyConfirmation = true
            } label: {
                Text("Emergency unlock · \(clasp.emergencyReleasesLeft) left")
            }
            .buttonStyle(.claspSecondary)
            .disabled(clasp.emergencyReleasesLeft == 0)
            .accessibilityIdentifier("home.emergencyUnlock")
        case .needsCard:
            Link("Get a Clasp card", destination: AppConfig.shopURL)
                .appText(.callout)
                .underline()
                .foregroundStyle(Color.textSecondary)
        case .needsScreenTime, .needsApps, .ready:
            VStack(spacing: Spacing.xxs) {
                Text("\(DurationFormat.short(todaySeconds)) today · goal \(DurationFormat.short(goalSeconds))")
                    .accessibilityLabel(Text("\(DurationFormat.spoken(todaySeconds)) today, goal \(DurationFormat.spoken(goalSeconds))"))
                if let next = nextSchedule {
                    nextScheduleText(next)
                }
            }
            .appText(.caption)
            .foregroundStyle(Color.textSecondary)
        }
    }

    private func nextScheduleText(_ next: (schedule: FocusSchedule, start: Date)) -> Text {
        Calendar.current.isDateInToday(next.start)
            ? Text("Next: \(next.schedule.name) at \(next.start, format: .dateTime.hour().minute())")
            : Text("Next: \(next.schedule.name), \(next.start, format: .dateTime.weekday(.wide).hour().minute())")
    }

    private func cardAccessibilityValue(_ state: HomeState) -> Text {
        switch state {
        case .lockedIn:
            if let session = clasp.activeSession {
                return Text("Locked in since \(session.startedAt, format: .dateTime.hour().minute())")
            }
        case .scheduled:
            if let end = scheduledEnd {
                return Text("Locked until \(end, format: .dateTime.hour().minute())")
            }
        default:
            break
        }
        return Text(verbatim: "")
    }

    // MARK: - State

    private var currentMode: BlockMode? {
        modes.current(selectedID: selectedModeID)
    }

    private var state: HomeState {
        if clasp.isClasped { return .lockedIn }
        if !clasp.scheduledSessions.isEmpty { return .scheduled }
        #if DEBUG
        // Practice skips the card and Screen Time gates so rooms and lock-ins can be tried first.
        if practiceCard {
            return currentMode == nil ? .needsApps : .ready
        }
        #endif
        if !clasp.screenTime.isAuthorized { return .needsScreenTime }
        if cards.isEmpty { return .needsCard }
        if currentMode == nil { return .needsApps }
        if currentMode?.selection.isEmpty ?? true, !clasp.screenTime.isSimulated { return .needsApps }
        return .ready
    }

    /// The session the card shows: the one from Home first, else a schedule's.
    private var shownSession: FocusSession? {
        clasp.activeSession ?? clasp.scheduledSessions.first
    }

    /// When the schedule shown on the card ends.
    private var scheduledEnd: Date? {
        guard let id = clasp.scheduledSessions.first?.scheduleID,
              let schedule = schedules.first(where: { $0.id == id })
        else { return nil }
        return schedule.window.occurrence(containing: .now, calendar: .current)?.end
    }

    /// The soonest upcoming run of an enabled schedule.
    private var nextSchedule: (schedule: FocusSchedule, start: Date)? {
        let now = Date.now
        return schedules
            .filter(\.isEnabled)
            .compactMap { schedule in
                schedule.window.nextOccurrence(after: now, calendar: .current).map { (schedule: schedule, start: $0.start) }
            }
            .min { $0.start < $1.start }
    }

    #if DEBUG
    /// Shields are real only when Screen Time is allowed and the mode actually has apps.
    private var practiceShields: Bool {
        clasp.screenTime.isAuthorized && !(currentMode?.selection.isEmpty ?? true)
    }
    #endif

    private var goalSeconds: TimeInterval {
        TimeInterval(goalMinutes * 60)
    }

    private var todaySeconds: TimeInterval {
        let range = FocusStats.recentRange(days: 1, endingAt: .now, calendar: .current)
        return FocusStats.totalSeconds(of: sessions.map { $0.interval() }, in: range)
    }

    // MARK: - Actions

    private func performPrimaryAction() {
        switch state {
        case .lockedIn, .scheduled:
            Task { await clasp.release() }
        case .ready:
            guard let currentMode else { return }
            Task { await clasp.clasp(with: currentMode) }
        case .needsApps:
            editingMode = currentMode ?? addMode()
        case .needsCard:
            Task { await clasp.pairCard() }
        case .needsScreenTime:
            Task { await clasp.requestScreenTimeAccess() }
        }
    }

    private func addMode() -> BlockMode {
        let mode = BlockMode(name: modes.isEmpty ? String(localized: "Focus") : String(localized: "New mode"))
        context.insert(mode)
        selectedModeID = mode.id.uuidString
        return mode
    }
}

/// What Home offers right now, from first launch to locked in.
enum HomeState {
    case needsScreenTime, needsCard, needsApps, ready, lockedIn, scheduled

    var isLocked: Bool {
        self == .lockedIn || self == .scheduled
    }

    var title: Text {
        switch self {
        case .needsScreenTime: Text("Allow Screen Time")
        case .needsCard: Text("Pair your card")
        case .needsApps: Text("Choose apps to lock")
        case .ready: Text("Ready to lock in")
        case .lockedIn: Text("Locked in")
        case .scheduled: Text("Locked by a schedule")
        }
    }

    var buttonTitle: Text {
        switch self {
        case .needsScreenTime: Text("Allow access")
        case .needsCard: Text("Pair card")
        case .needsApps: Text("Choose apps")
        case .ready: Text("Scan to lock in")
        case .lockedIn: Text("Scan to unlock")
        case .scheduled: Text("Scan to unlock early")
        }
    }

    var buttonSymbol: String {
        switch self {
        case .needsScreenTime: "hourglass"
        case .needsCard, .ready, .lockedIn, .scheduled: "wave.3.right"
        case .needsApps: "square.grid.2x2"
        }
    }

    var actionHint: Text {
        switch self {
        case .needsScreenTime: Text("Shows Apple's Screen Time prompt.")
        case .needsCard: Text("Scans a card to pair it.")
        case .needsApps: Text("Opens the mode so you can choose apps.")
        case .ready: Text("Scans your card, then locks your apps.")
        case .lockedIn, .scheduled: Text("Scans your card, then unlocks your apps.")
        }
    }
}

#Preview("Ready") {
    HomeView()
        .previewEnvironment()
}

#Preview("Locked in") {
    HomeView()
        .previewEnvironment(clasped: true)
}

#Preview("First launch") {
    HomeView()
        .previewEnvironment(empty: true)
}
