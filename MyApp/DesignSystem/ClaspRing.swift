import SwiftUI

/// The big ring on Home: open while you're free, closed and filled while you're clasped.
struct ClaspRing<Content: View>: View {
    var isClasped: Bool
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let lineWidth: CGFloat = 2
    /// Share of the circle left open at the top while unclasped.
    private let gap: CGFloat = 0.05

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.actionPrimary)
                .opacity(isClasped ? 1 : 0)
                .scaleEffect(isClasped || reduceMotion ? 1 : 0.94)
            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: isClasped ? 0 : gap / 2, to: isClasped ? 1 : 1 - gap / 2)
                .stroke(Color.actionPrimary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            content
                .foregroundStyle(isClasped ? Color.actionOnPrimary : Color.textPrimary)
                .multilineTextAlignment(.center)
                .padding(Spacing.xl)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.2), value: isClasped)
    }
}

/// Gives the ring a soft press without the default button highlight.
struct RingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.25), value: configuration.isPressed)
    }
}

#Preview {
    @Previewable @State var isClasped = false
    Button {
        isClasped.toggle()
    } label: {
        ClaspRing(isClasped: isClasped) {
            Text(isClasped ? "Clasped" : "Clasp")
                .appText(.display)
        }
        .frame(maxWidth: 300)
    }
    .buttonStyle(RingButtonStyle())
    .padding(Spacing.l)
}
