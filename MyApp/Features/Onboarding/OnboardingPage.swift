import SwiftUI

/// Layout shared by every onboarding step: art, title, message, optional content, actions at the bottom.
struct OnboardingPage<Art: View, Content: View, Actions: View>: View {
    let title: Text
    let message: Text
    @ViewBuilder var art: Art
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    art
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        title
                            .appText(.display)
                            .accessibilityAddTraits(.isHeader)
                        message
                            .appText(.body)
                            .foregroundStyle(Color.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.xl)
                .padding(.bottom, Spacing.l)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: Spacing.xs) {
                actions
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)
            .padding(.bottom, Spacing.m)
        }
    }
}

extension OnboardingPage where Content == EmptyView {
    init(title: Text, message: Text, @ViewBuilder art: () -> Art, @ViewBuilder actions: () -> Actions) {
        self.init(title: title, message: message, art: art, content: { EmptyView() }, actions: actions)
    }
}

/// A symbol in a soft circle, at the top of a step.
struct StepSymbol: View {
    let systemName: String
    @ScaledMetric private var size: CGFloat = 56

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42))
            .frame(width: size, height: size)
            .background(Color.fillSubtle, in: .circle)
            .accessibilityHidden(true)
    }
}

/// A selectable row, used for picking the daily goal.
struct ChoiceRow: View {
    let title: String
    /// What VoiceOver reads instead of `title`, when the short form reads poorly.
    var spokenTitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .appText(.body)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.actionPrimary : Color.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 52)
            .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                    .strokeBorder(Color.actionPrimary, lineWidth: 1.5)
                    .opacity(isSelected ? 1 : 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spokenTitle ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
