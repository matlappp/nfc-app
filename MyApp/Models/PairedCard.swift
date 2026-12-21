import Foundation
import SwiftData

/// A physical Clasp card this iPhone accepts.
@Model
final class PairedCard {
    /// The ID written on the card. See `ClaspCardLink`.
    @Attribute(.unique) var cardID: String
    var name: String
    var pairedAt: Date

    init(cardID: String, name: String, pairedAt: Date = .now) {
        self.cardID = cardID
        self.name = name
        self.pairedAt = pairedAt
    }
}
