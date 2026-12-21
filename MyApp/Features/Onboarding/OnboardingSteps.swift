import FamilyControls
import SwiftUI

struct WelcomeStep: View {
    let flow: OnboardingFlow

    var body: some View {
        OnboardingPage(
            title: Text("Less phone.\nMore life."),
            message: Text("Clasp shields the apps that pull you in. They stay shut until you tap your card again.")
        ) {
            ClaspGlyph()
                .frame(width: 56, height: 56)
        } content: {
            HowItWorksList()
                .padding(.top, Spacing.m)
        } actions: {
            Button("Get started") { flow.next() }
                .buttonStyle(.claspPrimary)
                .accessibilityIdentifier("onboarding.start")
        }
    }
}

struct GoalStep: View {
    @Bindable var flow: OnboardingFlow

    var body: some View {
        OnboardingPage(
            title: Text("How much time do you want back each day?"),
            message: Text("Clasp tracks it for you. Change it any time in Settings.")
        ) {
            StepSymbol(systemName: "hourglass")
        } content: {
            VStack(spacing: Spacing.s) {
                ForEach(AppDefaults.goalOptions, id: \.self) { minutes in
                    ChoiceRow(
                        title: DurationFormat.short(TimeInterval(minutes * 60)),
                        spokenTitle: DurationFormat.spoken(TimeInterval(minutes * 60)),
                        isSelected: flow.goalMinutes == minutes
                    ) {
                        flow.goalMinutes = minutes
                    }
                }
            }
        } actions: {
            Button("Continue") { flow.next() }
                .buttonStyle(.claspPrimary)
        }
        .claspFeedback(.selection, trigger: flow.goalMinutes)
    }
}

struct ScreenTimeStep: View {
    let flow: OnboardingFlow
    @Environment(ClaspController.self) private var clasp
    @State private var isRequesting = false
    @State private var wasDeclined = false

    var body: some View {
        let isAuthorized = clasp.screenTime.isAuthorized
        let primaryTitle: LocalizedStringKey = isAuthorized ? "Continue" : "Allow access"
        OnboardingPage(
            title: Text("Allow Screen Time access"),
            message: Text("Clasp uses Screen Time to shield the apps you choose. Apple keeps your choices private, even from Clasp.")
        ) {
            StepSymbol(systemName: "checkmark.shield")
        } content: {
            if wasDeclined && !isAuthorized {
                Text("Access is off. You can turn it on later in Settings.")
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
            }
        } actions: {
            Button(primaryTitle) {
                Task { await allow() }
            }
            .buttonStyle(.claspPrimary)
            .disabled(isRequesting)
            if !isAuthorized {
                Button("Not now") { flow.go(to: .card) }
                    .buttonStyle(.claspSecondary)
            }
        }
    }

    private func allow() async {
        guard !clasp.screenTime.isAuthorized else {
            flow.next()
            return
        }
        isRequesting = true
        let allowed = await clasp.requestScreenTimeAccess()
        isRequesting = false
        if allowed {
            flow.next()
        } else {
            wasDeclined = true
        }
    }
}

struct AppsStep: View {
    @Bindable var flow: OnboardingFlow
    @Environment(ClaspController.self) private var clasp
    @State private var showsPicker = false

    var body: some View {
        OnboardingPage(
            title: Text("What pulls you in?"),
            message: Text("Choose the apps, categories and websites to shield. Social and games are a good place to start.")
        ) {
            StepSymbol(systemName: "square.grid.2x2")
        } content: {
            if !flow.selection.isEmpty {
                Panel {
                    HStack {
                        Text(flow.selection.summary)
                            .appText(.headline)
                        Spacer()
                        Image(systemName: "checkmark")
                    }
                }
            }
        } actions: {
            if flow.selection.isEmpty {
                Button("Choose apps") { showsPicker = true }
                    .buttonStyle(.claspPrimary)
                    .disabled(!clasp.screenTime.isAuthorized)
                Button("Skip for now") { flow.next() }
                    .buttonStyle(.claspSecondary)
            } else {
                Button("Continue") { flow.next() }
                    .buttonStyle(.claspPrimary)
                Button("Change apps") { showsPicker = true }
                    .buttonStyle(.claspSecondary)
            }
        }
        .familyActivityPicker(isPresented: $showsPicker, selection: $flow.selection)
    }
}
