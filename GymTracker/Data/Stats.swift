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
        for set in session.sets where set.done && set.weightKg > 0 {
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
            .filter(\.done)
            .reduce(0) { $0 + $1.weightKg * Double($1.reps) }
        // A session with no logged sets still counts as a light day.
        perDay[calendar.startOfDay(for: session.startedAt), default: 0] += volume > 0 ? volume : 1
    }
    return perDay
}
