import SwiftData
import SwiftUI

/// A challenge in the hub's list: its name, who's in it, and progress in tiles.
struct ChallengeCard: View {
    let challenge: FocusChallenge
    let progress: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label(challenge.title, systemImage: "trophy")
                    .appText(.callout)
                    .lineLimit(2)
                Spacer()
                ChallengeTiles(goalMinutes: challenge.goalMinutes, progress: progress, size: 15)
            }
            Text("\(challenge.peopleText) · \(DurationFormat.short(progress)) / \(DurationFormat.short(challenge.goalSeconds))")
                .appText(.footnote)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(cornerRadius: Radius.button)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Up to eight tiles toward the goal, each half an hour unless the goal needs bigger ones.
struct ChallengeTiles: View {
    let goalMinutes: Int
    let progress: TimeInterval
    let size: CGFloat

    var body: some View {
        let goal = Double(max(1, goalMinutes))
        let count = min(8, max(1, Int((goal / 30).rounded(.up))))
        let each = goal / Double(count)
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                let fraction = min(1, max(0, (progress / 60 - Double(index) * each) / each))
                RoundedRectangle(cornerRadius: min(3, size / 4), style: .continuous)
                    .fill(Color.fillEmpty)
                    .overlay(alignment: .leading) {
                        Color.statusLive.frame(width: size * fraction)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: min(3, size / 4), style: .continuous))
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

extension FocusChallenge {
    var goalSeconds: TimeInterval { TimeInterval(goalMinutes * 60) }

    /// "You & Theo", "You, Maya & Emma" or "Just you".
    var peopleText: String {
        guard !friendNames.isEmpty else { return String(localized: "Just you") }
        let names = [String(localized: "You")] + friendNames.map { $0.split(separator: " ").first.map(String.init) ?? $0 }
        return names.formatted(.list(type: .and, width: .short))
    }
}

/// One challenge: progress, who's in it, and leaving it.
struct ChallengeDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var sessions: [FocusSession]
    let challenge: FocusChallenge
    @State private var isConfirmingDelete = false
    /// Deleted once the page has gone, so nothing reads it while it animates out.
    @State private var deletesOnDisappear = false

    var body: some View {
        let progress = challenge.progress(from: sessions)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(challenge.title)
                        .appText(.title)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(DurationFormat.short(progress))
                            .font(ClaspFont.poppins(39, relativeTo: .largeTitle))
                            .monospacedDigit()
                        Text("of \(DurationFormat.short(challenge.goalSeconds))")
                            .appText(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(DurationFormat.spoken(progress)) of \(DurationFormat.spoken(challenge.goalSeconds))")
                    ChallengeTiles(goalMinutes: challenge.goalMinutes, progress: progress, size: 30)
                    if progress >= challenge.goalSeconds {
                        Label("Goal reached", systemImage: "checkmark.circle.fill")
                            .appText(.callout)
                            .foregroundStyle(Color.statusLive)
                    }
                }
                Rule()
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader("With")
                    person(String(localized: "You"), style: .highlighted)
                    ForEach(challenge.friendNames, id: \.self) { name in
                        person(name, style: .neutral)
                    }
                }
                Rule()
                Text("Counts your locked time since \(challenge.createdAt, format: .dateTime.month(.abbreviated).day()). Friends' time joins once Clasp has accounts.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
                Button("Delete challenge", role: .destructive) {
                    isConfirmingDelete = true
                }
                .appText(.callout)
                .frame(maxWidth: .infinity, minHeight: 44)
                .confirmationDialog("Delete this challenge?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                    Button("Delete challenge", role: .destructive) {
                        deletesOnDisappear = true
                        dismiss()
                    }
                }
            }
            .padding(20)
        }
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .claspTitle(Text("Challenge"), large: true)
        .onDisappear {
            if deletesOnDisappear {
                context.delete(challenge)
            }
        }
    }

    private func person(_ name: String, style: Avatar.Style) -> some View {
        HStack(spacing: 12) {
            Avatar(name: name, style: style, size: 34)
            Text(name)
                .appText(.callout)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Name, goal and friends for a new challenge.
struct NewChallengeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let friends: [Friend]

    @State private var title = ""
    @State private var goalHours = 2
    @State private var chosen: Set<Friend.ID> = []

    private let goalOptions = [2, 5, 10, 20]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("Name")
                        TextField(defaultTitle, text: $title)
                            .appText(.headline)
                            .submitLabel(.done)
                            .padding(Spacing.m)
                            .cardSurface(cornerRadius: Radius.button)
                            .accessibilityIdentifier("challenge.title")
                    }
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("Goal", caption: "Locked time")
                        Picker("Goal", selection: $goalHours) {
                            ForEach(goalOptions, id: \.self) { hours in
                                Text(DurationFormat.short(TimeInterval(hours * 3600))).tag(hours)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        SectionHeader("With", caption: "Optional")
                        ForEach(friends) { friend in
                            friendRow(friend)
                        }
                    }
                }
                .padding(Spacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button("Create challenge") {
                    create()
                }
                .buttonStyle(.claspPrimary)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.s)
                .background(Color.surfaceBase)
                .accessibilityIdentifier("challenge.create")
            }
            .claspPage()
            .claspTitle(Text("New challenge"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func friendRow(_ friend: Friend) -> some View {
        let isChosen = chosen.contains(friend.id)
        return Button {
            if isChosen {
                chosen.remove(friend.id)
            } else {
                chosen.insert(friend.id)
            }
        } label: {
            HStack(spacing: 12) {
                Avatar(name: friend.name, size: 34)
                Text(friend.name)
                    .appText(.callout)
                Spacer()
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChosen ? Color.actionPrimary : Color.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var defaultTitle: String {
        String(localized: "\(goalHours)-hour focus")
    }

    private func create() {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        context.insert(FocusChallenge(
            title: name.isEmpty ? defaultTitle : name,
            goalMinutes: goalHours * 60,
            friendNames: friends.filter { chosen.contains($0.id) }.map(\.name)
        ))
        try? context.save()
        dismiss()
    }
}

/// Challenges, in front: the ones you've started and invitations waiting.
struct ChallengesView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FocusChallenge.createdAt, order: .reverse) private var challenges: [FocusChallenge]
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.answeredInvites) private var answeredInvites = ""

    @State private var friends: [Friend] = []
    @State private var invites: [ChallengeInvite] = []
    @State private var composer: ChallengeComposer?
    private let social: any SocialService = SampleSocialService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    if challenges.isEmpty && pendingInvites.isEmpty {
                        Text("Create a focus challenge with your friends.")
                            .appText(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    ForEach(pendingInvites) { invite in
                        Button {
                            composer = .invite(invite)
                        } label: {
                            HStack {
                                Text("Invitation from \(invite.senderName)")
                                    .appText(.callout)
                                Spacer(minLength: Spacing.s)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(Color.textSecondary)
                            }
                            .frame(minHeight: 52)
                            .padding(.horizontal, Spacing.m)
                            .cardSurface(cornerRadius: Radius.button)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(challenges) { challenge in
                        NavigationLink {
                            ChallengeDetailView(challenge: challenge)
                        } label: {
                            ChallengeCard(challenge: challenge, progress: challenge.progress(from: sessions))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(Spacing.l)
            }
            .foregroundStyle(Color.textPrimary)
            .claspPage()
            .claspTitle(Text("Challenges"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        composer = .new
                    } label: {
                        Label("New", systemImage: "plus")
                    }
                    .accessibilityIdentifier("challenges.new")
                }
            }
            .sheet(item: $composer) { composer in
                composerSheet(composer)
                    .claspSheet()
            }
            .task { await load() }
            .refreshable { await load() }
        }
    }

    @ViewBuilder
    private func composerSheet(_ composer: ChallengeComposer) -> some View {
        switch composer {
        case .new:
            NewChallengeView(friends: friends)
        case .invite(let invite):
            InvitationView(invite: invite)
        }
    }

    private var pendingInvites: [ChallengeInvite] {
        let answered = Set(answeredInvites.split(separator: ",").map(String.init))
        return invites.filter { !answered.contains($0.id.uuidString) }
    }

    private func load() async {
        async let friends = social.friends()
        async let invites = social.challengeInvites()
        self.friends = (try? await friends) ?? []
        self.invites = (try? await invites) ?? []
    }

    private enum ChallengeComposer: Identifiable {
        case new
        case invite(ChallengeInvite)

        var id: String {
            switch self {
            case .new: "new"
            case .invite(let invite): invite.id.uuidString
            }
        }
    }
}

/// A friend's challenge: join it or decline.
struct InvitationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(AppStorageKey.answeredInvites) private var answeredInvites = ""
    let invite: ChallengeInvite

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Spacing.m) {
                HStack(spacing: 12) {
                    Avatar(name: invite.senderName, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(invite.senderName) invited you")
                            .appText(.caption)
                            .foregroundStyle(Color.textSecondary)
                        Text(invite.title)
                            .appText(.title)
                    }
                }
                Text("\(DurationFormat.short(TimeInterval(invite.goalMinutes * 60))) of locked time, with \(invite.friendNames.formatted(.list(type: .and))).")
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
                Spacer(minLength: Spacing.m)
                Button("Join challenge") {
                    context.insert(FocusChallenge(
                        title: invite.title, goalMinutes: invite.goalMinutes, friendNames: invite.friendNames
                    ))
                    try? context.save()
                    answer()
                }
                .buttonStyle(.claspPrimary)
                .accessibilityIdentifier("invite.join")
                Button("Decline") {
                    answer()
                }
                .buttonStyle(.claspSecondary)
            }
            .padding(Spacing.l)
            .claspPage()
            .claspTitle(Text("Invitation"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func answer() {
        var answered = answeredInvites.split(separator: ",").map(String.init)
        answered.append(invite.id.uuidString)
        answeredInvites = answered.joined(separator: ",")
        dismiss()
    }
}

#Preview("New") {
    NewChallengeView(friends: [])
        .previewEnvironment()
}

#Preview("Challenges") {
    ChallengesView()
        .previewEnvironment()
}
