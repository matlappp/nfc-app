import SwiftData
import SwiftUI

// MARK: - Time

/// Clock text for a room. Elapsed time is always recomputed from a start date.
nonisolated enum RoomTime {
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

/// Whether a person in a room is locked in. Unknown status is not treated as activity.
enum RoomPresence: Equatable {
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

/// Someone in the room, mapped from a session or a friend. Not stored.
struct RoomPerson: Identifiable, Equatable {
    let id: String
    var name: String
    var isViewer: Bool
    var presence: RoomPresence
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

/// The room the viewer is in, built from the session and the friends already loaded.
struct RoomPresentation: Equatable {
    var title: String
    var category: SessionCategory?
    var roomStartedAt: Date
    var members: [RoomPerson]
    var viewerIsLockedIn: Bool
    /// A room you started closes when you unlock. A friend's room stays open.
    var hasEnded: Bool

    var lockedInCount: Int {
        members.filter(\.presence.isLockedIn).count
    }

    var viewer: RoomPerson? {
        members.first { $0.isViewer }
    }

    /// The viewer first, then everyone else in the room's order.
    var orderedMembers: [RoomPerson] {
        guard let viewer else { return members }
        return [viewer] + members.filter { !$0.isViewer }
    }

    /// Up to three other people, then the viewer. The count is separate.
    var previewMembers: [RoomPerson] {
        Array(members.filter { !$0.isViewer }.prefix(3)) + members.filter(\.isViewer)
    }

    static func make(
        session: FocusSession,
        friends: [Friend],
        rooms: [FocusRoom],
        viewerName: String
    ) -> RoomPresentation {
        let joined = rooms.first { room in
            guard let host = friends.first(where: { $0.id == room.hostID }) else { return false }
            return host.name == session.joinedFriendName
        }
        let trimmed = viewerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? String(localized: "You") : trimmed
        var members = [
            RoomPerson(
                id: "viewer",
                name: name,
                isViewer: true,
                presence: session.isActive ? .lockedIn(since: session.startedAt) : .notLocked,
                friendID: nil
            ),
        ]
        if let joined {
            for id in joined.participantIDs {
                guard let friend = friends.first(where: { $0.id == id }) else { continue }
                members.append(person(from: friend))
            }
        }
        return RoomPresentation(
            title: session.displayTitle,
            category: session.category ?? joined?.category,
            roomStartedAt: joined?.startedAt ?? session.startedAt,
            members: members,
            viewerIsLockedIn: session.isActive,
            hasEnded: !session.isActive && session.joinedFriendName == nil
        )
    }

    private static func person(from friend: Friend) -> RoomPerson {
        let presence: RoomPresence
        if !friend.sharesLiveStatus {
            presence = .unavailable
        } else if friend.isLockedIn, let started = friend.session?.startedAt {
            presence = .lockedIn(since: started)
        } else {
            presence = .notLocked
        }
        return RoomPerson(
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
private struct RoomAvatar: View {
    let person: RoomPerson
    var fill: Color
    var foreground: Color
    var ring: Color?
    var showsPresence = true

    @ScaledMetric private var scaled: CGFloat

    init(
        person: RoomPerson,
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

// MARK: - Your room card

/// Compact card for the room you're in. Shown only after the lock-in has succeeded.
struct YourRoomCard: View {
    let room: RoomPresentation
    var onViewRoom: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let category = room.category {
                    CategoryLabel(category: category)
                        .appText(.caption)
                }
                Spacer(minLength: 4)
                if room.viewerIsLockedIn {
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

            Text(room.title)
                .appText(.headline)
                .foregroundStyle(Color.actionOnPrimary)
                .fixedSize(horizontal: false, vertical: true)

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

            Button(action: onViewRoom) {
                HStack {
                    Text("View room")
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
            .accessibilityHint("Opens the room without ending your session")
            .accessibilityIdentifier("friends.viewRoom")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.actionPrimary, in: .rect(cornerRadius: Radius.m, style: .continuous))
    }

    private var participantSummary: some View {
        HStack(spacing: 8) {
            HStack(spacing: -6) {
                ForEach(room.previewMembers) { person in
                    RoomAvatar(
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
            Text("\(room.members.count) in room")
                .appText(.caption)
                .foregroundStyle(Color.actionOnPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func elapsed(at now: Date) -> some View {
        let seconds = room.viewer?.presence.elapsed(at: now)
        return VStack(alignment: .trailing, spacing: 2) {
            Text(seconds.map(RoomTime.compact) ?? "—")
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
        .accessibilityLabel(seconds.map { Text("Your elapsed time, \(RoomTime.spoken($0))") } ?? Text("Your elapsed time"))
    }
}

// MARK: - Room

/// The room you're in. Back returns to Friends and leaves the lock running.
struct ActiveRoomView: View {
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.displayName) private var displayName = ""
    @State private var friends: [Friend]
    @State private var rooms: [FocusRoom]

    private let sessionID: UUID
    private let service: any SocialService = SampleSocialService()

    init(sessionID: UUID, friends: [Friend], rooms: [FocusRoom]) {
        self.sessionID = sessionID
        _friends = State(initialValue: friends)
        _rooms = State(initialValue: rooms)
    }

    var body: some View {
        Group {
            if let session {
                ActiveRoomScreen(room: presentation(for: session), friends: friends, rooms: rooms)
            } else {
                Text("This room is unavailable.")
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .claspPage()
                    .claspTitle(Text("Room"))
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private var session: FocusSession? {
        sessions.first { $0.id == sessionID }
    }

    private func presentation(for session: FocusSession) -> RoomPresentation {
        RoomPresentation.make(session: session, friends: friends, rooms: rooms, viewerName: displayName)
    }

    private func load() async {
        async let loadedFriends = service.friends()
        async let loadedRooms = service.rooms()
        if let loadedFriends = try? await loadedFriends { friends = loadedFriends }
        if let loadedRooms = try? await loadedRooms { rooms = loadedRooms }
    }
}

private struct ActiveRoomScreen: View {
    let room: RoomPresentation
    let friends: [Friend]
    let rooms: [FocusRoom]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8, alignment: .top), count: count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                header
                members
            }
            .padding(.horizontal, 20)
            .padding(.top, Spacing.m)
            .padding(.bottom, Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if room.viewerIsLockedIn {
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
            }
        }
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .claspTitle(Text("Room"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                InviteLink(title: "Invite a friend", iconOnly: true)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let category = room.category {
                CategoryLabel(category: category)
                    .appText(.caption)
                    .foregroundStyle(category.color)
            }
            Text(room.title)
                .appText(.title)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    lockedCount
                    Rectangle()
                        .fill(Color.lineSubtle)
                        .frame(width: 1, height: 12)
                        .accessibilityHidden(true)
                    started
                }
                VStack(alignment: .leading, spacing: 5) {
                    lockedCount
                    started
                }
            }
            if room.hasEnded {
                Text("This room has ended.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var lockedCount: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(room.lockedInCount > 0 ? Color.statusLive : Color.textTertiary)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text("\(room.lockedInCount) locked in")
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
        }
    }

    private var started: some View {
        Text("Started \(room.roomStartedAt, format: .dateTime.hour().minute())")
            .appText(.footnote)
            .foregroundStyle(Color.textSecondary)
    }

    private var members: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Members")
            if room.members.isEmpty {
                Text("No members in this room.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    LazyVGrid(columns: columns, alignment: .center, spacing: 20) {
                        ForEach(room.orderedMembers) { person in
                            memberCell(person, now: context.date)
                        }
                    }
                }
            }
            if room.members.count == 1, !room.hasEnded {
                Text("Friends can join once Clasp has accounts.")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func memberCell(_ person: RoomPerson, now: Date) -> some View {
        if person.isViewer {
            RoomMemberCell(person: person, now: now, accent: room.category?.color)
        } else if let friendID = person.friendID, let profile = profile(for: friendID) {
            NavigationLink {
                profile
            } label: {
                RoomMemberCell(person: person, now: now, accent: room.category?.color)
            }
            .buttonStyle(.plain)
        } else {
            RoomMemberCell(person: person, now: now, accent: room.category?.color)
        }
    }

    private func profile(for id: UUID) -> FriendProfileView? {
        guard let friend = friends.first(where: { $0.id == id }) else { return nil }
        let room = rooms.first { $0.participantIDs.contains(id) }
        let host = room.flatMap { item in friends.first { $0.id == item.hostID } }
        return FriendProfileView(friend: friend, room: room, host: host)
    }
}

private struct RoomMemberCell: View {
    let person: RoomPerson
    let now: Date
    var accent: Color?

    private var timerText: String {
        if let seconds = person.presence.elapsed(at: now) {
            return RoomTime.digital(seconds)
        }
        switch person.presence {
        case .notLocked: return String(localized: "Not locked")
        case .unavailable, .lockedIn: return "—"
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            RoomAvatar(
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
            return Text("Locked in for \(RoomTime.spoken(seconds))")
        }
        switch person.presence {
        case .notLocked: return Text("Not locked in")
        case .unavailable, .lockedIn: return Text("Status unavailable")
        }
    }
}

#Preview("Your room") {
    ScrollView {
        YourRoomCard(room: .preview, onViewRoom: {})
            .padding(20)
    }
    .claspPage()
    .previewEnvironment()
}

#Preview("Room") {
    NavigationStack {
        ActiveRoomScreen(room: .preview, friends: [], rooms: [])
    }
    .previewEnvironment()
}

extension RoomPresentation {
    fileprivate static let preview = RoomPresentation(
        title: "Orgo midterm review",
        category: .study,
        roomStartedAt: .now.addingTimeInterval(-52 * 60),
        members: [
            RoomPerson(id: "you", name: "You", isViewer: true, presence: .lockedIn(since: .now.addingTimeInterval(-(24 * 60 + 16))), friendID: nil),
            RoomPerson(id: "maya", name: "Maya Chen", isViewer: false, presence: .lockedIn(since: .now.addingTimeInterval(-(53 * 60 + 12))), friendID: nil),
            RoomPerson(id: "emma", name: "Emma Wilson", isViewer: false, presence: .lockedIn(since: .now.addingTimeInterval(-(42 * 60 + 5))), friendID: nil),
            RoomPerson(id: "noah", name: "Noah Singh", isViewer: false, presence: .lockedIn(since: .now.addingTimeInterval(-(35 * 60 + 43))), friendID: nil),
            RoomPerson(id: "sam", name: "Sam Okafor", isViewer: false, presence: .notLocked, friendID: nil),
        ],
        viewerIsLockedIn: true,
        hasEnded: false
    )
}
