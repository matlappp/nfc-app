import SwiftUI

/// The main action on a screen: filled, with the same rounded corners as the cards.
struct ClaspPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .appText(.headline)
            .foregroundStyle(Color.actionOnPrimary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, Spacing.m)
            .background(Color.actionPrimary, in: .rect(cornerRadius: Radius.button, style: .continuous))
            .contentShape(.rect)
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// Quiet text button that sits under a primary button.
struct ClaspSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .appText(.callout)
            .foregroundStyle(Color.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : (isEnabled ? 1 : 0.35))
    }
}

/// Small filled button for an action inside a card or row, like Join group.
struct ClaspCompactButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .appText(.caption)
            .foregroundStyle(Color.actionOnPrimary)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 36)
            .background(Color.actionPrimary, in: .rect(cornerRadius: Radius.s, style: .continuous))
            // A taller target than it looks.
            .frame(minHeight: 44)
            .contentShape(.rect)
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == ClaspPrimaryButtonStyle {
    static var claspPrimary: Self { .init() }
}

extension ButtonStyle where Self == ClaspCompactButtonStyle {
    static var claspCompact: Self { .init() }
}

extension ButtonStyle where Self == ClaspSecondaryButtonStyle {
    static var claspSecondary: Self { .init() }
}

#Preview {
    VStack(spacing: Spacing.s) {
        Button("Lock in now") {}
            .buttonStyle(.claspPrimary)
        Button("Later") {}
            .buttonStyle(.claspSecondary)
        Button("Join group") {}
            .buttonStyle(.claspCompact)
        Button("Disabled") {}
            .buttonStyle(.claspPrimary)
            .disabled(true)
    }
    .padding(Spacing.l)
    .background(Color.surfaceBase)
}
