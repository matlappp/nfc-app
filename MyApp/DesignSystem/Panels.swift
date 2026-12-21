import SwiftUI

/// A raised, rounded panel that groups content.
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surfaceRaised, in: .rect(cornerRadius: Radius.m, style: .continuous))
    }
}

/// Small uppercase heading above a group.
struct SectionLabel: View {
    private let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .appText(.label)
            .foregroundStyle(Color.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A label and a number, for the Stats grid.
struct StatTile: View {
    let title: LocalizedStringKey
    let value: String
    /// What VoiceOver reads instead of `value`, when the short form reads poorly ("2h 5m", "3/7").
    var spokenValue: String?

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(title)
                Text(value)
                    .appText(.metric)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(spokenValue ?? value))
    }
}

/// A circle with someone's initials.
struct Avatar: View {
    let name: String
    var isHighlighted = false
    @ScaledMetric private var size: CGFloat

    init(name: String, isHighlighted: Bool = false, size: CGFloat = 36) {
        self.name = name
        self.isHighlighted = isHighlighted
        _size = ScaledMetric(wrappedValue: size)
    }

    var body: some View {
        Text(verbatim: initials)
            .font(.system(size: size * 0.38, weight: .semibold))
            .frame(width: size, height: size)
            .foregroundStyle(isHighlighted ? Color.actionOnPrimary : Color.textPrimary)
            .background(isHighlighted ? Color.actionPrimary : Color.fillSubtle, in: .circle)
            .accessibilityHidden(true)
    }

    private var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "·" : String(letters).uppercased()
    }
}

#Preview {
    VStack(alignment: .leading, spacing: Spacing.m) {
        SectionLabel("This week")
        HStack {
            StatTile(title: "Streak", value: "4 days")
            StatTile(title: "Sessions", value: "12")
        }
        HStack {
            Avatar(name: "Maya Chen")
            Avatar(name: "You", isHighlighted: true, size: 56)
        }
    }
    .padding(Spacing.l)
}
