import XCTest

// The project defaults to MainActor isolation, but XCTestCase's initializers are nonisolated.
nonisolated final class HomeUITests: XCTestCase {
    @MainActor
    func testDemoDataFillsStatsAndClearEmptiesThem() {
        let app = XCUIApplication()
        app.launch()

        app.swipeUp()
        app.buttons["Clear history"].tap()
        XCTAssertTrue(app.staticTexts["0 days trained"].waitForExistence(timeout: 5))

        app.buttons["Load demo data"].tap()
        let trained = NSPredicate(format: "label ENDSWITH 'days trained' AND NOT label BEGINSWITH '0 '")
        XCTAssertTrue(app.staticTexts.matching(trained).firstMatch.waitForExistence(timeout: 10))

        app.buttons["Clear history"].tap()
        XCTAssertTrue(app.staticTexts["0 days trained"].waitForExistence(timeout: 5))

        // Leave demo data behind so the app can be looked at afterwards.
        app.buttons["Load demo data"].tap()
        XCTAssertTrue(app.staticTexts.matching(trained).firstMatch.waitForExistence(timeout: 10))
    }
}
