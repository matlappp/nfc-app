import SwiftUI

/// Clasp's mark, traced from the logo. A template image, so it takes the surrounding foreground color.
struct ClaspGlyph: View {
    var body: some View {
        Image("ClaspMark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

/// The word "clasp" from the logo, as a template image.
struct ClaspWordmark: View {
    var body: some View {
        Image("ClaspWordmark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

/// The glyph and the name, used at the top of Home.
///
/// The editable SVG sources live in `Brand/` and are copied into the asset catalog.
struct Wordmark: View {
    @ScaledMetric(relativeTo: .title3) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .title3) private var wordmarkHeight: CGFloat = 20

    var body: some View {
        HStack(spacing: Spacing.s) {
            ClaspGlyph()
                .frame(width: glyphSize, height: glyphSize)
            ClaspWordmark()
                .frame(height: wordmarkHeight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clasp")
        .accessibilityAddTraits(.isHeader)
    }
}

/// The physical Clasp card, shown while pairing.
struct ClaspCardArt: View {
    var isPaired = false
    var isPulsing = false
    @ScaledMetric private var width: CGFloat = 280
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image("ClaspCardFront")
            .resizable()
            .scaledToFit()
            .frame(width: min(width, 340))
            .overlay(alignment: .topTrailing) {
                Image(systemName: isPaired ? "checkmark.circle.fill" : "wave.3.right")
                    .font(.title2.weight(.semibold))
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: isPulsing && !isPaired && !reduceMotion)
                    .foregroundStyle(Color.black)
                    .padding(Spacing.m)
                    .accessibilityHidden(true)
            }
            .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
            .animation(.spring(duration: 0.5, bounce: 0.3), value: isPaired)
            .accessibilityElement()
            .accessibilityLabel(isPaired ? Text("Clasp card, paired") : Text("Clasp card"))
    }
}

#Preview {
    VStack(spacing: Spacing.xl) {
        Wordmark()
        ClaspGlyph()
            .frame(width: 64)
        ClaspWordmark()
            .frame(height: 28)
            .foregroundStyle(Color.textPrimary)
        ClaspCardArt()
        ClaspCardArt(isPaired: true)
        Image("ClaspCardBack")
            .resizable()
            .scaledToFit()
            .frame(width: 260)
            .accessibilityLabel("Back of the Clasp card")
    }
    .padding(Spacing.l)
}
