import Foundation

/// App-wide constants.
///
/// The links are placeholders. Point them at Clasp's real pages before release.
nonisolated enum AppConfig {
    static let supportURL = URL(string: "mailto:support@example.com")!
    static let privacyPolicyURL = URL(string: "https://example.com/privacy")!
    static let termsURL = URL(string: "https://example.com/terms")!
    static let shopURL = URL(string: "https://example.com/card")!
    static let shareURL = URL(string: "https://example.com")!

    /// Web hosts allowed in card links (`https://<host>/card/<card ID>`).
    /// `clasp://card/<card ID>` links always work.
    static let cardHosts: Set<String> = []

    /// Emergency unlocks allowed each calendar month.
    static let emergencyReleasesPerMonth = 3

    /// iOS watches a limited number of schedules for an app (an overnight one counts twice), so Clasp caps them.
    static let maximumSchedules = 8

    /// "1.0 (1)"
    static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
