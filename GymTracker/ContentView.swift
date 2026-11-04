import SwiftUI

/// Root layout: three tabs. The tab bar gets Liquid Glass from the system.
struct ContentView: View {
    var body: some View {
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

#Preview(traits: .sampleData) {
    ContentView()
}
