import SwiftData
import SwiftUI

/// The ring. Tap it, hold your card near your iPhone, and your apps are shielded.
struct HomeView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.modelContext) private var context
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @Query private var cards: [PairedCard]
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    @AppStorage(AppStorageKey.dailyGoalMinutes) private var goalMinutes = AppDefaults.dailyGoalMinutes
    @State private var showsEmergencyConfirmation = false
    @State private var editingMode: BlockMode?

    var body: some View {
        let state = state
        VStack(spacing: 0) {
            header
            Spacer(minLength: Spacing.l)
            ring(state)
            status(state)
                .padding(.top, Spacing.l)
            Spacer(minLength: Spacing.l)
            footer(state)
                .frame(minHeight: 56)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.m)
        .confirmationDialog("Release without your card?", isPresented: $showsEmergencyConfirmation, titleVisibility: .visible) {
            Button("Use an emergency release", role: .destructive) {
                clasp.emergencyRelease()
            }
        } message: {
            Text("You have \(clasp.emergencyReleasesLeft) of \(AppConfig.emergencyReleasesPerMonth) left this month.")
        }
        .sheet(item: $editingMode) { mode in
            NavigationStack {
                ModeEditorView(mode: mode, showsDoneButton: true)
            }
        }
    }

    // MARK: - Sections

    private var header: some View {
        HStack {
            Wordmark()
            Spacer()
            Text(Date.now, format: .dateTime.weekday(.wide).month().day())
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.top, Spacing.s)
    }

    private func ring(_ state: HomeState) -> some View {
        Button(action: performPrimaryAction) {
            ClaspRing(isClasped: state == .clasped) {
                ringLabel(state)
            }
            .frame(maxWidth: 300)
            .contentShape(.circle)
        }
        .buttonStyle(RingButtonStyle())
        .disabled(clasp.isScanning)
        .accessibilityLabel(state.actionTitle)
        .accessibilityValue(clasp.activeSession.map { Text("Clasped for \($0.startedAt, style: .relative)") } ?? Text(verbatim: ""))
        .accessibilityHint(state.actionHint)
        .accessibilityIdentifier("home.ring")
    }

    @ViewBuilder
    private func ringLabel(_ state: HomeState) -> some View {
        if state == .clasped, let session = clasp.activeSession {
            VStack(spacing: Spacing.s) {
                RingTimer(since: session.startedAt)
                Text("Clasped")
                    .appText(.label)
            }
        } else {
            VStack(spacing: Spacing.s) {
                state.actionTitle
                    .appText(.display)
                state.detail
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func status(_ state: HomeState) -> some View {
        Group {
            if let session = clasp.activeSession {
                Text("\(session.modeName) · since \(session.startedAt, format: .dateTime.hour().minute())")
            } else if state == .needsCard {
                Link("Get a Clasp card", destination: AppConfig.shopURL)
                    .underline()
            } else {
                Text("\(DurationFormat.short(todaySeconds)) today · goal \(DurationFormat.short(goalSeconds))")
                    .accessibilityLabel(Text("\(DurationFormat.spoken(todaySeconds)) today, goal \(DurationFormat.spoken(goalSeconds))"))
            }
        }
        .appText(.caption)
        .foregroundStyle(Color.textSecondary)
        .contentTransition(.opacity)
    }

    @ViewBuilder
    private func footer(_ state: HomeState) -> some View {
        if state == .clasped {
            Button {
                showsEmergencyConfirmation = true
            } label: {
                Text("Emergency release · \(clasp.emergencyReleasesLeft) left")
            }
            .buttonStyle(.claspSecondary)
            .disabled(clasp.emergencyReleasesLeft == 0)
            .accessibilityIdentifier("home.emergencyRelease")
        } else if let currentMode, state == .ready || state == .needsApps {
            ModeMenu(
                modes: modes,
                current: currentMode,
                onSelect: { selectedModeID = $0.id.uuidString },
                onEdit: { editingMode = $0 },
                onNew: { editingMode = addMode() }
            )
        }
    }

    // MARK: - State

    private var currentMode: BlockMode? {
        modes.first { $0.id.uuidString == selectedModeID } ?? modes.first
    }

    private var state: HomeState {
        if clasp.isClasped { return .clasped }
        if !clasp.screenTime.isAuthorized { return .needsScreenTime }
        if cards.isEmpty { return .needsCard }
        if currentMode?.selection.isEmpty ?? true { return .needsApps }
        return .ready
    }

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
        case .clasped:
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

/// What the ring offers right now, from first launch to clasped.
enum HomeState {
    case needsScreenTime, needsCard, needsApps, ready, clasped

    var actionTitle: Text {
        switch self {
        case .needsScreenTime: Text("Allow access")
        case .needsCard: Text("Pair card")
        case .needsApps: Text("Choose apps")
        case .ready: Text("Clasp")
        case .clasped: Text("Release")
        }
    }

    var detail: Text {
        switch self {
        case .needsScreenTime: Text("Clasp needs Screen Time to shield apps")
        case .needsCard: Text("Your card clasps and releases")
        case .needsApps: Text("Pick what this mode shields")
        case .ready: Text("Tap, then hold your card near")
        case .clasped: Text("Hold your card near to release")
        }
    }

    var actionHint: Text {
        switch self {
        case .needsScreenTime: Text("Shows Apple's Screen Time prompt.")
        case .needsCard: Text("Scans a card to pair it.")
        case .needsApps: Text("Opens the mode so you can choose apps.")
        case .ready: Text("Scans your card, then shields your apps.")
        case .clasped: Text("Scans your card, then unlocks your apps.")
        }
    }
}

/// Time since clasping, counting up every second.
private struct RingTimer: View {
    let since: Date
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 52

    var body: some View {
        Text(since, style: .timer)
            .font(.system(size: min(size, 76), weight: .light).monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

#Preview("Ready") {
    HomeView()
        .previewEnvironment()
}

#Preview("Clasped") {
    HomeView()
        .previewEnvironment(clasped: true)
}

#Preview("First launch") {
    HomeView()
        .previewEnvironment(empty: true)
}
