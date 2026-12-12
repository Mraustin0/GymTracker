import SwiftUI

/// Root layout: shows `LoginView` until Sign in with Apple writes a user
/// identifier, then swaps to the three-tab app.
struct ContentView: View {
    @AppStorage("userIdentifier") private var userIdentifier: String = ""

    var body: some View {
        if userIdentifier.isEmpty {
            LoginView()
        } else {
            TabView {
                Tab("Home", systemImage: "dumbbell.fill") {
                    HomeView()
                }
                Tab("History", systemImage: "calendar") {
                    HistoryView()
                }
                Tab("Settings", systemImage: "gearshape.fill") {
                    MeView()
                }
            }
        }
    }
}

#Preview(traits: .sampleData) {
    ContentView()
}
