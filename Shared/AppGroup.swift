import Foundation

/// The App Group that Clasp shares with its ClaspSchedule extension.
///
/// The identifier comes from the `ClaspAppGroup` key in each target's Info.plist,
/// which the build fills in from the `APP_GROUP_IDENTIFIER` build setting.
nonisolated enum AppGroup {
    static let identifier = Bundle.main.object(forInfoDictionaryKey: "ClaspAppGroup") as? String

    /// The shared folder, or nil when the App Group isn't set up, as in a build without signing.
    static var containerURL: URL? {
        guard let identifier, !identifier.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}
