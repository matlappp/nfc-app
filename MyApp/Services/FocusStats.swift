import Foundation

/// A span of clasped time.
nonisolated struct FocusInterval: Equatable, Sendable {
    var start: Date
    var end: Date
}

/// Clasped time on one calendar day.
nonisolated struct DayTotal: Identifiable, Equatable, Sendable {
    /// Start of the day.
    var day: Date
    var seconds: TimeInterval

    var id: Date { day }
}

/// Totals and streaks from clasped time. Sessions that cross midnight count toward both days.
nonisolated enum FocusStats {
    /// A day counts toward a streak once it has at least this much clasped time.
    static let minimumDaySeconds: TimeInterval = 60

    /// Clasped seconds that fall inside `range`.
    static func totalSeconds(of intervals: [FocusInterval], in range: DateInterval) -> TimeInterval {
        intervals.reduce(0) { $0 + overlap($1, range) }
    }

    /// The last `days` days including today: from the start of the first day until `now`.
    static func recentRange(days: Int, endingAt now: Date, calendar: Calendar) -> DateInterval {
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -(max(1, days) - 1), to: today) ?? today
        return DateInterval(start: start, end: max(start, now))
    }

    /// Clasped seconds for each of the last `days` days, oldest first, ending with the day of `now`.
    static func dailyTotals(of intervals: [FocusInterval], days: Int, endingAt now: Date, calendar: Calendar) -> [DayTotal] {
        let today = calendar.startOfDay(for: now)
        return (0..<max(0, days)).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: day)
            else { return nil }
            return DayTotal(day: day, seconds: totalSeconds(of: intervals, in: DateInterval(start: day, end: next)))
        }
    }

    /// Days in a row with clasped time, counting back from today. Today without time yet doesn't break it.
    static func currentStreak(of intervals: [FocusInterval], now: Date, calendar: Calendar) -> Int {
        let days = activeDays(of: intervals, calendar: calendar)
        var day = calendar.startOfDay(for: now)
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// The most days in a row with clasped time, ever.
    static func longestStreak(of intervals: [FocusInterval], calendar: Calendar) -> Int {
        var longest = 0
        var current = 0
        var previous: Date?
        for day in activeDays(of: intervals, calendar: calendar).sorted() {
            if let previous, let expected = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(day, inSameDayAs: expected) {
                current += 1
            } else {
                current = 1
            }
            longest = max(longest, current)
            previous = day
        }
        return longest
    }

    /// Start-of-day dates with at least `minimumDaySeconds` of clasped time.
    static func activeDays(of intervals: [FocusInterval], calendar: Calendar) -> Set<Date> {
        var totals: [Date: TimeInterval] = [:]
        for interval in intervals where interval.end > interval.start {
            var day = calendar.startOfDay(for: interval.start)
            while day < interval.end {
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                totals[day, default: 0] += overlap(interval, DateInterval(start: day, end: next))
                day = next
            }
        }
        return Set(totals.filter { $0.value >= minimumDaySeconds }.keys)
    }

    static func overlap(_ interval: FocusInterval, _ range: DateInterval) -> TimeInterval {
        let start = max(interval.start, range.start)
        let end = min(interval.end, range.end)
        return max(0, end.timeIntervalSince(start))
    }
}
