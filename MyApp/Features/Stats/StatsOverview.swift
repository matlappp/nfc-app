import SwiftUI

/// Total locked time, the last 30 days, and where that pace leads.
struct StatsOverview: View {
    @Environment(\.statsPalette) private var ink
    var model: StatsModel
    @Binding var age: Int
    @Binding var targetAge: Int
    var compact: Bool
    var onExplore: () -> Void

    var body: some View {
        let forecast = model.forecast(age: age, target: targetAge)
        VStack(alignment: .leading, spacing: 0) {
            hero
            metrics
                .padding(.top, 22)
            projection(forecast)
                .padding(.top, 24)
            Button(action: onExplore) {
                HStack {
                    Text("Explore your breakdown")
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .medium))
                }
                .font(MosaicFont.poppins(12, relativeTo: .caption))
                .foregroundStyle(ink.accentForeground)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(ink.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 15)
        }
    }

    private var hero: some View {
        let total = Int(model.allMinutes.rounded())
        let days = total / 1_440
        let hours = (total % 1_440) / 60
        return VStack(alignment: .leading, spacing: 0) {
            Text("Total time protected")
                .font(MosaicFont.poppins(11, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
                .padding(.bottom, 9)
            StatsTimeText(minutes: model.allMinutes, size: compact ? 36 : 42, unitSize: 18, tracking: -1.9)
                .foregroundStyle(ink.foreground)
            Text(equivalent(days: days, hours: hours))
                .font(MosaicFont.poppins(10.5, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
                .padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// One sentence, so "1 day" and "1 hour" stay singular.
    private func equivalent(days: Int, hours: Int) -> LocalizedStringKey {
        switch (days == 1, hours == 1) {
        case (true, true): "Equivalent to 1 day 1 hour of locked time."
        case (true, false): "Equivalent to 1 day \(hours) hours of locked time."
        case (false, true): "Equivalent to \(days) days 1 hour of locked time."
        case (false, false): "Equivalent to \(days) days \(hours) hours of locked time."
        }
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: 0) {
            metric(
                text: StatsModel.durationText(model.pace),
                spoken: DurationFormat.spoken(model.pace * 60),
                caption: "Daily average · last 30 days"
            )
            .padding(.trailing, 12)
            metric(
                text: "\(model.recentActiveDays) / 30",
                spoken: String(localized: "\(model.recentActiveDays) of 30 days"),
                caption: "Active days · last 30 days"
            )
            .padding(.leading, 17)
            .overlay(alignment: .leading) {
                Rectangle().fill(ink.line).frame(width: 1).padding(.vertical, 2)
            }
        }
        .padding(.vertical, 17)
        .overlay(alignment: .top) { Rectangle().fill(ink.line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(ink.line).frame(height: 1) }
    }

    private func metric(text: String, spoken: String, caption: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: text)
                .font(MosaicFont.poppins(24, relativeTo: .title2))
                .tracking(-0.6)
                .foregroundStyle(ink.foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(caption)
                .font(MosaicFont.poppins(10.5, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(spoken))
    }

    private func projection(_ forecast: (span: Int, lifetimeYears: Double, yearDays: Double)) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your future, at this pace")
                .font(MosaicFont.poppins(15, relativeTo: .headline))
                .tracking(-0.15)
                .foregroundStyle(ink.foreground)
                .padding(.bottom, 17)
            Text("By age \(targetAge)")
                .font(MosaicFont.poppins(11, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
                .padding(.bottom, 5)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(forecast.lifetimeYears, format: .number.precision(.fractionLength(1)))
                    .font(MosaicFont.poppins(compact ? 34 : 39, relativeTo: .largeTitle))
                    .tracking(-1.7)
                Text("years")
                    .font(MosaicFont.poppins(18, relativeTo: .title3))
                    .tracking(-0.3)
            }
            .foregroundStyle(ink.foreground)
            .accessibilityElement(children: .combine)
            Text("Equivalent time protected over your remaining lifetime")
                .font(MosaicFont.poppins(11, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
                .padding(.top, 7)
                .padding(.bottom, 14)
                .fixedSize(horizontal: false, vertical: true)
            LifeGrid(span: forecast.span, lifetimeYears: forecast.lifetimeYears)
            HStack {
                Text("1 square = 1 year")
                Spacer(minLength: 8)
                Text("\(forecast.span) years remaining")
            }
            .font(.custom(MosaicFont.postScriptName, size: 9))
            .foregroundStyle(ink.muted)
            .padding(.top, 8)
            HStack(alignment: .firstTextBaseline) {
                Text("In one year, at this pace")
                    .font(MosaicFont.poppins(11, relativeTo: .caption2))
                    .foregroundStyle(ink.muted)
                Spacer(minLength: 12)
                Text("\(forecast.yearDays.formatted(.number.precision(.fractionLength(1)))) days")
                    .font(MosaicFont.poppins(21, relativeTo: .title2))
                    .tracking(-0.6)
                    .foregroundStyle(ink.foreground)
            }
            .padding(.top, 15)
            .overlay(alignment: .top) { Rectangle().fill(ink.line).frame(height: 1) }
            .padding(.top, 15)
            ageFields
                .padding(.top, 15)
            Text("Based on your average locked time over the last 30 days, including inactive days. This is a projection of locked time, not measured screen-time reduction or a prediction of lifespan.")
                .font(MosaicFont.poppins(10, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(compact ? 14 : 18)
        .background(ink.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(ink.line, lineWidth: 1)
        }
    }

    private var ageFields: some View {
        HStack(alignment: .top, spacing: 10) {
            ageField("Age now", value: $age)
            ageField("Project to age", value: $targetAge)
        }
    }

    private func ageField(_ title: LocalizedStringKey, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(MosaicFont.poppins(10, relativeTo: .caption2))
                .foregroundStyle(ink.muted)
            TextField("", value: value, format: .number.grouping(.never))
                .keyboardType(.numberPad)
                .textFieldStyle(.plain)
                .font(MosaicFont.poppins(12, relativeTo: .caption))
                .foregroundStyle(ink.foreground)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                .background(Color.surfaceBase, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(ink.line, lineWidth: 1)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One square per year still ahead. The fill is how much of that year this pace would lock.
private struct LifeGrid: View {
    @Environment(\.statsPalette) private var ink
    var span: Int
    var lifetimeYears: Double

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 16)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(0..<span, id: \.self) { index in
                let fraction = max(0, min(1, lifetimeYears - Double(index)))
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(ink.empty)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(alignment: .leading) {
                        if fraction > 0 {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(ink.accent)
                                .scaleEffect(x: fraction, anchor: .leading)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(lifetimeYears.formatted(.number.precision(.fractionLength(1)))) of \(span) years of remaining life, equivalent locked time"))
    }
}
