import SwiftData
import SwiftUI

/// Friends' posts and your own, newest first, with the way into the friends hub.
struct FeedView: View {
    @Query(filter: #Predicate<FocusSession> { $0.postedAt != nil }, sort: \FocusSession.startedAt, order: .reverse)
    private var myPosts: [FocusSession]
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.displayName) private var displayName = ""
    @State private var friends: [Friend] = []
    @State private var friendPosts: [FeedPost] = []
    @State private var kudosGiven: Set<UUID> = []
    @State private var showsFriends = false
    @State private var editingSession: FocusSession?
    @State private var compactMosaic = false

    private let service: any SocialService = SampleSocialService()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    friendsButton
                    ForEach(posts) { post in
                        FeedPostCard(
                            post: post,
                            hasGivenKudos: kudosGiven.contains(post.id),
                            onKudos: { toggleKudos(for: post) },
                            onEdit: post.isMine ? { editingSession = myPosts.first { $0.id == post.id } } : nil
                        )
                    }
                    Text("Friends here are samples until Clasp has accounts.")
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 12)
                .padding(.top, Spacing.m)
                .padding(.bottom, Spacing.xl)
            }
            .claspPage()
            .claspTitle(Text("Feed"), large: true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ScrollView {
                            LeaderboardView(entries: leaderboard)
                                .padding(20)
                        }
                        .claspPage()
                        .claspTitle(Text("Leaderboard"), large: true)
                    } label: {
                        Label("Leaderboard", systemImage: "trophy")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    InviteLink(title: "Invite friends")
                }
            }
            .navigationDestination(isPresented: $showsFriends) {
                FriendsHubView()
            }
            .sheet(item: $editingSession) { session in
                SessionReviewView(session: session, isJustFinished: false)
                    .claspSheet()
            }
            .task {
                await load()
                #if DEBUG
                if DemoLaunch.current == .friends { showsFriends = true }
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

    private var friendsButton: some View {
        let lockedIn = friends.filter(\.isLockedIn)
        return Button {
            showsFriends = true
        } label: {
            HStack(spacing: 10) {
                AvatarStack(friends: Array(lockedIn.prefix(3)))
                VStack(alignment: .leading, spacing: 2) {
                    if lockedIn.isEmpty {
                        Text("No friends locked in")
                            .appText(.callout)
                    } else {
                        Text("^[\(lockedIn.count) friend](inflect: true) locked in")
                            .appText(.callout)
                    }
                    Text("Rooms, challenges and friends")
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            .foregroundStyle(Color.textPrimary)
            .contentShape(.rect)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("feed.friends")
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

/// Up to three overlapping avatars, the first on top.
private struct AvatarStack: View {
    let friends: [Friend]

    var body: some View {
        HStack(spacing: -6) {
            if friends.isEmpty {
                Avatar(name: "", style: .muted)
            }
            ForEach(Array(friends.enumerated()), id: \.element.id) { index, friend in
                Avatar(name: friend.name, style: .tinted(SessionCategory.color(of: friend.session?.category)))
                    .background(Color.surfaceBase, in: .circle)
                    .overlay(Circle().stroke(Color.surfaceBase, lineWidth: 2))
                    .zIndex(Double(friends.count - index))
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    FeedView()
        .previewEnvironment()
}
