import SwiftData
import SwiftUI

@main
struct GymTrackerApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Exercise.self, WorkoutSession.self, SetEntry.self,
                Routine.self, RoutineExercise.self
            )
            try container.mainContext.seedExercisesIfNeeded()
            try container.mainContext.seedMockRoutines()
        } catch {
            fatalError("Could not open the database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(.white)
                .task {
                    await ExerciseLibraryLoader.enrichIfNeeded(into: container.mainContext)
                }
        }
        .modelContainer(container)
    }
}
