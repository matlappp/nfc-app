import SwiftUI
import UIKit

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
    static let s: CGFloat = 8
    static let m: CGFloat = 16
    static let l: CGFloat = 24
}

/// Colors by role. Clasp is monochrome: ink on paper, flipped in Dark Mode.
extension Color {
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    static let textTertiary = Color(uiColor: .tertiaryLabel)

    static let surfaceBase = Color(uiColor: .systemBackground)
    static let surfaceRaised = Color(uiColor: .secondarySystemBackground)
    static let lineSubtle = Color(uiColor: .separator)

    /// Fill for primary actions, selected tiles and the card. A solid color rather than `Color.primary`,
    /// which turns a vibrant gray on glass, as in a sheet at half height.
    static let actionPrimary = Color(uiColor: .label)
    /// Text and icons on top of `actionPrimary`.
    static let actionOnPrimary = Color(uiColor: .systemBackground)
    /// Faint fill for chips and avatars. Reads on both base and raised surfaces.
    static let fillSubtle = Color.primary.opacity(0.07)
    /// Fill for days and bars that haven't reached the goal.
    static let dataMuted = Color.primary.opacity(0.22)
}
