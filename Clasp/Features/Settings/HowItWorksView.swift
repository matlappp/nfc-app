import SwiftUI

/// The three steps of Clasp. Shown in onboarding and in Settings.
struct HowItWorksList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HowItWorksRow(number: 1, title: "Pick your distractions", detail: "Choose the apps and websites Clasp locks.")
            HowItWorksRow(number: 2, title: "Tap to lock in", detail: "Hold your card near your iPhone. Those apps lock.")
            HowItWorksRow(number: 3, title: "Tap again to unlock", detail: "Keep the card somewhere you'd have to get up for.")
        }
    }
}

private struct HowItWorksRow: View {
    let number: Int
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @ScaledMetric private var badgeSize: CGFloat = 28

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Text(number, format: .number)
                .appText(.caption)
                .fontWeight(.semibold)
                .frame(width: badgeSize, height: badgeSize)
                .background(Color.fillSubtle, in: .circle)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .appText(.headline)
                Text(detail)
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The explainer sheet from Settings.
struct HowItWorksView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    HowItWorksList()
                    note(
                        "If you really need out",
                        "Emergency unlocks work without your card. You get \(AppConfig.emergencyReleasesPerMonth) each month."
                    )
                    note(
                        "Schedules",
                        "Schedules lock your apps on their own at the times you pick, even when Clasp is closed. Tap your card to unlock early."
                    )
                    note(
                        "Strict mode",
                        "Turn it on in Settings to stop apps from being deleted while you're locked in, Clasp included."
                    )
                    note(
                        "Your privacy",
                        "Apple's Screen Time keeps the apps you choose private, even from Clasp. Your sessions stay on this iPhone."
                    )
                }
                .padding(Spacing.l)
            }
            .foregroundStyle(Color.textPrimary)
            .claspPage()
            .claspTitle(Text("How Clasp works"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func note(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title)
            Text(text)
                .appText(.callout)
        }
    }
}

#Preview {
    HowItWorksView()
}
