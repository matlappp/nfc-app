import SwiftData
import SwiftUI

/// Time saved, what it went to, streaks and history.
struct StatsView: View {
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.dailyGoalMinutes) private var goalMinutes = AppDefaults.dailyGoalMinutes
    @State private var period: StatsPeriod = .week
    @State private var selectedSession: FocusSession?

    var body: some View {
        NavigationStack {
            Group {
                if sessions.isEmpty {
                    ContentUnavailableView(
                        "No sessions yet",
                        systemImage: "circle.dashed",
                        description: Text("Lock in with your card, or set a schedule, and your time shows up here.")
                    )
                } else {
                    TimelineView(.everyMinute) { context in
                        content(now: context.date)
                    }
                }
            }
            .navigationTitle("Stats")
            .sheet(item: $selectedSession) { session in
                SessionReviewView(session: session, isJustFinished: false)
            }
        }
    }

    private func content(now: Date) -> some View {
        let summary = StatsSummary(
            sessions: sessions,
            period: period,
            goalSeconds: TimeInterval(goalMinutes * 60),
            now: now
        )
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                Picker("Period", selection: $period) {
                    ForEach(StatsPeriod.allCases) { period in
                        Text(period.title).tag(period)
                    }
                }
                .pickerStyle(.segmented)

                TimeSavedHeader(summary: summary, period: period)
                FocusChart(days: summary.days, goalSeconds: summary.goalSeconds, period: period)
                if summary.hasCategories {
                    CategoryBreakdownView(totals: summary.categories)
                }
                if !summary.activities.isEmpty {
                    TopActivitiesView(activities: summary.activities)
                }
                StatGrid(summary: summary, period: period)
                RecentSessionsView(sessions: Array(sessions.prefix(10)), now: now) { session in
                    selectedSession = session
                }
            }
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.xl)
        }
        .animation(.smooth, value: period)
    }
}

/// The big number: time the apps were locked, which is time you got back.
private struct TimeSavedHeader: View {
    let summary: StatsSummary
    let period: StatsPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionLabel("Time saved")
            Text(DurationFormat.short(summary.totalSeconds))
                .appText(.heroMetric)
                .contentTransition(.numericText())
                .accessibilityLabel(DurationFormat.spoken(summary.totalSeconds))
            Text(period == .week ? "away from your apps in the last 7 days" : "away from your apps in the last 30 days")
                .appText(.callout)
                .foregroundStyle(Color.textSecondary)
            if let change = summary.change {
                Label {
                    changeText(change, amount: DurationFormat.short(abs(change)))
                        .accessibilityLabel(changeText(change, amount: DurationFormat.spoken(abs(change))))
                } icon: {
                    Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                }
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
                .padding(.top, Spacing.xs)
            }
            Text("\(DurationFormat.short(summary.allTimeSeconds)) saved since you started")
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
                .accessibilityLabel(Text("\(DurationFormat.spoken(summary.allTimeSeconds)) saved since you started"))
        }
        .accessibilityElement(children: .combine)
    }

    /// Whole sentences, so each language can order "more" and "less" its own way.
    private func changeText(_ change: TimeInterval, amount: String) -> Text {
        change >= 0
            ? Text("\(amount) more than the \(period.days) days before")
            : Text("\(amount) less than the \(period.days) days before")
    }
}

private struct StatGrid: View {
    let summary: StatsSummary
    let period: StatsPeriod

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
            StatTile(title: "Streak", value: days(summary.currentStreak))
            StatTile(title: "Best streak", value: days(summary.longestStreak))
            StatTile(
                title: "Goal met",
                value: "\(summary.daysMeetingGoal)/\(period.days)",
                spokenValue: String(localized: "\(summary.daysMeetingGoal) of \(period.days) days")
            )
            StatTile(title: "Sessions", value: summary.sessionCount.formatted())
            StatTile(
                title: "Average",
                value: DurationFormat.short(summary.averageSessionSeconds),
                spokenValue: DurationFormat.spoken(summary.averageSessionSeconds)
            )
            StatTile(
                title: "Longest",
                value: DurationFormat.short(summary.longestSessionSeconds),
                spokenValue: DurationFormat.spoken(summary.longestSessionSeconds)
            )
            StatTile(
                title: "Scheduled",
                value: DurationFormat.short(summary.scheduledSeconds),
                spokenValue: DurationFormat.spoken(summary.scheduledSeconds)
            )
            StatTile(title: "With friends", value: summary.sessionsWithFriends.formatted())
        }
    }

    private func days(_ count: Int) -> String {
        String(AttributedString(localized: "^[\(count) day](inflect: true)").characters)
    }
}

#Preview {
    StatsView()
        .previewEnvironment()
}

#Preview("Empty") {
    StatsView()
        .previewEnvironment(empty: true)
}
