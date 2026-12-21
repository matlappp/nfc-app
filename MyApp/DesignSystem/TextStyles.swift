import SwiftUI

/// One text style: font, tracking and case, applied together with `.appText(_:)`.
struct AppTextStyle {
    var font: Font
    var tracking: CGFloat = 0
    var textCase: Text.Case? = nil

    /// The same style without a case change, for text people typed.
    var original: AppTextStyle {
        var style = self
        style.textCase = nil
        return style
    }
}

extension AppTextStyle {
    /// Screen titles in onboarding.
    static let display = AppTextStyle(font: .system(.largeTitle, weight: .semibold), tracking: -0.6)
    static let title = AppTextStyle(font: .system(.title2, weight: .semibold), tracking: -0.3)
    static let headline = AppTextStyle(font: .headline)
    static let body = AppTextStyle(font: .body)
    static let callout = AppTextStyle(font: .callout)
    static let caption = AppTextStyle(font: .footnote)
    /// Small uppercase labels over sections and stats.
    static let label = AppTextStyle(font: .caption.weight(.medium), tracking: 1.2, textCase: .uppercase)
    /// Numbers in stat tiles.
    static let metric = AppTextStyle(font: .system(.title2, weight: .regular).monospacedDigit(), tracking: -0.3)
    /// The one big number on a screen.
    static let heroMetric = AppTextStyle(font: .system(.largeTitle, weight: .light).monospacedDigit(), tracking: -1)
    static let wordmark = AppTextStyle(font: .system(.title3, weight: .semibold), tracking: -0.4)
}

extension View {
    func appText(_ style: AppTextStyle) -> some View {
        font(style.font)
            .tracking(style.tracking)
            .textCase(style.textCase)
    }
}
