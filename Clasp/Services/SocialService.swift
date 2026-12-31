import Foundation

/// A friend's lock-in that's happening now.
struct FriendSession: Hashable {
    var startedAt: Date
    var category: SessionCategory
    var title: String
}

struct Friend: Identifiable, Hashable {
    let id: UUID
    var name: String
    /// Locked time in the last 7 days.
    var weeklySeconds: TimeInterval
    /// False when they keep their live status to themselves.
    var sharesLiveStatus = true
    /// Nil when they aren't locked in, or don't share it.
    var session: FriendSession?
    /// Nil when they don't share statistics.
    var stats: FriendStats?

    var isLockedIn: Bool { sharesLiveStatus && session != nil }

    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }
}

/// A lock-in happening in a group right now.
struct GroupLockIn: Hashable {
    var title: String
    var category: SessionCategory
    var hostID: Friend.ID
    /// Friends locked in with the group, the host included. You are not in this list.
    var participantIDs: [Friend.ID]
    var startedAt: Date
}

/// Friends you lock in with. The group stays when nobody is locked in.
struct FriendGroup: Identifiable, Hashable {
    let id: UUID
    var name: String
    /// Friends in the group, not including you.
    var memberIDs: [Friend.ID]
    /// The same people, by name, in the same order as `memberIDs`.
    var memberNames: [String]
    /// Nil when this group is not locking in together.
    var live: GroupLockIn?
    /// True for a group saved on this iPhone. Sample groups are not.
    var isLocal: Bool

    /// Members in order, skipping a name that wasn't stored.
    var roster: [(id: Friend.ID, name: String)] {
        memberIDs.enumerated().compactMap { index, id in
            let stored = memberNames.indices.contains(index) ? memberNames[index] : ""
            let name = stored.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            return (id, name)
        }
    }

    /// "Maya, Emma and Noah".
    var memberList: String {
        let names = roster.map { entry in
            entry.name.split(separator: " ").first.map(String.init) ?? entry.name
        }
        guard !names.isEmpty else { return String(localized: "No friends yet") }
        return names.formatted(.list(type: .and, width: .short))
    }
}

/// What a friend chose to share about their locked time.
struct FriendStats: Hashable {
    var totalSeconds: TimeInterval
    /// Monday of the week the days cover.
    var weekStart: Date
    /// Locked seconds each day of that week, Monday first.
    var daySeconds: [TimeInterval]
    /// That week's time by category, largest first.
    var categories: [CategoryTime]

    var weekSeconds: TimeInterval { daySeconds.reduce(0, +) }
    var activeDays: Int { daySeconds.filter { $0 > 0 }.count }
}

struct CategoryTime: Identifiable, Hashable {
    var category: SessionCategory
    var seconds: TimeInterval

    var id: SessionCategory { category }
}

/// A friend asking you to join a challenge.
struct ChallengeInvite: Identifiable, Hashable {
    let id: UUID
    var senderName: String
    var title: String
    var goalMinutes: Int
    var friendNames: [String]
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

/// Where friends, their groups and their posts come from.
///
/// Clasp has no accounts yet, so the app uses `SampleSocialService`.
/// Swap in a service backed by your server or CloudKit when accounts exist.
protocol SocialService {
    func friends() async throws -> [Friend]
    /// Groups of friends, live ones first.
    func groups() async throws -> [FriendGroup]
    func challengeInvites() async throws -> [ChallengeInvite]
    /// Friends' posts, newest first. Your own posts come from your sessions.
    func posts() async throws -> [FeedPost]
}

/// Example friends, groups and posts that show how Clasp will look with people in it.
struct SampleSocialService: SocialService {
    func friends() async throws -> [Friend] {
        let now = Date.now
        func session(_ minutesAgo: Double, _ category: SessionCategory, _ title: String) -> FriendSession {
            FriendSession(startedAt: now.addingTimeInterval(-minutesAgo * 60), category: category, title: title)
        }
        return [
            Friend(
                id: Self.id(1), name: "Maya Chen", weeklySeconds: 14 * 3600 + 20 * 60,
                session: session(52, .study, "Orgo midterm review"), stats: Self.mayaStats(now: now)
            ),
            Friend(
                id: Self.id(2), name: "Theo Martin", weeklySeconds: 11 * 3600 + 5 * 60,
                session: session(100, .work, "Portfolio site")
            ),
            Friend(id: Self.id(3), name: "Sam Okafor", weeklySeconds: 8 * 3600 + 40 * 60),
            Friend(
                id: Self.id(4), name: "Léa Roy", weeklySeconds: 6 * 3600 + 10 * 60,
                session: session(18, .reading, "The Overstory")
            ),
            Friend(
                id: Self.id(5), name: "Noah Singh", weeklySeconds: 3 * 3600 + 30 * 60,
                session: session(31, .study, "Orgo midterm review")
            ),
            Friend(
                id: Self.id(6), name: "Emma Wilson", weeklySeconds: 7 * 3600 + 45 * 60,
                session: session(40, .study, "Orgo midterm review")
            ),
            Friend(id: Self.id(7), name: "Iris Bouchard", weeklySeconds: 4 * 3600 + 15 * 60, sharesLiveStatus: false),
        ]
    }

    func groups() async throws -> [FriendGroup] {
        let now = Date.now
        return [
            // Maya, Emma and Noah are locking in together. They are not solo.
            FriendGroup(
                id: Self.id(201), name: "Orgo crew",
                memberIDs: [Self.id(1), Self.id(6), Self.id(5)],
                memberNames: ["Maya Chen", "Emma Wilson", "Noah Singh"],
                live: GroupLockIn(
                    title: "Orgo midterm review", category: .study, hostID: Self.id(1),
                    participantIDs: [Self.id(1), Self.id(6), Self.id(5)],
                    startedAt: now.addingTimeInterval(-52 * 60)
                ),
                isLocal: false
            ),
            // Sam isn't locked in, and Iris doesn't share her status. The group is idle.
            FriendGroup(
                id: Self.id(202), name: "Canal runs",
                memberIDs: [Self.id(3), Self.id(7)],
                memberNames: ["Sam Okafor", "Iris Bouchard"],
                live: nil,
                isLocal: false
            ),
        ]
    }

    func challengeInvites() async throws -> [ChallengeInvite] {
        [
            ChallengeInvite(
                id: Self.id(301), senderName: "Maya Chen", title: "Library weekend",
                goalMinutes: 4 * 60, friendNames: ["Maya Chen", "Emma Wilson"]
            ),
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

    /// Last Monday-to-Sunday week, so the week label is never in the future.
    private static func mayaStats(now: Date) -> FriendStats {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let lastWeek = calendar.date(byAdding: .day, value: -7, to: thisWeek) ?? thisWeek
        let minutes: [TimeInterval] = [120, 90, 150, 60, 135, 75, 120]
        let categories: [(SessionCategory, TimeInterval)] = [
            (.study, 480), (.reading, 120), (.workout, 60), (.work, 60), (.together, 30),
        ]
        return FriendStats(
            totalSeconds: 2_900 * 60,
            weekStart: lastWeek,
            daySeconds: minutes.map { $0 * 60 },
            categories: categories.map { CategoryTime(category: $0.0, seconds: $0.1 * 60) }
        )
    }
}
