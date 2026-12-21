import Foundation

struct Friend: Identifiable, Hashable {
    let id: UUID
    var name: String
    /// Clasped time in the last 7 days.
    var weeklySeconds: TimeInterval
    var streakDays: Int
}

/// Where friends come from.
///
/// Clasp has no accounts yet, so Social uses `SampleSocialService`.
/// Swap in a service backed by your server or CloudKit when accounts exist.
protocol SocialService {
    func friends() async throws -> [Friend]
}

/// Example friends that show how Social will look.
struct SampleSocialService: SocialService {
    func friends() async throws -> [Friend] {
        [
            Friend(id: UUID(), name: "Maya Chen", weeklySeconds: 14 * 3600 + 20 * 60, streakDays: 12),
            Friend(id: UUID(), name: "Theo Martin", weeklySeconds: 11 * 3600 + 5 * 60, streakDays: 6),
            Friend(id: UUID(), name: "Sam Okafor", weeklySeconds: 8 * 3600 + 40 * 60, streakDays: 3),
            Friend(id: UUID(), name: "Léa Roy", weeklySeconds: 6 * 3600 + 10 * 60, streakDays: 9),
            Friend(id: UUID(), name: "Noah Singh", weeklySeconds: 3 * 3600 + 30 * 60, streakDays: 1),
        ]
    }
}
