import SwiftUI

/// Poppins Medium, Clasp's face, scaled with Dynamic Type. It's the only weight bundled,
/// so size sets the hierarchy, not boldness.
nonisolated enum ClaspFont {
    static let postScriptName = "Poppins-Medium"

    static func poppins(_ size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font {
        .custom(postScriptName, size: size, relativeTo: textStyle)
    }

    /// Chart ticks. A fixed size, so narrow label columns still fit.
    static func tick(_ size: CGFloat) -> Font {
        .custom(postScriptName, fixedSize: size)
    }
}

/// One text style: font, tracking and case, applied together with `.appText(_:)`.
struct AppTextStyle {
    var font: Font
    var tracking: CGFloat = 0
    var textCase: Text.Case? = nil
}

extension AppTextStyle {
    /// Screen titles: tabs and onboarding.
    static let display = AppTextStyle(font: ClaspFont.poppins(30, relativeTo: .largeTitle), tracking: -0.8)
    static let title = AppTextStyle(font: ClaspFont.poppins(21, relativeTo: .title2), tracking: -0.4)
    static let headline = AppTextStyle(font: ClaspFont.poppins(16, relativeTo: .headline), tracking: -0.15)
    static let body = AppTextStyle(font: ClaspFont.poppins(15, relativeTo: .body))
    static let callout = AppTextStyle(font: ClaspFont.poppins(13.5, relativeTo: .callout))
    static let caption = AppTextStyle(font: ClaspFont.poppins(12, relativeTo: .footnote))
    /// Captions under numbers and section headers.
    static let footnote = AppTextStyle(font: ClaspFont.poppins(10.5, relativeTo: .caption2))
    /// Small uppercase words on the card, like "LOCKED IN".
    static let label = AppTextStyle(font: ClaspFont.poppins(11, relativeTo: .caption), tracking: 1.2, textCase: .uppercase)
}

extension View {
    func appText(_ style: AppTextStyle) -> some View {
        font(style.font)
            .tracking(style.tracking)
            .textCase(style.textCase)
    }
}
