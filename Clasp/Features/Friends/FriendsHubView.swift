import SwiftData
import SwiftUI

/// Friends, in order: the group you're locking in with, your groups, solo sessions, challenges, and friends.
struct FriendsHubView: View {
    @Environment(ClaspController.self) private var clasp
    @Query(sort: \FocusChallenge.createdAt) private var challenges: [FocusChallenge]
    @Query(sort: \FocusGroup.createdAt) private var savedGroups: [FocusGroup]
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.answeredInvites) private var answeredInvites = ""
    @AppStorage(AppStorageKey.displayName) private var displayName = ""

    @State private var friends: [Friend] = []
    @State private var sampleGroups: [FriendGroup] = []
    @State private var invites: [ChallengeInvite] = []
    @State private var isSearching = false
    @State private var query = ""
    @State private var sheet: HubSheet?
    /// The group screen to push. Set when a lock-in succeeds, and from a group card.
    @State private var route: GroupRoute?
    @FocusState private var searchIsFocused: Bool

    private let service: any SocialService = SampleSocialService()

    var body: some View {
        NavigationStack {
            hub
        }
    }

    private var hub: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                liveOverview
                yourGroupSection
                Rule()
                groupsSection
                Rule()
                soloSection
                Rule()
                challengeSection
                Rule()
                directory
                Text("Friends and sample groups stay here until Clasp has accounts. Groups you create stay on this iPhone.")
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
        .claspTitle(Text("Groups"), large: true)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                InviteLink(title: "Add friend")
            }
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .session(let id):
                GroupScreen(sessionID: id, friends: friends, sampleGroups: sampleGroups)
            case .group(let id):
                GroupScreen(groupID: id, friends: friends, sampleGroups: sampleGroups)
            }
        }
        .onChange(of: clasp.activeSession?.id) { _, newID in
            guard let session = clasp.activeSession, session.id == newID, session.isActive, session.isSharedLockIn else { return }
            if case .group(let id) = route, id == session.groupID { return }
            route = .session(session.id)
        }
        .sheet(item: $sheet) { sheet in
            Group {
                switch sheet {
                case .newGroup:
                    NewGroupView(friends: friends)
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

    /// A count, not its own section. The five sections start underneath.
    private var liveOverview: some View {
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
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The session you're in, once locking in with a group has succeeded.
    private var yourSession: FocusSession? {
        guard let session = clasp.activeSession, session.isActive, session.isSharedLockIn else { return nil }
        return session
    }

    private var yourGroupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Your group")
            if let session = yourSession {
                YourGroupCard(group: GroupPresentation.make(
                    group: group(for: session),
                    session: session,
                    friends: friends,
                    viewerName: displayName
                )) {
                    route = .session(session.id)
                }
            } else {
                Text("You're not locking in with a group.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var groupsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Groups") {
                HStack(spacing: 8) {
                    SectionCaption(text: Text(allGroups.count, format: .number))
                    Button {
                        sheet = .newGroup
                    } label: {
                        Label("New", systemImage: "plus")
                            .labelStyle(.titleAndIcon)
                            .appText(.caption)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("friends.newGroup")
                }
            }
            if allGroups.isEmpty {
                Text("Make a group with friends, then lock in together.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            } else if listedGroups.isEmpty {
                Text("You're locking in with your only group.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            } else {
                let firstLiveID = listedGroups.first { $0.live != nil }?.id
                ForEach(listedGroups) { group in
                    Button {
                        route = .group(group.id)
                    } label: {
                        GroupCard(
                            group: group,
                            members: members(of: group),
                            isFeatured: yourSession == nil && group.id == firstLiveID
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the group")
                }
            }
            if clasp.isClasped, !listedGroups.isEmpty {
                Text("You're locked in. Unlock first to lock in with another group.")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var soloSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(soloFriends.count == 1 ? "Solo session" : "Solo sessions")
            if soloFriends.isEmpty {
                Text("No friends are locking in on their own.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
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
            SectionHeader("Friends") {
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

    private var allGroups: [FriendGroup] {
        let local = savedGroups.map(\.friendGroup)
        let localIDs = Set(local.map(\.id))
        let merged = local + sampleGroups.filter { !localIDs.contains($0.id) }
        return merged.sorted { lhs, rhs in
            let lhsLive = lhs.live != nil
            let rhsLive = rhs.live != nil
            if lhsLive != rhsLive { return lhsLive }
            if let left = lhs.live, let right = rhs.live, left.participantIDs.count != right.participantIDs.count {
                return left.participantIDs.count > right.participantIDs.count
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// Groups other than the one you're locking in with. That one is in Your group.
    private var listedGroups: [FriendGroup] {
        guard let session = yourSession else { return allGroups }
        return allGroups.filter { group in
            if let id = session.groupID { return group.id != id }
            if let joined = session.joinedFriendName,
               let hostID = group.live?.hostID,
               friend(hostID)?.name == joined {
                return false
            }
            return true
        }
    }

    /// Friends locked in on their own, rather than with a group.
    private var soloFriends: [Friend] {
        let inGroups = Set(allGroups.compactMap(\.live).flatMap(\.participantIDs))
        return friends.filter { $0.isLockedIn && !inGroups.contains($0.id) }
    }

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

    private func members(of group: FriendGroup) -> [Friend] {
        group.memberIDs.compactMap(friend)
    }

    private func group(for session: FocusSession) -> FriendGroup? {
        if let id = session.groupID {
            return allGroups.first { $0.id == id }
        }
        if let joined = session.joinedFriendName {
            return allGroups.first { group in
                guard let hostID = group.live?.hostID else { return false }
                return friend(hostID)?.name == joined
            }
        }
        return nil
    }

    private func profile(_ friend: Friend) -> FriendProfileView {
        let group = allGroups.first { $0.live?.participantIDs.contains(friend.id) == true }
        let host = group?.live.flatMap { self.friend($0.hostID) }
        return FriendProfileView(friend: friend, group: group, host: host)
    }

    private func load() async {
        async let friends = service.friends()
        async let groups = service.groups()
        async let invites = service.challengeInvites()
        self.friends = (try? await friends) ?? []
        self.sampleGroups = (try? await groups) ?? []
        self.invites = (try? await invites) ?? []
    }

    private enum GroupRoute: Hashable {
        case session(UUID)
        case group(UUID)
    }

    private enum HubSheet: Identifiable {
        case newGroup, newChallenge
        case invite(ChallengeInvite)

        var id: String {
            switch self {
            case .newGroup: "new-group"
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
    FriendsHubView()
        .previewEnvironment()
}
