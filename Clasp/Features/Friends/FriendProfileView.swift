import SwiftUI

/// A friend: whether they're locked in, and the statistics they chose to share.
struct FriendProfileView: View {
    let friend: Friend
    /// The group they're locking in with, and who started it.
    var group: FriendGroup? = nil
    var host: Friend? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                identity
                Rule()
                if let stats = friend.stats {
                    lifetime(stats)
                    Rule()
                    week(stats)
                    Rule()
                    categories(stats)
                    Rule()
                    Label("Shared by \(friend.firstName)", systemImage: "lock")
                        .appText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("No statistics shared yet", systemImage: "lock")
                            .appText(.callout)
                        Text("This friend can choose which activity statistics to share.")
                            .appText(.caption)
                    }
                    .foregroundStyle(Color.textSecondary)
                }
            }
            .padding(20)
        }
        .foregroundStyle(Color.textPrimary)
        .claspPage()
        .claspTitle(Text("Profile"), large: true)
    }

    private var identity: some View {
        HStack(spacing: 12) {
            Avatar(
                name: friend.name,
                style: friend.isLockedIn ? .tinted(SessionCategory.color(of: friend.session?.category)) : .muted,
                size: 58
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.name)
                    .appText(.title)
                    .lineLimit(2)
                friend.statusText
                    .appText(.footnote)
                    .foregroundStyle(friend.isLockedIn ? Color.statusLive : Color.textSecondary)
            }
            Spacer(minLength: 6)
            if friend.isLockedIn, let group {
                JoinGroupButton(group: group, host: host)
            }
        }
    }

    private func lifetime(_ stats: FriendStats) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Total time locked in")
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
            HStack(alignment: .firstTextBaseline) {
                Text(DurationFormat.short(stats.totalSeconds))
                    .font(ClaspFont.poppins(39, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .accessibilityLabel(DurationFormat.spoken(stats.totalSeconds))
                Spacer()
                SectionCaption(text: Text("All time"))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func week(_ stats: FriendStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Last week") {
                SectionCaption(text: Text(weekLabel(from: stats.weekStart)))
            }
            HStack(alignment: .firstTextBaseline) {
                Text(DurationFormat.short(stats.weekSeconds))
                    .font(ClaspFont.poppins(27, relativeTo: .title))
                    .accessibilityLabel(DurationFormat.spoken(stats.weekSeconds))
                Spacer()
                SectionCaption(text: Text("^[\(stats.activeDays) active day](inflect: true)"))
            }
            WeekMosaic(weekStart: stats.weekStart, daySeconds: stats.daySeconds)
        }
    }

    private func categories(_ stats: FriendStats) -> some View {
        let total = stats.categories.reduce(0) { $0 + $1.seconds }
        return VStack(alignment: .leading, spacing: 13) {
            SectionHeader("Focus categories", caption: "Last week")
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    ForEach(stats.categories) { item in
                        item.category.color
                            .frame(width: total > 0 ? geometry.size.width * item.seconds / total : 0)
                    }
                }
            }
            .frame(height: 10)
            .background(Color.fillEmpty)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .accessibilityHidden(true)
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())],
                alignment: .leading,
                spacing: 10
            ) {
                ForEach(stats.categories) { item in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(item.category.color)
                            .frame(width: 7, height: 7)
                        Text(item.category.title)
                            .lineLimit(1)
                        Spacer(minLength: 3)
                        Text(DurationFormat.short(item.seconds))
                            .foregroundStyle(Color.textSecondary)
                            .lineLimit(1)
                    }
                    .appText(.footnote)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// "Dec 21 – 27".
    private func weekLabel(from start: Date) -> String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
        return (start..<end).formatted(.interval.month(.abbreviated).day())
    }
}

/// A week as columns of half-hour tiles.
private struct WeekMosaic: View {
    let weekStart: Date
    let daySeconds: [TimeInterval]

    var body: some View {
        let maxTiles = max(1, daySeconds.map { tiles(for: $0) }.max() ?? 1)
        let gap = min(3, 16 / CGFloat(maxTiles))
        let size = max(1, min(17, (104 - gap * CGFloat(maxTiles - 1)) / CGFloat(maxTiles)))
        return VStack(alignment: .trailing, spacing: 6) {
            SectionCaption(text: Text("30 min / tile"))
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(daySeconds.enumerated()), id: \.offset) { index, seconds in
                    let day = Calendar.current.date(byAdding: .day, value: index, to: weekStart) ?? weekStart
                    VStack(spacing: 5) {
                        VStack(spacing: gap) {
                            ForEach(Array((0..<tiles(for: seconds)).reversed()), id: \.self) { tile in
                                MosaicTile(fraction: (seconds - TimeInterval(tile) * 1800) / 1800, size: size)
                            }
                        }
                        .frame(height: 104, alignment: .bottom)
                        Text(day, format: .dateTime.weekday(.abbreviated))
                            .appText(.footnote)
                            .foregroundStyle(Color.textSecondary)
                        Text(DurationFormat.short(seconds))
                            .font(ClaspFont.poppins(9, relativeTo: .caption2))
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide))), \(DurationFormat.spoken(seconds)) locked in")
                }
            }
        }
    }

    private func tiles(for seconds: TimeInterval) -> Int {
        Int((max(0, seconds) / 1800).rounded(.up))
    }
}

/// A half hour, filled from the bottom.
private struct MosaicTile: View {
    let fraction: Double
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: min(3, size / 4), style: .continuous)
            .fill(Color.fillEmpty)
            .overlay(alignment: .bottom) {
                Color.statusLive.frame(height: size * min(1, max(0, fraction)))
            }
            .clipShape(RoundedRectangle(cornerRadius: min(3, size / 4), style: .continuous))
            .frame(width: size, height: size)
    }
}

#Preview {
    NavigationStack {
        FriendProfileView(friend: Friend(
            id: UUID(), name: "Maya Chen", weeklySeconds: 0,
            session: FriendSession(startedAt: .now.addingTimeInterval(-3_100), category: .study, title: "Orgo midterm review"),
            stats: FriendStats(
                totalSeconds: 174_000, weekStart: .now.addingTimeInterval(-7 * 86_400),
                daySeconds: [7_200, 5_400, 9_000, 3_600, 8_100, 4_500, 7_200],
                categories: [CategoryTime(category: .study, seconds: 28_800), CategoryTime(category: .reading, seconds: 7_200)]
            )
        ))
    }
    .previewEnvironment()
}
