import Charts
import SwiftUI

/// Clasped hours per day, with the daily goal as a dashed line.
struct FocusChart: View {
    let days: [DayTotal]
    let goalSeconds: TimeInterval
    let period: StatsPeriod

    var body: some View {
        Chart {
            ForEach(days) { day in
                BarMark(
                    x: .value("Day", day.day, unit: .day),
                    y: .value("Hours", day.seconds / 3600)
                )
                .foregroundStyle(day.seconds >= goalSeconds ? Color.actionPrimary : Color.dataMuted)
                .cornerRadius(3)
            }
            RuleMark(y: .value("Goal", goalSeconds / 3600))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .foregroundStyle(Color.textSecondary)
                .annotation(position: .top, alignment: .leading, spacing: Spacing.xxs) {
                    Text("Goal")
                        .appText(.label)
                        .foregroundStyle(Color.textSecondary)
                }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: period == .week ? 1 : 7)) { _ in
                AxisValueLabel(format: dayFormat, centered: true)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let hours = value.as(Double.self) {
                        Text(verbatim: "\(hours.formatted(.number.precision(.fractionLength(0...1))))h")
                    }
                }
            }
        }
        .frame(height: 180)
    }

    private var dayFormat: Date.FormatStyle {
        period == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.defaultDigits)
    }
}

#Preview {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    let days = (0..<7).reversed().map { offset in
        DayTotal(day: calendar.date(byAdding: .day, value: -offset, to: today)!, seconds: Double((offset * 37) % 5) * 3600)
    }
    FocusChart(days: days, goalSeconds: 2 * 3600, period: .week)
        .padding(Spacing.l)
}
