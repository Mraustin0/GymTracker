import SwiftData
import SwiftUI

/// Settings tab — profile, goals, preferences (units + reminders), data, about.
struct MeView: View {
    @Environment(\.modelContext) private var context

    @AppStorage("displayName") private var displayName: String = "Lifter"
    @AppStorage("userIdentifier") private var userIdentifier: String = ""
    @AppStorage("userEmail") private var userEmail: String = ""
    @AppStorage("stepGoal") private var stepGoal: Int = 10_000
    @AppStorage("units") private var units: WeightUnit = .kg

    @AppStorage("remindersEnabled") private var remindersEnabled: Bool = false
    @AppStorage("reminderHour") private var reminderHour: Int = 18
    @AppStorage("reminderMinute") private var reminderMinute: Int = 0
    @AppStorage("reminderDaysRaw") private var reminderDaysRaw: String = "2,3,5"

    @State private var confirmingClear = false
    @State private var confirmingSignOut = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                profileSection
                goalsSection
                preferencesSection
                remindersSection
                dataSection
                aboutSection

                Section {
                    Button(role: .destructive) {
                        confirmingSignOut = true
                    } label: {
                        Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.bg)
            .navigationTitle("Settings")
            .confirmationDialog(
                "Sign out of GymTracker?",
                isPresented: $confirmingSignOut,
                titleVisibility: .visible
            ) {
                Button("Sign out", role: .destructive) { signOut() }
                Button("Keep signed in", role: .cancel) {}
            } message: {
                Text("Your workouts stay on this device. Sign back in anytime with Apple.")
            }
            .onChange(of: remindersEnabled) { _, _ in Task { await reschedule() } }
            .onChange(of: reminderHour) { _, _ in Task { await reschedule() } }
            .onChange(of: reminderMinute) { _, _ in Task { await reschedule() } }
            .onChange(of: reminderDaysRaw) { _, _ in Task { await reschedule() } }
            .confirmationDialog(
                "Delete every workout?",
                isPresented: $confirmingClear,
                titleVisibility: .visible
            ) {
                Button("Delete everything", role: .destructive) { clearHistory() }
                Button("Keep", role: .cancel) {}
            } message: {
                Text("Routines and the exercise library stay. Only logged workouts are removed.")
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

    private var profileSection: some View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: "person.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(AppColors.muted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName)
                        .font(.system(size: 18, weight: .semibold))
                    Text(userEmail.isEmpty ? "Signed in with Apple" : userEmail)
                        .font(.mono(11))
                        .foregroundStyle(AppColors.muted)
                        .lineLimit(1)
                }
            }
            .padding(.vertical, 4)

            LabeledContent("Display name") {
                TextField("Name", text: $displayName)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
            }
        } header: {
            Text("Profile")
        }
    }

    private var goalsSection: some View {
        Section("Goals") {
            Stepper(value: $stepGoal, in: 1_000...30_000, step: 500) {
                LabeledContent("Daily steps") {
                    Text(stepGoal.formatted(.number))
                        .font(.mono(14))
                        .foregroundStyle(AppColors.muted)
                }
            }
        }
    }

    private var preferencesSection: some View {
        Section("Preferences") {
            Picker("Weight units", selection: $units) {
                ForEach(WeightUnit.allCases) { unit in
                    Text(unit.displayName).tag(unit)
                }
            }
        }
    }

    private var remindersSection: some View {
        Section("Reminders") {
            Toggle("Workout reminders", isOn: $remindersEnabled)

            if remindersEnabled {
                DatePicker(
                    "Time",
                    selection: reminderTimeBinding,
                    displayedComponents: .hourAndMinute
                )

                VStack(alignment: .leading, spacing: 10) {
                    Text("Days")
                        .font(.system(size: 13))
                        .foregroundStyle(AppColors.muted)
                    WeekdayPicker(selection: reminderDaysBinding)
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var dataSection: some View {
        Section("Data") {
            Button(role: .destructive) {
                confirmingClear = true
            } label: {
                Label("Clear all history", systemImage: "trash")
            }
        }
    }

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("Version", value: appVersion)
        }
    }

    // MARK: Bindings + helpers

    private var reminderDaysBinding: Binding<Set<Int>> {
        Binding(
            get: {
                Set(reminderDaysRaw.split(separator: ",").compactMap { Int($0) })
            },
            set: { newValue in
                reminderDaysRaw = newValue.sorted().map(String.init).joined(separator: ",")
            }
        )
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                var components = DateComponents()
                components.hour = reminderHour
                components.minute = reminderMinute
                return Calendar.current.date(from: components) ?? .now
            },
            set: { newDate in
                let components = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                reminderHour = components.hour ?? reminderHour
                reminderMinute = components.minute ?? reminderMinute
            }
        )
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    private func signOut() {
        userIdentifier = ""
        userEmail = ""
        displayName = "Lifter"
    }

    private func clearHistory() {
        do {
            try context.clearHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reschedule() async {
        guard remindersEnabled else {
            await NotificationService.cancel()
            return
        }
        let granted = await NotificationService.requestAuthorization()
        if granted {
            let days = Set(reminderDaysRaw.split(separator: ",").compactMap { Int($0) })
            await NotificationService.reschedule(
                hour: reminderHour,
                minute: reminderMinute,
                weekdays: days
            )
        } else {
            remindersEnabled = false
        }
    }
}

/// Seven circular buttons (Sun → Sat), using the weekday numbering iOS uses in
/// `UNCalendarNotificationTrigger` (1 = Sunday … 7 = Saturday).
private struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    private let labels = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(1...7, id: \.self) { day in
                let isOn = selection.contains(day)
                Button {
                    if isOn { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(labels[day - 1])
                        .font(.mono(13, weight: .semibold))
                        .frame(width: 32, height: 32)
                        .foregroundStyle(isOn ? AppColors.bg : AppColors.text)
                        .background(
                            isOn ? AppColors.text : AppColors.surfaceHigh,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview(traits: .sampleData) {
    MeView()
}
