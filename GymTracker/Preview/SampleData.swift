import SwiftData
import SwiftUI

/// In-memory database with the exercise library and demo history, shared by previews.
struct SampleData: PreviewModifier {
    static func makeSharedContext() throws -> ModelContainer {
        let container = try ModelContainer(
            for: Exercise.self, WorkoutSession.self, SetEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        try container.mainContext.seedExercisesIfNeeded()
        try container.mainContext.seedDemoHistory()
        return container
    }

    func body(content: Content, context: ModelContainer) -> some View {
        content
            .modelContainer(context)
            .preferredColorScheme(.dark)
            .tint(.white)
    }
}

extension PreviewTrait where T == Preview.ViewTraits {
    @MainActor static var sampleData: Self = .modifier(SampleData())
}
