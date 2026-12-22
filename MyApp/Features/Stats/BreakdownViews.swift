import SwiftUI

/// Locked time by category, as bars.
struct CategoryBreakdownView: View {
    let totals: [CategoryTotal]

    var body: some View {
        let largest = totals.first?.seconds ?? 0
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("By category")
            VStack(spacing: Spacing.m) {
                ForEach(totals) { total in
                    BarRow(
                        symbol: total.category?.symbol ?? "circle.dashed",
                        title: total.category.map { Text($0.title) } ?? Text("No category"),
                        seconds: total.seconds,
                        fraction: largest > 0 ? total.seconds / largest : 0
                    )
                }
            }
            .padding(Spacing.m)
            .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
        }
    }
}

/// What people wrote down after their sessions, by time spent.
struct TopActivitiesView: View {
    let activities: [ActivityTotal]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("What you worked on")
            VStack(spacing: 0) {
                ForEach(activities) { activity in
                    HStack(spacing: Spacing.m) {
                        Image(systemName: activity.category?.symbol ?? "circle.dashed")
                            .frame(width: 24)
                            .foregroundStyle(Color.textSecondary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text(activity.title)
                                .appText(.body)
                                .lineLimit(1)
                            Text("^[\(activity.sessionCount) session](inflect: true)")
                                .appText(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                        Spacer(minLength: Spacing.s)
                        Text(DurationFormat.short(activity.seconds))
                            .appText(.callout)
                            .monospacedDigit()
                            .accessibilityLabel(DurationFormat.spoken(activity.seconds))
                    }
                    .padding(.vertical, Spacing.s + Spacing.xs)
                    .accessibilityElement(children: .combine)
                    if activity.id != activities.last?.id {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, Spacing.m)
            .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
        }
    }
}

/// A symbol, a name, a bar and a duration.
private struct BarRow: View {
    let symbol: String
    let title: Text
    let seconds: TimeInterval
    let fraction: Double

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.s) {
                Image(systemName: symbol)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                title
                    .appText(.body)
                Spacer(minLength: Spacing.s)
                Text(DurationFormat.short(seconds))
                    .appText(.callout)
                    .monospacedDigit()
                    .accessibilityLabel(DurationFormat.spoken(seconds))
            }
            ProgressView(value: min(max(fraction, 0), 1))
                .tint(Color.actionPrimary)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    VStack(spacing: Spacing.xl) {
        CategoryBreakdownView(totals: [
            CategoryTotal(category: .study, seconds: 30_000),
            CategoryTotal(category: .reading, seconds: 9_000),
            CategoryTotal(category: nil, seconds: 4_000),
        ])
        TopActivitiesView(activities: [
            ActivityTotal(title: "Calculus", category: .study, seconds: 14_000, sessionCount: 4),
            ActivityTotal(title: "The Overstory", category: .reading, seconds: 5_400, sessionCount: 2),
        ])
    }
    .padding(Spacing.l)
}
