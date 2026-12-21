import Foundation

/// Shared duration formatting, so every screen writes time the same way. Drops seconds.
nonisolated enum DurationFormat {
    /// "2h 5m", "45m" or "0m" in US English. Units follow the person's region.
    static func short(_ seconds: TimeInterval) -> String {
        format(seconds, width: .narrow)
    }

    /// "2 hours, 5 minutes". Use as the VoiceOver label wherever `short` is shown,
    /// since "2h 5m" can be read out letter by letter.
    static func spoken(_ seconds: TimeInterval) -> String {
        format(seconds, width: .wide)
    }

    private static func format(_ seconds: TimeInterval, width: Duration.UnitsFormatStyle.UnitWidth) -> String {
        let minutes = Int(max(0, seconds) / 60)
        guard minutes > 0 else {
            return Duration.seconds(0).formatted(.units(allowed: [.minutes], width: width, zeroValueUnits: .show(length: 1)))
        }
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: width))
    }
}
