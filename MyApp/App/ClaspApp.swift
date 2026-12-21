import SwiftData
import SwiftUI

@main
struct ClaspApp: App {
    private let container: ModelContainer
    @State private var clasp: ClaspController

    init() {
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

    private static func makeContainer() -> ModelContainer {
        let schema = Schema([FocusSession.self, PairedCard.self, BlockMode.self])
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
