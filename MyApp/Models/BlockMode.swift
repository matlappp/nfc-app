import FamilyControls
import Foundation
import SwiftData

/// A named set of apps, categories and websites to shield, like "Focus" or "Sleep".
@Model
final class BlockMode {
    var id: UUID
    var name: String
    /// An SF Symbol name from `BlockMode.symbols`.
    var symbol: String
    /// The encoded `FamilyActivitySelection`. Use `selection` instead.
    var selectionData: Data
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        symbol: String = "circle",
        selection: FamilyActivitySelection = FamilyActivitySelection(),
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.selectionData = Self.encode(selection)
        self.createdAt = createdAt
    }

    /// What this mode shields. Apple keeps the actual apps private: these are opaque tokens.
    var selection: FamilyActivitySelection {
        get { (try? JSONDecoder().decode(FamilyActivitySelection.self, from: selectionData)) ?? FamilyActivitySelection() }
        set { selectionData = Self.encode(newValue) }
    }

    static let symbols = ["circle", "moon", "sun.max", "briefcase", "book", "figure.walk", "fork.knife", "bed.double"]

    private static func encode(_ selection: FamilyActivitySelection) -> Data {
        (try? JSONEncoder().encode(selection)) ?? Data()
    }
}

extension FamilyActivitySelection {
    var isEmpty: Bool {
        applicationTokens.isEmpty && categoryTokens.isEmpty && webDomainTokens.isEmpty
    }

    /// "12 apps, 2 categories" or "Nothing chosen".
    var summary: String {
        var parts: [String] = []
        if !applicationTokens.isEmpty {
            parts.append(String(AttributedString(localized: "^[\(applicationTokens.count) app](inflect: true)").characters))
        }
        if !categoryTokens.isEmpty {
            parts.append(String(AttributedString(localized: "^[\(categoryTokens.count) category](inflect: true)").characters))
        }
        if !webDomainTokens.isEmpty {
            parts.append(String(AttributedString(localized: "^[\(webDomainTokens.count) website](inflect: true)").characters))
        }
        return parts.isEmpty ? String(localized: "Nothing chosen") : parts.formatted(.list(type: .and, width: .narrow))
    }
}
