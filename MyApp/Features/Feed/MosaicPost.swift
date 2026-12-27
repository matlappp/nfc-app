import Foundation
import SwiftUI

/// One day as 48 half-hour blocks. A session fills the exact slice of each block it covers.
nonisolated enum DayMosaic {
    static let blockCount = 48
    static let minutesPerBlock = 30.0
    static let animationDuration: TimeInterval = 2.3

    struct Fill: Equatable, Sendable {
        var offset: Double
        var width: Double
    }

    static func minuteOfDay(for date: Date, calendar: Calendar) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }

    /// "09:05". Wraps into a 24-hour clock, and does not wrap the mosaic itself.
    static func clock(minutes: Int) -> String {
        let day = 24 * 60
        let wrapped = ((minutes % day) + day) % day
        return String(format: "%02d:%02d", wrapped / 60, wrapped % 60)
    }

    /// `start` and `end` are minutes from midnight of the session's first day.
    static func fills(start: Double, end: Double) -> [Fill] {
        (0..<blockCount).map { index in
            let lo = Double(index) * minutesPerBlock
            let hi = lo + minutesPerBlock
            let lower = max(lo, start)
            let upper = min(hi, end)
            return Fill(
                offset: min(1, max(0, (lower - lo) / minutesPerBlock)),
                width: max(0, upper - lower) / minutesPerBlock
            )
        }
    }
}

/// The words under a mosaic: the title, the note, or both.
enum MosaicCaption {
    static func text(title: String, note: String?) -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if title.isEmpty { return note }
        if note.isEmpty || note == title { return title }
        return "\(title)\n\(note)"
    }
}

/// A posted session, drawn as the mosaic card and filled over 2.3 seconds.
struct MosaicPostCard: View {
    var authorName: String
    var startedAt: Date
    var duration: TimeInterval
    var category: SessionCategory?
    var caption: String
    var photo: Data?
    /// Nil hides the heart. Own posts still pass a count, with `onKudos` nil.
    var kudos: Int?
    var kudosGiven = false
    var onKudos: (() -> Void)?
    var onEdit: (() -> Void)?
    var joinedFriendName: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.mosaicCompact) private var compact
    @State private var started = Date.now
    @State private var settled = false

    private var totalMinutes: Int { Int(max(0, duration) / 60) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: holdsStill)) { context in
            MosaicFace(
                authorName: authorName,
                startedAt: startedAt,
                duration: duration,
                totalMinutes: totalMinutes,
                progress: progress(at: context.date),
                category: category,
                caption: caption,
                photo: photo,
                kudos: kudos,
                kudosGiven: kudosGiven,
                onKudos: onKudos,
                onEdit: onEdit,
                joinedFriendName: joinedFriendName,
                compact: compact
            )
        }
        .task(id: replayID) {
            started = .now
            settled = false
            guard !reduceMotion, totalMinutes > 0 else {
                settled = true
                return
            }
            try? await Task.sleep(for: .seconds(DayMosaic.animationDuration))
            if !Task.isCancelled {
                settled = true
            }
        }
    }

    private var holdsStill: Bool {
        reduceMotion || settled || totalMinutes == 0
    }

    /// Changes when the session itself changes, so a new length plays again.
    private var replayID: String {
        "\(startedAt.timeIntervalSinceReferenceDate)-\(totalMinutes)"
    }

    private func progress(at date: Date) -> Double {
        if holdsStill { return 1 }
        let elapsed = date.timeIntervalSince(started)
        return min(1, max(0, elapsed / DayMosaic.animationDuration))
    }
}

/// The obsidian card: who, the category, the time, the day, and the note.
private struct MosaicFace: View {
    var authorName: String
    var startedAt: Date
    var duration: TimeInterval
    var totalMinutes: Int
    var progress: Double
    var category: SessionCategory?
    var caption: String
    var photo: Data?
    var kudos: Int?
    var kudosGiven: Bool
    var onKudos: (() -> Void)?
    var onEdit: (() -> Void)?
    var joinedFriendName: String?
    var compact: Bool

    private var accent: Color { MosaicColor.accent(for: category) }
    private var revealedMinutes: Int { Int((Double(totalMinutes) * progress).rounded()) }
    private var startMinutes: Int { DayMosaic.minuteOfDay(for: startedAt, calendar: .current) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            person
            if let category {
                categoryRow(category)
            }
            postBody
                .padding(.top, category == nil ? 14 : 10)
                .padding(.bottom, caption.isEmpty ? 0 : 14)
            if !caption.isEmpty {
                Text(verbatim: caption)
                    .font(MosaicFont.poppins(12, relativeTo: .caption))
                    .foregroundStyle(MosaicColor.foreground)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.top, 13)
                    .frame(minHeight: 48, alignment: .topLeading)
                    .overlay(alignment: .top) {
                        Rectangle().fill(MosaicColor.border).frame(height: 1)
                    }
                    .accessibilityLabel(caption)
            }
            if let photo {
                PostPhoto(data: photo, maxPixelSize: 800)
                    .padding(.top, 14)
            }
            if kudos != nil || joinedFriendName != nil {
                social
                    .padding(.top, 15)
            }
        }
        .padding(compact ? 13 : 18)
        .background(MosaicColor.background, in: RoundedRectangle(cornerRadius: 14, style: .circular))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .circular)
                .strokeBorder(MosaicColor.border, lineWidth: 1)
        }
    }

    private var person: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(verbatim: initial)
                    .font(MosaicFont.poppins(12, relativeTo: .caption))
                    .foregroundStyle(MosaicColor.foreground)
                    .frame(width: 34, height: 34)
                    .background(MosaicColor.block, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: authorName)
                        .font(MosaicFont.poppins(13, relativeTo: .subheadline))
                        .foregroundStyle(MosaicColor.foreground)
                        .lineLimit(1)
                    MosaicWhen(end: endDate)
                        .font(MosaicFont.poppins(10, relativeTo: .caption2))
                        .foregroundStyle(MosaicColor.muted)
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if let onEdit {
                Button("Edit post", systemImage: "ellipsis", action: onEdit)
                    .labelStyle(.iconOnly)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(MosaicColor.muted)
                    .frame(width: 34, height: 34)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
        }
    }

    private func categoryRow(_ category: SessionCategory) -> some View {
        HStack(spacing: 9) {
            Circle()
                .fill(accent)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(category.title)
                .font(MosaicFont.poppins(11, relativeTo: .caption2))
        }
        .foregroundStyle(accent)
        .padding(.top, 14)
        .accessibilityElement(children: .combine)
    }

    private var postBody: some View {
        MosaicColumns(
            spacing: compact ? 7 : 10,
            fraction: compact ? 0.46 : 0.45,
            minimumMosaic: compact ? 135 : 144
        ) {
            durationColumn
            MosaicGrid(
                fills: DayMosaic.fills(start: Double(startMinutes), end: Double(startMinutes) + Double(totalMinutes) * progress),
                accent: accent,
                compact: compact
            )
        }
    }

    private var durationColumn: some View {
        let hours = revealedMinutes / 60
        let minutes = revealedMinutes % 60
        return VStack(alignment: .leading, spacing: 0) {
            Text("Time locked in")
                .font(MosaicFont.poppins(10, relativeTo: .caption2))
                .foregroundStyle(MosaicColor.muted)
                .padding(.bottom, 7)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: "\(hours)")
                    .font(durationFont)
                    .tracking(-1.3)
                Text(verbatim: "h")
                    .font(unitFont)
                    .padding(.leading, 4)
                    .padding(.trailing, 2)
                Text(verbatim: String(format: "%02d", minutes))
                    .font(durationFont)
                    .tracking(-1.3)
                Text(verbatim: "min")
                    .font(unitFont)
                    .padding(.leading, 4)
                    .padding(.trailing, 2)
            }
            .foregroundStyle(MosaicColor.foreground)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            Text(verbatim: "\(DayMosaic.clock(minutes: startMinutes)) – \(DayMosaic.clock(minutes: startMinutes + revealedMinutes))")
                .font(MosaicFont.poppins(11, relativeTo: .caption2))
                .foregroundStyle(MosaicColor.muted)
                .padding(.top, 13)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Locked in for \(DurationFormat.spoken(duration)), from \(DayMosaic.clock(minutes: startMinutes)) to \(DayMosaic.clock(minutes: startMinutes + totalMinutes))")
    }

    private var durationFont: Font {
        MosaicFont.poppins(compact ? 30 : 38, relativeTo: .largeTitle).monospacedDigit()
    }

    private var unitFont: Font {
        MosaicFont.poppins(compact ? 11 : 14, relativeTo: .footnote)
    }

    private var social: some View {
        HStack(spacing: 20) {
            if let kudos {
                kudosControl(count: kudos)
            }
            if let joinedFriendName {
                Text("With \(joinedFriendName)")
                    .font(MosaicFont.poppins(11, relativeTo: .caption2))
                    .foregroundStyle(MosaicColor.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func kudosControl(count: Int) -> some View {
        let label = HStack(spacing: 5) {
            MosaicHeartIcon(filled: kudosGiven, color: MosaicColor.muted)
            Text(count, format: .number)
                .font(MosaicFont.poppins(11, relativeTo: .caption2).monospacedDigit())
                .contentTransition(.numericText())
        }
        .foregroundStyle(MosaicColor.muted)

        return Group {
            if let onKudos {
                Button(action: onKudos) { label }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Kudos")
                    .accessibilityValue(Text(count, format: .number))
                    .accessibilityAddTraits(kudosGiven ? .isSelected : [])
                    .claspFeedback(.impact(weight: .light), trigger: kudosGiven)
            } else {
                label
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Kudos")
                    .accessibilityValue(Text(count, format: .number))
            }
        }
    }

    private var initial: String {
        let letter = authorName.first { $0.isLetter }
        return letter.map { String($0).uppercased() } ?? "·"
    }

    private var endDate: Date {
        Calendar.current.date(byAdding: .minute, value: revealedMinutes, to: startedAt) ?? startedAt
    }
}

/// "Today · 16:15", using a 24-hour clock so it matches the mosaic.
private struct MosaicWhen: View {
    let end: Date

    var body: some View {
        let clock = DayMosaic.clock(minutes: DayMosaic.minuteOfDay(for: end, calendar: .current))
        let calendar = Calendar.current
        if calendar.isDateInToday(end) {
            Text("Today · \(clock)")
        } else if calendar.isDateInYesterday(end) {
            Text("Yesterday · \(clock)")
        } else if let days = calendar.dateComponents([.day], from: end, to: .now).day, (0..<7).contains(days) {
            Text("\(end.formatted(.dateTime.weekday(.wide))) · \(clock)")
        } else {
            Text("\(end.formatted(.dateTime.month(.abbreviated).day())) · \(clock)")
        }
    }
}

/// The 6 by 8 day. Width decides the block size, and the height follows.
private struct MosaicGrid: View {
    var fills: [DayMosaic.Fill]
    var accent: Color
    var compact: Bool

    var body: some View {
        MosaicGridLayout(gap: compact ? 3 : 4, labelWidth: compact ? 21 : 23) {
            ForEach(0..<6, id: \.self) { row in
                Text(verbatim: String(format: "%02dh", row * 4))
                    .font(MosaicFont.tick)
                    .foregroundStyle(MosaicColor.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.trailing, 3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .accessibilityHidden(true)
                ForEach(0..<8, id: \.self) { column in
                    MosaicBlock(fill: fills[row * 8 + column], accent: accent)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Session across 48 blocks of 30 minutes")
    }
}

private struct MosaicBlock: View {
    var fill: DayMosaic.Fill
    var accent: Color

    var body: some View {
        MosaicColor.block
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    accent
                        .frame(width: geo.size.width * fill.width, height: geo.size.height)
                        .offset(x: geo.size.width * fill.offset)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .circular))
            .accessibilityHidden(true)
    }
}

/// The heart from the mosaic, stroked at 1.7 inside a 24-unit box.
private struct MosaicHeartIcon: View {
    var filled: Bool
    var color: Color
    private let size: CGFloat = 15

    var body: some View {
        MosaicHeart()
            .fill(filled ? color : .clear)
            .overlay {
                MosaicHeart()
                    .stroke(color, style: StrokeStyle(lineWidth: 1.7 * size / 24, lineCap: .round, lineJoin: .round))
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

nonisolated private struct MosaicHeart: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        }
        var path = Path()
        path.move(to: point(20.8, 8.6))
        path.addCurve(to: point(12, 18), control1: point(20.8, 12.8), control2: point(12, 18))
        path.addCurve(to: point(3.2, 8.6), control1: point(12, 18), control2: point(3.2, 12.8))
        path.addCurve(to: point(6.712, 4.051), control1: point(3.199, 6.461), control2: point(4.642, 4.591))
        path.addCurve(to: point(12, 6.3), control1: point(8.781, 3.51), control2: point(10.954, 4.434))
        path.addCurve(to: point(17.288, 4.051), control1: point(13.046, 4.434), control2: point(15.219, 3.51))
        path.addCurve(to: point(20.8, 8.6), control1: point(19.358, 4.591), control2: point(20.801, 6.461))
        path.closeSubpath()
        return path
    }
}

/// Duration on the left, mosaic on the right, the right column at least 144 points and at most 45%.
nonisolated private struct MosaicColumns: Layout {
    var spacing: CGFloat
    var fraction: CGFloat
    var minimumMosaic: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let mosaicWidth = mosaicWidth(in: width)
        let textWidth = max(0, width - spacing - mosaicWidth)
        let textHeight = subviews.first?.sizeThatFits(.init(width: textWidth, height: nil)).height ?? 0
        let mosaicHeight = subviews.dropFirst().first?.sizeThatFits(.init(width: mosaicWidth, height: nil)).height ?? 0
        return CGSize(width: width, height: max(textHeight, mosaicHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first, let mosaic = subviews.dropFirst().first else { return }
        let mosaicWidth = mosaicWidth(in: bounds.width)
        let textWidth = max(0, bounds.width - spacing - mosaicWidth)
        let textSize = text.sizeThatFits(.init(width: textWidth, height: nil))
        let mosaicSize = mosaic.sizeThatFits(.init(width: mosaicWidth, height: nil))
        text.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY - textSize.height / 2),
            anchor: .topLeading,
            proposal: .init(width: textWidth, height: textSize.height)
        )
        mosaic.place(
            at: CGPoint(x: bounds.maxX - mosaicWidth, y: bounds.midY - mosaicSize.height / 2),
            anchor: .topLeading,
            proposal: .init(width: mosaicWidth, height: mosaicSize.height)
        )
    }

    private func mosaicWidth(in total: CGFloat) -> CGFloat {
        let preferred = min(total * fraction, max(0, total - spacing))
        return min(total, max(preferred, min(minimumMosaic, total)))
    }
}

nonisolated private struct MosaicGridLayout: Layout {
    var gap: CGFloat
    var labelWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 160
        let block = blockSize(width: width)
        return CGSize(width: width, height: block * 6 + gap * 5)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let block = blockSize(width: bounds.width)
        let blockProposal = ProposedViewSize(width: block, height: block)
        let labelProposal = ProposedViewSize(width: labelWidth, height: block)
        var index = subviews.startIndex
        for row in 0..<6 {
            let y = bounds.minY + CGFloat(row) * (block + gap)
            guard index < subviews.endIndex else { return }
            subviews[index].place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: labelProposal)
            index = subviews.index(after: index)
            for column in 0..<8 {
                guard index < subviews.endIndex else { return }
                let x = bounds.minX + labelWidth + gap + CGFloat(column) * (block + gap)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: blockProposal)
                index = subviews.index(after: index)
            }
        }
    }

    private func blockSize(width: CGFloat) -> CGFloat {
        max(0, (width - labelWidth - gap * 8) / 8)
    }
}
