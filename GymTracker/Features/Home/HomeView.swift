import SwiftData
import SwiftUI

/// Home tab: one job — get the user into a workout. Routines up top (one tap
/// to resume last session's shape), empty-start underneath.
struct HomeView: View {
    @Environment(\.modelContext) private var context

    @Query(
        filter: #Predicate<WorkoutSession> { $0.endedAt != nil },
        sort: \.startedAt,
        order: .reverse
    )
    private var finished: [WorkoutSession]

    @Query(
        filter: #Predicate<WorkoutSession> { $0.endedAt == nil },
        sort: \.startedAt,
        order: .reverse
    )
    private var running: [WorkoutSession]

    @Query(sort: \Routine.createdAt, order: .reverse)
    private var savedRoutines: [Routine]

    @State private var presentedSession: WorkoutSession?
    @State private var editingRoutine: Routine?
    @State private var steps = StepsService()
    @State private var errorMessage: String?

    @AppStorage("stepGoal") private var stepGoal: Int = 10_000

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

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    if isFirstTime {
                        welcomeCard
                        stepsCard
                    } else {
                        activity(volumes: volumes, weeks: weeks, now: now)
                        streakCard(stats: stats)
                        stepsCard
                        if let active = running.first {
                            resumeCard(active)
                        }
                        routinesSection
                        startEmpty

                        HStack(spacing: 8) {
                            StatTile(value: "\(stats.thisWeek)", label: "This week")
                            StatTile(value: "\(stats.streakWeeks)", suffix: " wk", label: "Streak")
                            StatTile(value: "\(stats.total)", label: "All time")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 28)
            }
            .background(AppColors.bg)
            .navigationBarHidden(true)
            .navigationDestination(item: $presentedSession) { session in
                WorkoutView(session: session)
            }
            .sheet(item: $editingRoutine) { routine in
                RoutineEditorView(routine: routine)
            }
            .task {
                await steps.requestAccessIfNeeded()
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

    @ViewBuilder
    private var stepsCard: some View {
        if steps.status != .unavailable {
            HStack(spacing: 8) {
                healthTile(
                    icon: "figure.walk",
                    value: "\(steps.todaySteps ?? 0)",
                    label: "steps · \(stepGoal) goal",
                    progress: stepGoal > 0
                        ? Double(steps.todaySteps ?? 0) / Double(stepGoal)
                        : 0
                )
                healthTile(
                    icon: "flame",
                    value: "\(steps.todayCalories ?? 0)",
                    label: "kcal today",
                    progress: nil
                )
            } 
        }
    }

    private func healthTile(
        icon: String,
        value: String,
        label: String,
        progress: Double?
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundStyle(AppColors.muted)
                Text(value)
                    .font(.mono(18, weight: .semibold))
            }
            Text(label)
                .font(.mono(10))
                .foregroundStyle(AppColors.muted)
                .lineLimit(1)
            if let progress {
                GeometryReader { geometry in
                    let clamped = min(1, max(0, progress))
                    ZStack(alignment: .leading) {
                        Capsule().fill(AppColors.surfaceHigh)
                        Capsule().fill(AppColors.text).frame(width: geometry.size.width * clamped)
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface, in: .rect(cornerRadius: 14))
    }

    private var isFirstTime: Bool {
        finished.isEmpty && running.isEmpty && savedRoutines.isEmpty
    }

    /// First-launch state: no sessions, no routines yet. Push the one action
    /// that matters (start a workout) and skip stats / heatmap noise.
    private var welcomeCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(AppColors.text)
                Text("Welcome to GymTracker")
                    .font(.system(size: 20, weight: .semibold))
                Text("Start your first workout — the heatmap, PRs and streak fill in as you log.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppColors.muted)
            }

            Button {
                perform {
                    presentedSession = try context.startOrResumeSession()
                }
            } label: {
                Label("Start your first workout", systemImage: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(AppColors.bg)
                    .background(AppColors.text, in: .rect(cornerRadius: 14))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface, in: .rect(cornerRadius: 16))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Self.dateFormatter.string(from: .now).uppercased())
                .font(.mono(12))
                .tracking(1)
                .foregroundStyle(AppColors.muted)
            Text("What are we lifting?")
                .font(.system(size: 32, weight: .semibold))
                .tracking(-0.6)
        }
    }

    /// Prominent card when there's a session mid-flight — resume with one tap.
    private func resumeCard(_ session: WorkoutSession) -> some View {
        Button {
            presentedSession = session
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 32))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Workout in progress")
                        .font(.system(size: 15, weight: .semibold))
                    Text("\(session.exercises.count) exercises · tap to resume")
                        .font(.mono(11))
                        .opacity(0.8)
                }
                Spacer()
            }
            .padding(16)
            .foregroundStyle(AppColors.bg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.text, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var routinesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Routines")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppColors.muted)
                .tracking(0.5)

            if savedRoutines.isEmpty {
                Text("Finish a workout and tap Save as routine to build your library.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppColors.muted)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay {
                        RoundedRectangle(cornerRadius: 14).strokeBorder(AppColors.border)
                    }
            } else {
                VStack(spacing: 8) {
                    ForEach(savedRoutines) { routine in
                        RoutineCard(routine: routine) {
                            perform {
                                presentedSession = try context.startSession(from: routine)
                            }
                        } onEdit: {
                            editingRoutine = routine
                        } onDelete: {
                            perform { try context.deleteRoutine(routine) }
                        }
                    }
                }
            }
        }
    }

    private var startEmpty: some View {
        Button {
            perform {
                presentedSession = try context.startOrResumeSession()
            }
        } label: {
            Label("Start empty workout", systemImage: "plus")
                .font(.system(size: 15, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(AppColors.text)
                .overlay {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(AppColors.border)
                }
        }
    }

    /// Compact one-row streak pill: fire + count + mini progress bar.
    private func streakCard(stats: HomeStats) -> some View {
        let goal = streakGoal(stats.streakWeeks)
        let progress = goal > 0 ? min(1, Double(stats.streakWeeks) / Double(goal)) : 1
        let active = stats.streakWeeks > 0

        return HStack(spacing: 10) {
            Image(systemName: "flame.fill")
                .font(.system(size: 14))
                .foregroundStyle(active ? .orange : AppColors.muted)
            Text("\(stats.streakWeeks)")
                .font(.mono(14, weight: .semibold))
            Text("week streak")
                .font(.mono(11))
                .foregroundStyle(AppColors.muted)
            Spacer()
            ZStack(alignment: .leading) {
                Capsule().fill(AppColors.surfaceHigh).frame(width: 60, height: 4)
                Capsule()
                    .fill(active ? Color.orange : AppColors.muted)
                    .frame(width: 60 * progress, height: 4)
            }
            Text("/\(goal)")
                .font(.mono(10))
                .foregroundStyle(AppColors.muted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(AppColors.surface, in: .rect(cornerRadius: 12))
    }

    private func streakGoal(_ weeks: Int) -> Int {
        let milestones = [1, 2, 4, 8, 12, 24, 52]
        return milestones.first(where: { $0 > weeks }) ?? weeks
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

private struct RoutineCard: View {
    let routine: Routine
    let onStart: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let exercises = routine.orderedExercises
        Button(action: onStart) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppColors.text)
                    Text(summary(for: exercises))
                        .font(.mono(11))
                        .foregroundStyle(AppColors.muted)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "play.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(AppColors.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.surface, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Edit routine", systemImage: "pencil", action: onEdit)
            Button("Delete routine", systemImage: "trash", role: .destructive, action: onDelete)
        }
    }

    private func summary(for exercises: [Exercise]) -> String {
        guard !exercises.isEmpty else { return "No exercises" }
        let names = exercises.prefix(3).map(\.name).joined(separator: " · ")
        let extra = exercises.count - 3
        return extra > 0 ? "\(names) +\(extra)" : names
    }
}

#Preview(traits: .sampleData) {
    HomeView()
}
