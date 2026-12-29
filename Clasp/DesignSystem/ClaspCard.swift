import SwiftUI

/// The Clasp card as drawn in the app: the mark, the name, and a symbol in the corner.
struct ClaspCard<Content: View>: View {
    var isClosed: Bool
    /// An SF Symbol for the top corner, like "wave.3.right" or "lock.fill".
    var symbol: String
    /// Pulses the symbol, for while a scan is waiting for the card.
    var isPulsing = false
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var glyphSize: CGFloat = 28
    @ScaledMetric(relativeTo: .title3) private var wordmarkHeight: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
            .fill(Color.actionPrimary)
            .aspectRatio(1.586, contentMode: .fit)
            .overlay {
                content
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.l)
            }
            .overlay(alignment: .topLeading) {
                ClaspGlyph()
                    .frame(width: glyphSize, height: glyphSize)
                    .padding(Spacing.l)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: isPulsing && !reduceMotion)
                    .contentTransition(.symbolEffect(.replace))
                    .padding(Spacing.l)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottomLeading) {
                ClaspWordmark()
                    .frame(height: wordmarkHeight)
                    .padding(Spacing.l)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.actionOnPrimary)
            .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.25), value: isClosed)
    }
}

/// A soft press for big tappable shapes, without the default button highlight.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.25), value: configuration.isPressed)
    }
}

#Preview {
    @Previewable @State var isClosed = false
    Button {
        isClosed.toggle()
    } label: {
        ClaspCard(isClosed: isClosed, symbol: isClosed ? "lock.fill" : "wave.3.right") {
            if isClosed {
                Text(verbatim: "1:23:45")
                    .font(.system(size: 44, weight: .light).monospacedDigit())
            }
        }
    }
    .buttonStyle(PressableButtonStyle())
    .padding(Spacing.l)
}
