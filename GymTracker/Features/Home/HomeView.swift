import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var context

    @Query(
        filter: #Predicate<WorkoutSession> { $0.endedAt != nil },
        sort: \.startedAt,
        order: .reverse
    )
    private var finished: [WorkoutSession]

    @State private var errorMessage: String?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE · dd MMM"
        return formatter
    }()

    var body: some View {
        let now = Date.now
        let weeks = Heatmap.weeks(endingAt: now)
        let stats = HomeStats(starts: finished.map(\.startedAt), now: now)
        let volumes = volumePerDay(sessions: finished, from: weeks[0][0])

        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header(now: now)

                HStack(spacing: 8) {
                    StatTile(value: "\(stats.thisWeek)", label: "This week")
                    StatTile(value: "\(stats.streakWeeks)", suffix: " wk", label: "Streak")
                    StatTile(value: "\(stats.total)", label: "All time")
                }

                activity(volumes: volumes, weeks: weeks, now: now)
                startButton
                routines

                #if DEBUG
                    debugButtons
                #endif
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 28)
        }
        .background(AppColors.bg)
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

    private func header(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Self.dateFormatter.string(from: now).uppercased())
                .font(.mono(12))
                .tracking(1)
                .foregroundStyle(AppColors.muted)
            Text("Ready to lift?")
                .font(.system(size: 32, weight: .semibold))
                .tracking(-0.6)
        }
    }

    private func activity(volumes: [Date: Double], weeks: [[Date]], now: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Activity").font(.system(size: 17, weight: .semibold))
                Spacer()
                Text("\(volumes.count) days trained")
                    .font(.mono(12))
                    .foregroundStyle(AppColors.muted)
            }
            VStack(spacing: 14) {
                ActivityHeatmap(volumeByDay: volumes, weeks: weeks, today: now)
                HeatmapLegend()
            }
            .padding(14)
            .background(AppColors.surface, in: .rect(cornerRadius: 16))
        }
    }

    // Enabled once the Workout screen exists.
    private var startButton: some View {
        Button {
        } label: {
            Label("Start empty workout", systemImage: "plus")
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(AppColors.bg)
                .background(AppColors.text, in: .rect(cornerRadius: 16))
        }
        .disabled(true)
    }

    private var routines: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Routines").font(.system(size: 17, weight: .semibold))
            Text("No routines yet. Save a workout as a routine to start it in one tap.")
                .font(.system(size: 13))
                .foregroundStyle(AppColors.muted)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(AppColors.border)
                }
        }
    }

    #if DEBUG
        /// Gives the heatmap data while building the UI.
        private var debugButtons: some View {
            HStack(spacing: 8) {
                Button("Load demo data") { perform { try context.seedDemoHistory() } }
                    .frame(maxWidth: .infinity)
                Button("Clear history") { perform { try context.clearHistory() } }
                    .frame(maxWidth: .infinity)
            }
            .font(.system(size: 14))
        }
    #endif

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct StatTile: View {
    let value: String
    var suffix = ""
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(value).font(.mono(22, weight: .semibold))
                Text(suffix).font(.mono(14)).foregroundStyle(AppColors.muted)
            }
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(AppColors.muted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

#Preview(traits: .sampleData) {
    HomeView()
}
