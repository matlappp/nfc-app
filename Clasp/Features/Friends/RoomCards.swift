import SwiftData
import SwiftUI

/// A friend's open room. The first one is featured, with a bigger elapsed time.
struct RoomCard: View {
    let room: FocusRoom
    let host: Friend
    let participants: [Friend]
    let isFeatured: Bool

    var body: some View {
        Group {
            if isFeatured {
                featured
            } else {
                compact
            }
        }
        .roomSurface(room.category.color)
    }

    private var featured: some View {
        VStack(alignment: .leading, spacing: 9) {
            RoomCategoryLabel(category: room.category)
            Text(room.title)
                .appText(.headline)
                .lineLimit(2)
            HStack(alignment: .center) {
                HStack(spacing: 7) {
                    HStack(spacing: 3) {
                        ForEach(participants.prefix(3)) { participant in
                            Avatar(name: participant.name, style: .tinted(room.category.color), size: 24)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(others > 0 ? "\(host.firstName) + \(others)" : host.firstName)
                            .appText(.caption)
                            .lineLimit(1)
                        Text("\(room.participantIDs.count) in room")
                            .appText(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 0) {
                    bigElapsed
                    Text("Elapsed time")
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }
            }
            HStack {
                StartedText(at: room.startedAt)
                Spacer()
                JoinRoomButton(room: room, host: host)
            }
        }
    }

    private var compact: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                RoomCategoryLabel(category: room.category)
                Text(room.title)
                    .appText(.callout)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Avatar(name: host.name, style: .tinted(room.category.color), size: 20)
                    Text("\(host.firstName) · \(room.participantIDs.count) in room")
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                ElapsedText(since: room.startedAt)
                    .appText(.title)
                StartedText(at: room.startedAt)
                JoinRoomButton(room: room, host: host)
            }
        }
    }

    /// "52 min" large, or "1h 40m" once it's over an hour.
    private var bigElapsed: some View {
        TimelineView(.everyMinute) { context in
            let elapsed = max(0, context.date.timeIntervalSince(room.startedAt))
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

    private var others: Int {
        max(0, room.participantIDs.count - 1)
    }
}

/// The room you started, while it's open. Unlocking closes it.
struct MyRoomCard: View {
    @Environment(ClaspController.self) private var clasp
    let session: FocusSession

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let category = session.category {
                RoomCategoryLabel(category: category)
            }
            Text(session.displayTitle)
                .appText(.headline)
                .lineLimit(2)
            HStack(spacing: 7) {
                Avatar(name: String(localized: "You"), style: .highlighted, size: 24)
                Text("Your room")
                    .appText(.caption)
                Spacer(minLength: 6)
                ElapsedText(since: session.startedAt)
                    .appText(.title)
            }
            Text("Friends can join once Clasp has accounts.")
                .appText(.footnote)
                .foregroundStyle(Color.textSecondary)
            HStack {
                StartedText(at: session.startedAt)
                Spacer()
                Button("Scan to unlock") {
                    Task { await clasp.unlock(session) }
                }
                .buttonStyle(.claspCompact)
                .disabled(clasp.isScanning)
            }
        }
        .roomSurface(SessionCategory.color(of: session.category))
    }
}

/// "Join room", then a confirmation before the card scan.
struct JoinRoomButton: View {
    @Environment(ClaspController.self) private var clasp
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    #if DEBUG
    @AppStorage(AppStorageKey.practiceCard) private var practiceCard = false
    #endif
    let room: FocusRoom
    let host: Friend
    @State private var isConfirming = false

    var body: some View {
        if clasp.activeSession?.joinedFriendName == host.name {
            Label("You're in", systemImage: "checkmark")
                .appText(.caption)
                .foregroundStyle(Color.statusLive)
                .frame(minHeight: 44)
        } else {
            Button("Join room") {
                isConfirming = true
            }
            .buttonStyle(.claspCompact)
            .disabled(clasp.isClasped || clasp.isScanning)
            .accessibilityLabel(Text("Join \(host.firstName)'s room"))
            .confirmationDialog("Join \(host.firstName)'s room?", isPresented: $isConfirming, titleVisibility: .visible) {
                Button("Lock in with \(host.firstName)") {
                    join()
                }
            } message: {
                #if DEBUG
                if practiceCard {
                    Text("You'll lock in with \(host.firstName). No card needed.")
                } else {
                    Text("Hold your card near your iPhone to lock \(mode?.name ?? String(localized: "your apps")). Your session shows up next to \(host.firstName)'s.")
                }
                #else
                Text("Hold your card near your iPhone to lock \(mode?.name ?? String(localized: "your apps")). Your session shows up next to \(host.firstName)'s.")
                #endif
            }
        }
    }

    private var mode: BlockMode? {
        modes.current(selectedID: selectedModeID)
    }

    private func join() {
        guard let mode else {
            clasp.presentedError = .noAppsChosen
            return
        }
        let lockIn = LockInContext(title: room.title, category: room.category, joinedFriendName: host.name)
        Task { await clasp.clasp(with: mode, for: lockIn) }
    }
}

private struct RoomCategoryLabel: View {
    let category: SessionCategory

    var body: some View {
        CategoryLabel(category: category)
            .appText(.caption)
            .foregroundStyle(category.color)
    }
}

private struct StartedText: View {
    let at: Date

    var body: some View {
        Text("Started \(at, format: .dateTime.hour().minute())")
            .appText(.footnote)
            .foregroundStyle(Color.textSecondary)
    }
}

private extension View {
    /// A room's card, tinted with its category.
    func roomSurface(_ color: Color) -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.07), in: .rect(cornerRadius: Radius.m, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                    .strokeBorder(color.opacity(0.22), lineWidth: 1)
            }
    }
}
