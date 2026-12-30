import XCTest
final class Flow:XCTestCase {
    func testFocus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        func tap(_ name:String) {
            XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout:5),name)
            app.buttons[name].firstMatch.tap()
        }
        if app.buttons["Reset"].exists { tap("Reset") }
        tap("Focus"); tap("Start focus"); tap("Pause")
        app.terminate(); app.launch()
        tap("Resume"); tap("Skip"); tap("Start short break"); tap("Reset")
        tap("Stopwatch"); tap("Start stopwatch"); tap("Pause"); tap("Reset")
        tap("Focus")
        app.tabBars.buttons["Tasks"].tap()
        XCTAssertTrue(app.textFields["Task name"].waitForExistence(timeout:3))
        app.tabBars.buttons["Insights"].tap()
        XCTAssertTrue(app.buttons["Month"].waitForExistence(timeout:3))
        app.tabBars.buttons["You"].tap()
        XCTAssertTrue(app.navigationBars["Preferences"].waitForExistence(timeout:3))
    }
}
