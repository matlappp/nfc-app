import SwiftData
import SwiftUI

/// Friends: the room you're in, their open rooms and solo sessions, your challenges, and everyone you've added.
struct FriendsHubView: View {
    @Environment(ClaspController.self) private var clasp
    @Query(sort: \FocusChallenge.createdAt) private var challenges: [FocusChallenge]
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.answeredInvites) private var answeredInvites = ""
    @AppStorage(AppStorageKey.displayName) private var displayName = ""

    @State private var friends: [Friend] = []
    @State private var rooms: [FocusRoom] = []
    @State private var invites: [ChallengeInvite] = []
    @State private var isSearching = false
    @State private var query = ""
    @State private var sheet: HubSheet?
    /// The room screen to push. Set when a lock-in succeeds, and again from View room.
    @State private var openRoomSessionID: UUID?
    /// A room to start once its sheet has closed, so the scan and any error appear over this screen.
    @State private var pendingRoom: (mode: BlockMode, lockIn: LockInContext)?
    @FocusState private var searchIsFocused: Bool

    private let service: any SocialService = SampleSocialService()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                liveOverview
                yourRoomSection
                openRooms
                if !soloFriends.isEmpty {
                    soloSection
                }
                Rule()
                challengeSection
                Rule()
                directory
                Text("Friends here are samples until Clasp has accounts.")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, Spacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .claspTitle(Text("Friends"), large: true)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                InviteLink(title: "Add friend")
            }
        }
        .navigationDestination(item: $openRoomSessionID) { id in
            ActiveRoomView(sessionID: id, friends: friends, rooms: rooms)
        }
        .onChange(of: clasp.activeSession?.id) { _, newID in
            guard let session = clasp.activeSession, session.id == newID, session.isActive else { return }
            guard session.isRoom == true || session.joinedFriendName != nil else { return }
            openRoomSessionID = session.id
        }
        .sheet(item: $sheet, onDismiss: startPendingRoom) { sheet in
            Group {
                switch sheet {
                case .startRoom:
                    StartRoomView { mode, lockIn in
                        pendingRoom = (mode, lockIn)
                    }
                case .newChallenge:
                    NewChallengeView(friends: friends)
                case .invite(let invite):
                    InvitationView(invite: invite)
                }
            }
            .claspSheet()
        }
        .task { await load() }
        .refreshable { await load() }
    }

    // MARK: - Sections

    private var liveOverview: some View {
        HStack {
            HStack(spacing: 7) {
                Circle()
                    .fill(Color.statusLive)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text("^[\(friends.filter(\.isLockedIn).count) friend](inflect: true) locked in")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button {
                sheet = .startRoom
            } label: {
                Label("Start room", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
                    .appText(.caption)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(clasp.isClasped)
            .opacity(clasp.isClasped ? 0.4 : 1)
            .accessibilityIdentifier("friends.startRoom")
        }
    }

    /// The session you're in, once starting or joining a room has succeeded.
    private var yourSession: FocusSession? {
        guard let session = clasp.activeSession, session.isActive else { return nil }
        guard session.isRoom == true || session.joinedFriendName != nil else { return nil }
        return session
    }

    @ViewBuilder
    private var yourRoomSection: some View {
        if let session = yourSession {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Your room")
                YourRoomCard(room: RoomPresentation.make(
                    session: session,
                    friends: friends,
                    rooms: rooms,
                    viewerName: displayName
                )) {
                    openRoomSessionID = session.id
                }
            }
        }
    }

    /// Open rooms, without the one you just joined.
    private var otherRooms: [FocusRoom] {
        guard let name = yourSession?.joinedFriendName else { return rooms }
        return rooms.filter { friend($0.hostID)?.name != name }
    }

    private var openRooms: some View {
        let listed = otherRooms
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Open rooms") {
                SectionCaption(text: Text("\(listed.count) open"))
            }
            if listed.isEmpty {
                Text("No open rooms right now.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .padding(.vertical, 12)
            }
            ForEach(listed) { room in
                if let host = friend(room.hostID) {
                    RoomCard(
                        room: room,
                        host: host,
                        participants: room.participantIDs.compactMap(friend),
                        isFeatured: yourSession == nil && room.id == listed.first?.id
                    )
                }
            }
            if clasp.isClasped && yourSession == nil && !listed.isEmpty {
                Text("You're locked in. Unlock first to join someone else.")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    /// Friends locked in on their own, rather than in a room.
    private var soloFriends: [Friend] {
        let inRooms = Set(rooms.flatMap(\.participantIDs))
        return friends.filter { $0.isLockedIn && !inRooms.contains($0.id) }
    }

    private var soloSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(soloFriends.count == 1 ? "Solo session" : "Solo sessions")
            ForEach(soloFriends) { friend in
                if let session = friend.session {
                    NavigationLink {
                        profile(friend)
                    } label: {
                        SoloRow(friend: friend, session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var challengeSection: some View {
        let pending = invites.filter { !answeredIDs.contains($0.id.uuidString) }
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Challenges") {
                Button {
                    sheet = .newChallenge
                } label: {
                    Label("New", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                        .appText(.caption)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("friends.newChallenge")
            }
            if challenges.isEmpty && pending.isEmpty {
                Text("Create a focus challenge with your friends.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            ForEach(challenges) { challenge in
                NavigationLink {
                    ChallengeDetailView(challenge: challenge)
                } label: {
                    ChallengeCard(challenge: challenge, progress: challenge.progress(from: sessions))
                }
                .buttonStyle(.plain)
            }
            ForEach(pending) { invite in
                Button {
                    sheet = .invite(invite)
                } label: {
                    HStack {
                        Text("Invitation from \(invite.senderName)")
                            .appText(.caption)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var directory: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("All friends") {
                HStack(spacing: 4) {
                    Text(friends.count, format: .number)
                        .appText(.caption)
                        .foregroundStyle(Color.textSecondary)
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isSearching.toggle()
                            if !isSearching { query = "" }
                        }
                        searchIsFocused = isSearching
                    } label: {
                        Image(systemName: isSearching ? "xmark" : "magnifyingglass")
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isSearching ? Text("Close search") : Text("Search friends"))
                    .accessibilityIdentifier("friends.search")
                }
            }
            if isSearching {
                TextField("Search friends", text: $query)
                    .appText(.body)
                    .focused($searchIsFocused)
                    .autocorrectionDisabled()
                    .padding(12)
                    .cardSurface(cornerRadius: Radius.button)
            }
            if visibleFriends.isEmpty {
                Text(query.isEmpty ? "No friends yet." : "No matching friends.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .padding(.vertical, 12)
            }
            ForEach(visibleFriends) { friend in
                NavigationLink {
                    profile(friend)
                } label: {
                    FriendRow(friend: friend)
                }
                .buttonStyle(.plain)
                if friend.id != visibleFriends.last?.id {
                    Rule()
                        .padding(.leading, 48)
                }
            }
        }
    }

    // MARK: - Data

    private var visibleFriends: [Friend] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = friends.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return needle.isEmpty ? sorted : sorted.filter { $0.name.localizedCaseInsensitiveContains(needle) }
    }

    private var answeredIDs: Set<String> {
        Set(answeredInvites.split(separator: ",").map(String.init))
    }

    private func friend(_ id: Friend.ID) -> Friend? {
        friends.first { $0.id == id }
    }

    private func profile(_ friend: Friend) -> FriendProfileView {
        let room = rooms.first { $0.participantIDs.contains(friend.id) }
        return FriendProfileView(friend: friend, room: room, host: room.flatMap { self.friend($0.hostID) })
    }

    private func load() async {
        async let friends = service.friends()
        async let rooms = service.rooms()
        async let invites = service.challengeInvites()
        self.friends = (try? await friends) ?? []
        self.rooms = (try? await rooms) ?? []
        self.invites = (try? await invites) ?? []
    }

    private func startPendingRoom() {
        guard let room = pendingRoom else { return }
        pendingRoom = nil
        Task { await clasp.clasp(with: room.mode, for: room.lockIn) }
    }

    private enum HubSheet: Identifiable {
        case startRoom, newChallenge
        case invite(ChallengeInvite)

        var id: String {
            switch self {
            case .startRoom: "start-room"
            case .newChallenge: "new-challenge"
            case .invite(let invite): invite.id.uuidString
            }
        }
    }
}

/// A friend locked in on their own. Solo sessions can't be joined.
private struct SoloRow: View {
    let friend: Friend
    let session: FriendSession

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: friend.name, style: .tinted(session.category.color), size: 34)
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.name)
                    .appText(.callout)
                Label(session.title, systemImage: session.category.symbol)
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                ElapsedText(since: session.startedAt)
                    .appText(.title)
                Label("Solo", systemImage: "lock")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct FriendRow: View {
    let friend: Friend

    var body: some View {
        HStack(spacing: 12) {
            Avatar(
                name: friend.name,
                style: friend.isLockedIn ? .tinted(SessionCategory.color(of: friend.session?.category)) : .muted,
                isLive: friend.isLockedIn,
                size: 35
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(friend.name)
                    .appText(.callout)
                friend.statusText
                    .appText(.footnote)
                    .foregroundStyle(friend.isLockedIn ? Color.statusLive : Color.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

extension Friend {
    /// "Locked in · Study", "Not locked in" or "Status not shared".
    var statusText: Text {
        if !sharesLiveStatus {
            return Text("Status not shared")
        }
        if let session {
            return Text("Locked in · \(String(localized: session.category.title))")
        }
        return Text("Not locked in")
    }
}

/// How long something's been running, updated every minute.
struct ElapsedText: View {
    let since: Date

    var body: some View {
        TimelineView(.everyMinute) { context in
            let elapsed = max(0, context.date.timeIntervalSince(since))
            Text(DurationFormat.short(elapsed))
                .monospacedDigit()
                .accessibilityLabel(DurationFormat.spoken(elapsed))
        }
    }
}

/// Shares a link to Clasp, to invite someone.
struct InviteLink: View {
    let title: LocalizedStringKey
    var iconOnly = false

    var body: some View {
        ShareLink(item: AppConfig.shareURL, message: Text("I'm using Clasp to spend less time on my phone. Want to lock in with me?")) {
            if iconOnly {
                Image(systemName: "person.badge.plus")
            } else {
                Label(title, systemImage: "person.badge.plus")
            }
        }
        .accessibilityLabel(Text(title))
    }
}

#Preview {
    NavigationStack {
        FriendsHubView()
    }
    .previewEnvironment()
}
