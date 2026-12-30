import SwiftData
import SwiftUI

struct CardStep: View {
    let flow: OnboardingFlow
    @Environment(ClaspController.self) private var clasp
    @Query private var cards: [PairedCard]

    var body: some View {
        let isPaired = !cards.isEmpty
        OnboardingPage(
            title: isPaired ? Text("Card paired") : Text("Pair your Clasp card"),
            message: isPaired
                ? Text("This card now locks and unlocks your apps.")
                : Text("Hold the top of your iPhone near your card.")
        ) {
            ClaspCardArt(isPaired: isPaired, isPulsing: clasp.isScanning)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.m)
        } actions: {
            if isPaired {
                Button("Continue") { flow.next() }
                    .buttonStyle(.claspPrimary)
            } else {
                Button("Pair card") {
                    Task { await clasp.pairCard() }
                }
                .buttonStyle(.claspPrimary)
                .disabled(clasp.isScanning)
                .accessibilityIdentifier("onboarding.pairCard")
                Button("I don't have a card yet") {
                    #if DEBUG
                    clasp.setPracticeCard(true)
                    #else
                    flow.next()
                    #endif
                }
                .buttonStyle(.claspSecondary)
            }
        }
        .claspFeedback(.success, trigger: isPaired)
    }
}

struct RemindersStep: View {
    let flow: OnboardingFlow
    @AppStorage(AppStorageKey.reminderEnabled) private var reminderEnabled = false
    @AppStorage(AppStorageKey.reminderMinutes) private var reminderMinutes = AppDefaults.reminderMinutes
    @State private var isRequesting = false

    var body: some View {
        OnboardingPage(
            title: Text("Want a nudge each evening?"),
            message: Text("Clasp can remind you to put your phone away at \(reminderTime, format: .dateTime.hour().minute()). Change the time in Settings.")
        ) {
            StepSymbol(systemName: "bell")
        } actions: {
            Button("Remind me") {
                Task { await turnOn() }
            }
            .buttonStyle(.claspPrimary)
            .disabled(isRequesting)
            Button("Not now") { flow.next() }
                .buttonStyle(.claspSecondary)
        }
    }

    private var reminderTime: Date {
        Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now) ?? .now
    }

    private func turnOn() async {
        isRequesting = true
        if await ReminderService.requestPermission() {
            reminderEnabled = true
            await ReminderService.schedule(atMinute: reminderMinutes)
        }
        isRequesting = false
        flow.next()
    }
}

struct ReadyStep: View {
    let flow: OnboardingFlow
    let onFinish: (_ claspNow: Bool) -> Void
    @Environment(ClaspController.self) private var clasp
    @Query private var cards: [PairedCard]

    var body: some View {
        let canClaspNow = !cards.isEmpty && clasp.screenTime.isAuthorized && !flow.selection.isEmpty
        OnboardingPage(
            title: Text("You're set."),
            message: canClaspNow
                ? Text("Lock in now to try it. Your apps stay locked until you tap your card again.")
                : Text("Finish setting up from Home whenever you're ready.")
        ) {
            ClaspGlyph()
                .frame(width: 56, height: 56)
        } actions: {
            if canClaspNow {
                Button("Lock in now") { onFinish(true) }
                    .buttonStyle(.claspPrimary)
                    .accessibilityIdentifier("onboarding.claspNow")
                Button("Later") { onFinish(false) }
                    .buttonStyle(.claspSecondary)
            } else {
                Button("Start using Clasp") { onFinish(false) }
                    .buttonStyle(.claspPrimary)
                    .accessibilityIdentifier("onboarding.finish")
            }
        }
    }
}
