import XCTest
@testable import StationCore
@testable import VictorSierra

/// What someone sees who has never played, and what Apple wants in the app before outside testers get it.
@MainActor
final class FirstTimeTests: XCTestCase {
    private func store() -> Store { var s = Store(); s.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString); return s }

    func testTheControlsComeBeforeTheFirstCallAndOnlyOnce() {
        let m = GameModel(store: store(), arguments: []), old = m.settings; defer { m.settings = old }
        m.settings.knowsHow = false
        m.showHowFirst { m.playCareer() }; XCTAssertEqual(m.screen, .howTo); XCTAssertFalse(m.hasCase); XCTAssertTrue(m.isAtMenu)
        // BACK starts nothing, and the page comes again.
        m.closeHow(); XCTAssertEqual(m.screen, .home); m.showHowFirst { m.playCareer() }; XCTAssertEqual(m.screen, .howTo)
        m.startAfterHow(); XCTAssertEqual(m.screen, .log); XCTAssertTrue(m.hasCase)
        m.suspend(); m.putAwayReview(); m.openMenu(); m.showHowFirst { m.screen = .record }; XCTAssertEqual(m.screen, .record)
        // From SETTINGS it only explains.
        m.screen = .settings; m.openHow(); XCTAssertNil(m.afterHow); m.closeHow(); XCTAssertEqual(m.screen, .settings)
    }
    func testAPlayerFromAnEarlierBuildIsNotStopped() {
        let s = store(), m = GameModel(store: s, arguments: []), old = m.settings; defer { m.settings = old }
        m.settings.knowsHow = false; m.newCase(); m.openMenu()
        m.showHowFirst { m.playCareer() }; XCTAssertEqual(m.screen, .log, "an open case goes straight on")
        m.suspend(); m.putAwayReview(); m.openMenu(); m.showHowFirst { m.playCareer() }; XCTAssertNotEqual(m.screen, .howTo)
    }
    /// The weekly event can be played once, so a new player must not use it up before seeing the controls.
    func testTheWeeksEventWaitsForTheControls() throws {
        let m = GameModel(store: store(), arguments: []), old = m.settings; defer { m.settings = old }
        m.settings.knowsHow = false; m.openEvent()
        try XCTUnwrap(m.careerKeys(.event).first { $0.id == "go" }).act(); XCTAssertEqual(m.screen, .howTo); XCTAssertEqual(m.status(of: m.thisWeek), .ready)
        m.closeHow(); XCTAssertEqual(m.screen, .career(.event))
        try XCTUnwrap(m.careerKeys(.event).first { $0.id == "go" }).act(); m.startAfterHow(); XCTAssertTrue(m.isEvent)
    }
    /// A new player reads slowly, so the list of orders must not vanish because someone made a report.
    func testOrdersStayOpenThroughAReportButNotAQuestion() throws {
        let m = GameModel(store: store(), arguments: []); m.newCase(); let g = m.game!
        XCTAssertNotNil(g.question); m.pressOrders(); m.callArrived(); XCTAssertEqual(m.screen, .orders, "that question was there before")
        m.reply(0); for _ in 0..<2000 where g.question != nil { g.advance(1) }
        XCTAssertNil(g.question); m.pressOrders(); m.callArrived(); XCTAssertEqual(m.screen, .orders, "a report asks nothing")
        for _ in 0..<7200 where g.question == nil && !g.isClosed { g.advance(1) }
        try XCTSkipIf(g.question == nil, "nobody asked anything more"); m.callArrived(); XCTAssertEqual(m.screen, .log)
    }
    func testThePrivacyManifestIsInTheApp() throws {
        let u = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let p = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: u), format: nil) as? [String: Any])
        XCTAssertEqual(p["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual(Set((p["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []).compactMap { $0["NSPrivacyAccessedAPIType"] as? String }), ["NSPrivacyAccessedAPICategoryUserDefaults", "NSPrivacyAccessedAPICategoryFileTimestamp"])
    }
}
