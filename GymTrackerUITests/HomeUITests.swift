import XCTest

// The project defaults to MainActor isolation, but XCTestCase's initializers are nonisolated.
nonisolated final class HomeUITests: XCTestCase {
    @MainActor
    func testDemoDataFillsStatsAndClearEmptiesThem() {
        let app = XCUIApplication()
        app.launch()

        
    }
}
