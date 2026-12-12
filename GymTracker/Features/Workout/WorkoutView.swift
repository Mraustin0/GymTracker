import AudioToolbox
import SwiftData
import SwiftUI

/// Full-screen editor for the running workout. Shows one section per exercise,
/// each with editable sets and an "add set" button at the bottom.
struct WorkoutView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var session: WorkoutSession

    @State private var picking = false
    @State private var confirmingDiscard = false
    @State private var savingRoutine = false
    @State private var routineName = ""
    @State private var savedRoutineName: String?
    @State private var restEndsAt: Date?
    @State private var restFinishedCount: Int = 0
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if session.exercises.isEmpty {
                    empty
                } else {
                    ForEach(session.exercises) { group in
                        ExerciseSection(group: group, onError: setError)
                    }
                }

                addExerciseButton

                if !session.exercises.isEmpty {
                    saveRoutineButton
                    discardButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(AppColors.bg)
        .safeAreaInset(edge: .bottom) {
            RestBar(endsAt: $restEndsAt)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
        .onChange(of: restEndsAt) { _, newValue in
            guard let newValue else { return }
            Task {
                let delay = newValue.timeIntervalSinceNow
                if delay > 0 {
                    try? await Task.sleep(for: .seconds(delay))
                }
                if restEndsAt == newValue {
                    restEndsAt = nil
                    restFinishedCount += 1
                    AudioServicesPlaySystemSound(1007)
                }
            }
        }
        .sensoryFeedback(.success, trigger: restFinishedCount)
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColors.muted)
                        .padding(6)
                }
                .accessibilityLabel("Close workout")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Finish") { finish() }
                    .font(.system(size: 15, weight: .semibold))
                    .disabled(session.sets.isEmpty)
            }
        }
        .sheet(isPresented: $picking) {
            ExercisePickerView { exercise in
                perform { try context.add(exercise, to: session) }
            }
        }
        .confirmationDialog(
            "Discard this workout?",
            isPresented: $confirmingDiscard,
            titleVisibility: .visible
        ) {
            Button("Discard", role: .destructive) { discard() }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("Every set you've logged here will be removed.")
        }
        .alert("Save as routine", isPresented: $savingRoutine) {
            TextField("Name", text: $routineName)
            Button("Save") { saveRoutine() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Start this workout again in one tap.")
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            TimelineView(.periodic(from: session.startedAt, by: 1)) { context in
                Text(elapsed(now: context.date).uppercased())
                    .font(.mono(12))
                    .tracking(1)
                    .foregroundStyle(AppColors.muted)
            }
            Text(session.title)
                .font(.system(size: 28, weight: .semibold))
                .tracking(-0.5)
            Text("\(session.exercises.count) exercises · \(session.sets.count) sets")
                .font(.mono(12))
                .foregroundStyle(AppColors.muted)
        }
    }

    private var empty: some View {
        Text("No exercises yet. Add one to start logging sets.")
            .font(.system(size: 13))
            .foregroundStyle(AppColors.muted)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: 16).strokeBorder(AppColors.border)
            }
    }

    private var addExerciseButton: some View {
        Button {
            picking = true
        } label: {
            Label("Add exercise", systemImage: "plus")
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(AppColors.bg)
                .background(AppColors.text, in: .rect(cornerRadius: 16))
        }
    }

    private func elapsed(now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(session.startedAt)))
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%02d:%02d", m, s)
    }

    private var saveRoutineButton: some View {
        Button {
            routineName = session.title
            savingRoutine = true
        } label: {
            Group {
                if let name = savedRoutineName {
                    Label("Saved as \(name)", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Label("Save as routine", systemImage: "square.and.arrow.down")
                        .foregroundStyle(AppColors.text)
                }
            }
            .font(.system(size: 14, weight: .medium))
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay {
                RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.border)
            }
        }
        .disabled(savedRoutineName != nil)
        .animation(.easeInOut(duration: 0.2), value: savedRoutineName)
    }

    /// Explicit destructive action, tucked under the fold so accidental
    /// discards are hard to trigger. The toolbar X just closes the view,
    /// preserving the session so the user can resume from Home.
    private var discardButton: some View {
        Button(role: .destructive) {
            confirmingDiscard = true
        } label: {
            Text("Discard workout")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.red.opacity(0.9))
                .frame(maxWidth: .infinity, minHeight: 36)
        }
    }

    private func saveRoutine() {
        let name = routineName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        perform {
            _ = try context.saveRoutine(from: session, name: name)
        }
        savedRoutineName = name
        Task {
            try? await Task.sleep(for: .seconds(2))
            savedRoutineName = nil
        }
    }

    private func finish() {
        perform {
            try context.finish(session)
            dismiss()
        }
    }

    private func discard() {
        perform {
            try context.discard(session)
            dismiss()
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func setError(_ error: Error) {
        errorMessage = error.localizedDescription
    }
}

/// Sticky bar above the tab bar. Shows duration chips when idle; when the user
/// picks one it flips to a countdown with Skip. Everyone rests different —
/// this just gives you the clock on tap.
private struct RestBar: View {
    @Binding var endsAt: Date?

    private static let presets: [(label: String, seconds: TimeInterval)] = [
        ("1 m", 60), ("2 m", 120), ("3 m", 180), ("5 m", 300),
    ]

    var body: some View {
        Group {
            if let endsAt {
                countdown(endsAt: endsAt)
            } else {
                picker
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AppColors.surface, in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.border)
        }
    }

    private var picker: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
                .font(.system(size: 14))
                .foregroundStyle(AppColors.muted)
            Text("Rest")
                .font(.mono(11))
                .tracking(1)
                .foregroundStyle(AppColors.muted)
            Spacer(minLength: 4)
            ForEach(Self.presets, id: \.label) { preset in
                chip(preset.label, seconds: preset.seconds)
            }
        }
    }

    private func chip(_ label: String, seconds: TimeInterval) -> some View {
        Button {
            endsAt = .now.addingTimeInterval(seconds)
        } label: {
            Text(label)
                .font(.mono(13, weight: .semibold))
                .foregroundStyle(AppColors.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppColors.surfaceHigh, in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func countdown(endsAt: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let remaining = max(0, Int(endsAt.timeIntervalSince(context.date).rounded(.up)))
            HStack(spacing: 10) {
                Image(systemName: "timer")
                    .font(.system(size: 16, weight: .semibold))
                Text(format(remaining))
                    .font(.mono(20, weight: .semibold))
                    .monospacedDigit()
                Spacer()
                Button {
                    self.endsAt = endsAt.addingTimeInterval(30)
                } label: {
                    Text("+30s").font(.mono(13, weight: .medium))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay {
                    RoundedRectangle(cornerRadius: 8).strokeBorder(AppColors.border)
                }
                Button {
                    self.endsAt = nil
                } label: {
                    Text("Skip").font(.mono(13, weight: .semibold))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppColors.text, in: .rect(cornerRadius: 8))
                .foregroundStyle(AppColors.bg)
            }
        }
    }

    private func format(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

private struct ExerciseSection: View {
    @Environment(\.modelContext) private var context
    let group: SessionExercise
    let onError: (Error) -> Void

    var body: some View {
        let allDone = !group.sets.isEmpty && group.sets.allSatisfy(\.done)

        VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                ExerciseHistoryView(exercise: group.exercise)
            } label: {
                HStack(spacing: 12) {
                    ExerciseThumbnail(exercise: group.exercise, size: 44, showsPlayOverlay: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.exercise.name)
                            .font(.system(size: 17, weight: .semibold))
                        Text("\(group.exercise.equipment) · \(group.exercise.muscle)")
                            .font(.mono(11))
                            .foregroundStyle(AppColors.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppColors.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(spacing: 0) {
                columnHeader
                ForEach(Array(group.sets.enumerated()), id: \.element.id) { index, set in
                    SetRow(set: set, onDelete: { delete(set) })
                    if index < group.sets.count - 1 {
                        Divider().overlay(AppColors.border)
                    }
                }
            }

            Button {
                addSet()
            } label: {
                Label("Add set", systemImage: "plus")
                    .font(.system(size: 14, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .foregroundStyle(AppColors.text)
                    .background(AppColors.surfaceHigh, in: .rect(cornerRadius: 12))
            }
        }
        .padding(14)
        .background(AppColors.surface, in: .rect(cornerRadius: 16))
        .overlay {
            if allDone {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(AppColors.text.opacity(0.5), lineWidth: 1)
            }
        }
    }

    private var columnHeader: some View {
        @AppStorage("units") var units: WeightUnit = .kg
        return HStack {
            Text("SET").frame(width: 36, alignment: .leading)
            Text(units.symbol.uppercased()).frame(maxWidth: .infinity, alignment: .leading)
            Text("REPS").frame(maxWidth: .infinity, alignment: .leading)
            Text("DONE").frame(width: 48, alignment: .trailing)
        }
        .font(.mono(10))
        .tracking(1)
        .foregroundStyle(AppColors.muted)
        .padding(.vertical, 8)
    }

    private func addSet() {
        guard let last = group.sets.last else { return }
        do {
            try context.addSet(after: last)
        } catch {
            onError(error)
        }
    }

    private func delete(_ set: SetEntry) {
        do {
            try context.deleteSet(set)
        } catch {
            onError(error)
        }
    }
}

private struct SetRow: View {
    @Bindable var set: SetEntry
    let onDelete: () -> Void

    @AppStorage("units") private var units: WeightUnit = .kg

    private var weightBinding: Binding<Double> {
        Binding(
            get: { units.display(fromKg: set.weightKg) },
            set: { set.weightKg = units.toKg($0) }
        )
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Text("\(set.setOrder + 1)")
                    .font(.mono(14, weight: .semibold))
                    .foregroundStyle(AppColors.muted)
                if set.kind.accent {
                    Text(set.kind.short)
                        .font(.mono(9, weight: .bold))
                        .foregroundStyle(AppColors.bg)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(AppColors.muted, in: .rect(cornerRadius: 3))
                }
            }
            .frame(width: 44, alignment: .leading)

            TextField("0", value: weightBinding, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .font(.mono(16))
                .frame(maxWidth: .infinity, alignment: .leading)

            TextField("0", value: $set.reps, format: .number)
                .keyboardType(.numberPad)
                .font(.mono(16))
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                set.done.toggle()
            } label: {
                Image(systemName: set.done ? "checkmark.square.fill" : "square")
                    .font(.system(size: 22))
                    .foregroundStyle(set.done ? AppColors.text : AppColors.muted)
            }
            .frame(width: 48, alignment: .trailing)
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            Picker("Set type", selection: Binding(
                get: { set.kind },
                set: { set.kind = $0 }
            )) {
                ForEach(SetKind.allCases) { kind in
                    Text(kind.label).tag(kind)
                }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Delete", role: .destructive, action: onDelete)
        }
    }
}

#Preview("Workout", traits: .sampleData) {
    NavigationStack {
        PreviewActiveWorkout()
    }
}

/// Picks the running session that `SampleData` seeded so the preview mirrors
/// how `WorkoutView` is pushed from Home.
private struct PreviewActiveWorkout: View {
    @Query(filter: #Predicate<WorkoutSession> { $0.endedAt == nil })
    private var running: [WorkoutSession]

    var body: some View {
        if let session = running.first {
            WorkoutView(session: session)
        } else {
            ContentUnavailableView("No active workout", systemImage: "dumbbell")
        }
    }
}
