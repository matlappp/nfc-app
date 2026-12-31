import Foundation
import SwiftData

/// Friends you lock in with. The group stays after a session ends.
///
/// Only this iPhone knows about it until Clasp has accounts.
@Model
final class FocusGroup {
    var id: UUID
    var name: String
    var createdAt: Date
    /// Friend IDs, as UUID strings. Friends themselves aren't stored.
    var memberIDs: [String]
    /// The same friends, by name, so the group still reads if they aren't loaded.
    var memberNames: [String]

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = .now,
        memberIDs: [String],
        memberNames: [String]
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.memberIDs = memberIDs
        self.memberNames = memberNames
    }

    /// The group as the friends hub shows it. A saved group has no live session of its own.
    var friendGroup: FriendGroup {
        FriendGroup(
            id: id,
            name: name,
            memberIDs: memberIDs.compactMap(UUID.init(uuidString:)),
            memberNames: memberNames,
            live: nil,
            isLocal: true
        )
    }
}
