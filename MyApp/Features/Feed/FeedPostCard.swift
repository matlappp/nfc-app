import SwiftUI

/// One post in the feed: who, when, what they did, for how long, and kudos.
struct FeedPostCard: View {
    let post: FeedPost
    var hasGivenKudos = false
    var onKudos: () -> Void = {}
    /// Set for your own posts.
    var onEdit: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            header
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(post.title)
                    .appText(.title)
                if let note = post.note {
                    Text(note)
                        .appText(.callout)
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(4)
                }
            }
            metrics
            if let photo = post.photo {
                PostPhoto(data: photo)
            }
            footer
        }
        .padding(Spacing.m)
        .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
    }

    private var header: some View {
        HStack(spacing: Spacing.s) {
            Avatar(name: post.authorName, isHighlighted: post.isMine)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(post.isMine ? String(localized: "You") : post.authorName)
                    .appText(.headline)
                    .lineLimit(1)
                PostTime(date: post.startedAt)
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer(minLength: Spacing.s)
            if let onEdit {
                Button("Edit post", systemImage: "ellipsis", action: onEdit)
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: Spacing.xl) {
            PostMetric(title: "Locked in", value: DurationFormat.short(post.duration), spokenValue: DurationFormat.spoken(post.duration))
            if let category = post.category {
                PostMetric(title: "Category", value: String(localized: category.title))
            }
        }
    }

    private var footer: some View {
        HStack(spacing: Spacing.m) {
            Button(action: onKudos) {
                Label {
                    Text(kudosCount, format: .number)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                } icon: {
                    Image(systemName: hasGivenKudos ? "hands.clap.fill" : "hands.clap")
                        .contentTransition(.symbolEffect(.replace))
                }
                .appText(.callout)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(post.isMine)
            .accessibilityLabel(Text("Kudos"))
            .accessibilityValue(Text(kudosCount, format: .number))
            .accessibilityAddTraits(hasGivenKudos ? .isSelected : [])
            .claspFeedback(.impact(weight: .light), trigger: hasGivenKudos)

            Spacer(minLength: Spacing.s)
            if let friend = post.joinedFriendName {
                Label("With \(friend)", systemImage: "person.2")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var kudosCount: Int {
        post.kudos + (hasGivenKudos ? 1 : 0)
    }
}

/// A label over a value, like Strava's stats row.
private struct PostMetric: View {
    let title: LocalizedStringKey
    let value: String
    var spokenValue: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            SectionLabel(title)
            Text(value)
                .appText(.metric)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(spokenValue ?? value))
    }
}

/// "Today at 7:02 PM", "Yesterday at 7:02 PM" or "Monday at 7:02 PM".
struct PostTime: View {
    let date: Date

    var body: some View {
        let calendar = Calendar.current
        let time = date.formatted(.dateTime.hour().minute())
        if calendar.isDateInToday(date) {
            Text("Today at \(time)")
        } else if calendar.isDateInYesterday(date) {
            Text("Yesterday at \(time)")
        } else if let days = calendar.dateComponents([.day], from: date, to: .now).day, days < 7 {
            Text("\(date.formatted(.dateTime.weekday(.wide))) at \(time)")
        } else {
            Text(date, format: .dateTime.month().day().hour().minute())
        }
    }
}

#Preview {
    ScrollView {
        VStack(spacing: Spacing.l) {
            FeedPostCard(post: FeedPost(
                id: UUID(), authorName: "Maya Chen", isMine: false, startedAt: .now.addingTimeInterval(-18_000),
                duration: 7_800, category: .study, title: "Calculus problem set 6",
                note: "All 14 problems done. Integration by parts finally clicked.", kudos: 12
            ), hasGivenKudos: true)
            FeedPostCard(post: FeedPost(
                id: UUID(), authorName: "You", isMine: true, startedAt: .now.addingTimeInterval(-90_000),
                duration: 3_300, category: .workout, title: "Long run, no phone", kudos: 0, joinedFriendName: "Sam Okafor"
            ), onEdit: {})
        }
        .padding(Spacing.l)
    }
}
