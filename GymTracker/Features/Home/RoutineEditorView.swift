import SwiftData
import SwiftUI

/// Edit a saved routine: rename it, pick its exercises, drop them, reorder
/// them. Opened as a sheet from the Home tab.
struct RoutineEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var routine: Routine

    @State private var picking = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Routine name", text: $routine.name)
                }

                Section("Exercises") {
                    ForEach(routine.orderedExerciseEntries) { entry in
                        row(for: entry)
                    }
                    .onDelete(perform: deleteEntries)
                    .onMove(perform: moveEntries)

                    Button {
                        picking = true
                    } label: {
                        Label("Add exercise", systemImage: "plus")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.bg)
            .navigationTitle("Edit routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 15, weight: .semibold))
                }
            }
            .sheet(isPresented: $picking) {
                ExercisePickerView { exercise in
                    add(exercise)
                }
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private func row(for entry: RoutineExercise) -> some View {
        if let exercise = entry.exercise {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .font(.system(size: 15, weight: .medium))
                Text("\(exercise.equipment) · \(exercise.muscle)")
                    .font(.mono(11))
                    .foregroundStyle(AppColors.muted)
            }
        }
    }

    private func add(_ exercise: Exercise) {
        perform { try context.addExercise(exercise, to: routine) }
    }

    private func deleteEntries(_ offsets: IndexSet) {
        let entries = routine.orderedExerciseEntries
        for index in offsets {
            let entry = entries[index]
            perform { try context.removeRoutineExercise(entry) }
        }
    }

    private func moveEntries(from source: IndexSet, to destination: Int) {
        perform { try context.moveRoutineExercises(in: routine, from: source, to: destination) }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

extension Routine {
    /// `exercises` relationship sorted by `order`. Views read this instead of
    /// the raw relationship so set/dict ordering can't surprise us.
    var orderedExerciseEntries: [RoutineExercise] {
        exercises.sorted { $0.order < $1.order }
    }
}

#Preview(traits: .sampleData) {
    RoutineEditorPreview()
}

private struct RoutineEditorPreview: View {
    @Query(sort: \Routine.createdAt) private var routines: [Routine]

    var body: some View {
        if let routine = routines.first {
            RoutineEditorView(routine: routine)
        } else {
            ContentUnavailableView("No routines", systemImage: "list.bullet")
        }
    }
}
