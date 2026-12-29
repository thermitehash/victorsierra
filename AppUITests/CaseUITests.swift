import XCTest

final class CaseUITests: XCTestCase {
    /// Play the opening the way a person would: take the call, launch, plan, send.
    @MainActor func testPlayTheOpening() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh"]; app.launch()
        let primary = app.buttons["primary"], secondary = app.buttons["secondary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 20)); primary.tap()          // NEW CASE
        primary.tap(); app.buttons["reply0"].firstMatch.tap()                        // REPLY, ask about the kayak
        secondary.tap(); app.buttons["order-launch"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Launch for a person'")).firstMatch.waitForExistence(timeout: 5) || app.otherElements.containing(NSPredicate(format: "label CONTAINS 'Launch for a person'")).firstMatch.exists)
        // Run fast until the boat is outside and asks for a plan.
        let order = app.buttons["order-search"]; var ready = false
        for _ in 0..<40 where !ready {
            app.buttons["time2"].tap(); app.buttons["time2"].tap(); sleep(1)
            // Pause first: a radio call closes the orders page, and at speed one can land between looking and tapping.
            app.buttons["time0"].tap()
            secondary.tap(); ready = order.waitForExistence(timeout: 2) && order.isEnabled
            if !ready { primary.tap() }
        }
        XCTAssertTrue(ready); order.tap()
        XCTAssertTrue(app.staticTexts["chance"].waitForExistence(timeout: 5)); primary.tap()         // SEND
        XCTAssertTrue(app.buttons["secondary"].waitForExistence(timeout: 5)); XCTAssertEqual(secondary.label, "ORDERS")
        // Put the radio away and bring it back.
        app.buttons["radio"].tap(); app.buttons["recenter"].tap(); XCTAssertFalse(secondary.exists && secondary.isHittable)
        app.buttons["radio"].tap(); XCTAssertTrue(secondary.waitForExistence(timeout: 5)); sleep(1); XCTAssertTrue(secondary.isHittable)
        // Leave and come back: the case is still there.
        app.terminate(); app.launchArguments = []; app.launch()
        XCTAssertTrue(primary.waitForExistence(timeout: 20)); XCTAssertEqual(primary.label, "CONTINUE")
    }
}
