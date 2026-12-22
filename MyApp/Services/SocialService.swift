import Foundation

/// A friend's lock-in that's happening now.
struct FriendSession: Hashable {
    var startedAt: Date
    var category: SessionCategory
    var title: String
    /// False when they're locking in alone. Only open sessions can be joined.
    var isOpen: Bool
}

struct Friend: Identifiable, Hashable {
    let id: UUID
    var name: String
    /// Locked time in the last 7 days.
    var weeklySeconds: TimeInterval
    var streakDays: Int
    /// Nil when they aren't locked in.
    var session: FriendSession?
}

/// A finished session someone shared to the feed, Strava style.
struct FeedPost: Identifiable, Hashable {
    let id: UUID
    var authorName: String
    var isMine: Bool
    var startedAt: Date
    var duration: TimeInterval
    var category: SessionCategory?
    var title: String
    var note: String?
    var photo: Data?
    var kudos: Int
    var joinedFriendName: String?
}

/// Where friends and their posts come from.
///
/// Clasp has no accounts yet, so the feed uses `SampleSocialService`.
/// Swap in a service backed by your server or CloudKit when accounts exist.
protocol SocialService {
    func friends() async throws -> [Friend]
    /// Friends' posts, newest first. Your own posts come from your sessions.
    func posts() async throws -> [FeedPost]
}

/// Example friends and posts that show how the feed will look.
struct SampleSocialService: SocialService {
    func friends() async throws -> [Friend] {
        let now = Date.now
        return [
            Friend(
                id: Self.id(1), name: "Maya Chen", weeklySeconds: 14 * 3600 + 20 * 60, streakDays: 12,
                session: FriendSession(startedAt: now.addingTimeInterval(-52 * 60), category: .study, title: "Orgo midterm review", isOpen: true)
            ),
            Friend(
                id: Self.id(2), name: "Theo Martin", weeklySeconds: 11 * 3600 + 5 * 60, streakDays: 6,
                session: FriendSession(startedAt: now.addingTimeInterval(-100 * 60), category: .work, title: "Portfolio site", isOpen: false)
            ),
            Friend(id: Self.id(3), name: "Sam Okafor", weeklySeconds: 8 * 3600 + 40 * 60, streakDays: 3),
            Friend(
                id: Self.id(4), name: "Léa Roy", weeklySeconds: 6 * 3600 + 10 * 60, streakDays: 9,
                session: FriendSession(startedAt: now.addingTimeInterval(-18 * 60), category: .reading, title: "The Overstory", isOpen: true)
            ),
            Friend(id: Self.id(5), name: "Noah Singh", weeklySeconds: 3 * 3600 + 30 * 60, streakDays: 1),
        ]
    }

    func posts() async throws -> [FeedPost] {
        let now = Date.now
        func ago(hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }
        return [
            FeedPost(
                id: Self.id(101), authorName: "Maya Chen", isMine: false, startedAt: ago(hours: 5.2),
                duration: 2 * 3600 + 10 * 60, category: .study, title: "Calculus problem set 6",
                note: "All 14 problems done. Integration by parts finally clicked.", kudos: 12
            ),
            FeedPost(
                id: Self.id(102), authorName: "Noah Singh", isMine: false, startedAt: ago(hours: 20),
                duration: 3 * 3600 + 5 * 60, category: .work, title: "Thesis intro, first draft",
                note: "1,200 words. Phone stayed in the other room.", kudos: 8
            ),
            FeedPost(
                id: Self.id(103), authorName: "Léa Roy", isMine: false, startedAt: ago(hours: 26),
                duration: 75 * 60, category: .reading, title: "80 pages of The Overstory", kudos: 5
            ),
            FeedPost(
                id: Self.id(104), authorName: "Theo Martin", isMine: false, startedAt: ago(hours: 47),
                duration: 55 * 60, category: .workout, title: "Long run, no phone",
                note: "10K along the canal.", kudos: 9, joinedFriendName: "Sam Okafor"
            ),
            FeedPost(
                id: Self.id(105), authorName: "Sam Okafor", isMine: false, startedAt: ago(hours: 52),
                duration: 90 * 60, category: .creative, title: "Painting session",
                note: "Started the big canvas.", kudos: 6
            ),
        ]
    }

    /// Fixed IDs, so a friend or post keeps its identity between loads.
    private static func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "5A3F0000-0000-0000-0000-%012d", number)) ?? UUID()
    }
}
