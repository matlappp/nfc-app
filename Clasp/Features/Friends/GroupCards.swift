import SwiftData
import SwiftUI

/// A group of friends. A live one shows the lock-in; an idle one shows who's in it.
struct GroupCard: View {
    let group: FriendGroup
    let members: [Friend]
    /// The first live group is larger when you aren't already locking in with one.
    let isFeatured: Bool

    var body: some View {
        Group {
            if isFeatured, group.live != nil {
                featured
            } else {
                compact
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .groupCardChrome(tint: group.live?.category.color)
        .accessibilityElement(children: .combine)
    }

    private var featured: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let live = group.live {
                CategoryLabel(category: live.category)
                    .appText(.caption)
                    .foregroundStyle(live.category.color)
            }
            titleRow
            if let live = group.live, live.title != group.name {
                Text(live.title)
                    .appText(.callout)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(2)
            }
            HStack(alignment: .center) {
                memberSummary(avatarSize: 24)
                Spacer(minLength: 6)
                if let live = group.live {
                    VStack(alignment: .trailing, spacing: 0) {
                        BigElapsed(since: live.startedAt)
                        Text("Elapsed time")
                            .appText(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
            }
            if let live = group.live {
                Text("Started \(live.startedAt, format: .dateTime.hour().minute())")
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var compact: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                if let live = group.live {
                    CategoryLabel(category: live.category)
                        .appText(.caption)
                        .foregroundStyle(live.category.color)
                }
                titleRow
                Text(group.memberList)
                    .appText(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                if let live = group.live {
                    ElapsedText(since: live.startedAt)
                        .appText(.title)
                    Text("\(live.participantIDs.count) locked in")
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                } else {
                    statusLine
                }
            }
        }
    }

    private var titleRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(group.name)
                .appText(isFeatured ? .headline : .callout)
                .lineLimit(2)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .accessibilityHidden(true)
        }
    }

    private func memberSummary(avatarSize: CGFloat) -> some View {
        HStack(spacing: 7) {
            HStack(spacing: 3) {
                ForEach(members.prefix(3)) { member in
                    Avatar(name: member.name, style: .tinted(group.live?.category.color ?? Color.textSecondary), size: avatarSize)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(group.memberList)
                    .appText(.caption)
                    .lineLimit(1)
                statusLine
            }
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        if let live = group.live {
            Text("\(live.participantIDs.count) locked in")
                .appText(.footnote)
                .foregroundStyle(Color.textSecondary)
        } else {
            Text("Not locking in")
                .appText(.footnote)
                .foregroundStyle(Color.textSecondary)
        }
    }
}

/// "52 min" large, or "1h 40m" once it's over an hour.
private struct BigElapsed: View {
    let since: Date

    var body: some View {
        TimelineView(.everyMinute) { context in
            let elapsed = max(0, context.date.timeIntervalSince(since))
            let minutes = Int(elapsed / 60)
            Group {
                if minutes < 60 {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(minutes, format: .number)
                            .font(ClaspFont.poppins(33, relativeTo: .largeTitle))
                        Text("min")
                            .appText(.caption)
                    }
                } else {
                    Text(DurationFormat.short(elapsed))
                        .font(ClaspFont.poppins(26, relativeTo: .title))
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(DurationFormat.spoken(elapsed))
        }
    }
}

/// "Join group", then a confirmation before the card scan.
struct JoinGroupButton: View {
    @Environment(ClaspController.self) private var clasp
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    #if DEBUG
    @AppStorage(AppStorageKey.practiceCard) private var practiceCard = false
    #endif
    let group: FriendGroup
    let host: Friend?
    var prominent = false
    @State private var isConfirming = false

    var body: some View {
        if isMember {
            Label("You're in", systemImage: "checkmark")
                .appText(.caption)
                .foregroundStyle(Color.statusLive)
                .frame(minHeight: 44)
        } else if prominent {
            joinButton
                .buttonStyle(.claspPrimary)
        } else {
            joinButton
                .buttonStyle(.claspCompact)
        }
    }

    private var joinButton: some View {
        Button("Join group") {
            isConfirming = true
        }
        .disabled(clasp.isClasped || clasp.isScanning)
        .accessibilityLabel(Text("Join \(group.name)"))
        .confirmationDialog("Join \(group.name)?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Lock in with \(hostFirstName)") {
                join()
            }
        } message: {
            #if DEBUG
            if practiceCard {
                Text("You'll lock in with \(group.name). No card needed.")
            } else {
                Text("Hold your card near your iPhone to lock \(mode?.name ?? String(localized: "your apps")). You join \(group.name).")
            }
            #else
            Text("Hold your card near your iPhone to lock \(mode?.name ?? String(localized: "your apps")). You join \(group.name).")
            #endif
        }
    }

    private var isMember: Bool {
        if clasp.activeSession?.groupID == group.id { return true }
        if let host, clasp.activeSession?.joinedFriendName == host.name { return true }
        return false
    }

    private var hostFirstName: String {
        host?.firstName ?? group.name
    }

    private var mode: BlockMode? {
        modes.current(selectedID: selectedModeID)
    }

    private func join() {
        guard let mode else {
            clasp.presentedError = .noAppsChosen
            return
        }
        let lockIn = LockInContext(
            title: group.live?.title ?? group.name,
            category: group.live?.category,
            joinedFriendName: host?.name,
            groupID: group.id,
            groupName: group.name
        )
        Task { await clasp.clasp(with: mode, for: lockIn) }
    }
}

private extension View {
    /// A live group's tint, or the plain raised card when the group is idle.
    @ViewBuilder
    func groupCardChrome(tint: Color?) -> some View {
        if let tint {
            background(tint.opacity(0.07), in: .rect(cornerRadius: Radius.m, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                        .strokeBorder(tint.opacity(0.22), lineWidth: 1)
                }
        } else {
            cardSurface()
        }
    }
}
