import Foundation

/// What a session was for. Picked after a session, and on schedules, so Stats can break time down.
nonisolated enum SessionCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case study, work, reading, creative, workout, together, rest, other

    var id: Self { self }

    /// The order charts stack categories in, from the stats prototype.
    static let chartOrder: [SessionCategory] = [
        .study, .together, .workout, .work, .creative, .reading, .rest, .other,
    ]

    var title: LocalizedStringResource {
        switch self {
        case .study: "Study"
        case .work: "Work"
        case .reading: "Reading"
        case .creative: "Creative"
        case .workout: "Workout"
        case .together: "Together"
        case .rest: "Rest"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .study: "graduationcap"
        case .work: "briefcase"
        case .reading: "book"
        case .creative: "paintbrush.pointed"
        case .workout: "figure.run"
        case .together: "person.2"
        case .rest: "moon"
        case .other: "circle"
        }
    }

    /// The category saved on a session or schedule. Nil when none was picked.
    init?(stored rawValue: String?) {
        guard let rawValue, let category = Self(rawValue: rawValue) else { return nil }
        self = category
    }
}
