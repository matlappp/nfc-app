import SwiftUI

/// The latest sessions, newest first.
struct RecentSessionsView: View {
    let sessions: [FocusSession]
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("Recent")
            VStack(spacing: 0) {
                ForEach(sessions) { session in
                    SessionRow(session: session, now: now)
                    if session.id != sessions.last?.id {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, Spacing.m)
            .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
        }
    }
}

private struct SessionRow: View {
    let session: FocusSession
    let now: Date

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(session.modeName)
                    .appText(.body.original)
                Text(session.startedAt, format: .dateTime.weekday(.abbreviated).month().day().hour().minute())
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer(minLength: Spacing.s)
            VStack(alignment: .trailing, spacing: Spacing.xxs) {
                Group {
                    if session.isActive {
                        Text("Now")
                    } else {
                        Text(DurationFormat.short(session.duration(until: now)))
                            .accessibilityLabel(DurationFormat.spoken(session.duration(until: now)))
                    }
                }
                .appText(.body)
                .monospacedDigit()
                if session.endedWithEmergency {
                    Text("Emergency")
                        .appText(.label)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .padding(.vertical, Spacing.s + Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}
