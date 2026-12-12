import SwiftData
import SwiftUI

/// Read-only breakdown of one past workout — every exercise and every set as
/// they were logged. The chevron row on `HistoryView` pushes here.
struct SessionDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let session: WorkoutSession

    @AppStorage("units") private var units: WeightUnit = .kg

    @State private var confirmingDelete = false
    @State private var repeatedSession: WorkoutSession?
    @State private var errorMessage: String?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE dd MMM yyyy"
        return formatter
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                HStack(spacing: 8) {
                    MetricTile(value: "\(session.exercises.count)", label: "Exercises")
                    MetricTile(value: "\(doneSetCount)", label: "Sets")
                    MetricTile(value: volumeLabel, suffix: " \(units.symbol)", label: "Volume")
                }

                ForEach(session.exercises) { group in
                    ExerciseBlock(group: group, units: units)
                }

                Button {
                    startAgain()
                } label: {
                    Label("Start workout like this", systemImage: "arrow.clockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(AppColors.bg)
                        .background(AppColors.text, in: .rect(cornerRadius: 14))
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(AppColors.bg)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) { confirmingDelete = true } label: {
                    Image(systemName: "trash")
                }
            }
        }
        .confirmationDialog(
            "Delete this workout?",
            isPresented: $confirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { delete() }
            Button("Keep", role: .cancel) {}
        }
        .fullScreenCover(item: $repeatedSession) { session in
            NavigationStack {
                WorkoutView(session: session)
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
            Text(errorMessage ?? "NULL")
        }
    }

    private func startAgain() {
        do {
            repeatedSession = try context.startSession(copying: session)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Self.dateFormatter.string(from: session.startedAt).uppercased())
                .font(.mono(11))
                .tracking(1)
                .foregroundStyle(AppColors.muted)
            Text(session.title)
                .font(.system(size: 28, weight: .semibold))
                .tracking(-0.5)
            if let duration = durationLabel {
                Text(duration)
                    .font(.mono(12))
                    .foregroundStyle(AppColors.muted)
            }
        }
    }

    private var doneSetCount: Int {
        session.sets.filter { $0.done && $0.kind == .working }.count
    }

    private var totalVolume: Double {
        session.sets.filter { $0.done && $0.kind == .working }.reduce(0) { $0 + $1.weightKg * Double($1.reps) }
    }

    private var volumeLabel: String {
        let value = units.display(fromKg: totalVolume)
        return value >= 1000
            ? String(format: "%.1fk", value / 1000)
            : String(format: "%.0f", value)
    }

    private var durationLabel: String? {
        guard let endedAt = session.endedAt else { return nil }
        let minutes = max(1, Int(endedAt.timeIntervalSince(session.startedAt) / 60))
        return minutes >= 60
            ? String(format: "%dh %02dm", minutes / 60, minutes % 60)
            : "\(minutes) min"
    }

    private func delete() {
        try? context.discard(session)
        dismiss()
    }
}

private struct MetricTile: View {
    let value: String
    var suffix = ""
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(value).font(.mono(20, weight: .semibold))
                Text(suffix).font(.mono(12)).foregroundStyle(AppColors.muted)
            }
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(AppColors.muted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
    }
}

private struct ExerciseBlock: View {
    let group: SessionExercise
    let units: WeightUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                ExerciseHistoryView(exercise: group.exercise)
            } label: {
                HStack(spacing: 12) {
                    ExerciseThumbnail(exercise: group.exercise, size: 40, showsPlayOverlay: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.exercise.name)
                            .font(.system(size: 16, weight: .semibold))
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
                    row(index: index, set: set)
                    if index < group.sets.count - 1 {
                        Divider().overlay(AppColors.border)
                    }
                }
            }
        }
        .padding(14)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
    }

    private var columnHeader: some View {
        HStack {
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

    private func row(index: Int, set: SetEntry) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Text("\(index + 1)")
                    .foregroundStyle(AppColors.muted)
                if set.kind.accent {
                    Text(set.kind.short)
                        .font(.mono(8, weight: .bold))
                        .foregroundStyle(AppColors.bg)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(AppColors.muted, in: .rect(cornerRadius: 2))
                }
            }
            .frame(width: 36, alignment: .leading)
            Text(units.format(fromKg: set.weightKg))
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(set.done ? AppColors.text : AppColors.muted)
            Text("\(set.reps)")
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(set.done ? AppColors.text : AppColors.muted)
            Image(systemName: set.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(set.done ? AppColors.text : AppColors.muted)
                .frame(width: 48, alignment: .trailing)
        }
        .font(.mono(14))
        .padding(.vertical, 8)
    }
}

#Preview(traits: .sampleData) {
    NavigationStack {
        SessionDetailPreview()
    }
}

private struct SessionDetailPreview: View {
    @Query(
        filter: #Predicate<WorkoutSession> { $0.endedAt != nil },
        sort: \.startedAt,
        order: .reverse
    )
    private var sessions: [WorkoutSession]

    var body: some View {
        if let session = sessions.first {
            SessionDetailView(session: session)
        } else {
            ContentUnavailableView("No sessions", systemImage: "calendar")
        }
    }
}
