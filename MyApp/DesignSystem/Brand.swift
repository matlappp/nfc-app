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

/// A drawing of the physical Clasp card, shown while pairing.
struct ClaspCardArt: View {
    var isPaired = false
    @ScaledMetric private var width: CGFloat = 220

    var body: some View {
        let cardWidth = min(width, 300)
        RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
            .fill(Color.actionPrimary)
            .frame(width: cardWidth, height: cardWidth / 1.586)
            .overlay(alignment: .topLeading) {
                ClaspGlyph(isClosed: isPaired)
                    .frame(width: cardWidth * 0.12, height: cardWidth * 0.12)
                    .padding(Spacing.m)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: isPaired ? "checkmark" : "wave.3.right")
                    .font(.title3.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .padding(Spacing.m)
            }
            .overlay(alignment: .bottomLeading) {
                Text(verbatim: "clasp")
                    .appText(.wordmark)
                    .padding(Spacing.m)
            }
            .foregroundStyle(Color.actionOnPrimary)
            .shadow(color: .black.opacity(0.15), radius: 20, y: 10)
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
