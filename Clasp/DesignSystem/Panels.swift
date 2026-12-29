import SwiftUI

extension View {
    /// A card: the raised surface with a hairline edge.
    func cardSurface(cornerRadius: CGFloat = Radius.m) -> some View {
        background(Color.surfaceRaised, in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.lineSubtle, lineWidth: 1)
            }
    }
}

/// A raised, rounded panel that groups content.
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
    }
}

/// A section's title, with a note or an action on the right.
struct SectionHeader<Accessory: View>: View {
    private let title: LocalizedStringKey
    private let accessory: Accessory

    init(_ title: LocalizedStringKey, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Text(title)
                .appText(.headline)
                .foregroundStyle(Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Spacing.s)
            accessory
        }
    }
}

extension SectionHeader where Accessory == EmptyView {
    init(_ title: LocalizedStringKey) {
        self.init(title) { EmptyView() }
    }
}

extension SectionHeader where Accessory == SectionCaption {
    init(_ title: LocalizedStringKey, caption: LocalizedStringKey) {
        self.init(title) { SectionCaption(text: Text(caption)) }
    }
}

/// The small note on the right of a section header, like "30 min / tile".
struct SectionCaption: View {
    let text: Text

    var body: some View {
        text
            .appText(.footnote)
            .foregroundStyle(Color.textSecondary)
            .lineLimit(1)
    }
}

/// A hairline between sections.
struct Rule: View {
    var body: some View {
        Rectangle()
            .fill(Color.lineSubtle)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// A circle with someone's initials.
struct Avatar: View {
    enum Style {
        /// Ink on a faint fill.
        case neutral
        /// Faded, for a friend who isn't locked in.
        case muted
        /// The category color of what they're locked in on.
        case tinted(Color)
        /// Filled with the accent, for you in a list.
        case highlighted
    }

    let name: String
    var style: Style
    /// A dot on the corner: green when locked in, gray when not. Nil for none.
    var isLive: Bool?
    @ScaledMetric private var size: CGFloat

    init(name: String, style: Style = .neutral, isLive: Bool? = nil, size: CGFloat = 36) {
        self.name = name
        self.style = style
        self.isLive = isLive
        _size = ScaledMetric(wrappedValue: size)
    }

    var body: some View {
        Text(verbatim: initials)
            .font(ClaspFont.tick(size * 0.32))
            .frame(width: size, height: size)
            .foregroundStyle(foreground)
            .background(background, in: .circle)
            .overlay(alignment: .bottomTrailing) {
                if let isLive {
                    Circle()
                        .fill(isLive ? Color.statusLive : Color.textTertiary)
                        .frame(width: size * 0.24, height: size * 0.24)
                        .overlay(Circle().stroke(Color.surfaceBase, lineWidth: 1.5))
                }
            }
            .accessibilityHidden(true)
    }

    private var foreground: Color {
        switch style {
        case .neutral: .textPrimary
        case .muted: .textSecondary
        case .tinted(let color): color
        case .highlighted: .actionOnPrimary
        }
    }

    private var background: Color {
        switch style {
        case .neutral: .fillSubtle
        case .muted: Color.textSecondary.opacity(0.15)
        case .tinted(let color): color.opacity(0.16)
        case .highlighted: .actionPrimary
        }
    }

    private var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "·" : String(letters).uppercased()
    }
}

#Preview {
    VStack(alignment: .leading, spacing: Spacing.m) {
        SectionHeader("Daily rhythm", caption: "30 min / tile")
        Panel {
            Text(verbatim: "A panel")
                .appText(.body)
        }
        Rule()
        HStack {
            Avatar(name: "Maya Chen", style: .tinted(SessionCategory.study.color), isLive: true)
            Avatar(name: "Sam Okafor", style: .muted, isLive: false)
            Avatar(name: "Noah Singh")
            Avatar(name: "You", style: .highlighted, size: 56)
        }
    }
    .padding(Spacing.l)
    .background(Color.surfaceBase)
}
