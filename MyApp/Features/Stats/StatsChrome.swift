import SwiftUI

/// Overview or Breakdown, the two pages of Stats.
enum StatsPage: String, Hashable {
    case overview, breakdown

    var title: LocalizedStringKey {
        switch self {
        case .overview: "Overview"
        case .breakdown: "Breakdown"
        }
    }
}

/// The segmented control from the prototype: a panel, with the selected segment in the accent color.
struct StatsTabs<Item: Hashable>: View {
    @Environment(\.statsPalette) private var ink
    var selection: Item
    var options: [(Item, LocalizedStringKey)]
    var compact: Bool
    var onSelect: (Item) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.0) { item, title in
                Button {
                    onSelect(item)
                } label: {
                    Text(title)
                        .font(MosaicFont.poppins(compact ? 11 : 12, relativeTo: .caption))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .padding(.horizontal, 8)
                        .background(
                            selection == item ? ink.accent : Color.clear,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                        .foregroundStyle(selection == item ? ink.accentForeground : ink.muted)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .padding(3)
        .background(ink.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// A section title, with an optional note on the right.
struct StatsSectionHeader: View {
    @Environment(\.statsPalette) private var ink
    var title: LocalizedStringKey
    var caption: LocalizedStringKey?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(MosaicFont.poppins(16, relativeTo: .headline))
                .tracking(-0.15)
                .foregroundStyle(ink.foreground)
            Spacer(minLength: 8)
            if let caption {
                Text(caption)
                    .font(MosaicFont.poppins(10.5, relativeTo: .caption2))
                    .foregroundStyle(ink.muted)
                    .lineLimit(1)
            }
        }
        .padding(.bottom, 12)
    }
}

/// The big locked-time number. Hours and minutes use a smaller unit, as in the prototype.
struct StatsTimeText: View {
    var minutes: Double
    var size: CGFloat
    var unitSize: CGFloat
    var tracking: CGFloat

    var body: some View {
        let total = Int(minutes.rounded())
        let hours = total / 60
        let mins = total % 60
        let number = MosaicFont.poppins(size, relativeTo: .largeTitle)
        let unitFont = MosaicFont.poppins(unitSize, relativeTo: .title3)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if hours > 0 {
                Text(verbatim: "\(hours)")
                    .font(number)
                    .tracking(tracking)
                unitText("h", gap: 5, font: unitFont)
                Text(verbatim: String(format: "%02d", mins))
                    .font(number)
                    .tracking(tracking)
                unitText("m", gap: 0, font: unitFont)
            } else {
                Text(verbatim: "\(mins)")
                    .font(number)
                    .tracking(tracking)
                unitText("m", gap: 0, font: unitFont)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(DurationFormat.spoken(TimeInterval(total * 60)))
    }

    private func unitText(_ text: String, gap: CGFloat, font: Font) -> some View {
        Text(verbatim: text)
            .font(font)
            .tracking(-0.2)
            .padding(.leading, 3)
            .padding(.trailing, gap)
    }
}

struct StatsFill: Identifiable {
    var id: Int
    var offset: Double
    var width: Double
    var color: Color
}

/// One half-hour tile. Several categories can share it, each painted where it overlaps.
struct StatsSlot: View {
    @Environment(\.statsPalette) private var ink
    var fills: [StatsFill]
    var corner: CGFloat = 3

    var body: some View {
        Canvas { context, size in
            let tile = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: corner)
            context.fill(tile, with: .color(ink.empty))
            for fill in fills where fill.width > 0 {
                let rect = CGRect(
                    x: size.width * fill.offset,
                    y: 0,
                    width: max(0, size.width * fill.width),
                    height: size.height
                )
                context.fill(Path(rect), with: .color(fill.color))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .accessibilityHidden(true)
    }
}

enum StatsSlots {
    static func fills(of slices: [StatsSlice], slotStart: Double, ink: StatsPalette) -> [StatsFill] {
        let slotEnd = slotStart + 30
        var result: [StatsFill] = []
        for (index, slice) in slices.enumerated() {
            let start = max(slice.startMinute, slotStart)
            let end = min(slice.endMinute, slotEnd)
            let width = (end - start) / 30
            guard width > 0 else { continue }
            result.append(StatsFill(
                id: index,
                offset: (start - slotStart) / 30,
                width: width,
                color: ink.category(slice.category)
            ))
        }
        return result
    }
}

/// Category dots, wrapping onto as many lines as they need.
struct StatsLegend: View {
    @Environment(\.statsPalette) private var ink
    var items: [CategoryMinutes]

    var body: some View {
        if !items.isEmpty {
            StatsWrap(spacing: 13, lineSpacing: 7) {
                ForEach(items) { item in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(ink.category(item.category))
                            .frame(width: 8, height: 8)
                        Text(item.name)
                            .font(MosaicFont.poppins(10, relativeTo: .caption2))
                            .foregroundStyle(ink.muted)
                    }
                }
            }
            .padding(.top, 14)
            .accessibilityElement(children: .combine)
        }
    }
}

nonisolated struct StatsWrap: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .greatestFiniteMagnitude
        let rows = rows(of: subviews, width: width)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(of: subviews, width: bounds.width) {
            var x = bounds.minX
            for (view, size) in row.items {
                view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var items: [(LayoutSubview, CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(of subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row()]
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let row = rows.count - 1
            let used = rows[row].items.isEmpty ? 0 : rows[row].width + spacing
            if !rows[row].items.isEmpty, used + size.width > width {
                rows.append(Row())
            }
            let index = rows.count - 1
            rows[index].items.append((view, size))
            rows[index].width = (rows[index].items.count == 1 ? 0 : rows[index].width + spacing) + size.width
            rows[index].height = max(rows[index].height, size.height)
        }
        return rows
    }
}
