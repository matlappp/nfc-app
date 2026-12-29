import Foundation

/// Problems Clasp explains to the person.
nonisolated enum ClaspError: LocalizedError, Equatable {
    case nfcUnavailable
    case notAClaspCard
    case cardNotPaired
    case scanFailed
    case scanTimedOut
    case screenTimeNotAllowed
    case noAppsChosen
    case noCardPaired
    case noEmergencyReleasesLeft
    case tooManySchedules
    case schedulesNotRunning

    var errorDescription: String? {
        switch self {
        case .nfcUnavailable: String(localized: "This iPhone can't read cards")
        case .notAClaspCard: String(localized: "That's not a Clasp card")
        case .cardNotPaired: String(localized: "This card isn't paired")
        case .scanFailed: String(localized: "Couldn't read your card")
        case .scanTimedOut: String(localized: "No card found")
        case .screenTimeNotAllowed: String(localized: "Screen Time access is off")
        case .noAppsChosen: String(localized: "No apps chosen")
        case .noCardPaired: String(localized: "No card paired")
        case .noEmergencyReleasesLeft: String(localized: "No emergency unlocks left")
        case .tooManySchedules: String(localized: "Too many schedules")
        case .schedulesNotRunning: String(localized: "Schedules aren't running")
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .nfcUnavailable:
            String(localized: "Clasp needs an iPhone that can read NFC.")
        case .notAClaspCard:
            String(localized: "Hold a Clasp card near the top of your iPhone.")
        case .cardNotPaired:
            String(localized: "Use a card you've paired, or pair this one in Settings.")
        case .scanFailed, .scanTimedOut:
            String(localized: "Hold your card still near the top of your iPhone and try again.")
        case .screenTimeNotAllowed:
            String(localized: "To lock apps, allow Screen Time access in Settings › Screen Time › Apps with Screen Time Access.")
        case .noAppsChosen:
            String(localized: "Choose the apps to lock.")
        case .noCardPaired:
            String(localized: "Pair your Clasp card first.")
        case .noEmergencyReleasesLeft:
            String(localized: "They refill on the 1st of the month. Until then, use your card.")
        case .tooManySchedules:
            String(localized: "iOS runs a limited number of schedules. Turn one off, or merge two.")
        case .schedulesNotRunning:
            String(localized: "iOS didn't accept your schedules. Open Clasp again later to retry.")
        }
    }

    /// False for problems the scan sheet already showed, and for a timed-out scan.
    var needsAlert: Bool {
        switch self {
        case .notAClaspCard, .cardNotPaired, .scanFailed, .scanTimedOut: false
        default: true
        }
    }
}
