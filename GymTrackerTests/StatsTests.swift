import Foundation
import Testing

@testable import GymTracker

struct HomeStatsTests {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.gym.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    // 2026-11-04 is a Wednesday; its week starts on Monday 2026-11-02.
    private var now: Date { date(2026, 11, 4) }

    @Test func countsSessionsInCurrentWeekAndAllTime() {
        let stats = HomeStats(
            starts: [date(2026, 11, 4), date(2026, 11, 2), date(2026, 11, 1)],  // Nov 1 is a Sunday
            now: now
        )

        #expect(stats.thisWeek == 2)
        #expect(stats.total == 3)
        #expect(stats.streakWeeks == 2)
    }

    @Test func emptyCurrentWeekDoesNotBreakStreak() {
        let stats = HomeStats(starts: [date(2026, 10, 28), date(2026, 10, 21)], now: now)

        #expect(stats.thisWeek == 0)
        #expect(stats.streakWeeks == 2)
    }

    @Test func skippedWeekEndsStreak() {
        let stats = HomeStats(starts: [date(2026, 11, 3), date(2026, 10, 20)], now: now)

        #expect(stats.streakWeeks == 1)
    }

    @Test func noWorkoutsMeansZeros() {
        let stats = HomeStats(starts: [], now: now)

        #expect(stats.thisWeek == 0)
        #expect(stats.streakWeeks == 0)
        #expect(stats.total == 0)
    }
}
