import SwiftData
import SwiftUI

/// Sample data for SwiftUI previews and the debug demo.
enum PreviewData {
    /// An in-memory store with a card, two modes, three schedules, a challenge and two weeks of
    /// sessions, some of them described and posted.
    /// - Parameters:
    ///   - clasped: Adds a session from Home that's running now.
    ///   - scheduleRunning: Adds a schedule whose time is now.
    ///   - empty: Returns the store with nothing in it, as on first launch.
    static func container(clasped: Bool = false, scheduleRunning: Bool = false, empty: Bool = false) -> ModelContainer {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: ClaspApp.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        } catch {
            fatalError("Couldn't create the preview store: \(error)")
        }
        guard !empty else { return container }

        let context = container.mainContext
        context.insert(PairedCard(cardID: SimulatedCardReader.cardID, name: "Clasp card"))
        let focus = BlockMode(name: "Focus", symbol: "circle")
        context.insert(focus)
        context.insert(BlockMode(name: "Sleep", symbol: "moon", createdAt: .now.addingTimeInterval(1)))

        let study = FocusSchedule(
            name: "Study", category: .study,
            window: ScheduleWindow(startMinute: 9 * 60, endMinute: 12 * 60, weekdays: Weekdays.monToFri)
        )
        context.insert(study)
        let sleep = FocusSchedule(
            name: "Sleep", category: .rest,
            window: ScheduleWindow(startMinute: 22 * 60 + 30, endMinute: 7 * 60, weekdays: Weekdays.all),
            createdAt: .now.addingTimeInterval(1)
        )
        context.insert(sleep)
        context.insert(FocusSchedule(
            name: "Homework", category: .study,
            window: ScheduleWindow(startMinute: 18 * 60 + 30, endMinute: 20 * 60 + 30, weekdays: [1, 2, 3, 4, 5]),
            isEnabled: false,
            createdAt: .now.addingTimeInterval(2)
        ))
        // Whatever the time, the demo's screens stay as asked: a schedule whose time is now counts as unlocked.
        for schedule in [study, sleep] {
            schedule.skippedUntil = schedule.window.occurrence(containing: .now, calendar: .current)?.end
        }
        if scheduleRunning {
            let now = Date.now.minuteOfDay()
            context.insert(FocusSchedule(
                name: "Deep work", category: .work,
                window: ScheduleWindow(
                    startMinute: max(0, now - 40),
                    endMinute: min(ScheduleWindow.minutesPerDay - 1, now + 80),
                    weekdays: Weekdays.all
                ),
                createdAt: .now.addingTimeInterval(3)
            ))
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        for (offset, sample) in samples.enumerated() where sample.hours > 0 {
            guard let day = calendar.date(byAdding: .day, value: -(offset + 1), to: today) else { continue }
            let start = day.addingTimeInterval(sample.startHour * 3600)
            let session = FocusSession(
                startedAt: start,
                endedAt: start.addingTimeInterval(sample.hours * 3600),
                modeID: sample.isScheduled ? nil : focus.id,
                modeName: sample.isScheduled ? study.name : focus.name,
                endedWithEmergency: offset == 4,
                scheduleID: sample.isScheduled ? study.id : nil,
                category: sample.category,
                title: sample.title,
                joinedFriendName: sample.friend
            )
            session.note = sample.note
            session.postedAt = sample.isPosted ? session.endedAt : nil
            context.insert(session)
        }
        // A challenge started this afternoon, three quarters done.
        context.insert(FocusChallenge(
            title: "2-hour focus", goalMinutes: 120, friendNames: ["Theo Martin"],
            createdAt: .now.addingTimeInterval(-4 * 3600)
        ))
        context.insert(FocusSession(
            startedAt: .now.addingTimeInterval(-3 * 3600), endedAt: .now.addingTimeInterval(-1.5 * 3600),
            modeID: focus.id, modeName: focus.name, category: .study
        ))
        if clasped {
            context.insert(FocusSession(startedAt: .now.addingTimeInterval(-4_520), modeID: focus.id, modeName: focus.name))
        }
        return container
    }

    private struct Sample {
        var hours: Double
        var startHour: Double = 19
        var category: SessionCategory?
        var title: String?
        var note: String?
        var isPosted = false
        var isScheduled = false
        var friend: String?
    }

    /// One per day, starting yesterday. Zero hours means a day off.
    private static let samples: [Sample] = [
        Sample(hours: 2.2, category: .study, title: "Calculus, chapter 4", note: "Problems 1–20, and the review sheet.", isPosted: true),
        Sample(hours: 3, startHour: 9, category: .study, isScheduled: true),
        Sample(hours: 0),
        Sample(hours: 1.2, category: .reading, title: "The Overstory", note: "80 pages.", isPosted: true),
        Sample(hours: 2, category: .study, title: "Calculus, chapter 3"),
        Sample(hours: 1, category: .workout, title: "Run by the river", isPosted: true, friend: "Sam Okafor"),
        Sample(hours: 3, startHour: 9, category: .study, isScheduled: true),
        Sample(hours: 2.5, category: .creative, title: "Sketchbook"),
        Sample(hours: 0.5),
        Sample(hours: 3.5, category: .study, title: "Orgo midterm review", isPosted: true, friend: "Maya Chen"),
        Sample(hours: 2, category: .work, title: "Resume and cover letter"),
        Sample(hours: 0),
        Sample(hours: 1.2, category: .reading, title: "The Overstory"),
        Sample(hours: 2.8, category: .study, title: "Calculus, chapter 2"),
    ]
}

extension View {
    /// Wraps a preview in sample data and a controller that reads a simulated card.
    func previewEnvironment(clasped: Bool = false, scheduleRunning: Bool = false, empty: Bool = false) -> some View {
        let container = PreviewData.container(clasped: clasped, scheduleRunning: scheduleRunning, empty: empty)
        let controller = ClaspController(
            context: container.mainContext,
            screenTime: ScreenTimeService(simulated: true),
            cardReader: SimulatedCardReader()
        )
        return modelContainer(container)
            .environment(controller)
    }
}
