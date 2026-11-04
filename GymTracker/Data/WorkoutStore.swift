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

    // MARK: Routines

    /// Snapshots the session's exercises into a reusable routine.
    @discardableResult
    func saveRoutine(from session: WorkoutSession, name: String) throws -> Routine {
        let routine = Routine(name: name)
        insert(routine)
        for (index, group) in session.exercises.enumerated() {
            insert(RoutineExercise(routine: routine, exercise: group.exercise, order: index))
        }
        try save()
        return routine
    }

    /// Starts (or resumes) a workout and, if it's fresh, fills it from the
    /// routine. Each exercise is added with its previous weights and reps.
    func startSession(from routine: Routine, now: Date = .now) throws -> WorkoutSession {
        let session = try startOrResumeSession(now: now)
        if session.sets.isEmpty {
            for exercise in routine.orderedExercises {
                try add(exercise, to: session)
            }
        }
        return session
    }

    func deleteRoutine(_ routine: Routine) throws {
        delete(routine)
        try save()
    }

    /// Appends an exercise to the end of a routine's ordered list.
    func addExercise(_ exercise: Exercise, to routine: Routine) throws {
        let nextOrder = (routine.exercises.map(\.order).max() ?? -1) + 1
        insert(RoutineExercise(routine: routine, exercise: exercise, order: nextOrder))
        try save()
    }

    /// Removes a routine slot and re-numbers the remaining ones so order stays
    /// contiguous (0, 1, 2, ...).
    func removeRoutineExercise(_ item: RoutineExercise) throws {
        guard let routine = item.routine else {
            delete(item)
            try save()
            return
        }
        delete(item)
        let remaining = routine.exercises
            .filter { $0 !== item }
            .sorted { $0.order < $1.order }
        for (index, entry) in remaining.enumerated() {
            entry.order = index
        }
        try save()
    }

    /// Applies a SwiftUI `onMove` reorder to a routine's exercise list.
    func moveRoutineExercises(
        in routine: Routine,
        from source: IndexSet,
        to destination: Int
    ) throws {
        var items = routine.exercises.sorted { $0.order < $1.order }
        items.move(fromOffsets: source, toOffset: destination)
        for (index, item) in items.enumerated() {
            item.order = index
        }
        try save()
    }

    /// Starts (or resumes) a workout and copies the exercises from a past
    /// session into it when it's still fresh. Used by the "Start again" action
    /// on history details.
    func startSession(copying past: WorkoutSession, now: Date = .now) throws -> WorkoutSession {
        let session = try startOrResumeSession(now: now)
        if session.sets.isEmpty {
            for group in past.exercises {
                try add(group.exercise, to: session)
            }
        }
        return session
    }

    // MARK: Starter routines

    /// First-launch seed: three starter routines (push / pull / legs) built from
    /// the exercise library. Skips if the user already has any routine saved.
    func seedMockRoutines() throws {
        guard try fetchCount(FetchDescriptor<Routine>()) == 0 else { return }
        let library = try fetch(FetchDescriptor<Exercise>())
        let byName = Dictionary(uniqueKeysWithValues: library.map { ($0.name, $0) })

        let templates: [(name: String, exercises: [String])] = [
            ("Push Day", ["Bench Press", "Incline DB Press", "Chest Dip", "Push-up"]),
            ("Pull Day", ["Pull-up", "Lat Pulldown", "Barbell Row", "Seated Cable Row"]),
            ("Leg Day", ["Back Squat", "Romanian Deadlift", "Leg Press", "Calf Raise"]),
        ]

        for template in templates {
            let routine = Routine(name: template.name)
            insert(routine)
            var order = 0
            for exerciseName in template.exercises {
                guard let exercise = byName[exerciseName] else { continue }
                insert(RoutineExercise(routine: routine, exercise: exercise, order: order))
                order += 1
            }
        }
        try save()
    }

    // MARK: Debug helpers

    /// Fills the last `days` days with random finished workouts so the heatmap
    /// has something to show.
    func seedDemoHistory(days: Int = 140, now: Date = .now, calendar: Calendar = .gym) throws {
        let library = Array(try fetch(FetchDescriptor<Exercise>()).prefix(16))
        guard !library.isEmpty else { return }

        // Chance of training on Sun, Mon, Tue, Wed, Thu, Fri, Sat.
        let odds = [0.12, 0.72, 0.68, 0.3, 0.72, 0.6, 0.22]
        let today = calendar.startOfDay(for: now)

        for daysAgo in stride(from: days, through: 1, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            guard Double.random(in: 0..<1) <= odds[weekday - 1] else { continue }

            let start = day.addingTimeInterval(17 * 3600 + .random(in: 0..<3600))
            let session = WorkoutSession(
                title: "Demo workout",
                startedAt: start,
                endedAt: start.addingTimeInterval(.random(in: 2400..<4200))
            )
            insert(session)

            for order in 0..<Int.random(in: 3...5) {
                let exercise = library[.random(in: 0..<library.count)]
                for setOrder in 0..<Int.random(in: 2...4) {
                    insert(
                        SetEntry(
                            session: session,
                            exercise: exercise,
                            exerciseOrder: order,
                            setOrder: setOrder,
                            weightKg: 20 + Double.random(in: 0..<16).rounded(.down) * 5,
                            reps: .random(in: 5...12),
                            done: true
                        )
                    )
                }
            }
        }
        try save()
    }

    /// Seeds a running session with two exercises so previews of the Workout
    /// screen have something to show on first render.
    func seedActiveWorkout() throws {
        guard try activeSession() == nil else { return }
        let library = try fetch(FetchDescriptor<Exercise>())
        let session = try startOrResumeSession()
        for exercise in library.prefix(2) {
            try add(exercise, to: session)
        }
    }

    /// Deletes every workout (keeps the exercise library).
    func clearHistory() throws {
        for session in try fetch(FetchDescriptor<WorkoutSession>()) {
            delete(session)
        }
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
