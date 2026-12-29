import SwiftUI

/// Spacing scale. Use these instead of loose numbers.
enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
}

/// Corner radius scale.
enum Radius {
    /// Tiles, fields and small buttons.
    static let s: CGFloat = 8
    /// Main buttons and rows.
    static let button: CGFloat = 12
    /// Cards and panels.
    static let m: CGFloat = 14
    /// The Clasp card.
    static let l: CGFloat = 24
}

/// Colors by role. Obsidian in Dark Mode and chalk in Light Mode: the values are the Theme color sets
/// in the asset catalog. Category colors (`SessionCategory.color`) are the only accents.
extension Color {
    static let textPrimary = Color(.themeInk)
    static let textSecondary = Color(.themeMuted)
    static let textTertiary = Color(.themeFaint)

    /// The page.
    static let surfaceBase = Color(.themeBackground)
    /// Cards, rows and fields.
    static let surfaceRaised = Color(.themeCard)
    /// Segmented controls and other controls set into the page.
    static let surfaceControl = Color(.themePanel)
    static let lineSubtle = Color(.themeLine)
    /// A tile with nothing in it.
    static let fillEmpty = Color(.themeEmpty)
    /// Faint fill for chips and avatars. Reads on the page and on cards.
    static let fillSubtle = Color(.themeInk).opacity(0.07)

    /// Fill for primary actions, selected tiles and the card. A solid color rather than `Color.primary`,
    /// which turns a vibrant gray on glass, as in a sheet at half height.
    static let actionPrimary = Color(.themeAccent)
    /// Text and icons on top of `actionPrimary`.
    static let actionOnPrimary = Color(.themeOnAccent)
    /// Someone's locked in.
    static let statusLive = Color(.themeLive)
}

extension Color {
    /// For the few fixed colors in the charts, like `0x61675B`.
    nonisolated init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
