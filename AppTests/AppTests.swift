import XCTest
import StationCore
@testable import VictorSierra

@MainActor
final class AppTests: XCTestCase {
    private func store() -> Store { var s = Store(); s.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString); return s }

    func testArtAndTypeAreInTheApp() {
        XCTAssertEqual(Art.boat[false]!.count, 24); XCTAssertEqual(Art.boat[true]!.count, 24); XCTAssertEqual(Art.kayak[false]!.count, 8)
        XCTAssertEqual(Art.load("chart", "jpg").size.width, 3513, accuracy: 3); XCTAssertEqual(Art.load("panel-night", "jpg").size.width, 891, accuracy: 2)
        for f in ["DINishVS-SemiBold", "DINishVS-Medium", "BarlowSemiCondensed-SemiBold", "BarlowSemiCondensed-Medium"] { XCTAssertNotNil(UIFont(name: f, size: 12), f) }
    }
    func testChartArtLinesUpWithTheRules() {
        // The art is 895 by 822 cells of 50 m; the rules grid covers the same ground.
        XCTAssertEqual(SeaChart.ludington.width, 44750, accuracy: 100); XCTAssertEqual(SeaChart.ludington.height, 41100, accuracy: 100)
        var v = Viewport(); let s = CGSize(width: 500, height: 393); v.settle(s)
        let p = v.position(CGPoint(x: 120, y: 60), s), q = v.point(p, s)
        XCTAssertEqual(q.x, 120, accuracy: 1e-6); XCTAssertEqual(q.y, 60, accuracy: 1e-6)
    }
    func testACaseIsSavedAndComesBack() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); m.reply(0); m.perform(.launch); m.leave()
        let again = GameModel(store: s, arguments: [])
        XCTAssertTrue(again.hasCase); XCTAssertEqual(again.game?.state.messages, m.game?.state.messages); XCTAssertEqual(again.screen, .home)
    }
    func testAnOutcomeGoesOnTheRecordAndStays() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); XCTAssertTrue(m.game!.state.isFirst); m.perform(.suspend); XCTAssertEqual(m.screen, .confirmSuspend); m.suspend()
        XCTAssertNotNil(m.review); XCTAssertNil(s.loadCase()); XCTAssertEqual(s.loadCareer().records.count, 1)
        m.putAwayReview(); m.newCase(); XCTAssertFalse(m.game!.state.isFirst)
        m.clearEverything(); XCTAssertTrue(s.loadCareer().records.isEmpty); XCTAssertNil(s.loadCase())
    }
    func testNightFollowsTheCase() {
        let m = GameModel(store: store(), arguments: []); m.settings.chart = .followCase; m.newCase()
        XCTAssertFalse(m.isNight(system: true)); m.settings.chart = .night; XCTAssertTrue(m.isNight(system: false))
        m.settings.chart = .phone; XCTAssertTrue(m.isNight(system: true)); XCTAssertFalse(m.isNight(system: false)); m.settings.chart = .followCase
    }
}
