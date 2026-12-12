import SwiftData
import SwiftUI

/// Searchable list of the exercise library. Tapping one hands it back to the
/// caller and dismisses.
struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var query = ""

    let onPick: (Exercise) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(grouped, id: \.muscle) { group in
                    Section {
                        ForEach(group.exercises) { exercise in
                            Button {
                                onPick(exercise)
                                dismiss()
                            } label: {
                                row(for: exercise)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(AppColors.surface)
                        }
                    } header: {
                        Text(group.muscle)
                            .font(.mono(11))
                            .tracking(1)
                            .foregroundStyle(AppColors.muted)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AppColors.bg)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
            .navigationTitle("Add exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func row(for exercise: Exercise) -> some View {
        HStack(spacing: 12) {
            ExerciseThumbnail(exercise: exercise, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .font(.system(size: 15))
                    .foregroundStyle(AppColors.text)
                Text(exercise.equipment)
                    .font(.mono(11))
                    .foregroundStyle(AppColors.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
    }

    /// Filters by the search query (name or muscle), then groups by muscle.
    private var grouped: [(muscle: String, exercises: [Exercise])] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = needle.isEmpty
            ? exercises
            : exercises.filter {
                $0.name.lowercased().contains(needle)
                    || $0.muscle.lowercased().contains(needle)
            }
        return Dictionary(grouping: filtered, by: \.muscle)
            .map { (muscle: $0.key, exercises: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.muscle < $1.muscle }
    }
}

#Preview(traits: .sampleData) {
    ExercisePickerView { _ in }
}
