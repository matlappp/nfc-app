import SwiftUI

/// Colors and type for the mosaic post. They stay on the card, separate from the monochrome tokens.
enum MosaicColor {
    /// Obsidian, the card's default theme.
    static let background = Color(hex: 0x181A17)
    static let foreground = Color(hex: 0xF1EDE3)
    static let muted = Color(hex: 0xA5A49B)
    static let border = Color(hex: 0x30332F)
    static let block = Color(hex: 0x2E322F)

    /// The accent used to fill the day. Obsidian uses the lighter of each pair.
    static func accent(for category: SessionCategory?) -> Color {
        switch category {
        case .study: Color(hex: 0x9BACF0)
        case .workout: Color(hex: 0xA2C5A2)
        case .together: Color(hex: 0xD39BA3)
        case .work: Color(hex: 0xE3AE96)
        case .creative: Color(hex: 0xC5B4E9)
        case .reading: Color(hex: 0xBBD18D)
        case .rest: Color(hex: 0xB7C4CE)
        case .other, nil: Color(hex: 0xC4C1B6)
        }
    }
}

/// Poppins Medium, the face the mosaic is set in.
enum MosaicFont {
    static let postScriptName = "Poppins-Medium"

    static func poppins(_ size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font {
        .custom(postScriptName, size: size, relativeTo: textStyle)
    }

    /// Hour ticks. A fixed size, so the 23pt label column still fits.
    static let tick = Font.custom(postScriptName, size: 8)
}

private struct MosaicCompactKey: EnvironmentKey {
    nonisolated static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    /// True when the feed is at the mosaic's narrow width, 370 points or less.
    var mosaicCompact: Bool {
        get { self[MosaicCompactKey.self] }
        set { self[MosaicCompactKey.self] = newValue }
    }
}

extension Color {
    nonisolated init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
