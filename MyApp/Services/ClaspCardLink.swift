import CryptoKit
import Foundation

/// The link written on every Clasp card, as an NDEF URI record: `clasp://card/<card ID>`.
///
/// A card can carry `https://<host>/card/<card ID>` instead, for a host in `AppConfig.cardHosts`,
/// so tapping it on a phone without Clasp opens a web page.
/// Card IDs are 6–64 letters, digits or dashes, compared without case.
nonisolated enum ClaspCardLink {
    static let scheme = "clasp"

    /// The card ID in `url`, or nil when it isn't a Clasp card link.
    static func cardID(from url: URL) -> String? {
        let path = url.pathComponents.filter { $0 != "/" }
        switch url.scheme?.lowercased() {
        case scheme:
            guard url.host()?.lowercased() == "card", path.count == 1 else { return nil }
            return validated(path[0])
        case "https":
            guard let host = url.host()?.lowercased(), AppConfig.cardHosts.contains(host),
                  path.count == 2, path[0].lowercased() == "card"
            else { return nil }
            return validated(path[1])
        default:
            return nil
        }
    }

    /// The link to write on a new card.
    static func url(forCardID cardID: String) -> URL? {
        guard let id = validated(cardID) else { return nil }
        return URL(string: "\(scheme)://card/\(id)")
    }

    static func validated(_ raw: String) -> String? {
        let id = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")
        guard (6...64).contains(id.count), id.unicodeScalars.allSatisfy(allowed.contains) else { return nil }
        return id
    }

    /// A stable ID for any tag's data, so development builds work with tags you already have.
    static func developmentID(for payload: Data) -> String {
        let digest = SHA256.hash(data: payload)
        return "DEV-" + digest.prefix(6).map { String(format: "%02X", $0) }.joined()
    }
}
