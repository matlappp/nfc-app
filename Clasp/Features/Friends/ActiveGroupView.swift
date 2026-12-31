import SwiftData
import SwiftUI

// MARK: - Time

/// Clock text for a group lock-in. Elapsed time is always recomputed from a start date.
nonisolated enum GroupTime {
    /// "24:16", or "1:05:03" once an hour has passed.
    static func digital(_ seconds: TimeInterval) -> String {
        let value = max(0, Int(seconds))
        let hours = value / 3600
        let minutes = (value % 3600) / 60
        let secs = value % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// "24m 16s", or "1h 5m" once an hour has passed.
    static func compact(_ seconds: TimeInterval) -> String {
        let value = max(0, Int(seconds))
        let hours = value / 3600
        let minutes = (value % 3600) / 60
        let secs = value % 60
        if hours > 0 { return String(localized: "\(hours)h \(minutes)m") }
        if minutes > 0 { return String(localized: "\(minutes)m \(secs)s") }
        return String(localized: "\(secs)s")
    }

    static func spoken(_ seconds: TimeInterval) -> String {
        Duration.seconds(max(0, Int(seconds))).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .wide, maximumUnitCount: 3)
        )
    }
}

// MARK: - Presentation

/// Whether a person in a group is locked in. Unknown status is not treated as activity.
enum GroupPresence: Equatable {
    case lockedIn(since: Date)
    case notLocked
    case unavailable

    var isLockedIn: Bool {
        if case .lockedIn = self { return true }
        return false
    }

    func elapsed(at now: Date) -> TimeInterval? {
        guard case let .lockedIn(since) = self else { return nil }
        return max(0, now.timeIntervalSince(since))
    }
}

/// Someone in the group, mapped from a session or a friend. Not stored.
struct GroupMember: Identifiable, Equatable {
    let id: String
    var name: String
    var isViewer: Bool
    var presence: GroupPresence
    /// Set for a friend, so their profile can open.
    var friendID: UUID?

    var shortName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }

    var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "·" : String(letters).uppercased()
    }
}

/// The group the viewer is looking at, built from the session and the friends already loaded.
struct GroupPresentation: Equatable {
    var groupName: String
    var activityTitle: String
    var category: SessionCategory?
    /// When this group started locking in. Nil while the group is idle.
    var startedAt: Date?
    var members: [GroupMember]
    var viewerIsLockedIn: Bool
    /// Your session ended. The group itself stays.
    var hasEnded: Bool

    var lockedInCount: Int {
        members.filter(\.presence.isLockedIn).count
    }

    var othersAreLockingIn: Bool {
        members.contains { !$0.isViewer && $0.presence.isLockedIn }
    }

    var viewer: GroupMember? {
        members.first { $0.isViewer }
    }

    /// The viewer first, then everyone else in the group's order.
    var orderedMembers: [GroupMember] {
        guard let viewer else { return members }
        return [viewer] + members.filter { !$0.isViewer }
    }

    /// Up to three other people, then the viewer. The count is separate.
    var previewMembers: [GroupMember] {
        Array(members.filter { !$0.isViewer }.prefix(3)) + members.filter(\.isViewer)
    }

    static func make(
        group: FriendGroup?,
        session: FocusSession?,
        friends: [Friend],
        viewerName: String
    ) -> GroupPresentation {
        let isYours = session.map { sessionBelongs($0, to: group, friends: friends) } ?? false
        let trimmed = viewerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? String(localized: "You") : trimmed
        let viewerLocked = isYours && session?.isActive == true
        var members = [
            GroupMember(
                id: "viewer",
                name: name,
                isViewer: true,
                presence: viewerLocked ? .lockedIn(since: session?.startedAt ?? .now) : .notLocked,
                friendID: nil
            ),
        ]
        let liveIDs = Set(group?.live?.participantIDs ?? [])
        for entry in group?.roster ?? [] {
            if let friend = friends.first(where: { $0.id == entry.id }) {
                members.append(member(from: friend, liveIDs: liveIDs))
            } else {
                members.append(GroupMember(
                    id: entry.id.uuidString,
                    name: entry.name,
                    isViewer: false,
                    presence: .unavailable,
                    friendID: nil
                ))
            }
        }
        let activity: String
        if isYours, let session {
            activity = session.displayTitle
        } else if let title = group?.live?.title {
            activity = title
        } else {
            activity = group?.name ?? String(localized: "Group")
        }
        return GroupPresentation(
            groupName: group?.name ?? session?.groupName ?? activity,
            activityTitle: activity,
            category: (isYours ? session?.category : nil) ?? group?.live?.category ?? session?.category,
            startedAt: group?.live?.startedAt ?? (isYours ? session?.startedAt : nil),
            members: members,
            viewerIsLockedIn: viewerLocked,
            hasEnded: session != nil && isYours && session?.isActive == false
        )
    }

    private static func sessionBelongs(_ session: FocusSession, to group: FriendGroup?, friends: [Friend]) -> Bool {
        guard let group else { return session.isSharedLockIn }
        if session.groupID == group.id { return true }
        if let joined = session.joinedFriendName,
           let hostID = group.live?.hostID,
           friends.first(where: { $0.id == hostID })?.name == joined {
            return true
        }
        return false
    }

    private static func member(from friend: Friend, liveIDs: Set<Friend.ID>) -> GroupMember {
        let presence: GroupPresence
        if !friend.sharesLiveStatus {
            presence = .unavailable
        } else if liveIDs.contains(friend.id), friend.isLockedIn, let started = friend.session?.startedAt {
            presence = .lockedIn(since: started)
        } else {
            presence = .notLocked
        }
        return GroupMember(
            id: friend.id.uuidString,
            name: friend.name,
            isViewer: false,
            presence: presence,
            friendID: friend.id
        )
    }
}

// MARK: - Avatar

/// Initials, with a ring for you and a green dot only when lock-in is confirmed.
private struct GroupAvatar: View {
    let person: GroupMember
    var fill: Color
    var foreground: Color
    var ring: Color?
    var showsPresence = true

    @ScaledMetric private var scaled: CGFloat

    init(
        person: GroupMember,
        fill: Color,
        foreground: Color,
        ring: Color? = nil,
        showsPresence: Bool = true,
        size: CGFloat = 58
    ) {
        self.person = person
        self.fill = fill
        self.foreground = foreground
        self.ring = ring
        self.showsPresence = showsPresence
        _scaled = ScaledMetric(wrappedValue: size)
    }

    var body: some View {
        Text(verbatim: person.initials)
            .font(ClaspFont.tick(scaled * 0.32))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: scaled, height: scaled)
            .foregroundStyle(foreground)
            .background(fill, in: Circle())
            .overlay {
                if let ring {
                    Circle().strokeBorder(ring, lineWidth: 2)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showsPresence, person.presence.isLockedIn {
                    Circle()
                        .fill(Color.statusLive)
                        .frame(width: scaled * 0.22, height: scaled * 0.22)
                        .overlay(Circle().stroke(Color.surfaceBase, lineWidth: 1.5))
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Your group card

/// Compact card for the group you're locking in with. Shown only after the lock-in has succeeded.
struct YourGroupCard: View {
    let group: GroupPresentation
    var onViewGroup: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let category = group.category {
                    CategoryLabel(category: category)
                        .appText(.caption)
                }
                Spacer(minLength: 4)
                if group.viewerIsLockedIn {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color.statusLive)
                            .frame(width: 7, height: 7)
                            .accessibilityHidden(true)
                        Text("Locked in")
                            .appText(.caption)
                    }
                }
            }
            .foregroundStyle(Color.actionOnPrimary)

            Text(group.groupName)
                .appText(.headline)
                .foregroundStyle(Color.actionOnPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if group.activityTitle != group.groupName {
                Text(group.activityTitle)
                    .appText(.caption)
                    .foregroundStyle(Color.actionOnPrimary.opacity(0.8))
                    .lineLimit(2)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        participantSummary
                        Spacer(minLength: 0)
                        Rectangle()
                            .fill(Color.actionOnPrimary.opacity(0.28))
                            .frame(width: 1, height: 42)
                            .accessibilityHidden(true)
                        elapsed(at: context.date)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        participantSummary
                        elapsed(at: context.date)
                    }
                }
            }

            Button(action: onViewGroup) {
                HStack {
                    Text("View group")
                        .appText(.callout)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Color.actionPrimary)
                .padding(.horizontal, Spacing.m)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Color.actionOnPrimary, in: .rect(cornerRadius: Radius.button, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the group without ending your session")
            .accessibilityIdentifier("friends.viewGroup")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.actionPrimary, in: .rect(cornerRadius: Radius.m, style: .continuous))
    }

    private var participantSummary: some View {
        HStack(spacing: 8) {
            HStack(spacing: -6) {
                ForEach(group.previewMembers) { person in
                    GroupAvatar(
                        person: person,
                        fill: Color.actionOnPrimary.opacity(0.16),
                        foreground: Color.actionOnPrimary,
                        showsPresence: false,
                        size: 28
                    )
                    .padding(1.5)
                    .background(Color.actionPrimary, in: Circle())
                }
            }
            .accessibilityHidden(true)
            Text("\(group.lockedInCount) locked in")
                .appText(.caption)
                .foregroundStyle(Color.actionOnPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func elapsed(at now: Date) -> some View {
        let seconds = group.viewer?.presence.elapsed(at: now)
        return VStack(alignment: .trailing, spacing: 2) {
            Text(seconds.map(GroupTime.compact) ?? "—")
                .font(ClaspFont.poppins(22, relativeTo: .title2))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text("Your elapsed time")
                .appText(.footnote)
                .opacity(0.72)
        }
        .foregroundStyle(Color.actionOnPrimary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(seconds.map { Text("Your elapsed time, \(GroupTime.spoken($0))") } ?? Text("Your elapsed time"))
    }
}

// MARK: - Group

/// A group: who's in it, and the lock-in when there is one. Back returns to Friends and leaves a lock running.
struct GroupScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(ClaspController.self) private var clasp
    @Query private var sessions: [FocusSession]
    @Query private var savedGroups: [FocusGroup]
    @AppStorage(AppStorageKey.displayName) private var displayName = ""

    @State private var friends: [Friend]
    @State private var sampleGroups: [FriendGroup]
    @State private var isLockingIn = false
    @State private var pending: (mode: BlockMode, lockIn: LockInContext)?
    @State private var deletesOnDisappear = false

    private let sessionID: UUID?
    private let groupID: UUID?
    private let service: any SocialService = SampleSocialService()

    init(sessionID: UUID? = nil, groupID: UUID? = nil, friends: [Friend], sampleGroups: [FriendGroup]) {
        self.sessionID = sessionID
        self.groupID = groupID
        _friends = State(initialValue: friends)
        _sampleGroups = State(initialValue: sampleGroups)
    }

    var body: some View {
        Group {
            if let presentation {
                GroupDetailScreen(
                    presentation: presentation,
                    group: group,
                    host: host,
                    friends: friends,
                    groups: groups,
                    canDelete: canDelete,
                    onLockIn: { isLockingIn = true },
                    onDelete: {
                        deletesOnDisappear = true
                        dismiss()
                    }
                )
            } else {
                Text("This group is unavailable.")
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .claspPage()
                    .claspTitle(Text("Group"))
            }
        }
        .sheet(isPresented: $isLockingIn, onDismiss: startPending) {
            if let group {
                GroupLockInView(group: group) { mode, lockIn in
                    pending = (mode, lockIn)
                }
                .claspSheet()
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .onDisappear {
            guard deletesOnDisappear, let saved = savedGroup else { return }
            context.delete(saved)
        }
    }

    private var groups: [FriendGroup] {
        let local = savedGroups.map(\.friendGroup)
        let localIDs = Set(local.map(\.id))
        return local + sampleGroups.filter { !localIDs.contains($0.id) }
    }

    private var session: FocusSession? {
        if let sessionID {
            return sessions.first { $0.id == sessionID }
        }
        guard let groupID else { return nil }
        return sessions.first { $0.isActive && $0.groupID == groupID }
    }

    private var group: FriendGroup? {
        if let groupID {
            return groups.first { $0.id == groupID }
        }
        guard let session else { return nil }
        if let id = session.groupID {
            return groups.first { $0.id == id }
        }
        if let joined = session.joinedFriendName {
            return groups.first { item in
                guard let hostID = item.live?.hostID else { return false }
                return friends.first { $0.id == hostID }?.name == joined
            }
        }
        return nil
    }

    private var host: Friend? {
        guard let hostID = group?.live?.hostID else { return nil }
        return friends.first { $0.id == hostID }
    }

    private var savedGroup: FocusGroup? {
        guard let id = group?.id else { return nil }
        return savedGroups.first { $0.id == id }
    }

    private var canDelete: Bool {
        savedGroup != nil && presentation?.viewerIsLockedIn != true
    }

    private var presentation: GroupPresentation? {
        if group == nil, session == nil { return nil }
        return GroupPresentation.make(group: group, session: session, friends: friends, viewerName: displayName)
    }

    private func load() async {
        async let loadedFriends = service.friends()
        async let loadedGroups = service.groups()
        if let loadedFriends = try? await loadedFriends { friends = loadedFriends }
        if let loadedGroups = try? await loadedGroups { sampleGroups = loadedGroups }
    }

    private func startPending() {
        guard let pending else { return }
        self.pending = nil
        let lockIn = pending
        Task { await clasp.clasp(with: lockIn.mode, for: lockIn.lockIn) }
    }
}

private struct GroupDetailScreen: View {
    @Environment(ClaspController.self) private var clasp
    let presentation: GroupPresentation
    let group: FriendGroup?
    let host: Friend?
    let friends: [Friend]
    let groups: [FriendGroup]
    let canDelete: Bool
    var onLockIn: () -> Void
    var onDelete: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isConfirmingDelete = false

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8, alignment: .top), count: count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                header
                members
                if canDelete {
                    Button("Delete group", role: .destructive) {
                        isConfirmingDelete = true
                    }
                    .appText(.callout)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .confirmationDialog("Delete this group?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                        Button("Delete group", role: .destructive, action: onDelete)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Spacing.m)
            .padding(.bottom, Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .claspTitle(Text("Group"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                InviteLink(title: "Invite a friend", iconOnly: true)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let category = presentation.category {
                CategoryLabel(category: category)
                    .appText(.caption)
                    .foregroundStyle(category.color)
            }
            Text(presentation.groupName)
                .appText(.title)
                .fixedSize(horizontal: false, vertical: true)
            if presentation.activityTitle != presentation.groupName {
                Text(presentation.activityTitle)
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    lockedCount
                    if presentation.startedAt != nil {
                        Rectangle()
                            .fill(Color.lineSubtle)
                            .frame(width: 1, height: 12)
                            .accessibilityHidden(true)
                        started
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    lockedCount
                    if presentation.startedAt != nil {
                        started
                    }
                }
            }
            if presentation.viewerIsLockedIn == false, presentation.othersAreLockingIn, presentation.hasEnded {
                Text("You unlocked. This group is still locking in.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            } else if presentation.hasEnded {
                Text("This lock-in has ended.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var lockedCount: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(presentation.lockedInCount > 0 ? Color.statusLive : Color.textTertiary)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text("\(presentation.lockedInCount) locked in")
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
        }
    }

    @ViewBuilder
    private var started: some View {
        if let startedAt = presentation.startedAt {
            Text("Started \(startedAt, format: .dateTime.hour().minute())")
                .appText(.footnote)
                .foregroundStyle(Color.textSecondary)
        }
    }

    private var members: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Members")
            if presentation.members.isEmpty {
                Text("No one is in this group yet.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    LazyVGrid(columns: columns, alignment: .center, spacing: 20) {
                        ForEach(presentation.orderedMembers) { person in
                            memberCell(person, now: context.date)
                        }
                    }
                }
            }
            if presentation.viewerIsLockedIn, presentation.lockedInCount <= 1, !presentation.hasEnded {
                Text("Friends can lock in with you once Clasp has accounts.")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func memberCell(_ person: GroupMember, now: Date) -> some View {
        if person.isViewer {
            GroupMemberCell(person: person, now: now, accent: presentation.category?.color)
        } else if let friendID = person.friendID, let profile = profile(for: friendID) {
            NavigationLink {
                profile
            } label: {
                GroupMemberCell(person: person, now: now, accent: presentation.category?.color)
            }
            .buttonStyle(.plain)
        } else {
            GroupMemberCell(person: person, now: now, accent: presentation.category?.color)
        }
    }

    private func profile(for id: UUID) -> FriendProfileView? {
        guard let friend = friends.first(where: { $0.id == id }) else { return nil }
        let liveGroup = groups.first { $0.live?.participantIDs.contains(id) == true }
        let liveHost = liveGroup?.live.flatMap { item in friends.first { $0.id == item.hostID } }
        return FriendProfileView(friend: friend, group: liveGroup, host: liveHost)
    }

    @ViewBuilder
    private var bottomBar: some View {
        if presentation.viewerIsLockedIn {
            HStack(spacing: 6) {
                Image(systemName: "wave.3.right")
                    .accessibilityHidden(true)
                Text("Tap your Clasp card to unlock.")
                    .multilineTextAlignment(.center)
            }
            .appText(.caption)
            .foregroundStyle(Color.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.m)
            .background(Color.surfaceBase)
            .accessibilityHint("Going back does not unlock your apps")
        } else if clasp.isClasped {
            Text("You're locked in. Unlock first to lock in with this group.")
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.m)
                .padding(.vertical, Spacing.m)
                .background(Color.surfaceBase)
        } else if let group, group.live != nil {
            JoinGroupButton(group: group, host: host, prominent: true)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.s)
                .background(Color.surfaceBase)
        } else if group != nil {
            Button(action: onLockIn) {
                Label("Lock in", systemImage: "wave.3.right")
            }
            .buttonStyle(.claspPrimary)
            .disabled(clasp.isScanning)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.s)
            .background(Color.surfaceBase)
            .accessibilityIdentifier("group.lockIn")
        }
    }
}

private struct GroupMemberCell: View {
    let person: GroupMember
    let now: Date
    var accent: Color?

    private var timerText: String {
        if let seconds = person.presence.elapsed(at: now) {
            return GroupTime.digital(seconds)
        }
        switch person.presence {
        case .notLocked: return String(localized: "Not locked")
        case .unavailable, .lockedIn: return "—"
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            GroupAvatar(
                person: person,
                fill: (accent ?? Color.textSecondary).opacity(0.16),
                foreground: accent ?? Color.textSecondary,
                ring: person.isViewer ? accent : nil
            )
            Text(person.isViewer ? "You" : person.shortName)
                .appText(.caption)
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
            Text(verbatim: timerText)
                .font(ClaspFont.poppins(person.presence.isLockedIn ? 15 : 11, relativeTo: .caption))
                .monospacedDigit()
                .foregroundStyle(person.presence.isLockedIn ? Color.textPrimary : Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(spokenStatus)
    }

    private var accessibilityName: Text {
        if person.isViewer {
            return person.name == String(localized: "You") ? Text("You") : Text("You, \(person.name)")
        }
        return Text(verbatim: person.name)
    }

    private var spokenStatus: Text {
        if let seconds = person.presence.elapsed(at: now) {
            return Text("Locked in for \(GroupTime.spoken(seconds))")
        }
        switch person.presence {
        case .notLocked: return Text("Not locked in")
        case .unavailable, .lockedIn: return Text("Status unavailable")
        }
    }
}

#Preview("Your group") {
    ScrollView {
        YourGroupCard(group: .preview, onViewGroup: {})
            .padding(20)
    }
    .claspPage()
    .previewEnvironment()
}

#Preview("Group") {
    NavigationStack {
        GroupDetailScreen(
            presentation: .preview,
            group: nil,
            host: nil,
            friends: [],
            groups: [],
            canDelete: false,
            onLockIn: {},
            onDelete: {}
        )
    }
    .previewEnvironment()
}

extension GroupPresentation {
    fileprivate static let preview = GroupPresentation(
        groupName: "Orgo crew",
        activityTitle: "Orgo midterm review",
        category: .study,
        startedAt: .now.addingTimeInterval(-52 * 60),
        members: [
            GroupMember(id: "you", name: "You", isViewer: true, presence: .lockedIn(since: .now.addingTimeInterval(-(24 * 60 + 16))), friendID: nil),
            GroupMember(id: "maya", name: "Maya Chen", isViewer: false, presence: .lockedIn(since: .now.addingTimeInterval(-(53 * 60 + 12))), friendID: nil),
            GroupMember(id: "emma", name: "Emma Wilson", isViewer: false, presence: .lockedIn(since: .now.addingTimeInterval(-(42 * 60 + 5))), friendID: nil),
            GroupMember(id: "noah", name: "Noah Singh", isViewer: false, presence: .lockedIn(since: .now.addingTimeInterval(-(35 * 60 + 43))), friendID: nil),
            GroupMember(id: "sam", name: "Sam Okafor", isViewer: false, presence: .notLocked, friendID: nil),
        ],
        viewerIsLockedIn: true,
        hasEnded: false
    )
}
