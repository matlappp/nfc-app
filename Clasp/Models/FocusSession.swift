import Foundation
import SwiftData

/// One stretch of locked time: from tapping the card to unlocking, or a schedule's run.
@Model
final class FocusSession {
    var id: UUID
    var startedAt: Date
    /// Nil while the session is in progress.
    var endedAt: Date?
    var modeID: UUID?
    /// The mode's name, or the schedule's. Kept as text so history still reads right after a rename or delete.
    var modeName: String
    /// True when the session ended with an emergency unlock instead of the card.
    var endedWithEmergency: Bool

    // Everything below is optional, so stores from before it existed open without a migration.

    /// The schedule that locked this time. Nil for sessions started with the card on Home.
    var scheduleID: UUID?
    /// What the time was for. Use `category` instead.
    var categoryRawValue: String?
    /// What the person did, in their own words, like "Calculus, chapter 4".
    var title: String?
    var note: String?
    /// A JPEG from the post. Kept outside the database file.
    @Attribute(.externalStorage) var photo: Data?
    /// When the session was shared to the feed. Nil while it's private.
    var postedAt: Date?
    /// Set when the session joined a friend's.
    var joinedFriendName: String?
    /// True when you started it as a room, before groups existed.
    var isRoom: Bool?
    /// The group this lock-in belongs to. Nil for a session from Home.
    var groupID: UUID?
    /// The group's name, kept so history still reads right if the group is deleted.
    var groupName: String?

    init(
        id: UUID = UUID(),
        startedAt: Date = .now,
        endedAt: Date? = nil,
        modeID: UUID? = nil,
        modeName: String,
        endedWithEmergency: Bool = false,
        scheduleID: UUID? = nil,
        category: SessionCategory? = nil,
        title: String? = nil,
        joinedFriendName: String? = nil,
        isRoom: Bool? = nil,
        groupID: UUID? = nil,
        groupName: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.modeID = modeID
        self.modeName = modeName
        self.endedWithEmergency = endedWithEmergency
        self.scheduleID = scheduleID
        self.categoryRawValue = category?.rawValue
        self.title = title
        self.joinedFriendName = joinedFriendName
        self.isRoom = isRoom
        self.groupID = groupID
        self.groupName = groupName
    }

    var isActive: Bool { endedAt == nil }
    var isScheduled: Bool { scheduleID != nil }
    var isPosted: Bool { postedAt != nil }

    /// A lock-in with a group, including a room started before groups existed.
    var isSharedLockIn: Bool {
        groupID != nil || isRoom == true || !(joinedFriendName ?? "").isEmpty
    }

    /// The group name when this session has one, otherwise the friend it joined.
    var togetherWith: String? {
        if let groupName = groupName?.trimmingCharacters(in: .whitespacesAndNewlines), !groupName.isEmpty {
            return groupName
        }
        if let joinedFriendName = joinedFriendName?.trimmingCharacters(in: .whitespacesAndNewlines), !joinedFriendName.isEmpty {
            return joinedFriendName
        }
        return nil
    }

    var category: SessionCategory? {
        get { SessionCategory(stored: categoryRawValue) }
        set { categoryRawValue = newValue?.rawValue }
    }

    /// The title, or a name from the time of day ("Evening lock-in"), or the schedule's name.
    var displayTitle: String {
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            return title
        }
        return isScheduled ? modeName : Self.defaultTitle(startingAt: startedAt)
    }

    func duration(until now: Date = .now) -> TimeInterval {
        max(0, (endedAt ?? now).timeIntervalSince(startedAt))
    }

    /// The session as a plain interval, with an active session running up to `now`.
    func interval(until now: Date = .now) -> FocusInterval {
        FocusInterval(start: startedAt, end: max(startedAt, endedAt ?? now))
    }

    /// "Morning lock-in" and so on, for sessions nobody named.
    static func defaultTitle(startingAt date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: String(localized: "Morning lock-in")
        case 12..<17: String(localized: "Afternoon lock-in")
        case 17..<22: String(localized: "Evening lock-in")
        default: String(localized: "Night lock-in")
        }
    }
}
