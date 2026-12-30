import SwiftUI

/// UserDefaults keys. Read and write them with @AppStorage.
nonisolated enum AppStorageKey {
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
    static let dailyGoalMinutes = "dailyGoalMinutes"
    static let strictMode = "strictMode"
    static let haptics = "haptics"
    static let appearance = "appearance"
    static let reminderEnabled = "reminderEnabled"
    static let reminderMinutes = "reminderMinutes"
    static let displayName = "displayName"
    static let selectedModeID = "selectedModeID"
    /// Age used by the Stats projection.
    static let statsAge = "statsAge"
    /// Age the Stats projection runs to.
    static let statsTargetAge = "statsTargetAge"
    /// Challenge invitations already answered, as IDs separated by commas.
    static let answeredInvites = "answeredInvites"
    /// Debug only. Scans succeed without a Clasp card. Release builds ignore it.
    static let practiceCard = "practiceCard"

    static let all = [
        hasCompletedOnboarding, dailyGoalMinutes, strictMode, haptics, appearance,
        reminderEnabled, reminderMinutes, displayName, selectedModeID,
        statsAge, statsTargetAge, answeredInvites, practiceCard,
    ]
}

/// Default values that more than one screen needs.
nonisolated enum AppDefaults {
    static let dailyGoalMinutes = 120
    /// The projection starts here until someone types their age.
    static let statsAge = 19
    /// The projection runs to this age until someone changes it.
    static let statsTargetAge = 80
    /// 9:00 PM, in minutes after midnight.
    static let reminderMinutes = 21 * 60
    static let goalOptions = [30, 60, 90, 120, 180, 240]
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
