import Charts
import SwiftData
import SwiftUI

/// History tab: this-week counters + 8-week volume chart at top, then every
/// finished workout grouped by week. Tap a row for the full breakdown.
struct HistoryView: View {
    @Query(
        filter: #Predicate<WorkoutSession> { $0.endedAt != nil },
        sort: \.startedAt,
        order: .reverse
    )
    private var sessions: [WorkoutSession]

    @AppStorage("units") private var units: WeightUnit = .kg
    @AppStorage("displayName") private var displayName: String = "Lifter"

    @State private var sharePayload: ShareImageItem?

    var body: some View {
        let now = Date.now
        let totals = weekTotals(sessions: sessions, inWeekOf: now)
        let weekly = weeklyVolumes(sessions: sessions, now: now, weeks: 8)
        let monthly = monthlyVolumes(sessions: sessions, now: now, months: 6)
        let muscles = muscleBreakdown(sessions: sessions, inWeekOf: now)
        let groups = groupByWeek(sessions)
        let prs = personalRecords(from: sessions)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("History")
                        .font(.system(size: 32, weight: .semibold))
                        .tracking(-0.6)
                        .padding(.horizontal, 20)

                    summary(totals: totals, weekly: weekly)
                        .padding(.horizontal, 20)

                    if !muscles.isEmpty {
                        muscleSection(muscles).padding(.horizontal, 20)
                    }

                    if !monthly.allSatisfy({ $0.volumeKg == 0 }) {
                        monthlySection(monthly).padding(.horizontal, 20)
                    }

                    if !prs.isEmpty {
                        prsSection(prs).padding(.horizontal, 20)
                    }

                    if groups.isEmpty {
                        empty
                    } else {
                        ForEach(groups, id: \.weekStart) { group in
                            section(for: group)
                        }
                    }
                }
                .padding(.vertical, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(AppColors.bg)
            .navigationBarHidden(true)
            .navigationDestination(for: WorkoutSession.self) { session in
                SessionDetailView(session: session)
            }
            .sheet(item: $sharePayload) { payload in
                ShareSheet(items: [payload.image])
            }
        }
    }

    private func summary(totals: WeekTotals, weekly: [WeekBar]) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                SummaryTile(value: "\(totals.workoutCount)", label: "Workouts")
                SummaryTile(value: totals.volumeLabel, suffix: " kg", label: "Volume")
                SummaryTile(value: totals.durationLabel, label: "Time")
            }

            if !weekly.allSatisfy({ $0.volume == 0 }) {
                weeklyChart(weekly)
            }
        }
    }

    private func weeklyChart(_ bars: [WeekBar]) -> some View {
        Chart(bars) { bar in
            BarMark(
                x: .value("Week", bar.weekStart, unit: .weekOfYear),
                y: .value("Volume", bar.volume)
            )
            .foregroundStyle(AppColors.text)
            .cornerRadius(3)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .weekOfYear, count: 2)) {
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    .font(.mono(9))
                    .foregroundStyle(AppColors.muted)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 100)
        .padding(14)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
    }

    private func muscleSection(_ muscles: [MusclePortion]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This week by muscle".uppercased())
                .font(.mono(11))
                .tracking(1)
                .foregroundStyle(AppColors.muted)

            let topVolume = muscles.first?.volumeKg ?? 1
            VStack(spacing: 10) {
                ForEach(muscles) { portion in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(portion.muscle)
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            Text("\(portion.sets) sets · \(units.format(fromKg: portion.volumeKg)) \(units.symbol)")
                                .font(.mono(11))
                                .foregroundStyle(AppColors.muted)
                        }
                        GeometryReader { geometry in
                            let width = topVolume > 0
                                ? geometry.size.width * (portion.volumeKg / topVolume)
                                : 0
                            ZStack(alignment: .leading) {
                                Capsule().fill(AppColors.surfaceHigh)
                                Capsule().fill(AppColors.text).frame(width: width)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
            .padding(14)
            .background(AppColors.surface, in: .rect(cornerRadius: 14))
        }
    }

    private func monthlySection(_ bars: [MonthVolume]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Monthly volume".uppercased())
                .font(.mono(11))
                .tracking(1)
                .foregroundStyle(AppColors.muted)

            Chart(bars) { bar in
                BarMark(
                    x: .value("Month", bar.month, unit: .month),
                    y: .value("Volume", units.display(fromKg: bar.volumeKg))
                )
                .foregroundStyle(AppColors.text)
                .cornerRadius(3)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) {
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                        .font(.mono(9))
                        .foregroundStyle(AppColors.muted)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 120)
            .padding(14)
            .background(AppColors.surface, in: .rect(cornerRadius: 14))
        }
    }

    private func share(_ record: PersonalRecord) {
        guard let image = renderPRShareImage(
            record: record,
            units: units,
            displayName: displayName
        ) else { return }
        sharePayload = ShareImageItem(image: image)
    }

    private func prsSection(_ records: [PersonalRecord]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Personal records".uppercased())
                .font(.mono(11))
                .tracking(1)
                .foregroundStyle(AppColors.muted)
            VStack(spacing: 6) {
                ForEach(records.prefix(5)) { record in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(record.exercise.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppColors.text)
                            Text(record.achievedAt, format: .relative(presentation: .named))
                                .font(.mono(10))
                                .foregroundStyle(AppColors.muted)
                        }
                        Spacer()
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(units.format(fromKg: record.weightKg))
                                .font(.mono(18, weight: .semibold))
                            Text("\(units.symbol) × \(record.reps)")
                                .font(.mono(10))
                                .foregroundStyle(AppColors.muted)
                        }
                        Button {
                            share(record)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppColors.muted)
                                .padding(.leading, 8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Share \(record.exercise.name) PR")
                    }
                    .padding(12)
                    .background(AppColors.surface, in: .rect(cornerRadius: 12))
                }
            }
        }
    }

    private func section(for group: WeekGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(group.heading.uppercased())
                    .font(.mono(11))
                    .tracking(1)
                    .foregroundStyle(AppColors.muted)
                Spacer()
                Text("\(group.sessions.count)")
                    .font(.mono(11))
                    .foregroundStyle(AppColors.muted)
            }
            .padding(.horizontal, 20)

            VStack(spacing: 8) {
                ForEach(group.sessions) { session in
                    NavigationLink(value: session) {
                        SessionRow(session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar")
                .font(.system(size: 32))
                .foregroundStyle(AppColors.muted)
            Text("No workouts yet. Start one from Home.")
                .font(.system(size: 13))
                .foregroundStyle(AppColors.muted)
        }
        .padding(.vertical, 60)
        .frame(maxWidth: .infinity)
    }
}

private struct SummaryTile: View {
    let value: String
    var suffix = ""
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(value).font(.mono(20, weight: .semibold))
                Text(suffix).font(.mono(11)).foregroundStyle(AppColors.muted)
            }
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(AppColors.muted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface, in: .rect(cornerRadius: 12))
    }
}

private struct SessionRow: View {
    let session: WorkoutSession

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE dd MMM"
        return formatter
    }()

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppColors.text)
                Text(summary)
                    .font(.mono(11))
                    .foregroundStyle(AppColors.muted)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(Self.dayFormatter.string(from: session.startedAt))
                    .font(.mono(11))
                    .foregroundStyle(AppColors.muted)
                if let duration = durationLabel {
                    Text(duration)
                        .font(.mono(11))
                        .foregroundStyle(AppColors.muted)
                }
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppColors.muted)
        }
        .padding(14)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
    }

    private var summary: String {
        let exerciseCount = session.exercises.count
        let setCount = session.sets.filter { $0.done && $0.kind == .working }.count
        return "\(exerciseCount) exercises · \(setCount) sets"
    }

    private var durationLabel: String? {
        guard let endedAt = session.endedAt else { return nil }
        let minutes = max(1, Int(endedAt.timeIntervalSince(session.startedAt) / 60))
        return minutes >= 60
            ? String(format: "%dh %02dm", minutes / 60, minutes % 60)
            : "\(minutes)m"
    }
}

// MARK: Grouping + metrics

private struct WeekGroup {
    let weekStart: Date
    let heading: String
    let sessions: [WorkoutSession]
}

struct WeekBar: Identifiable {
    let id = UUID()
    let weekStart: Date
    let volume: Double
}

struct WeekTotals {
    let workoutCount: Int
    let totalVolume: Double
    let totalMinutes: Int

    var volumeLabel: String {
        totalVolume >= 1000
            ? String(format: "%.1fk", totalVolume / 1000)
            : "\(Int(totalVolume))"
    }

    var durationLabel: String {
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
    }
}

private func groupByWeek(_ sessions: [WorkoutSession]) -> [WeekGroup] {
    let calendar = Calendar.gym
    let now = Date.now
    let currentWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start

    let grouped = Dictionary(grouping: sessions) { session in
        calendar.dateInterval(of: .weekOfYear, for: session.startedAt)?.start ?? session.startedAt
    }

    let monthFormatter = DateFormatter()
    monthFormatter.locale = Locale(identifier: "en_US_POSIX")
    monthFormatter.dateFormat = "d MMM"

    return grouped
        .map { weekStart, sessions in
            let heading: String
            if weekStart == currentWeek {
                heading = "This week"
            } else if let lastWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeek ?? now),
                      weekStart == lastWeek {
                heading = "Last week"
            } else {
                heading = "Week of \(monthFormatter.string(from: weekStart))"
            }
            return WeekGroup(weekStart: weekStart, heading: heading, sessions: sessions)
        }
        .sorted { $0.weekStart > $1.weekStart }
}

func weekTotals(sessions: [WorkoutSession], inWeekOf date: Date) -> WeekTotals {
    let calendar = Calendar.gym
    guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else {
        return WeekTotals(workoutCount: 0, totalVolume: 0, totalMinutes: 0)
    }
    let inWeek = sessions.filter { session in
        session.endedAt != nil && week.contains(session.startedAt)
    }
    let volume = inWeek.reduce(0.0) { acc, session in
        acc + session.sets.filter { $0.done && $0.kind == .working }.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
    }
    let minutes = inWeek.reduce(0) { acc, session in
        guard let end = session.endedAt else { return acc }
        return acc + max(0, Int(end.timeIntervalSince(session.startedAt) / 60))
    }
    return WeekTotals(workoutCount: inWeek.count, totalVolume: volume, totalMinutes: minutes)
}

/// Zero-filled last `weeks` weeks so empty weeks still render as gaps.
func weeklyVolumes(sessions: [WorkoutSession], now: Date, weeks: Int) -> [WeekBar] {
    let calendar = Calendar.gym
    guard let currentWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }

    var byWeek: [Date: Double] = [:]
    for i in 0..<weeks {
        if let weekStart = calendar.date(byAdding: .weekOfYear, value: -i, to: currentWeek) {
            byWeek[weekStart] = 0
        }
    }

    for session in sessions where session.endedAt != nil {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: session.startedAt)?.start,
              byWeek[weekStart] != nil else { continue }
        let volume = session.sets.filter { $0.done && $0.kind == .working }.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
        byWeek[weekStart, default: 0] += volume
    }

    return byWeek
        .map { WeekBar(weekStart: $0.key, volume: $0.value) }
        .sorted { $0.weekStart < $1.weekStart }
}

#Preview(traits: .sampleData) {
    HistoryView()
}
