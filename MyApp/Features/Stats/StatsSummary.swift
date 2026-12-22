import Foundation
import SwiftUI

enum StatsPeriod: String, CaseIterable, Identifiable {
    case week, month

    var id: Self { self }

    var days: Int {
        switch self {
        case .week: 7
        case .month: 30
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .week: "7 days"
        case .month: "30 days"
        }
    }
}

/// Locked time in one category. A nil category is time nobody labeled.
nonisolated struct CategoryTotal: Identifiable, Equatable, Sendable {
    let category: SessionCategory?
    let seconds: TimeInterval

    var id: String { category?.rawValue ?? "none" }
}

/// Locked time on one thing people wrote down, like "Calculus".
nonisolated struct ActivityTotal: Identifiable, Equatable, Sendable {
    let title: String
    let category: SessionCategory?
    let seconds: TimeInterval
    let sessionCount: Int

    var id: String { title.lowercased() }
}

/// The numbers on the Stats screen, worked out from saved sessions.
/// Locked time is time saved: the apps you chose weren't there to take it.
struct StatsSummary {
    let days: [DayTotal]
    let totalSeconds: TimeInterval
    let previousTotalSeconds: TimeInterval
    let allTimeSeconds: TimeInterval
    let goalSeconds: TimeInterval
    let daysMeetingGoal: Int
    let currentStreak: Int
    let longestStreak: Int
    let sessionCount: Int
    let averageSessionSeconds: TimeInterval
    let longestSessionSeconds: TimeInterval
    /// Time that schedules locked, in the period.
    let scheduledSeconds: TimeInterval
    /// Sessions in the period that joined a friend's.
    let sessionsWithFriends: Int
    /// Largest first.
    let categories: [CategoryTotal]
    /// The most time first, at most five.
    let activities: [ActivityTotal]

    init(sessions: [FocusSession], period: StatsPeriod, goalSeconds: TimeInterval, now: Date, calendar: Calendar = .current) {
        let intervals = sessions.map { $0.interval(until: now) }
        let range = FocusStats.recentRange(days: period.days, endingAt: now, calendar: calendar)
        let previousStart = calendar.date(byAdding: .day, value: -period.days, to: range.start) ?? range.start

        days = FocusStats.dailyTotals(of: intervals, days: period.days, endingAt: now, calendar: calendar)
        totalSeconds = FocusStats.totalSeconds(of: intervals, in: range)
        previousTotalSeconds = FocusStats.totalSeconds(of: intervals, in: DateInterval(start: previousStart, end: range.start))
        allTimeSeconds = intervals.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) }
        self.goalSeconds = goalSeconds
        daysMeetingGoal = days.filter { $0.seconds >= goalSeconds }.count
        currentStreak = FocusStats.currentStreak(of: intervals, now: now, calendar: calendar)
        longestStreak = FocusStats.longestStreak(of: intervals, calendar: calendar)

        let inPeriod = sessions.filter { $0.startedAt >= range.start }
        let durations = inPeriod.map { $0.duration(until: now) }
        sessionCount = durations.count
        averageSessionSeconds = durations.isEmpty ? 0 : durations.reduce(0, +) / Double(durations.count)
        longestSessionSeconds = durations.max() ?? 0
        sessionsWithFriends = inPeriod.filter { $0.joinedFriendName != nil }.count

        var scheduled: TimeInterval = 0
        var byCategory: [SessionCategory?: TimeInterval] = [:]
        var byActivity: [String: ActivityTotal] = [:]
        for session in sessions {
            let seconds = FocusStats.overlap(session.interval(until: now), range)
            guard seconds > 0 else { continue }
            if session.isScheduled {
                scheduled += seconds
            }
            byCategory[session.category, default: 0] += seconds
            if let title = session.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
                let key = title.lowercased()
                let earlier = byActivity[key]
                byActivity[key] = ActivityTotal(
                    title: earlier?.title ?? title,
                    category: earlier?.category ?? session.category,
                    seconds: (earlier?.seconds ?? 0) + seconds,
                    sessionCount: (earlier?.sessionCount ?? 0) + 1
                )
            }
        }
        scheduledSeconds = scheduled
        categories = byCategory
            .map { CategoryTotal(category: $0.key, seconds: $0.value) }
            .sorted { $0.seconds > $1.seconds }
        activities = Array(byActivity.values.sorted { $0.seconds > $1.seconds }.prefix(5))
    }

    /// Change from the period before, or nil when there's nothing to compare.
    var change: TimeInterval? {
        totalSeconds == 0 && previousTotalSeconds == 0 ? nil : totalSeconds - previousTotalSeconds
    }

    /// True when some time in the period has a category, so the breakdown says something.
    var hasCategories: Bool {
        categories.contains { $0.category != nil }
    }
}
