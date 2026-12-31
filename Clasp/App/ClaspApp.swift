import SwiftData
import SwiftUI

@main
struct ClaspApp: App {
    private let container: ModelContainer
    @State private var clasp: ClaspController

    init() {
        #if DEBUG
        if let demo = DemoLaunch.current {
            container = demo.container
            _clasp = State(initialValue: demo.makeController(context: container.mainContext))
            return
        }
        #endif
        let container = Self.makeContainer()
        self.container = container
        _clasp = State(initialValue: ClaspController(context: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(clasp)
        }
        .modelContainer(container)
    }

    static let schema = Schema([
        FocusSession.self, PairedCard.self, BlockMode.self, FocusSchedule.self, FocusChallenge.self, FocusGroup.self,
    ])

    private static func makeContainer() -> ModelContainer {
        do {
            return try ModelContainer(for: schema)
        } catch {
            // Keep Clasp usable if the store can't open. Nothing is saved in that case.
            assertionFailure("Couldn't open the Clasp store: \(error)")
            do {
                return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            } catch {
                fatalError("Couldn't create an in-memory store: \(error)")
            }
        }
    }
}

#if DEBUG
/// Launch arguments that open Clasp on sample data, for trying it in the simulator and taking screenshots.
/// Nothing is saved. For example:
///
///     xcrun simctl launch booted <bundle ID> -ClaspDemo ready -hasCompletedOnboarding YES -ClaspTab stats -ClaspStats breakdown -ClaspScope week
///
/// `-ClaspDemo` takes `ready`, `locked` (a session from Home), `scheduled` (a schedule running now),
/// `review` (the post sheet for the last session) or `friends` (the friends hub, with `-ClaspTab feed`).
enum DemoLaunch: String {
    case ready, locked, scheduled, review, friends

    static var current: DemoLaunch? {
        UserDefaults.standard.string(forKey: "ClaspDemo").flatMap(DemoLaunch.init(rawValue:))
    }

    var container: ModelContainer {
        PreviewData.container(clasped: self == .locked, scheduleRunning: self == .scheduled)
    }

    func makeController(context: ModelContext) -> ClaspController {
        let controller = ClaspController(
            context: context,
            screenTime: ScreenTimeService(simulated: true),
            cardReader: SimulatedCardReader()
        )
        if self == .review {
            let latest = FetchDescriptor<FocusSession>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
            controller.sessionToReview = try? context.fetch(latest).first { !$0.isActive && !$0.isPosted }
        }
        return controller
    }
}
#endif
