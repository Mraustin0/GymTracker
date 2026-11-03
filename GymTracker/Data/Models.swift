import Foundation
import SwiftData

/// Exercise library (seeded on first launch, users can add their own).
@Model
final class Exercise {
    var name: String

    /// Main muscle group, one of `muscleGroups`.
    var muscle: String

    /// One of `equipmentTypes`.
    var equipment: String

    var isCustom: Bool

    @Relationship(deleteRule: .deny, inverse: \SetEntry.exercise)
    var sets: [SetEntry] = []

    init(name: String, muscle: String, equipment: String, isCustom: Bool = false) {
        self.name = name
        self.muscle = muscle
        self.equipment = equipment
        self.isCustom = isCustom
    }
}

/// One visit to the gym. `endedAt` is nil while the workout is running.
@Model
final class WorkoutSession {
    var title: String
    var startedAt: Date
    var endedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.session)
    var sets: [SetEntry] = []

    init(title: String, startedAt: Date, endedAt: Date? = nil) {
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
    }
}

/// One set: weight × reps of one exercise in one session.
@Model
final class SetEntry {
    var session: WorkoutSession?
    var exercise: Exercise?

    /// Position of the exercise inside the session (0, 1, 2 ...).
    var exerciseOrder: Int

    /// Position of the set inside that exercise (0, 1, 2 ...).
    var setOrder: Int

    var weightKg: Double
    var reps: Int
    var done: Bool

    init(
        session: WorkoutSession,
        exercise: Exercise,
        exerciseOrder: Int,
        setOrder: Int,
        weightKg: Double = 0,
        reps: Int = 0,
        done: Bool = false
    ) {
        self.session = session
        self.exercise = exercise
        self.exerciseOrder = exerciseOrder
        self.setOrder = setOrder
        self.weightKg = weightKg
        self.reps = reps
        self.done = done
    }
}

/// One exercise inside a session, with its sets in order.
nonisolated struct SessionExercise: Identifiable {
    let exercise: Exercise

    /// Matches `SetEntry.exerciseOrder`. Unique in a session, unlike the
    /// exercise, which can appear twice.
    let order: Int
    let sets: [SetEntry]

    var id: Int { order }
}

extension WorkoutSession {
    /// Exercises of this session in order, each with its sets.
    var exercises: [SessionExercise] {
        Dictionary(grouping: sets, by: \.exerciseOrder)
            .sorted { $0.key < $1.key }
            .compactMap { order, sets in
                guard let exercise = sets.first?.exercise else { return nil }
                return SessionExercise(
                    exercise: exercise,
                    order: order,
                    sets: sets.sorted { $0.setOrder < $1.setOrder }
                )
            }
    }
}
