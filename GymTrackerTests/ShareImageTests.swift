import SwiftData
import Testing
import UIKit

@testable import GymTracker

@MainActor
struct ShareImageTests {
    let container: ModelContainer
    let record: PersonalRecord

    init() throws {
        container = try ModelContainer(
            for: Exercise.self, WorkoutSession.self, SetEntry.self,
            Routine.self, RoutineExercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let exercise = Exercise(name: "Bench Press", muscle: "Chest", equipment: "Barbell")
        container.mainContext.insert(exercise)
        record = PersonalRecord(
            exercise: exercise,
            weightKg: 100,
            reps: 5,
            achievedAt: .now
        )
    }

    @Test("renders a 1024×1024 image")
    func rendersSquareImage() {
        let image = renderPRShareImage(record: record, units: .kg, displayName: "Lifter")
        #expect(image != nil)
        #expect(image?.size.width == 1024)
        #expect(image?.size.height == 1024)
    }

    @Test("renders in both units", arguments: [WeightUnit.kg, WeightUnit.lb])
    func respectsUnits(_ units: WeightUnit) {
        let image = renderPRShareImage(record: record, units: units, displayName: "Lifter")
        #expect(image != nil)
    }

    @Test("renders with empty display name")
    func handlesEmptyDisplayName() {
        let image = renderPRShareImage(record: record, units: .kg, displayName: "")
        #expect(image != nil)
    }
}
