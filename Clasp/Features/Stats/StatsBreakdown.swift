import SwiftData
import SwiftUI

/// Day, week, month and all-time rhythms, drawn as the prototype's tiles.
struct StatsBreakdown: View {
    var model: StatsModel
    var sessions: [FocusSession]
    @Binding var scope: StatsScope
    @Binding var anchor: Date
    var compact: Bool
    var onOpenSession: (FocusSession) -> Void

    private let windows: [LocalizedStringKey] = [
        "Midnight – 6 AM", "6 AM – noon", "Noon – 6 PM", "6 PM – midnight",
    ]

    var body: some View {
        let span = model.span(scope: scope, anchor: anchor)
        let minutes = model.minutes(in: span)
        VStack(alignment: .leading, spacing: 0) {
            StatsTabs(
                selection: scope,
                options: StatsScope.allCases.map { ($0, $0.title) },
                compact: compact
            ) { scope = $0 }
            range(span)
            total(minutes, span: span)
            rhythm(span)
                .padding(.top, 24)
            if minutes <= 0 {
                Text("No lock sessions in this period.")
                    .font(ClaspFont.poppins(11, relativeTo: .caption))
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .padding(.horizontal, 10)
                    .background(Color.surfaceRaised, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .padding(.top, 10)
            } else if scope == .day {
                sessionsList(on: span.start)
                    .padding(.top, 24)
            } else {
                activity(span)
                    .padding(.top, 24)
            }
        }
    }

    private func range(_ span: DaySpan) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: model.rangeLabel(scope: scope, anchor: anchor))
                .font(ClaspFont.poppins(12, relativeTo: .caption))
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if scope != .all {
                stepButton(forward: false, enabled: model.canGoBack(scope: scope, anchor: anchor))
                stepButton(forward: true, enabled: model.canGoForward(scope: scope, anchor: anchor))
            }
        }
        .padding(.top, 17)
        .padding(.bottom, 20)
    }

    private func stepButton(forward: Bool, enabled: Bool) -> some View {
        Button {
            anchor = model.move(anchor, scope: scope, by: forward ? 1 : -1)
        } label: {
            Image(systemName: forward ? "chevron.right" : "chevron.left")
                .font(.system(size: 16, weight: .medium))
                .frame(width: 28, height: 28)
                .foregroundStyle(Color.textPrimary)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(Text(forward ? "Next \(scope.noun)" : "Previous \(scope.noun)"))
    }

    private func total(_ minutes: Double, span: DaySpan) -> some View {
        let days = model.activeDayCount(in: span)
        return VStack(alignment: .leading, spacing: 0) {
            Text("Total locked time")
                .font(ClaspFont.poppins(11, relativeTo: .caption2))
                .foregroundStyle(Color.textSecondary)
                .padding(.bottom, 9)
            StatsTimeText(minutes: minutes, size: compact ? 36 : 42, unitSize: 18, tracking: -1.9)
                .foregroundStyle(Color.textPrimary)
            HStack(spacing: 22) {
                count(model.sessionCount(in: span), singular: "session", plural: "sessions")
                count(days, singular: "active day", plural: "active days")
            }
            .padding(.top, 12)
            .padding(.bottom, 18)
        }
    }

    private func count(_ value: Int, singular: LocalizedStringKey, plural: LocalizedStringKey) -> some View {
        HStack(spacing: 4) {
            Text(value.formatted())
                .foregroundStyle(Color.textPrimary)
            Text(value == 1 ? singular : plural)
                .foregroundStyle(Color.textSecondary)
        }
        .font(ClaspFont.poppins(11, relativeTo: .caption2))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func rhythm(_ span: DaySpan) -> some View {
        switch scope {
        case .day: dayRhythm(span)
        case .week: weekRhythm(span)
        case .month: monthRhythm(span)
        case .all: monthTotals
        }
    }

    private func dayRhythm(_ span: DaySpan) -> some View {
        let slices = model.slices(on: span.start)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Daily rhythm", caption: "30 min / tile")
                .padding(.bottom, 12)
            VStack(spacing: 4) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 4) {
                        Text(verbatim: String(format: "%02dh", row * 4))
                            .font(ClaspFont.poppins(9, relativeTo: .body))
                            .foregroundStyle(Color.textSecondary)
                            .frame(width: 26, alignment: .trailing)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        ForEach(0..<8, id: \.self) { column in
                            StatsSlot(
                                fills: StatsSlots.fills(
                                    of: slices,
                                    slotStart: Double((row * 8 + column) * 30)
                                )
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: 300)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Daily rhythm, 30 minutes per tile"))
            StatsLegend(items: model.categoriesInOrder(in: span))
        }
    }

    private func weekRhythm(_ span: DaySpan) -> some View {
        let amounts = model.windowMinutes(in: span)
        var best = 0
        for index in amounts.indices where amounts[index] > amounts[best] {
            best = index
        }
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Weekly rhythm", caption: "30 min / tile")
                .padding(.bottom, 12)
            weekHalf(
                title: "AM",
                subtitle: "Midnight – noon",
                axis: ["12 AM", "4 AM", "8 AM", "12 PM"],
                slotStart: 0,
                span: span
            )
            weekHalf(
                title: "PM",
                subtitle: "Noon – midnight",
                axis: ["12 PM", "4 PM", "8 PM", "12 AM"],
                slotStart: 720,
                span: span
            )
            .padding(.top, 15)
            .overlay(alignment: .top) { Rectangle().fill(Color.lineSubtle).frame(height: 1) }
            StatsLegend(items: model.categoriesInOrder(in: span))
            if model.minutes(in: span) > 0 {
                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Most locked time")
                            .font(ClaspFont.poppins(11, relativeTo: .caption2))
                            .foregroundStyle(Color.textSecondary)
                        Text(windows[best])
                            .font(ClaspFont.poppins(16, relativeTo: .headline))
                            .foregroundStyle(Color.textPrimary)
                    }
                    Spacer(minLength: 8)
                    Text(verbatim: StatsModel.durationText(amounts[best]))
                        .font(ClaspFont.poppins(17, relativeTo: .title3))
                        .foregroundStyle(Color.textPrimary)
                        .accessibilityLabel(DurationFormat.spoken(amounts[best] * 60))
                }
                .padding(13)
                .background(Color.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.lineSubtle, lineWidth: 1)
                }
                .padding(.top, 18)
            }
        }
    }

    private func weekHalf(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        axis: [LocalizedStringKey],
        slotStart: Double,
        span: DaySpan
    ) -> some View {
        let days = model.days(in: span)
        let symbols = model.weekdaySymbols(veryShort: false)
        let gap: CGFloat = compact ? 1.2 : 1.7
        let labelWidth: CGFloat = compact ? 25 : 29
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(ClaspFont.poppins(12, relativeTo: .caption))
                    .foregroundStyle(Color.textPrimary)
                Spacer(minLength: 10)
                Text(subtitle)
                    .font(ClaspFont.poppins(9, relativeTo: .body))
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(.top, 15)
            .padding(.bottom, 9)
            HStack {
                ForEach(Array(axis.enumerated()), id: \.offset) { index, label in
                    if index > 0 { Spacer(minLength: 0) }
                    Text(label)
                }
            }
            .font(ClaspFont.poppins(8, relativeTo: .body))
            .foregroundStyle(Color.textSecondary)
            .padding(.leading, compact ? 26 : 31)
            .padding(.bottom, 6)
            VStack(spacing: 4) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    let slices = model.slices(on: day)
                    let openable = day >= model.firstDay && day <= model.today
                    HStack(spacing: gap) {
                        Button {
                            scope = .day
                            anchor = day
                        } label: {
                            Text(verbatim: symbols.indices.contains(index) ? symbols[index] : "")
                                .font(ClaspFont.poppins(9, relativeTo: .body))
                                .foregroundStyle(Color.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(width: labelWidth, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .disabled(!openable)
                        .opacity(openable ? 1 : 0.35)
                        .accessibilityLabel(Text(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())))
                        ForEach(0..<24, id: \.self) { slot in
                            StatsSlot(
                                fills: StatsSlots.fills(
                                    of: slices,
                                    slotStart: slotStart + Double(slot) * 30
                                ),
                                corner: 2
                            )
                        }
                    }
                }
            }
        }
    }

    private func monthRhythm(_ span: DaySpan) -> some View {
        let symbols = model.weekdaySymbols(veryShort: true)
        let blanks = model.mondayIndex(of: span.start)
        let days = model.days(in: span)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Monthly rhythm", caption: "1 tile / day")
                .padding(.bottom, 12)
            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                    Text(verbatim: symbol)
                        .font(ClaspFont.poppins(9, relativeTo: .body))
                        .foregroundStyle(Color.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 5)
                }
                ForEach(0..<blanks, id: \.self) { _ in
                    Color.clear.aspectRatio(1, contentMode: .fit)
                }
                ForEach(days, id: \.timeIntervalSinceReferenceDate) { day in
                    dayCell(day)
                }
            }
            HStack(spacing: 8) {
                HStack(spacing: 3) {
                    Text("0h")
                    heatSample(Color.fillEmpty)
                    ForEach(StatsHeat.middle, id: \.self) { heatSample($0) }
                    heatSample(Color.actionPrimary)
                    Text("4h+")
                }
                Spacer(minLength: 8)
                Text("Tap a day for details")
            }
            .font(ClaspFont.poppins(9, relativeTo: .body))
            .foregroundStyle(Color.textSecondary)
            .padding(.top, 10)
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let openable = day >= model.firstDay && day <= model.today
        let heat = StatsHeat.colors(StatsModel.heatLevel(model.minutes(on: day)))
        return Button {
            scope = .day
            anchor = day
        } label: {
            Text(day.formatted(.dateTime.day()))
                .font(ClaspFont.poppins(11, relativeTo: .caption2))
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(heat.fill, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color.lineSubtle, lineWidth: 1)
                }
                .foregroundStyle(heat.ink)
        }
        .buttonStyle(.plain)
        .disabled(!openable)
        .opacity(openable ? 1 : 0.5)
        .accessibilityLabel(Text("\(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())), \(StatsModel.durationText(model.minutes(on: day))) locked"))
    }

    private func heatSample(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(color)
            .frame(width: 10, height: 10)
            .accessibilityHidden(true)
    }

    private var monthTotals: some View {
        let months = model.months()
        let totals = months.map { model.minutes(in: model.span(scope: .month, anchor: $0)) }
        let peak = max(totals.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Monthly totals", caption: "Tap to explore")
                .padding(.bottom, 12)
            VStack(alignment: .leading, spacing: 13) {
                ForEach(Array(months.enumerated()), id: \.offset) { index, month in
                    Button {
                        scope = .month
                        anchor = month
                    } label: {
                        monthBar(month, minutes: totals[index], peak: peak)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)
        }
    }

    private func monthBar(_ month: Date, minutes: Double, peak: Double) -> some View {
        let parts = model.categoriesInOrder(in: model.span(scope: .month, anchor: month))
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(month.formatted(.dateTime.month(.wide).year()))
                Spacer(minLength: 8)
                Text(verbatim: StatsModel.durationText(minutes))
            }
            .font(ClaspFont.poppins(11, relativeTo: .caption))
            .foregroundStyle(Color.textPrimary)
            GeometryReader { geo in
                HStack(spacing: 0) {
                    ForEach(parts) { part in
                        SessionCategory.color(of: part.category)
                            .frame(width: geo.size.width * part.minutes / peak)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 10)
            .background(Color.fillEmpty, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(month.formatted(.dateTime.month(.wide).year())), \(StatsModel.durationText(minutes))"))
    }

    private func activity(_ span: DaySpan) -> some View {
        let items = model.categories(in: span)
        let total = items.reduce(0) { $0 + $1.minutes }
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Time by activity")
                .padding(.bottom, 12)
            GeometryReader { geo in
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        SessionCategory.color(of: item.category)
                            .frame(width: total > 0 ? geo.size.width * item.minutes / total : 0)
                    }
                }
            }
            .frame(height: 9)
            .background(Color.fillEmpty, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .padding(.top, 12)
            .padding(.bottom, 15)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(items) { item in
                    HStack(spacing: 10) {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(SessionCategory.color(of: item.category))
                                .frame(width: 8, height: 8)
                            Text(item.name)
                        }
                        Spacer(minLength: 10)
                        Text(verbatim: StatsModel.durationText(item.minutes))
                            .accessibilityLabel(DurationFormat.spoken(item.minutes * 60))
                    }
                    .font(ClaspFont.poppins(11, relativeTo: .caption2))
                    .foregroundStyle(Color.textPrimary)
                }
            }
        }
    }

    private func sessionsList(on day: Date) -> some View {
        let slices = model.slices(on: day)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Sessions")
            ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                let session = sessions.first { $0.id == slice.sessionID }
                // A session that's still running can't be described or posted yet.
                let isRunning = session?.isActive ?? false
                Button {
                    if let session {
                        onOpenSession(session)
                    }
                } label: {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(SessionCategory.color(of: slice.category))
                                    .frame(width: 8, height: 8)
                                Text(slice.category.map { String(localized: $0.title) } ?? String(localized: "No category"))
                            }
                            .font(ClaspFont.poppins(12, relativeTo: .caption))
                            (isRunning
                                ? Text("\(StatsModel.clock(slice.startMinute)) – now")
                                : Text(verbatim: "\(StatsModel.clock(slice.startMinute)) – \(StatsModel.clock(slice.endMinute))"))
                                .font(ClaspFont.poppins(10.5, relativeTo: .caption2))
                                .foregroundStyle(Color.textSecondary)
                                .padding(.leading, 15)
                        }
                        Spacer(minLength: 12)
                        Text(verbatim: StatsModel.durationText(slice.minutes))
                            .font(ClaspFont.poppins(12, relativeTo: .caption))
                            .accessibilityLabel(DurationFormat.spoken(slice.minutes * 60))
                    }
                    .foregroundStyle(Color.textPrimary)
                    .padding(.vertical, 11)
                    .overlay(alignment: .bottom) {
                        if index < slices.count - 1 {
                            Rule()
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                // Not `.disabled`, which would fade the session that's running now.
                .allowsHitTesting(!isRunning)
                .accessibilityRemoveTraits(isRunning ? .isButton : [])
            }
        }
    }
}
