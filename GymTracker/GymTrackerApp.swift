import SwiftData
import SwiftUI

@main
struct GymTrackerApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Exercise.self, WorkoutSession.self, SetEntry.self)
            try container.mainContext.seedExercisesIfNeeded()
        } catch {
            fatalError("Could not open the database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(.white)
        }
        .modelContainer(container)
    }
}
