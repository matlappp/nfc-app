import SwiftData
import SwiftUI

/// Friends' posts and your own, newest first, with a way to see who's locked in now.
struct FeedView: View {
    @Environment(ClaspController.self) private var clasp
    @Query(filter: #Predicate<FocusSession> { $0.postedAt != nil }, sort: \FocusSession.startedAt, order: .reverse)
    private var myPosts: [FocusSession]
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.displayName) private var displayName = ""
    @State private var friends: [Friend] = []
    @State private var friendPosts: [FeedPost] = []
    @State private var kudosGiven: Set<UUID> = []
    @State private var showsLockedIn = false
    @State private var editingSession: FocusSession?
    @State private var compactMosaic = false

    private let service: any SocialService = SampleSocialService()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    lockedInButton
                    ForEach(posts) { post in
                        FeedPostCard(
                            post: post,
                            hasGivenKudos: kudosGiven.contains(post.id),
                            onKudos: { toggleKudos(for: post) },
                            onEdit: post.isMine ? { editingSession = myPosts.first { $0.id == post.id } } : nil
                        )
                    }
                    Text("Friends here are samples until Clasp has accounts.")
                        .font(MosaicFont.poppins(10, relativeTo: .caption2))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 12)
                .padding(.top, Spacing.m)
                .padding(.bottom, Spacing.xl)
            }
            .navigationTitle("Feed")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ScrollView {
                            LeaderboardView(entries: leaderboard)
                                .padding(Spacing.l)
                        }
                        .navigationTitle("Leaderboard")
                    } label: {
                        Label("Leaderboard", systemImage: "trophy")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: AppConfig.shareURL, message: Text("I'm using Clasp to spend less time on my phone. Want to lock in with me?")) {
                        Label("Invite friends", systemImage: "person.badge.plus")
                    }
                }
            }
            .sheet(isPresented: $showsLockedIn) {
                LockedInView(friends: friends)
            }
            .sheet(item: $editingSession) { session in
                SessionReviewView(session: session, isJustFinished: false)
            }
            .task {
                await load()
                #if DEBUG
                if DemoLaunch.current == .friends { showsLockedIn = true }
                #endif
            }
            .refreshable {
                await load()
            }
        }
        .environment(\.mosaicCompact, compactMosaic)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            compactMosaic = width > 0 && width <= 370
        }
    }

    // MARK: - Sections

    private var lockedInButton: some View {
        let lockedIn = friends.filter { $0.session != nil }
        let canJoin = lockedIn.contains { $0.session?.isOpen == true }
        return Button {
            showsLockedIn = true
        } label: {
            HStack(spacing: 10) {
                AvatarStack(names: lockedIn.prefix(3).map(\.name))
                VStack(alignment: .leading, spacing: 2) {
                    if lockedIn.isEmpty {
                        Text("No friends locked in")
                            .font(MosaicFont.poppins(13, relativeTo: .subheadline))
                    } else {
                        Text("^[\(lockedIn.count) friend](inflect: true) locked in")
                            .font(MosaicFont.poppins(13, relativeTo: .subheadline))
                    }
                    Text(canJoin ? "See who you can join" : "See your friends")
                        .font(MosaicFont.poppins(11, relativeTo: .caption2))
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)
            }
            .foregroundStyle(Color.textPrimary)
            .contentShape(.rect)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("feed.lockedIn")
    }

    // MARK: - Data

    private var shownName: String {
        displayName.isEmpty ? String(localized: "You") : displayName
    }

    /// Your posts and friends', newest first.
    private var posts: [FeedPost] {
        let mine = myPosts.map { session in
            FeedPost(
                id: session.id,
                authorName: shownName,
                isMine: true,
                startedAt: session.startedAt,
                duration: session.duration(),
                category: session.category,
                title: session.displayTitle,
                note: session.note,
                photo: session.photo,
                kudos: 0,
                joinedFriendName: session.joinedFriendName
            )
        }
        return (mine + friendPosts).sorted { $0.startedAt.addingTimeInterval($0.duration) > $1.startedAt.addingTimeInterval($1.duration) }
    }

    private var leaderboard: [LeaderboardEntry] {
        let now = Date.now
        let range = FocusStats.recentRange(days: 7, endingAt: now, calendar: .current)
        let mySeconds = FocusStats.totalSeconds(of: sessions.map { $0.interval(until: now) }, in: range)
        let me = LeaderboardEntry(id: "me", name: shownName, seconds: mySeconds, isMe: true)
        let others = friends.map {
            LeaderboardEntry(id: $0.id.uuidString, name: $0.name, seconds: $0.weeklySeconds, isMe: false)
        }
        return (others + [me]).sorted { $0.seconds > $1.seconds }
    }

    private func load() async {
        async let friends = service.friends()
        async let posts = service.posts()
        self.friends = (try? await friends) ?? []
        friendPosts = (try? await posts) ?? []
    }

    private func toggleKudos(for post: FeedPost) {
        guard !post.isMine else { return }
        if kudosGiven.contains(post.id) {
            kudosGiven.remove(post.id)
        } else {
            kudosGiven.insert(post.id)
        }
    }
}

/// Up to three overlapping avatars.
private struct AvatarStack: View {
    let names: [String]

    var body: some View {
        HStack(spacing: -Spacing.s) {
            if names.isEmpty {
                Avatar(name: "")
            }
            ForEach(Array(names.enumerated()), id: \.offset) { _, name in
                Avatar(name: name, isHighlighted: true)
                    .overlay(Circle().stroke(Color.surfaceBase, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    FeedView()
        .previewEnvironment()
}
