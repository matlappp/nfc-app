import SwiftData
import SwiftUI

/// One category's locked minutes.
struct CategoryMinutes: Identifiable, Equatable {
    var category: SessionCategory?
    var minutes: Double

    var id: String { category?.rawValue ?? "none" }

    var name: String {
        category.map { String(localized: $0.title) } ?? String(localized: "No category")
    }
}

/// The portion of one session that falls on a single calendar day.
struct StatsSlice: Identifiable, Equatable {
    var sessionID: UUID
    /// Start of the calendar day.
    var day: Date
    /// Minutes after midnight, from 0 up to 1440.
    var startMinute: Double
    var endMinute: Double
    var category: SessionCategory?

    var id: String { "\(sessionID.uuidString)-\(day.timeIntervalSinceReferenceDate)" }
    var minutes: Double { max(0, endMinute - startMinute) }
}

/// A span of whole days. `end` is the start of the day after `last`.
struct DaySpan: Equatable {
    var start: Date
    var last: Date
    var end: Date
}

/// Which breakdown the stats screen is showing.
enum StatsScope: String, CaseIterable, Identifiable {
    case day, week, month, all

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .all: "All time"
        }
    }

    var noun: String {
        switch self {
        case .day: String(localized: "day")
        case .week: String(localized: "week")
        case .month: String(localized: "month")
        case .all: String(localized: "all time")
        }
    }
}

/// Locked time, split the way the stats screen draws it.
struct StatsModel {
    let now: Date
    let calendar: Calendar
    let slices: [StatsSlice]

    init(sessions: [FocusSession], now: Date, calendar: Calendar = .current) {
        self.now = now
        self.calendar = calendar
        slices = sessions.flatMap { session in
            Self.slices(of: session, now: now, calendar: calendar)
        }
    }

    var today: Date { calendar.startOfDay(for: now) }

    var firstDay: Date {
        slices.map(\.day).min() ?? today
    }

    /// Minutes per day over the last 30 days, counting days with nothing locked.
    var pace: Double { minutes(in: recent) / 30 }

    /// Locked minutes over the last 30 days, counting days with nothing locked.
    var recentMinutes: Double { minutes(in: recent) }

    /// Days in a row with locked time, counting back from today. Today with none yet doesn't break it.
    var currentStreak: Int {
        let active = daysWithLockedTime()
        var day = today
        if !active.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while active.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    var allMinutes: Double { slices.reduce(0) { $0 + $1.minutes } }

    /// Years of locked time at the current pace. `span` is how many years are left to draw.
    func forecast(age: Int, target: Int) -> (span: Int, lifetimeYears: Double, yearDays: Double) {
        let span = max(0, target - age)
        return (
            span,
            Double(span) * pace / 1_440,
            pace * 365.2425 / 1_440
        )
    }

    func span(scope: StatsScope, anchor: Date) -> DaySpan {
        switch scope {
        case .day:
            let day = clamped(anchor)
            return DaySpan(start: day, last: day, end: nextDay(day))
        case .week:
            let start = startOfWeek(containing: clamped(anchor))
            let last = calendar.date(byAdding: .day, value: 6, to: start) ?? start
            return DaySpan(start: start, last: last, end: nextDay(last))
        case .month:
            let day = clamped(anchor)
            let interval = calendar.dateInterval(of: .month, for: day)
            let start = interval?.start ?? day
            let end = interval?.end ?? nextDay(day)
            let last = calendar.date(byAdding: .day, value: -1, to: end).map { calendar.startOfDay(for: $0) } ?? day
            return DaySpan(start: start, last: last, end: end)
        case .all:
            return DaySpan(start: firstDay, last: today, end: nextDay(today))
        }
    }

    func canGoBack(scope: StatsScope, anchor: Date) -> Bool {
        scope != .all && span(scope: scope, anchor: anchor).start > firstDay
    }

    func canGoForward(scope: StatsScope, anchor: Date) -> Bool {
        scope != .all && span(scope: scope, anchor: anchor).last < today
    }

    func move(_ anchor: Date, scope: StatsScope, by direction: Int) -> Date {
        let moved: Date?
        switch scope {
        case .day: moved = calendar.date(byAdding: .day, value: direction, to: anchor)
        case .week: moved = calendar.date(byAdding: .day, value: 7 * direction, to: anchor)
        case .month: moved = calendar.date(byAdding: .month, value: direction, to: anchor)
        case .all: moved = anchor
        }
        return clamped(moved ?? anchor)
    }

    func rangeLabel(scope: StatsScope, anchor: Date) -> String {
        let span = span(scope: scope, anchor: anchor)
        switch scope {
        case .day:
            return span.start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())
        case .month:
            return span.start.formatted(.dateTime.month(.wide).year())
        case .week, .all:
            let end = span.last.formatted(.dateTime.month(.abbreviated).day().year())
            let startYear = calendar.component(.year, from: span.start)
            let endYear = calendar.component(.year, from: span.last)
            let start = startYear == endYear
                ? span.start.formatted(.dateTime.month(.abbreviated).day())
                : span.start.formatted(.dateTime.month(.abbreviated).day().year())
            return "\(start) – \(end)"
        }
    }

    func minutes(in span: DaySpan) -> Double {
        slices(in: span).reduce(0) { $0 + $1.minutes }
    }

    func minutes(on day: Date) -> Double {
        let start = calendar.startOfDay(for: day)
        return slices.filter { $0.day == start }.reduce(0) { $0 + $1.minutes }
    }

    func sessionCount(in span: DaySpan) -> Int {
        Set(slices(in: span).map(\.sessionID)).count
    }

    func slices(on day: Date) -> [StatsSlice] {
        let start = calendar.startOfDay(for: day)
        return slices.filter { $0.day == start }.sorted { $0.startMinute < $1.startMinute }
    }

    func slices(in span: DaySpan) -> [StatsSlice] {
        slices.filter { $0.day >= span.start && $0.day < span.end }
    }

    /// Largest first.
    func categories(in span: DaySpan) -> [CategoryMinutes] {
        totals(in: span)
            .map { CategoryMinutes(category: $0.key, minutes: $0.value) }
            .filter { $0.minutes > 0 }
            .sorted { $0.minutes > $1.minutes }
    }

    /// Prototype order, for a stacked bar.
    func categoriesInOrder(in span: DaySpan) -> [CategoryMinutes] {
        let totals = totals(in: span)
        var ordered = SessionCategory.chartOrder.compactMap { category -> CategoryMinutes? in
            guard let minutes = totals[category], minutes > 0 else { return nil }
            return CategoryMinutes(category: category, minutes: minutes)
        }
        if let minutes = totals[nil], minutes > 0 {
            ordered.append(CategoryMinutes(category: nil, minutes: minutes))
        }
        return ordered
    }

    /// Locked minutes in each 6-hour block of the day: midnight, morning, afternoon, evening.
    func windowMinutes(in span: DaySpan) -> [Double] {
        let edges = [0.0, 360, 720, 1_080, 1_440]
        return (0..<4).map { index in
            let lo = edges[index]
            let hi = edges[index + 1]
            return slices(in: span).reduce(0) { partial, slice in
                partial + max(0, min(slice.endMinute, hi) - max(slice.startMinute, lo))
            }
        }
    }

    func days(in span: DaySpan) -> [Date] {
        var day = span.start
        var result: [Date] = []
        while day <= span.last {
            result.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    /// First of each month from the first session through today.
    func months() -> [Date] {
        guard var cursor = calendar.dateInterval(of: .month, for: firstDay)?.start else { return [today] }
        let last = calendar.dateInterval(of: .month, for: today)?.start ?? cursor
        var result: [Date] = []
        while cursor <= last {
            result.append(cursor)
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    /// Monday is 0.
    func mondayIndex(of date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    func weekdaySymbols(veryShort: Bool) -> [String] {
        let symbols = veryShort ? calendar.veryShortWeekdaySymbols : calendar.shortWeekdaySymbols
        guard symbols.count == 7 else { return symbols }
        return Array(symbols[1...]) + [symbols[0]]
    }

    static func durationText(_ minutes: Double) -> String {
        DurationFormat.short(minutes.rounded() * 60)
    }

    static func clock(_ minute: Double) -> String {
        let rounded = Int(minute.rounded())
        if rounded >= 1_440 { return "24:00" }
        let clamped = min(1_439, max(0, rounded))
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    static func heatLevel(_ minutes: Double) -> Int {
        let total = Int(minutes.rounded())
        guard total > 0 else { return 0 }
        return min(5, (total + 47) / 48)
    }

    // MARK: - Private

    private func daysWithLockedTime() -> Set<Date> {
        var totals: [Date: Double] = [:]
        for slice in slices where slice.minutes > 0 {
            totals[slice.day, default: 0] += slice.minutes
        }
        return Set(totals.filter { $0.value * 60 >= FocusStats.minimumDaySeconds }.keys)
    }

    private var recent: DaySpan {
        let start = calendar.date(byAdding: .day, value: -29, to: today) ?? today
        return DaySpan(start: start, last: today, end: nextDay(today))
    }

    private func totals(in span: DaySpan) -> [SessionCategory?: Double] {
        var totals: [SessionCategory?: Double] = [:]
        for slice in slices(in: span) where slice.minutes > 0 {
            totals[slice.category, default: 0] += slice.minutes
        }
        return totals
    }

    private func clamped(_ date: Date) -> Date {
        let day = calendar.startOfDay(for: date)
        if day < firstDay { return firstDay }
        if day > today { return today }
        return day
    }

    private func nextDay(_ day: Date) -> Date {
        calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
    }

    /// Monday-start week, so the rows match the prototype.
    private func startOfWeek(containing date: Date) -> Date {
        let day = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: -mondayIndex(of: day), to: day) ?? day
    }

    private static func slices(of session: FocusSession, now: Date, calendar: Calendar) -> [StatsSlice] {
        let interval = session.interval(until: now)
        guard interval.end > interval.start else { return [] }
        var day = calendar.startOfDay(for: interval.start)
        var result: [StatsSlice] = []
        while day < interval.end {
            let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
            let start = max(interval.start, day)
            let end = min(interval.end, next)
            let startMinute = start.timeIntervalSince(day) / 60
            let endMinute = min(1_440, end.timeIntervalSince(day) / 60)
            if endMinute > startMinute {
                result.append(StatsSlice(
                    sessionID: session.id,
                    day: day,
                    startMinute: startMinute,
                    endMinute: endMinute,
                    category: session.category
                ))
            }
            day = next
        }
        return result
    }
}
