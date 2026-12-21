import Foundation
import SwiftData

/// One stretch of shielded time, from clasp to release.
@Model
final class FocusSession {
    var id: UUID
    var startedAt: Date
    /// Nil while the session is in progress.
    var endedAt: Date?
    var modeID: UUID?
    /// Kept as text so history still reads right after a mode is renamed or deleted.
    var modeName: String
    /// True when the session ended with an emergency release instead of the card.
    var endedWithEmergency: Bool

    init(
        id: UUID = UUID(),
        startedAt: Date = .now,
        endedAt: Date? = nil,
        modeID: UUID? = nil,
        modeName: String,
        endedWithEmergency: Bool = false
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.modeID = modeID
        self.modeName = modeName
        self.endedWithEmergency = endedWithEmergency
    }

    var isActive: Bool { endedAt == nil }

    func duration(until now: Date = .now) -> TimeInterval {
        max(0, (endedAt ?? now).timeIntervalSince(startedAt))
    }

    /// The session as a plain interval, with an active session running up to `now`.
    func interval(until now: Date = .now) -> FocusInterval {
        FocusInterval(start: startedAt, end: max(startedAt, endedAt ?? now))
    }
}
