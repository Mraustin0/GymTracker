import Charts
import SwiftData
import SwiftUI

/// Every finished workout that touched one exercise, with a max-weight chart
/// up top and each session's sets below.
struct ExerciseHistoryView: View {
    let exercise: Exercise

    @Query(
        filter: #Predicate<WorkoutSession> { $0.endedAt != nil },
        sort: \.startedAt,
        order: .reverse
    )
    private var sessions: [WorkoutSession]

    @AppStorage("units") private var units: WeightUnit = .kg

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE dd MMM"
        return formatter
    }()

    var body: some View {
        let rows = sessionsWith(exercise: exercise, from: sessions)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if rows.isEmpty {
                    empty
                } else {
                    chart(for: rows)
                    ForEach(rows) { row in
                        sessionCard(row)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(AppColors.bg)
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            if exercise.imageURL != nil {
                AnimatedGIFView(urlString: exercise.imageURL, size: 240)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            HStack(alignment: .center, spacing: 14) {
                if exercise.imageURL == nil {
                    ExerciseThumbnail(exercise: exercise, size: 64)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name)
                        .font(.system(size: 22, weight: .semibold))
                        .tracking(-0.4)
                    Text("\(exercise.equipment) · \(exercise.muscle)")
                        .font(.mono(11))
                        .foregroundStyle(AppColors.muted)
                }
                Spacer()
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 28))
                .foregroundStyle(AppColors.muted)
            Text("No logged sessions for this exercise yet.")
                .font(.system(size: 13))
                .foregroundStyle(AppColors.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 60)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func chart(for rows: [ExerciseSessionRow]) -> some View {
        if rows.count >= 2 {
            VStack(alignment: .leading, spacing: 10) {
                Text("Top weight (\(units.symbol))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppColors.muted)
                Chart(rows) { row in
                    LineMark(
                        x: .value("Date", row.date),
                        y: .value("Weight", units.display(fromKg: row.maxWeightKg))
                    )
                    .foregroundStyle(AppColors.text)
                    .interpolationMethod(.monotone)
                    PointMark(
                        x: .value("Date", row.date),
                        y: .value("Weight", units.display(fromKg: row.maxWeightKg))
                    )
                    .foregroundStyle(AppColors.text)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                            .font(.mono(10))
                            .foregroundStyle(AppColors.muted)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) {
                        AxisGridLine().foregroundStyle(AppColors.border)
                        AxisValueLabel()
                            .font(.mono(10))
                            .foregroundStyle(AppColors.muted)
                    }
                }
                .frame(height: 160)
            }
            .padding(14)
            .background(AppColors.surface, in: .rect(cornerRadius: 16))
        }
    }

    private func sessionCard(_ row: ExerciseSessionRow) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(Self.dateFormatter.string(from: row.date))
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("Top \(units.format(fromKg: row.maxWeightKg)) \(units.symbol)")
                    .font(.mono(11))
                    .foregroundStyle(AppColors.muted)
            }
            VStack(spacing: 4) {
                ForEach(Array(row.sets.enumerated()), id: \.element.id) { index, set in
                    HStack {
                        Text("\(index + 1)")
                            .frame(width: 24, alignment: .leading)
                            .foregroundStyle(AppColors.muted)
                        Text("\(units.format(fromKg: set.weightKg)) \(units.symbol)")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("× \(set.reps)")
                            .foregroundStyle(AppColors.muted)
                    }
                    .font(.mono(13))
                }
            }
        }
        .padding(14)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
    }
}

struct ExerciseSessionRow: Identifiable {
    let id: PersistentIdentifier
    let date: Date
    let maxWeightKg: Double
    let sets: [SetEntry]
}

/// Picks finished sessions containing `exercise` (ticked sets only), sorted
/// oldest → newest so the chart reads left-to-right.
func sessionsWith(
    exercise: Exercise,
    from sessions: [WorkoutSession]
) -> [ExerciseSessionRow] {
    var rows: [ExerciseSessionRow] = []
    for session in sessions where session.endedAt != nil {
        let matching = session.sets.filter {
            $0.done
                && $0.exercise?.persistentModelID == exercise.persistentModelID
        }
        guard !matching.isEmpty else { continue }
        let maxWeight = matching.map(\.weightKg).max() ?? 0
        let sorted = matching.sorted { $0.setOrder < $1.setOrder }
        rows.append(
            ExerciseSessionRow(
                id: session.persistentModelID,
                date: session.startedAt,
                maxWeightKg: maxWeight,
                sets: sorted
            )
        )
    }
    return rows.sorted { $0.date < $1.date }
}

#Preview(traits: .sampleData) {
    ExerciseHistoryPreview()
}

private struct ExerciseHistoryPreview: View {
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    var body: some View {
        if let exercise = exercises.first(where: { $0.name == "Bench Press" }) {
            NavigationStack {
                ExerciseHistoryView(exercise: exercise)
            }
        } else {
            ContentUnavailableView("No exercise", systemImage: "dumbbell")
        }
    }
}
