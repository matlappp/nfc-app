import SwiftUI

/// A category's symbol and name, inline.
struct CategoryLabel: View {
    let category: SessionCategory

    var body: some View {
        Label {
            Text(category.title)
        } icon: {
            Image(systemName: category.symbol)
        }
    }
}

/// Every category as a tappable tile. Tapping the selected one clears it.
struct CategoryGrid: View {
    @Binding var selection: SessionCategory?
    @ScaledMetric private var tileHeight: CGFloat = 64

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.s), count: 4), spacing: Spacing.s) {
            ForEach(SessionCategory.allCases) { category in
                let isSelected = selection == category
                Button {
                    selection = isSelected ? nil : category
                } label: {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: category.symbol)
                            .font(.title3)
                        Text(category.title)
                            .appText(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, minHeight: tileHeight)
                    .foregroundStyle(isSelected ? Color.actionOnPrimary : Color.textPrimary)
                    .background(isSelected ? Color.actionPrimary : Color.fillSubtle, in: .rect(cornerRadius: Radius.s, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(category.title))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .claspFeedback(.selection, trigger: selection)
    }
}

#Preview {
    @Previewable @State var selection: SessionCategory? = .study
    VStack(alignment: .leading, spacing: Spacing.l) {
        CategoryLabel(category: .reading)
        CategoryGrid(selection: $selection)
    }
    .padding(Spacing.l)
}
