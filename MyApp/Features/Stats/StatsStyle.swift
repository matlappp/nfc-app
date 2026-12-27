import SwiftUI

/// Obsidian and Chalk, the two themes in the stats prototype.
/// The page itself stays the app background. These colors are for the type, tiles and cards.
nonisolated struct StatsPalette: Equatable {
    var card: Color
    var panel: Color
    var foreground: Color
    var muted: Color
    var line: Color
    var empty: Color
    var accent: Color
    var accentForeground: Color
    var study: Color
    var family: Color
    var exercise: Color
    var work: Color
    var personal: Color
    var reading: Color
    var rest: Color
    var other: Color

    func category(_ category: SessionCategory?) -> Color {
        switch category {
        case .study: study
        case .together: family
        case .workout: exercise
        case .work: work
        case .creative: personal
        case .reading: reading
        case .rest: rest
        case .other, nil: other
        }
    }

    /// Heat of one calendar day. Levels match the prototype: one step per 48 minutes, up to 4 hours.
    func heat(_ level: Int) -> (fill: Color, ink: Color) {
        switch level {
        case 0: (empty, foreground)
        case 1: (panel, foreground)
        case 2: (Color(hex: 0x61675B), Color(hex: 0xF8F5EE))
        case 3: (Color(hex: 0x858D7A), Color(hex: 0x171916))
        case 4: (Color(hex: 0xC6CCBB), Color(hex: 0x171916))
        default: (accent, accentForeground)
        }
    }

    static func resolve(_ scheme: ColorScheme) -> StatsPalette {
        scheme == .dark ? .obsidian : .chalk
    }

    static let categoryOrder: [SessionCategory] = [
        .study, .together, .workout, .work, .creative, .reading, .rest, .other,
    ]

    /// The prototype's dark theme.
    static let obsidian = StatsPalette(
        card: Color(hex: 0x20231E),
        panel: Color(hex: 0x252824),
        foreground: Color(hex: 0xF1EEE5),
        muted: Color(hex: 0xAAA99E),
        line: Color(hex: 0x333630),
        empty: Color(hex: 0x30342F),
        accent: Color(hex: 0xF1EEE5),
        accentForeground: Color(hex: 0x1A1C18),
        study: Color(hex: 0x9BACF0),
        family: Color(hex: 0xD39BA3),
        exercise: Color(hex: 0xA2C5A2),
        work: Color(hex: 0xE3AE96),
        personal: Color(hex: 0xC1B8DB),
        reading: Color(hex: 0xBBD18D),
        rest: Color(hex: 0xB7C4CE),
        other: Color(hex: 0xC4C1B6)
    )

    /// The prototype's light theme. Category colors are the darker of each pair so they read on white.
    static let chalk = StatsPalette(
        card: Color(hex: 0xF0ECE2),
        panel: Color(hex: 0xEBE7DD),
        foreground: Color(hex: 0x222420),
        muted: Color(hex: 0x6E7067),
        line: Color(hex: 0xDCD8CD),
        empty: Color(hex: 0xDFDBD1),
        accent: Color(hex: 0x252723),
        accentForeground: Color(hex: 0xF8F5EE),
        study: Color(hex: 0x3657B8),
        family: Color(hex: 0x864A53),
        exercise: Color(hex: 0x396B4F),
        work: Color(hex: 0xA45C3B),
        personal: Color(hex: 0x76688F),
        reading: Color(hex: 0x5C6B3A),
        rest: Color(hex: 0x5D6A74),
        other: Color(hex: 0x6E6C64)
    )
}

private struct StatsPaletteKey: EnvironmentKey {
    nonisolated static var defaultValue: StatsPalette { .chalk }
}

extension EnvironmentValues {
    var statsPalette: StatsPalette {
        get { self[StatsPaletteKey.self] }
        set { self[StatsPaletteKey.self] = newValue }
    }
}
