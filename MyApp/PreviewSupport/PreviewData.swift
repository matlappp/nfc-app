import SwiftData
import SwiftUI

/// Sample data for SwiftUI previews.
enum PreviewData {
    /// An in-memory store with a card, two modes and two weeks of sessions.
    static func container(clasped: Bool = false, empty: Bool = false) -> ModelContainer {
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: FocusSession.self, PairedCard.self, BlockMode.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        } catch {
            fatalError("Couldn't create the preview store: \(error)")
        }
        guard !empty else { return container }

        let context = container.mainContext
        context.insert(PairedCard(cardID: SimulatedCardReader.cardID, name: "Clasp card"))
        let focus = BlockMode(name: "Focus", symbol: "circle")
        context.insert(focus)
        context.insert(BlockMode(name: "Sleep", symbol: "moon", createdAt: .now.addingTimeInterval(1)))

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let hours: [Double] = [1.5, 2.5, 0, 3, 2, 1, 4, 2.2, 0.5, 3.5, 2, 0, 1.2, 2.8]
        for (offset, length) in hours.enumerated() where length > 0 {
            guard let day = calendar.date(byAdding: .day, value: -(offset + 1), to: today) else { continue }
            let start = day.addingTimeInterval(19 * 3600)
            context.insert(FocusSession(
                startedAt: start,
                endedAt: start.addingTimeInterval(length * 3600),
                modeID: focus.id,
                modeName: focus.name,
                endedWithEmergency: offset == 4
            ))
        }
        if clasped {
            context.insert(FocusSession(startedAt: .now.addingTimeInterval(-4_520), modeID: focus.id, modeName: focus.name))
        }
        return container
    }
}

extension View {
    /// Wraps a preview in sample data and a controller that reads a simulated card.
    func previewEnvironment(clasped: Bool = false, empty: Bool = false) -> some View {
        let container = PreviewData.container(clasped: clasped, empty: empty)
        let controller = ClaspController(context: container.mainContext, cardReader: SimulatedCardReader())
        return modelContainer(container)
            .environment(controller)
    }
}
