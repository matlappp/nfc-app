import Foundation

/// When a schedule locks apps: a time of day on chosen weekdays.
/// When the end is earlier than the start, the window runs overnight into the next day.
nonisolated struct ScheduleWindow: Codable, Hashable, Sendable {
    /// Minutes after midnight, from 0 to 1439.
    var startMinute: Int
    var endMinute: Int
    /// `Calendar` weekday numbers, 1 for Sunday through 7 for Saturday. Each is the day a window starts.
    var weekdays: Set<Int>

    /// iOS won't run a schedule shorter than this.
    static let minimumMinutes = 15
    static let minutesPerDay = 24 * 60

    var isOvernight: Bool { endMinute < startMinute }

    var lengthMinutes: Int {
        isOvernight ? Self.minutesPerDay - startMinute + endMinute : endMinute - startMinute
    }

    var isValid: Bool {
        let range = 0..<Self.minutesPerDay
        return range.contains(startMinute) && range.contains(endMinute)
            && !weekdays.isEmpty && weekdays.isSubset(of: 1...7)
            && lengthMinutes >= Self.minimumMinutes
    }

    func isActive(at date: Date, calendar: Calendar) -> Bool {
        occurrence(containing: date, calendar: calendar) != nil
    }

    /// The run of the window that includes `date`, or nil when the window is closed then.
    func occurrence(containing date: Date, calendar: Calendar) -> DateInterval? {
        let today = calendar.startOfDay(for: date)
        // An overnight window that's still running may have started yesterday.
        for offset in [0, -1] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let occurrence = occurrence(startingOn: day, calendar: calendar)
            else { continue }
            if occurrence.start <= date, date < occurrence.end {
                return occurrence
            }
        }
        return nil
    }

    /// The run that starts on the day of `day`, or nil when that weekday is off.
    func occurrence(startingOn day: Date, calendar: Calendar) -> DateInterval? {
        let startOfDay = calendar.startOfDay(for: day)
        guard isValid, weekdays.contains(calendar.component(.weekday, from: startOfDay)),
              let start = Self.date(atMinute: startMinute, on: startOfDay, calendar: calendar),
              let endDay = calendar.date(byAdding: .day, value: isOvernight ? 1 : 0, to: startOfDay),
              let end = Self.date(atMinute: endMinute, on: endDay, calendar: calendar),
              end > start
        else { return nil }
        return DateInterval(start: start, end: end)
    }

    /// The next run that starts after `date`, looking a week ahead.
    func nextOccurrence(after date: Date, calendar: Calendar) -> DateInterval? {
        let today = calendar.startOfDay(for: date)
        for offset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let occurrence = occurrence(startingOn: day, calendar: calendar)
            else { continue }
            if occurrence.start > date {
                return occurrence
            }
        }
        return nil
    }

    private static func date(atMinute minute: Int, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day)
    }
}
