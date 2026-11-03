import SwiftUI

enum Heatmap {
    /// How many weeks Home shows.
    static let weekCount = 20

    /// Days at midnight, one array per week (Sun → Sat), oldest first. The last
    /// week holds `today` and runs past it to Saturday.
    static func weeks(
        endingAt today: Date,
        count: Int = weekCount,
        calendar: Calendar = .gym
    ) -> [[Date]] {
        let day0 = calendar.startOfDay(for: today)
        let weekday = calendar.component(.weekday, from: day0)  // Sun = 1
        let daysBack = weekday - 1 + (count - 1) * 7

        return (0..<count).map { week in
            (0..<7).compactMap { day in
                calendar.date(byAdding: .day, value: week * 7 + day - daysBack, to: day0)
            }
        }
    }

    /// Index into `AppColors.heat`.
    static func level(volume: Double, max: Double) -> Int {
        guard volume > 0 else { return 0 }
        let ratio = volume / max
        if ratio < 0.34 { return 1 }
        return ratio < 0.67 ? 2 : 3
    }
}

/// GitHub-style contribution grid: one column per week, brighter squares mean
/// more volume lifted that day.
struct ActivityHeatmap: View {
    /// Keys are dates at midnight.
    let volumeByDay: [Date: Double]
    let weeks: [[Date]]
    let today: Date

    // Without a locale the calendar returns placeholder symbols like "M06".
    private static let months: [String] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar.shortMonthSymbols.map { $0.uppercased() }
    }()

    var body: some View {
        let maxVolume = volumeByDay.values.max() ?? 1

        Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(weeks.indices, id: \.self) { index in
                    monthLabel(week: index)
                }
            }
            .padding(.bottom, 4)

            ForEach(0..<7, id: \.self) { day in
                GridRow {
                    Text(["", "M", "", "W", "", "F", ""][day])
                        .font(.mono(9))
                        .foregroundStyle(AppColors.muted)
                        .frame(width: 14, alignment: .leading)

                    ForEach(weeks.indices, id: \.self) { week in
                        cell(date: weeks[week][day], maxVolume: maxVolume)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Workout heatmap for the last \(weeks.count) weeks")
    }

    /// Shown only on the first week of a month. Takes no width of its own, so
    /// the text can run over the next columns.
    private func monthLabel(week index: Int) -> some View {
        let calendar = Calendar.gym
        let month = calendar.component(.month, from: weeks[index][0])
        let isNewMonth =
            index == 0 || calendar.component(.month, from: weeks[index - 1][0]) != month

        return Text(isNewMonth ? Self.months[month - 1] : "")
            .font(.mono(10))
            .foregroundStyle(AppColors.muted)
            .fixedSize()
            .frame(width: 0, alignment: .leading)
    }

    private func cell(date: Date, maxVolume: Double) -> some View {
        let isToday = Calendar.gym.isDate(date, inSameDayAs: today)
        let level = Heatmap.level(volume: volumeByDay[date] ?? 0, max: maxVolume)
        let isBlank = date > today || (isToday && level == 0)

        return RoundedRectangle(cornerRadius: 3)
            .fill(isBlank ? Color.clear : AppColors.heat[level])
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: 3).strokeBorder(AppColors.text, lineWidth: 1.5)
                }
            }
            .aspectRatio(1, contentMode: .fit)
    }
}

/// "Less ■■■■ More" key under the heatmap.
struct HeatmapLegend: View {
    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(AppColors.text, lineWidth: 1.5)
                .frame(width: 12, height: 12)
            Text("Today")
            Spacer()
            Text("Less")
            ForEach(AppColors.heat.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(AppColors.heat[index])
                    .frame(width: 12, height: 12)
            }
            Text("More")
        }
        .font(.system(size: 11))
        .foregroundStyle(AppColors.muted)
    }
}
