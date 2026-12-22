import FamilyControls
import SwiftData
import SwiftUI

/// A starting point for a new schedule.
struct ScheduleTemplate: Identifiable {
    let id: String
    let name: LocalizedStringResource
    let category: SessionCategory?
    let window: ScheduleWindow

    static let blank = ScheduleTemplate(
        id: "blank", name: "Focus time", category: nil,
        window: ScheduleWindow(startMinute: 9 * 60, endMinute: 11 * 60, weekdays: Weekdays.monToFri)
    )

    static let all = [
        ScheduleTemplate(
            id: "study", name: "Study", category: .study,
            window: ScheduleWindow(startMinute: 9 * 60, endMinute: 12 * 60, weekdays: Weekdays.monToFri)
        ),
        ScheduleTemplate(
            id: "homework", name: "Homework", category: .study,
            window: ScheduleWindow(startMinute: 18 * 60 + 30, endMinute: 20 * 60 + 30, weekdays: [1, 2, 3, 4, 5])
        ),
        ScheduleTemplate(
            id: "work", name: "Work hours", category: .work,
            window: ScheduleWindow(startMinute: 9 * 60, endMinute: 17 * 60, weekdays: Weekdays.monToFri)
        ),
        ScheduleTemplate(
            id: "sleep", name: "Sleep", category: .rest,
            window: ScheduleWindow(startMinute: 22 * 60 + 30, endMinute: 7 * 60, weekdays: Weekdays.all)
        ),
    ]
}

/// Schedules that lock apps on their own at set times, like Brick's and Bloom's.
struct SchedulesView: View {
    @Environment(ClaspController.self) private var clasp
    @Query(sort: \FocusSchedule.createdAt) private var schedules: [FocusSchedule]
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    @State private var editor: EditorRoute?

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.xl) {
                        if !clasp.screenTime.isAuthorized {
                            accessBanner
                        }
                        if let problem = clasp.scheduleProblem {
                            problemBanner(problem)
                        }
                        if schedules.isEmpty {
                            intro
                        } else {
                            list(now: context.date)
                        }
                        templates
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, Spacing.xl)
                }
            }
            .navigationTitle("Schedules")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New schedule", systemImage: "plus") {
                        editor = .new(nil)
                    }
                    .disabled(isFull)
                }
            }
            .sheet(item: $editor) { route in
                switch route {
                case .new(let template):
                    ScheduleEditorView(template: template, selection: currentMode?.selection ?? FamilyActivitySelection())
                case .edit(let schedule):
                    ScheduleEditorView(schedule: schedule)
                }
            }
        }
    }

    // MARK: - Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Lock your apps on a schedule")
                .appText(.title)
            Text("Pick the days and times. Clasp locks your apps on its own, even when it's closed. Tap your card to unlock early.")
                .appText(.callout)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.top, Spacing.s)
    }

    private func list(now: Date) -> some View {
        VStack(spacing: Spacing.s) {
            ForEach(schedules) { schedule in
                ScheduleRow(
                    schedule: schedule,
                    now: now,
                    isEnabled: Binding(
                        get: { schedule.isEnabled },
                        set: { clasp.setEnabled($0, for: schedule) }
                    ),
                    canEdit: clasp.canEdit(schedule),
                    onOpen: { editor = .edit(schedule) }
                )
            }
            if isFull {
                Text("That's the most schedules iOS can run. Turn one off or delete one to add another.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var templates: some View {
        if !isFull {
            VStack(alignment: .leading, spacing: Spacing.s) {
                SectionLabel(schedules.isEmpty ? "Start from" : "Add another")
                VStack(spacing: 0) {
                    ForEach(ScheduleTemplate.all) { template in
                        Button {
                            editor = .new(template)
                        } label: {
                            TemplateRow(template: template)
                        }
                        .buttonStyle(.plain)
                        if template.id != ScheduleTemplate.all.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, Spacing.m)
                .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
            }
        }
    }

    private var accessBanner: some View {
        Panel {
            VStack(alignment: .leading, spacing: Spacing.m) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Allow Screen Time")
                        .appText(.headline)
                    Text("Schedules need Screen Time access to lock apps.")
                        .appText(.callout)
                        .foregroundStyle(Color.textSecondary)
                }
                Button("Allow access") {
                    Task { await clasp.requestScreenTimeAccess() }
                }
                .buttonStyle(.claspPrimary)
            }
        }
    }

    private func problemBanner(_ problem: ClaspError) -> some View {
        Panel {
            Label {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(problem.errorDescription ?? "")
                        .appText(.headline)
                    if let suggestion = problem.recoverySuggestion {
                        Text(suggestion)
                            .appText(.callout)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
            } icon: {
                Image(systemName: "exclamationmark.circle")
            }
        }
    }

    // MARK: - Data

    private var currentMode: BlockMode? {
        modes.first { $0.id.uuidString == selectedModeID } ?? modes.first
    }

    private var isFull: Bool {
        schedules.count >= AppConfig.maximumSchedules
    }

    private enum EditorRoute: Identifiable {
        case new(ScheduleTemplate?)
        case edit(FocusSchedule)

        var id: String {
            switch self {
            case .new(let template): "new-\(template?.id ?? "blank")"
            case .edit(let schedule): schedule.id.uuidString
            }
        }
    }
}

/// One schedule: name, times, days, and a switch.
private struct ScheduleRow: View {
    let schedule: FocusSchedule
    let now: Date
    @Binding var isEnabled: Bool
    let canEdit: Bool
    var onOpen: () -> Void

    var body: some View {
        let window = schedule.window
        let running = schedule.isEnabled ? window.occurrence(containing: now, calendar: .current) : nil
        let isLocking = schedule.isLocking(at: now)
        HStack(alignment: .top, spacing: Spacing.m) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: Spacing.m) {
                    Image(systemName: schedule.category?.symbol ?? "calendar")
                        .font(.title3)
                        .frame(width: 28)
                        .padding(.top, Spacing.xxs)
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(schedule.name)
                            .appText(.headline)
                        TimeRangeText(window: window)
                            .appText(.body)
                            .monospacedDigit()
                        Text("\(Weekdays.summary(of: window.weekdays)) · \(schedule.selection.summary)")
                            .appText(.caption)
                            .foregroundStyle(Color.textSecondary)
                        if let running {
                            Label {
                                isLocking
                                    ? Text("Locking now, until \(running.end, format: .dateTime.hour().minute())")
                                    : Text("Unlocked until \(running.end, format: .dateTime.hour().minute())")
                            } icon: {
                                Image(systemName: isLocking ? "lock.fill" : "lock.open")
                            }
                            .appText(.caption)
                            .fontWeight(.medium)
                            .padding(.top, Spacing.xxs)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(canEdit ? Text("Opens the schedule.") : Text("Locking now. Unlock it with your card to change it."))

            Toggle("On", isOn: $isEnabled)
                .labelsHidden()
                .disabled(!canEdit)
                .accessibilityLabel(Text("\(schedule.name) on"))
        }
        .padding(Spacing.m)
        .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
        .opacity(schedule.isEnabled ? 1 : 0.6)
    }
}

/// A template's name, times and days.
private struct TemplateRow: View {
    let template: ScheduleTemplate

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: template.category?.symbol ?? "calendar")
                .frame(width: 28)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(template.name)
                    .appText(.body)
                HStack(spacing: Spacing.xs) {
                    TimeRangeText(window: template.window)
                    Text(verbatim: "·")
                    Text(Weekdays.summary(of: template.window.weekdays))
                }
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
            }
            Spacer(minLength: Spacing.s)
            Image(systemName: "plus")
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, Spacing.s + Spacing.xs)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Starts a new schedule from this one."))
    }
}

/// "9:00 AM – 12:00 PM".
struct TimeRangeText: View {
    let window: ScheduleWindow

    var body: some View {
        Text("\(Date(minuteOfDay: window.startMinute), format: .dateTime.hour().minute()) – \(Date(minuteOfDay: window.endMinute), format: .dateTime.hour().minute())")
    }
}

#Preview {
    SchedulesView()
        .previewEnvironment()
}

#Preview("Empty") {
    SchedulesView()
        .previewEnvironment(empty: true)
}
