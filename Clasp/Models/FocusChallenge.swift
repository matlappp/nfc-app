import Foundation
import SwiftData

/// A goal of locked time, started with friends.
///
/// Only your own time counts until Clasp has accounts.
@Model
final class FocusChallenge {
    var id: UUID
    var title: String
    var goalMinutes: Int
    /// The friends it's with, by name, so it still reads right without them loaded.
    var friendNames: [String]
    var createdAt: Date

    init(id: UUID = UUID(), title: String, goalMinutes: Int, friendNames: [String] = [], createdAt: Date = .now) {
        self.id = id
        self.title = title
        self.goalMinutes = goalMinutes
        self.friendNames = friendNames
        self.createdAt = createdAt
    }

    /// Locked seconds since the challenge started.
    func progress(from sessions: [FocusSession], now: Date = .now) -> TimeInterval {
        let range = DateInterval(start: createdAt, end: max(createdAt, now))
        return FocusStats.totalSeconds(of: sessions.map { $0.interval(until: now) }, in: range)
    }
}
