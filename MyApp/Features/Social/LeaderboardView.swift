import SwiftUI

struct LeaderboardEntry: Identifiable, Hashable {
    let id: String
    let name: String
    let seconds: TimeInterval
    let isMe: Bool
}

/// Friends ranked by clasped time over the last 7 days.
struct LeaderboardView: View {
    let entries: [LeaderboardEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("This week")
            VStack(spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    LeaderboardRow(rank: index + 1, entry: entry)
                    if index < entries.count - 1 {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, Spacing.m)
            .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
            Text("These friends are samples until Clasp has accounts.")
                .appText(.caption)
                .foregroundStyle(Color.textTertiary)
        }
    }
}

private struct LeaderboardRow: View {
    let rank: Int
    let entry: LeaderboardEntry
    @ScaledMetric private var rankWidth: CGFloat = 22

    var body: some View {
        HStack(spacing: Spacing.m) {
            Text(rank, format: .number)
                .appText(.callout)
                .monospacedDigit()
                .foregroundStyle(Color.textSecondary)
                .frame(width: rankWidth, alignment: .leading)
            Avatar(name: entry.name, isHighlighted: entry.isMe)
            Text(entry.isMe ? String(localized: "You") : entry.name)
                .appText(.body.original)
                .fontWeight(entry.isMe ? .semibold : .regular)
                .lineLimit(1)
            Spacer(minLength: Spacing.s)
            Text(DurationFormat.short(entry.seconds))
                .appText(.callout)
                .monospacedDigit()
                .accessibilityLabel(DurationFormat.spoken(entry.seconds))
        }
        .padding(.vertical, Spacing.s + Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    LeaderboardView(entries: [
        LeaderboardEntry(id: "1", name: "Maya Chen", seconds: 51_600, isMe: false),
        LeaderboardEntry(id: "me", name: "You", seconds: 40_000, isMe: true),
        LeaderboardEntry(id: "2", name: "Theo Martin", seconds: 12_300, isMe: false),
    ])
    .padding(Spacing.l)
}
