import SwiftData
import SwiftUI

/// Your week next to your friends', and a way to invite more.
struct SocialView: View {
    @Query private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.displayName) private var displayName = ""
    @State private var friends: [Friend] = []
    @State private var isEditingName = false
    @State private var draftName = ""

    private let service: any SocialService = SampleSocialService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    profile
                    LeaderboardView(entries: leaderboard)
                    invite
                }
                .padding(.horizontal, Spacing.l)
                .padding(.bottom, Spacing.xl)
            }
            .navigationTitle("Social")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: AppConfig.shareURL, message: inviteMessage) {
                        Label("Invite friends", systemImage: "person.badge.plus")
                    }
                }
            }
            .task {
                friends = (try? await service.friends()) ?? []
            }
            .alert("Your name", isPresented: $isEditingName) {
                TextField("Name", text: $draftName)
                Button("Save") {
                    displayName = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Friends see this on the leaderboard.")
            }
        }
    }

    // MARK: - Sections

    private var profile: some View {
        HStack(spacing: Spacing.m) {
            Avatar(name: shownName, isHighlighted: true, size: 56)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(shownName)
                    .appText(.title.original)
                    .lineLimit(1)
                Text("\(DurationFormat.short(myWeeklySeconds)) clasped this week")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .accessibilityLabel(Text("\(DurationFormat.spoken(myWeeklySeconds)) clasped this week"))
            }
            Spacer(minLength: Spacing.s)
            Button("Edit") {
                draftName = displayName
                isEditingName = true
            }
            .appText(.callout)
            .accessibilityLabel("Edit your name")
        }
        .padding(.top, Spacing.s)
    }

    private var invite: some View {
        Panel {
            VStack(alignment: .leading, spacing: Spacing.m) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Better together")
                        .appText(.headline)
                    Text("Invite a friend and keep each other off your phones.")
                        .appText(.callout)
                        .foregroundStyle(Color.textSecondary)
                }
                ShareLink(item: AppConfig.shareURL, message: inviteMessage) {
                    Text("Invite friends")
                }
                .buttonStyle(.claspPrimary)
            }
        }
    }

    // MARK: - Data

    private var shownName: String {
        displayName.isEmpty ? String(localized: "You") : displayName
    }

    private var inviteMessage: Text {
        Text("I'm using Clasp to spend less time on my phone. Want to join me?")
    }

    private var myWeeklySeconds: TimeInterval {
        let now = Date.now
        let range = FocusStats.recentRange(days: 7, endingAt: now, calendar: .current)
        return FocusStats.totalSeconds(of: sessions.map { $0.interval(until: now) }, in: range)
    }

    private var leaderboard: [LeaderboardEntry] {
        let me = LeaderboardEntry(id: "me", name: shownName, seconds: myWeeklySeconds, isMe: true)
        let others = friends.map {
            LeaderboardEntry(id: $0.id.uuidString, name: $0.name, seconds: $0.weeklySeconds, isMe: false)
        }
        return (others + [me]).sorted { $0.seconds > $1.seconds }
    }
}

#Preview {
    SocialView()
        .previewEnvironment()
}
