import Foundation
import SwiftData

extension Calendar {
    /// Weeks start on Monday, whatever the device region says.
    static var gym: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }
}

/// Summary numbers shown on Home.
struct HomeStats: Equatable {
    let thisWeek: Int
    let streakWeeks: Int
    let total: Int

    init(starts: [Date], now: Date, calendar: Calendar = .gym) {
        func week(of date: Date) -> Date {
            calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        }
        func weekBefore(_ week: Date) -> Date {
            calendar.date(byAdding: .weekOfYear, value: -1, to: week) ?? week
        }

        let currentWeek = week(of: now)
        let weeks = Set(starts.map(week(of:)))

        // Count back week by week. An empty current week doesn't break the
        // streak yet, since the user may still train later this week.
        var streak = 0
        var cursor = weeks.contains(currentWeek) ? currentWeek : weekBefore(currentWeek)
        while weeks.contains(cursor) {
            streak += 1
            cursor = weekBefore(cursor)
        }

        thisWeek = starts.filter { week(of: $0) == currentWeek }.count
        streakWeeks = streak
        total = starts.count
    }
}

/// Heaviest ticked set for one exercise.
struct PersonalRecord: Identifiable {
    let exercise: Exercise
    let weightKg: Double
    let reps: Int
    let achievedAt: Date
    var id: PersistentIdentifier { exercise.persistentModelID }
}

/// Heaviest ticked set per exercise across every finished session. Ties on
/// weight break toward the one with more reps.
func personalRecords(from sessions: [WorkoutSession]) -> [PersonalRecord] {
    var best: [Exercise: (weight: Double, reps: Int, date: Date)] = [:]

    for session in sessions where session.endedAt != nil {
        for set in session.sets where set.done && set.weightKg > 0 && set.kind == .working {
            guard let exercise = set.exercise else { continue }
            let candidate = (set.weightKg, set.reps, session.startedAt)
            if let current = best[exercise] {
                if (candidate.0, candidate.1) > (current.weight, current.reps) {
                    best[exercise] = candidate
                }
            } else {
                best[exercise] = candidate
            }
        }
    }

    return best
        .map { exercise, pr in
            PersonalRecord(exercise: exercise, weightKg: pr.weight, reps: pr.reps, achievedAt: pr.date)
        }
        .sorted { ($0.weightKg, $0.achievedAt) > ($1.weightKg, $1.achievedAt) }
}

struct MusclePortion: Identifiable, Sendable {
    let muscle: String
    let sets: Int
    let volumeKg: Double
    var id: String { muscle }
}

struct MonthVolume: Identifiable, Sendable {
    let month: Date
    let volumeKg: Double
    var id: Date { month }
}

/// Working-set volume per muscle group for the week containing `date`.
func muscleBreakdown(sessions: [WorkoutSession], inWeekOf date: Date) -> [MusclePortion] {
    let calendar = Calendar.gym
    guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }

    var sets: [String: Int] = [:]
    var volume: [String: Double] = [:]
    for session in sessions where session.endedAt != nil && week.contains(session.startedAt) {
        for set in session.sets where set.done && set.kind == .working {
            guard let muscle = set.exercise?.muscle else { continue }
            sets[muscle, default: 0] += 1
            volume[muscle, default: 0] += set.weightKg * Double(set.reps)
        }
    }
    return sets.keys
        .map { muscle in
            MusclePortion(
                muscle: muscle,
                sets: sets[muscle] ?? 0,
                volumeKg: volume[muscle] ?? 0
            )
        }
        .sorted { $0.volumeKg > $1.volumeKg }
}

/// Total working-set volume per calendar month over the last `months` months,
/// zero-filled so the chart doesn't skip empty months.
func monthlyVolumes(sessions: [WorkoutSession], now: Date, months: Int) -> [MonthVolume] {
    let calendar = Calendar.gym
    guard let currentMonth = calendar.dateInterval(of: .month, for: now)?.start else { return [] }

    var byMonth: [Date: Double] = [:]
    for i in 0..<months {
        if let monthStart = calendar.date(byAdding: .month, value: -i, to: currentMonth) {
            byMonth[monthStart] = 0
        }
    }

    for session in sessions where session.endedAt != nil {
        guard let monthStart = calendar.dateInterval(of: .month, for: session.startedAt)?.start,
              byMonth[monthStart] != nil else { continue }
        let volume = session.sets
            .filter { $0.done && $0.kind == .working }
            .reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
        byMonth[monthStart, default: 0] += volume
    }

    return byMonth
        .map { MonthVolume(month: $0.key, volumeKg: $0.value) }
        .sorted { $0.month < $1.month }
}

/// Lifted volume (kg × reps of ticked sets) per calendar day, for finished
/// sessions since `from`. Used by the activity heatmap.
func volumePerDay(
    sessions: [WorkoutSession],
    from: Date,
    calendar: Calendar = .gym
) -> [Date: Double] {
    var perDay: [Date: Double] = [:]
    for session in sessions where session.endedAt != nil && session.startedAt >= from {
        let volume = session.sets
            .filter { $0.done && $0.kind == .working }
            .reduce(0) { $0 + $1.weightKg * Double($1.reps) }
        // A session with no logged sets still counts as a light day.
        perDay[calendar.startOfDay(for: session.startedAt), default: 0] += volume > 0 ? volume : 1
    }
    return perDay
}
