import FamilyControls
import Foundation
import SwiftData

/// Apps that lock on their own at set times, like "Study, weekdays 9:00–12:00".
/// The ClaspSchedule extension does the locking, from the `ScheduleRule` Clasp shares with it.
@Model
final class FocusSchedule {
    var id: UUID
    var name: String
    var categoryRawValue: String?
    /// Minutes after midnight. An end before the start runs past midnight.
    var startMinute: Int
    var endMinute: Int
    /// `Calendar` weekday numbers, 1 for Sunday through 7 for Saturday.
    var weekdays: [Int]
    /// The encoded `FamilyActivitySelection`. Use `selection` instead.
    var selectionData: Data
    var isEnabled: Bool
    /// Set when the schedule was unlocked early with the card: it stays unlocked until this time.
    var skippedUntil: Date?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        category: SessionCategory? = nil,
        window: ScheduleWindow,
        selection: FamilyActivitySelection = FamilyActivitySelection(),
        isEnabled: Bool = true,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.categoryRawValue = category?.rawValue
        self.startMinute = window.startMinute
        self.endMinute = window.endMinute
        self.weekdays = window.weekdays.sorted()
        self.selectionData = selection.data
        self.isEnabled = isEnabled
        self.createdAt = createdAt
    }

    var window: ScheduleWindow {
        get { ScheduleWindow(startMinute: startMinute, endMinute: endMinute, weekdays: Set(weekdays)) }
        set {
            startMinute = newValue.startMinute
            endMinute = newValue.endMinute
            weekdays = newValue.weekdays.sorted()
        }
    }

    var selection: FamilyActivitySelection {
        get { FamilyActivitySelection(data: selectionData) }
        set { selectionData = newValue.data }
    }

    var category: SessionCategory? {
        get { SessionCategory(stored: categoryRawValue) }
        set { categoryRawValue = newValue?.rawValue }
    }

    /// What the extension needs to run this schedule.
    var rule: ScheduleRule {
        ScheduleRule(
            id: id,
            name: name,
            categoryRawValue: categoryRawValue,
            window: window,
            selectionData: selectionData,
            skippedUntil: skippedUntil
        )
    }

    /// True when the schedule is locking apps now, or would be if Screen Time allowed it.
    func isLocking(at date: Date = .now) -> Bool {
        isEnabled && rule.shouldLock(at: date)
    }
}
