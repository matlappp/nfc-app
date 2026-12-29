import FamilyControls
import SwiftData
import SwiftUI

/// The fields of a schedule while it's being edited. Saved to the model only on Save.
struct ScheduleDraft {
    var name: String
    var category: SessionCategory?
    var startMinute: Int
    var endMinute: Int
    var weekdays: Set<Int>
    var selection: FamilyActivitySelection

    var window: ScheduleWindow {
        ScheduleWindow(startMinute: startMinute, endMinute: endMinute, weekdays: weekdays)
    }

    var canSave: Bool {
        window.isValid && !selection.isEmpty
    }

    init(schedule: FocusSchedule) {
        name = schedule.name
        category = schedule.category
        startMinute = schedule.startMinute
        endMinute = schedule.endMinute
        weekdays = Set(schedule.weekdays)
        selection = schedule.selection
    }

    init(template: ScheduleTemplate?, selection: FamilyActivitySelection) {
        let template = template ?? .blank
        name = String(localized: template.name)
        category = template.category
        startMinute = template.window.startMinute
        endMinute = template.window.endMinute
        weekdays = template.window.weekdays
        self.selection = selection
    }
}

/// Name, times, days, category and apps for one schedule.
struct ScheduleEditorView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.dismiss) private var dismiss
    /// Nil for a new schedule.
    let schedule: FocusSchedule?
    @State private var draft: ScheduleDraft
    @State private var showsPicker = false
    @State private var showsDeleteConfirmation = false

    init(schedule: FocusSchedule) {
        self.schedule = schedule
        _draft = State(initialValue: ScheduleDraft(schedule: schedule))
    }

    init(template: ScheduleTemplate?, selection: FamilyActivitySelection) {
        schedule = nil
        _draft = State(initialValue: ScheduleDraft(template: template, selection: selection))
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section {
                    TextField("Name", text: $draft.name)
                }
                whenSection
                Section {
                    Picker("Category", selection: $draft.category) {
                        Text("None").tag(SessionCategory?.none)
                        ForEach(SessionCategory.allCases) { category in
                            CategoryLabel(category: category).tag(Optional(category))
                        }
                    }
                } footer: {
                    Text("Time from this schedule counts toward this category in Stats.")
                }
                appsSection
                if schedule != nil {
                    Section {
                        Button("Delete schedule", role: .destructive) {
                            showsDeleteConfirmation = true
                        }
                    }
                }
                }
                .listRowBackground(Color.surfaceRaised)
            }
            .disabled(isLocked)
            .claspForm()
            .claspTitle(schedule == nil ? Text("New schedule") : Text(verbatim: draft.name))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
            }
            .familyActivityPicker(isPresented: $showsPicker, selection: $draft.selection)
            .confirmationDialog("Delete this schedule?", isPresented: $showsDeleteConfirmation, titleVisibility: .visible) {
                Button("Delete schedule", role: .destructive) {
                    if let schedule {
                        clasp.delete(schedule)
                    }
                    dismiss()
                }
            }
        }
        .interactiveDismissDisabled(schedule == nil)
    }

    // MARK: - Sections

    private var whenSection: some View {
        Section {
            DatePicker("Starts", selection: time(\.startMinute), displayedComponents: .hourAndMinute)
            DatePicker("Ends", selection: time(\.endMinute), displayedComponents: .hourAndMinute)
            WeekdayPicker(selection: $draft.weekdays)
                .listRowInsets(EdgeInsets(top: Spacing.s, leading: Spacing.m, bottom: Spacing.s, trailing: Spacing.m))
        } header: {
            Text("When")
        } footer: {
            whenFooter
        }
    }

    @ViewBuilder
    private var whenFooter: some View {
        let window = draft.window
        if isLocked {
            Text("This schedule is locking now. Unlock it with your card to change it.")
        } else if window.weekdays.isEmpty {
            Text("Pick at least one day.")
        } else if window.lengthMinutes < ScheduleWindow.minimumMinutes {
            Text("Make it at least \(ScheduleWindow.minimumMinutes) minutes long.")
        } else if window.isActive(at: .now, calendar: .current) {
            Text("This time is now, so your apps lock as soon as you save.")
        } else if window.isOvernight {
            Text("\(Weekdays.summary(of: window.weekdays)) · \(DurationFormat.short(lengthSeconds)), ending the next morning")
        } else {
            Text("\(Weekdays.summary(of: window.weekdays)) · \(DurationFormat.short(lengthSeconds))")
        }
    }

    private var appsSection: some View {
        Section {
            Button(draft.selection.isEmpty ? "Choose apps" : "Change apps") {
                showsPicker = true
            }
            ForEach(Array(draft.selection.applicationTokens), id: \.self) { token in
                Label(token)
            }
            ForEach(Array(draft.selection.categoryTokens), id: \.self) { token in
                Label(token)
            }
            ForEach(Array(draft.selection.webDomainTokens), id: \.self) { token in
                Label(token)
            }
        } header: {
            Text("Locks")
        } footer: {
            Text(draft.selection.isEmpty ? String(localized: "Choose at least one app.") : draft.selection.summary)
        }
    }

    // MARK: - Data

    private var isLocked: Bool {
        schedule.map { !clasp.canEdit($0) } ?? false
    }

    /// The simulator can't pick apps, so a simulated demo saves without them.
    private var canSave: Bool {
        !isLocked && (draft.canSave || (clasp.screenTime.isSimulated && draft.window.isValid))
    }

    private var lengthSeconds: TimeInterval {
        TimeInterval(draft.window.lengthMinutes * 60)
    }

    private func time(_ keyPath: WritableKeyPath<ScheduleDraft, Int>) -> Binding<Date> {
        Binding(
            get: { Date(minuteOfDay: draft[keyPath: keyPath]) },
            set: { draft[keyPath: keyPath] = $0.minuteOfDay() }
        )
    }

    private func save() {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = name.isEmpty ? String(localized: "Schedule") : name
        if let schedule {
            guard clasp.canEdit(schedule) else { return }
            schedule.name = finalName
            schedule.category = draft.category
            schedule.window = draft.window
            schedule.selection = draft.selection
            // A changed schedule starts fresh, even if its last run was unlocked early.
            schedule.skippedUntil = nil
            clasp.schedulesDidChange()
        } else {
            clasp.addSchedule(FocusSchedule(
                name: finalName,
                category: draft.category,
                window: draft.window,
                selection: draft.selection
            ))
        }
        dismiss()
    }
}

/// Seven day chips, in the order of the person's week.
struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    @ScaledMetric private var size: CGFloat = 36

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Weekdays.ordered(), id: \.self) { weekday in
                let isOn = selection.contains(weekday)
                Button {
                    if isOn {
                        selection.remove(weekday)
                    } else {
                        selection.insert(weekday)
                    }
                } label: {
                    Text(Weekdays.letter(for: weekday))
                        .appText(.callout)
                        .fontWeight(.semibold)
                        .frame(width: size, height: size)
                        .foregroundStyle(isOn ? Color.actionOnPrimary : Color.textPrimary)
                        .background(isOn ? Color.actionPrimary : Color.fillSubtle, in: .circle)
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Weekdays.name(for: weekday))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .claspFeedback(.selection, trigger: selection)
    }
}

#Preview("New") {
    ScheduleEditorView(template: ScheduleTemplate.all[0], selection: FamilyActivitySelection())
        .previewEnvironment()
}
