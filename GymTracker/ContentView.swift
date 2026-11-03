import SwiftUI

/// Root layout: three tabs. The tab bar gets Liquid Glass from the system.
struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") {
                ContentUnavailableView("Home", systemImage: "house")
            }
            Tab("History", systemImage: "calendar") {
                ContentUnavailableView("History", systemImage: "calendar")
            }
            Tab("Progress", systemImage: "chart.xyaxis.line") {
                ContentUnavailableView("Progress", systemImage: "chart.xyaxis.line")
            }
        }
    }
}

#Preview {
    ContentView()
}
