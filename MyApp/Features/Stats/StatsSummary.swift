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

/// The numbers on the Stats screen, worked out from saved sessions.
struct StatsSummary {
    let days: [DayTotal]
    let totalSeconds: TimeInterval
    let previousTotalSeconds: TimeInterval
    let goalSeconds: TimeInterval
    let daysMeetingGoal: Int
    let currentStreak: Int
    let longestStreak: Int
    let sessionCount: Int
    let averageSessionSeconds: TimeInterval
    let longestSessionSeconds: TimeInterval

    init(sessions: [FocusSession], period: StatsPeriod, goalSeconds: TimeInterval, now: Date, calendar: Calendar = .current) {
        let intervals = sessions.map { $0.interval(until: now) }
        let range = FocusStats.recentRange(days: period.days, endingAt: now, calendar: calendar)
        let previousStart = calendar.date(byAdding: .day, value: -period.days, to: range.start) ?? range.start

        days = FocusStats.dailyTotals(of: intervals, days: period.days, endingAt: now, calendar: calendar)
        totalSeconds = FocusStats.totalSeconds(of: intervals, in: range)
        previousTotalSeconds = FocusStats.totalSeconds(of: intervals, in: DateInterval(start: previousStart, end: range.start))
        self.goalSeconds = goalSeconds
        daysMeetingGoal = days.filter { $0.seconds >= goalSeconds }.count
        currentStreak = FocusStats.currentStreak(of: intervals, now: now, calendar: calendar)
        longestStreak = FocusStats.longestStreak(of: intervals, calendar: calendar)

        let durations = sessions.filter { $0.startedAt >= range.start }.map { $0.duration(until: now) }
        sessionCount = durations.count
        averageSessionSeconds = durations.isEmpty ? 0 : durations.reduce(0, +) / Double(durations.count)
        longestSessionSeconds = durations.max() ?? 0
    }

    /// Change from the period before, or nil when there's nothing to compare.
    var change: TimeInterval? {
        totalSeconds == 0 && previousTotalSeconds == 0 ? nil : totalSeconds - previousTotalSeconds
    }
}
