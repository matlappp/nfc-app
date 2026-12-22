import SwiftUI

/// Clasp's mark: an open ring with the gap at the top. Closes when `isClosed` is true.
struct ClaspGlyph: View {
    var isClosed = false

    var body: some View {
        GeometryReader { proxy in
            let lineWidth = max(1.5, proxy.size.width * 0.13)
            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: isClosed ? 0 : 0.055, to: isClosed ? 1 : 0.945)
                .stroke(style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The glyph and the name, used at the top of Home.
struct Wordmark: View {
    @ScaledMetric(relativeTo: .title3) private var glyphSize: CGFloat = 18

    var body: some View {
        HStack(spacing: Spacing.s) {
            ClaspGlyph()
                .frame(width: glyphSize, height: glyphSize)
            Text(verbatim: "clasp")
                .appText(.wordmark)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clasp")
        .accessibilityAddTraits(.isHeader)
    }
}

/// The physical Clasp card, shown while pairing.
struct ClaspCardArt: View {
    var isPaired = false
    @ScaledMetric private var width: CGFloat = 260

    var body: some View {
        ClaspCard(isClosed: isPaired, symbol: isPaired ? "checkmark" : "wave.3.right") {
            EmptyView()
        }
        .frame(width: min(width, 320))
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
        ClaspCardArt()
        ClaspCardArt(isPaired: true)
    }
}
