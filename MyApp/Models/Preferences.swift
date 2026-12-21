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

    static let all = [
        hasCompletedOnboarding, dailyGoalMinutes, strictMode, haptics, appearance,
        reminderEnabled, reminderMinutes, displayName, selectedModeID,
    ]
}

/// Default values that more than one screen needs.
nonisolated enum AppDefaults {
    static let dailyGoalMinutes = 120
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
