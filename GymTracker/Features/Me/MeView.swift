import SwiftData
import SwiftUI

/// Settings tab — everything the user can tweak about the app lives here.
struct MeView: View {
    @Environment(\.modelContext) private var context

    @AppStorage("displayName") private var displayName: String = "Lifter"
    @AppStorage("stepGoal") private var stepGoal: Int = 10_000
    @AppStorage("units") private var units: String = "kg"
    @AppStorage("remindersEnabled") private var remindersEnabled: Bool = false

    @State private var confirmingClear = false
    @State private var confirmingSignOut = false
    @State private var exportPending = false
    @State private var errorMessage: String?

    private static let privacyURL = URL(string: "https://example.com/privacy")!
    private static let termsURL = URL(string: "https://example.com/terms")!

    var body: some View {
        NavigationStack {
            Form {
                profileSection
                workoutSection
                preferencesSection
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
                "Delete every workout?",
                isPresented: $confirmingClear,
                titleVisibility: .visible
            ) {
                Button("Delete everything", role: .destructive) { clearHistory() }
                Button("Keep", role: .cancel) {}
            } message: {
                Text("Routines and the exercise library stay. Only logged workouts are removed.")
            }
            .alert("Sign out", isPresented: $confirmingSignOut) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("GymTracker is a local-only app for now — there's no account to sign out of.")
            }
            .alert("Export workouts", isPresented: $exportPending) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("CSV export is coming soon. Your data is stored on-device.")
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
                    Text("Local account")
                        .font(.mono(11))
                        .foregroundStyle(AppColors.muted)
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

    private var workoutSection: some View {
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
            Picker("Units", selection: $units) {
                Text("Kilograms (kg)").tag("kg")
                Text("Pounds (lb)").tag("lb")
            }
            Toggle("Workout reminders", isOn: $remindersEnabled)
        }
    }

    private var dataSection: some View {
        Section("Data") {
            Button {
                exportPending = true
            } label: {
                Label("Export workouts", systemImage: "square.and.arrow.up")
            }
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
            Link(destination: Self.privacyURL) {
                Label("Privacy policy", systemImage: "hand.raised")
            }
            Link(destination: Self.termsURL) {
                Label("Terms of service", systemImage: "doc.text")
            }
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    private func clearHistory() {
        do {
            try context.clearHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview(traits: .sampleData) {
    MeView()
}
