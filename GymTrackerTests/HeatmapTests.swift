import Foundation
import SwiftData
import Testing

@testable import GymTracker

struct HeatmapTests {
    private let calendar = Calendar.gym

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test func weeksStartOnSundayAndEndInTheWeekOfToday() {
        // 2026-11-04 is a Wednesday; that week's Sunday is Nov 1.
        let weeks = Heatmap.weeks(endingAt: date(2026, 11, 4, hour: 15), count: 3)

        #expect(weeks.count == 3)
        #expect(weeks.allSatisfy { $0.count == 7 })
        #expect(weeks[2][0] == date(2026, 11, 1))
        #expect(weeks[2][3] == date(2026, 11, 4))
        #expect(weeks[2][6] == date(2026, 11, 7))
        #expect(weeks[0][0] == date(2026, 10, 18))
    }

    @Test func todayOnSundayStartsTheLastWeek() {
        let weeks = Heatmap.weeks(endingAt: date(2026, 11, 1), count: 2)

        #expect(weeks[1][0] == date(2026, 11, 1))
        #expect(weeks[0][0] == date(2026, 10, 25))
    }

    @Test(arguments: [
        (0.0, 0), (1.0, 1), (33.0, 1), (34.0, 2), (66.0, 2), (67.0, 3), (100.0, 3),
    ])
    func levelFollowsShareOfTheHeaviestDay(volume: Double, expected: Int) {
        #expect(Heatmap.level(volume: volume, max: 100) == expected)
    }
}

struct DemoDataTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try ModelContainer(
            for: Exercise.self, WorkoutSession.self, SetEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
        try context.seedExercisesIfNeeded()
    }

    @Test func demoHistoryIsFinishedAndInThePast() throws {
        let now = Date.now
        try context.seedDemoHistory(now: now)

        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
        #expect(!sessions.isEmpty)
        #expect(sessions.allSatisfy { $0.endedAt != nil && $0.startedAt < now })
        #expect(sessions.allSatisfy { !$0.sets.isEmpty })
    }

    @Test func clearHistoryKeepsTheExerciseLibrary() throws {
        try context.seedDemoHistory()

        try context.clearHistory()

        #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == seedExercises.count)
    }
}
