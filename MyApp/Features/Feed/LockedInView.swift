import SwiftData
import SwiftUI

/// Which friends are locked in right now, what they're on, and whether you can join them.
struct LockedInView: View {
    let friends: [Friend]
    @Environment(ClaspController.self) private var clasp
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    @State private var friendToJoin: Friend?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if lockedIn.isEmpty {
                        Text("Nobody's locked in right now.")
                            .foregroundStyle(Color.textSecondary)
                    }
                    ForEach(lockedIn) { friend in
                        LockedInRow(friend: friend, canJoin: !clasp.isClasped && !clasp.isScanning) {
                            friendToJoin = friend
                        }
                    }
                } header: {
                    Text("Locked in now")
                } footer: {
                    if clasp.isClasped {
                        Text("You're locked in. Unlock first to join someone else.")
                    } else {
                        Text("Join an open session to lock in together. Solo sessions can't be joined.")
                    }
                }

                if !free.isEmpty {
                    Section("Not locked in") {
                        ForEach(free) { friend in
                            HStack(spacing: Spacing.m) {
                                Avatar(name: friend.name)
                                Text(friend.name)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                joinTitle,
                isPresented: Binding(get: { friendToJoin != nil }, set: { if !$0 { friendToJoin = nil } }),
                titleVisibility: .visible,
                presenting: friendToJoin
            ) { friend in
                Button("Lock in with \(firstName(of: friend))") {
                    join(friend)
                }
            } message: { friend in
                Text("Hold your card near your iPhone to lock \(currentMode?.name ?? String(localized: "your apps")). Your session shows up next to \(firstName(of: friend))'s.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Data

    private var lockedIn: [Friend] {
        friends
            .filter { $0.session != nil }
            .sorted { ($0.session?.startedAt ?? .now) < ($1.session?.startedAt ?? .now) }
    }

    private var free: [Friend] {
        friends.filter { $0.session == nil }
    }

    private var currentMode: BlockMode? {
        modes.first { $0.id.uuidString == selectedModeID } ?? modes.first
    }

    private var joinTitle: Text {
        friendToJoin.map { Text("Join \(firstName(of: $0))?") } ?? Text(verbatim: "")
    }

    private func firstName(of friend: Friend) -> String {
        friend.name.split(separator: " ").first.map(String.init) ?? friend.name
    }

    private func join(_ friend: Friend) {
        guard let mode = currentMode else {
            clasp.presentedError = .noAppsChosen
            return
        }
        Task {
            if await clasp.clasp(with: mode, joining: friend) {
                dismiss()
            }
        }
    }
}

private struct LockedInRow: View {
    let friend: Friend
    let canJoin: Bool
    var onJoin: () -> Void

    var body: some View {
        if let session = friend.session {
            HStack(spacing: Spacing.m) {
                Avatar(name: friend.name, isHighlighted: true)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color.textPrimary)
                            .padding(3)
                            .background(Color.surfaceBase, in: .circle)
                            .offset(x: 3, y: 3)
                            .accessibilityHidden(true)
                    }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(friend.name)
                        .appText(.headline)
                        .lineLimit(1)
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: session.category.symbol)
                            .accessibilityHidden(true)
                        Text(session.title)
                            .lineLimit(1)
                    }
                    .appText(.caption)
                    TimelineView(.everyMinute) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(session.startedAt))
                        Text("For \(DurationFormat.short(elapsed))")
                            .accessibilityLabel(Text("For \(DurationFormat.spoken(elapsed))"))
                    }
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .monospacedDigit()
                }
                Spacer(minLength: Spacing.s)
                if session.isOpen {
                    Button("Join", action: onJoin)
                        .buttonStyle(.claspCompact)
                        .disabled(!canJoin)
                        .accessibilityLabel(Text("Join \(friend.name)"))
                } else {
                    Label("Solo", systemImage: "lock")
                        .appText(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .padding(.vertical, Spacing.xxs)
        }
    }
}

#Preview {
    Text(verbatim: "")
        .sheet(isPresented: .constant(true)) {
            LockedInView(friends: [
                Friend(id: UUID(), name: "Maya Chen", weeklySeconds: 0, streakDays: 3,
                       session: FriendSession(startedAt: .now.addingTimeInterval(-3_100), category: .study, title: "Orgo midterm review", isOpen: true)),
                Friend(id: UUID(), name: "Theo Martin", weeklySeconds: 0, streakDays: 1,
                       session: FriendSession(startedAt: .now.addingTimeInterval(-6_000), category: .work, title: "Portfolio site", isOpen: false)),
                Friend(id: UUID(), name: "Sam Okafor", weeklySeconds: 0, streakDays: 0),
            ])
        }
        .previewEnvironment()
}
