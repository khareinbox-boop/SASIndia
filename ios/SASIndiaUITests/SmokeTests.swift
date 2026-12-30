import XCTest

/// Starts the app and checks the main screens. Never submits a form.
@MainActor
final class SmokeTests: XCTestCase {

    func testMainScreens() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        // The opening screen lasts 2.5 s, so a slow machine may miss it.
        let tagline = app.staticTexts["A core Animal Welfare litigation Organization"]
        if tagline.waitForExistence(timeout: 2) { capture("1 Opening screen") }

        let report = app.buttons["Report a case"]
        XCTAssertTrue(report.waitForExistence(timeout: 30))
        waitUntilGone(tagline)
        capture("2 Home")
        XCTAssertFalse(app.buttons["Admin panel"].exists, "Staff section visible while signed out")

        app.tabBars.buttons["Login"].tap()
        expectPage(app, "SAS Admin Login")
        capture("3 Login")

        app.tabBars.buttons["Report"].tap()
        expectPage(app, "Animal Cruelty Case Registration")
        capture("4 Report")

        app.tabBars.buttons["Track"].tap()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 60))
        sleep(8)
        capture("5 Track")

        app.tabBars.buttons["Donate"].tap()
        XCTAssertTrue(app.buttons["Open the donation page"].waitForExistence(timeout: 10))
        capture("6 Donate")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.buttons["Track my case"].waitForExistence(timeout: 10))
        app.buttons["Pet negligence"].tap()
        let back = app.navigationBars.buttons["Back"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        sleep(8)
        capture("7 Category page")
        back.tap()
        XCTAssertTrue(report.waitForExistence(timeout: 10))
    }

    private func expectPage(_ app: XCUIApplication, _ text: String) {
        let match = app.webViews.staticTexts
            .matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 90), "'\(text)' not found")
    }

    private func waitUntilGone(_ element: XCUIElement) {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        wait(for: [gone], timeout: 15)
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
