import SwiftUI

/// The latest sessions, newest first. Tap a finished one to describe or post it.
struct RecentSessionsView: View {
    let sessions: [FocusSession]
    let now: Date
    var onSelect: (FocusSession) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("Recent")
            VStack(spacing: 0) {
                ForEach(sessions) { session in
                    Button {
                        onSelect(session)
                    } label: {
                        SessionRow(session: session, now: now)
                    }
                    .buttonStyle(.plain)
                    .disabled(session.isActive)
                    .accessibilityHint(session.isActive ? Text(verbatim: "") : Text("Opens the session so you can describe or post it."))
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
        HStack(spacing: Spacing.m) {
            Image(systemName: session.category?.symbol ?? (session.isScheduled ? "calendar" : "circle"))
                .frame(width: 24)
                .foregroundStyle(Color.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(session.displayTitle)
                    .appText(.body)
                    .lineLimit(1)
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
                if let badge {
                    badge
                        .appText(.label)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .padding(.vertical, Spacing.s + Spacing.xs)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var badge: Text? {
        if session.endedWithEmergency { return Text("Emergency") }
        if session.isPosted { return Text("Posted") }
        if session.isScheduled { return Text("Scheduled") }
        return nil
    }
}
