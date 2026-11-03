import Foundation
import SwiftData

extension ModelContext {
    // MARK: Exercises

    func seedExercisesIfNeeded() throws {
        guard try fetchCount(FetchDescriptor<Exercise>()) == 0 else { return }
        for (name, muscle, equipment) in seedExercises {
            insert(Exercise(name: name, muscle: muscle, equipment: equipment))
        }
        try save()
    }

    /// Adds a user-made exercise. Returns nil if the name is already taken,
    /// ignoring case.
    func createExercise(name: String, muscle: String, equipment: String) throws -> Exercise? {
        let taken = try fetch(FetchDescriptor<Exercise>()).contains {
            $0.name.caseInsensitiveCompare(name) == .orderedSame
        }
        if taken { return nil }

        let exercise = Exercise(name: name, muscle: muscle, equipment: equipment, isCustom: true)
        insert(exercise)
        try save()
        return exercise
    }

    // MARK: Workout

    /// The running workout, or nil when there is none.
    func activeSession() throws -> WorkoutSession? {
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.endedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    /// Returns the running workout, starting one only if none exists, so a
    /// double tap can't create two.
    func startOrResumeSession(now: Date = .now) throws -> WorkoutSession {
        if let active = try activeSession() { return active }
        let session = WorkoutSession(title: "Workout", startedAt: now)
        insert(session)
        try save()
        return session
    }

    func finish(_ session: WorkoutSession, now: Date = .now) throws {
        session.endedAt = now
        try save()
    }

    /// Deletes the session; its sets go with it through the cascade rule.
    func discard(_ session: WorkoutSession) throws {
        delete(session)
        try save()
    }

    /// Appends an exercise to the session, starting from the weight and reps of
    /// last time, unticked. An exercise never trained before gets one empty set.
    func add(_ exercise: Exercise, to session: WorkoutSession) throws {
        let order = (session.sets.map(\.exerciseOrder).max() ?? -1) + 1
        let previous = exercise.previousSets

        if previous.isEmpty {
            insert(SetEntry(session: session, exercise: exercise, exerciseOrder: order, setOrder: 0))
        }
        for (index, set) in previous.enumerated() {
            insert(
                SetEntry(
                    session: session,
                    exercise: exercise,
                    exerciseOrder: order,
                    setOrder: index,
                    weightKg: set.weightKg,
                    reps: set.reps
                )
            )
        }
        try save()
    }

    /// Adds a set after `last`, starting from the same weight and reps.
    func addSet(after last: SetEntry) throws {
        guard let session = last.session, let exercise = last.exercise else { return }
        insert(
            SetEntry(
                session: session,
                exercise: exercise,
                exerciseOrder: last.exerciseOrder,
                setOrder: last.setOrder + 1,
                weightKg: last.weightKg,
                reps: last.reps
            )
        )
        try save()
    }

    func deleteSet(_ set: SetEntry) throws {
        delete(set)
        try save()
    }
}

extension Exercise {
    /// Ticked sets from the last finished time this was trained. If it appeared
    /// more than once in that session, the last appearance is used.
    var previousSets: [SetEntry] {
        let finished = sets.filter { $0.done && $0.session?.endedAt != nil }
        let latest = finished.max { a, b in
            let aStart = a.session?.startedAt ?? .distantPast
            let bStart = b.session?.startedAt ?? .distantPast
            return (aStart, a.exerciseOrder) < (bStart, b.exerciseOrder)
        }
        guard let latest else { return [] }

        return finished
            .filter { $0.session == latest.session && $0.exerciseOrder == latest.exerciseOrder }
            .sorted { $0.setOrder < $1.setOrder }
    }
}
