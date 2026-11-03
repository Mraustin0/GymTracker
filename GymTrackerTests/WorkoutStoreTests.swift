import Foundation
import SwiftData
import Testing

@testable import GymTracker

struct WorkoutStoreTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let bench: Exercise
    private let squat: Exercise

    init() throws {
        container = try ModelContainer(
            for: Exercise.self, WorkoutSession.self, SetEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
        try context.seedExercisesIfNeeded()
        let library = try context.fetch(FetchDescriptor<Exercise>())
        bench = try #require(library.first { $0.name == "Bench Press" })
        squat = try #require(library.first { $0.name == "Back Squat" })
    }

    /// Finishes a session where `exercise` has these sets (kg, reps, ticked).
    private func train(
        _ exercise: Exercise,
        _ sets: [(Double, Int, Bool)],
        startedAt: Date = .now
    ) throws {
        let session = try context.startOrResumeSession(now: startedAt)
        try context.add(exercise, to: session)
        var entries = try #require(session.exercises.last).sets
        while entries.count < sets.count {
            try context.addSet(after: try #require(entries.last))
            entries = try #require(session.exercises.last).sets
        }
        for (entry, set) in zip(entries, sets) {
            entry.weightKg = set.0
            entry.reps = set.1
            entry.done = set.2
        }
        try context.finish(session, now: startedAt.addingTimeInterval(3600))
    }

    @Test func seedsOnlyOnce() throws {
        try context.seedExercisesIfNeeded()

        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == seedExercises.count)
    }

    @Test func startOrResumeReturnsRunningSession() throws {
        let first = try context.startOrResumeSession()
        let second = try context.startOrResumeSession()

        #expect(first == second)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 1)
        #expect(try context.activeSession() == first)
    }

    @Test func newSessionStartsAfterPreviousIsFinished() throws {
        let first = try context.startOrResumeSession()
        try context.finish(first)

        #expect(try context.activeSession() == nil)
        #expect(try context.startOrResumeSession() != first)
    }

    @Test func groupsSetsByExerciseAndKeepsRepeatedExerciseApart() throws {
        let session = try context.startOrResumeSession()
        try context.add(bench, to: session)
        try context.add(squat, to: session)
        try context.add(bench, to: session)
        try context.addSet(after: session.exercises[0].sets[0])

        let items = session.exercises
        #expect(items.map(\.exercise) == [bench, squat, bench])
        #expect(items.map(\.sets.count) == [2, 1, 1])
        #expect(items[0].sets.map(\.setOrder) == [0, 1])
    }

    @Test func addSetCopiesWeightAndRepsButNotDone() throws {
        let session = try context.startOrResumeSession()
        try context.add(bench, to: session)
        let first = session.exercises[0].sets[0]
        first.weightKg = 62.5
        first.reps = 8
        first.done = true

        try context.addSet(after: first)

        let added = try #require(session.exercises[0].sets.last)
        #expect(added.weightKg == 62.5)
        #expect(added.reps == 8)
        #expect(!added.done)
    }

    @Test func newExerciseStartsFromTickedSetsOfLastTime() throws {
        try train(bench, [(40, 12, true), (60, 8, true), (80, 1, false)])

        let session = try context.startOrResumeSession()
        try context.add(bench, to: session)

        let sets = session.exercises[0].sets
        #expect(sets.map(\.weightKg) == [40, 60])
        #expect(sets.map(\.reps) == [12, 8])
        #expect(sets.map(\.setOrder) == [0, 1])
        #expect(sets.allSatisfy { !$0.done })
    }

    @Test func usesMostRecentSessionNotAnOlderOne() throws {
        let now = Date.now
        try train(bench, [(50, 5, true)], startedAt: now)
        try train(bench, [(40, 10, true)], startedAt: now.addingTimeInterval(-86400))

        let session = try context.startOrResumeSession()
        try context.add(bench, to: session)

        #expect(session.exercises[0].sets.map(\.weightKg) == [50])
    }

    @Test func ignoresRunningSessionAndOtherExercises() throws {
        try train(bench, [(40, 10, true)])

        let session = try context.startOrResumeSession()
        try context.add(squat, to: session)
        #expect(session.exercises[0].sets[0].reps == 0)

        try context.add(bench, to: session)
        let running = session.exercises[1].sets[0]
        running.weightKg = 99
        running.done = true

        try context.add(bench, to: session)
        #expect(session.exercises[2].sets[0].weightKg == 40)
    }

    @Test func createExerciseMarksCustomAndRejectsTakenName() throws {
        let created = try context.createExercise(
            name: "Zottman Curl", muscle: "Arms", equipment: "Dumbbell")
        #expect(created?.isCustom == true)

        let duplicate = try context.createExercise(
            name: "zottman curl", muscle: "Arms", equipment: "Dumbbell")
        #expect(duplicate == nil)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == seedExercises.count + 1)
    }

    @Test func discardDeletesItsSetsToo() throws {
        let session = try context.startOrResumeSession()
        try context.add(bench, to: session)

        try context.discard(session)

        #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
    }

    @Test func volumeCountsOnlyTickedSetsOfFinishedSessions() throws {
        let from = Date.now.addingTimeInterval(-86400)
        let session = try context.startOrResumeSession()
        try context.add(bench, to: session)
        let first = session.exercises[0].sets[0]
        first.weightKg = 100
        first.reps = 5
        first.done = true
        try context.addSet(after: first)  // copied but left unticked

        #expect(volumePerDay(sessions: [session], from: from).isEmpty)

        try context.finish(session)
        #expect(Array(volumePerDay(sessions: [session], from: from).values) == [500])
    }

    @Test func finishedSessionWithoutSetsCountsAsLightDay() throws {
        let session = try context.startOrResumeSession()
        try context.finish(session)

        let perDay = volumePerDay(sessions: [session], from: .now.addingTimeInterval(-86400))
        #expect(Array(perDay.values) == [1])
    }
}
