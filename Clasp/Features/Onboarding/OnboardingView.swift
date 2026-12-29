import SwiftData
import SwiftUI

/// First launch: goal, Screen Time access, apps, card, reminder, then the first clasp.
struct OnboardingView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppStorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @AppStorage(AppStorageKey.dailyGoalMinutes) private var goalMinutes = AppDefaults.dailyGoalMinutes
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    @State private var flow = OnboardingFlow()

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                page
                    .id(flow.step)
                    .transition(transition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.4), value: flow.step)
    }

    private var header: some View {
        HStack(spacing: Spacing.m) {
            Button {
                flow.back()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .opacity(flow.canGoBack ? 1 : 0)
            .disabled(!flow.canGoBack)
            .accessibilityLabel("Back")

            ProgressView(value: flow.progress)
                .tint(Color.actionPrimary)
                .accessibilityLabel("Setup progress")
                .padding(.trailing, Spacing.m)
        }
        .padding(.horizontal, Spacing.s)
        .padding(.top, Spacing.xs)
    }

    @ViewBuilder
    private var page: some View {
        switch flow.step {
        case .welcome: WelcomeStep(flow: flow)
        case .goal: GoalStep(flow: flow)
        case .screenTime: ScreenTimeStep(flow: flow)
        case .apps: AppsStep(flow: flow)
        case .card: CardStep(flow: flow)
        case .reminders: RemindersStep(flow: flow)
        case .ready: ReadyStep(flow: flow, onFinish: finish)
        }
    }

    /// The new page drifts in from the side it comes from; the old one just fades.
    /// The removal can't depend on direction: SwiftUI removes a view with the
    /// transition from its last render, which still holds the previous direction.
    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(x: flow.isMovingForward ? 40 : -40).combined(with: .opacity),
            removal: .opacity
        )
    }

    /// Saves what was picked as the first mode, then shows Home. Clasps right away when asked.
    private func finish(claspNow: Bool) {
        goalMinutes = flow.goalMinutes
        let mode = BlockMode(name: String(localized: "Focus"), symbol: "circle", selection: flow.selection)
        context.insert(mode)
        try? context.save()
        selectedModeID = mode.id.uuidString
        hasCompletedOnboarding = true
        if claspNow {
            Task { await clasp.clasp(with: mode) }
        }
    }
}

#Preview {
    OnboardingView()
        .previewEnvironment(empty: true)
}
