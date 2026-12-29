import Foundation

/// Weekday names and orders for schedules. Weekdays are `Calendar` numbers: 1 is Sunday, 7 is Saturday.
enum Weekdays {
    static let monToFri: Set<Int> = [2, 3, 4, 5, 6]
    static let weekend: Set<Int> = [1, 7]
    static let all = Set(1...7)

    /// All seven, starting from the first day of the week where the person lives.
    static func ordered(calendar: Calendar = .current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    /// "Every day", "Weekdays", "Weekends" or "Mon, Wed, Fri".
    static func summary(of days: Set<Int>, calendar: Calendar = .current) -> String {
        switch days {
        case all: return String(localized: "Every day")
        case monToFri: return String(localized: "Weekdays")
        case weekend: return String(localized: "Weekends")
        case []: return String(localized: "No days")
        default:
            return ordered(calendar: calendar)
                .filter(days.contains)
                .map { calendar.shortWeekdaySymbols[$0 - 1] }
                .formatted(.list(type: .and, width: .narrow))
        }
    }

    /// "M", for a day chip.
    static func letter(for weekday: Int, calendar: Calendar = .current) -> String {
        calendar.veryShortWeekdaySymbols[weekday - 1]
    }

    /// "Monday", for VoiceOver.
    static func name(for weekday: Int, calendar: Calendar = .current) -> String {
        calendar.weekdaySymbols[weekday - 1]
    }
}

extension Date {
    /// Today at `minute` minutes after midnight, for showing and picking a time of day.
    init(minuteOfDay minute: Int, calendar: Calendar = .current) {
        self = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now) ?? .now
    }

    /// Minutes after midnight.
    func minuteOfDay(calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: self)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
