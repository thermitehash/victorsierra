import XCTest
import StationCore
@testable import VictorSierra

@MainActor
final class StormAppTests: XCTestCase {
    private func store() -> Store { Store(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)) }
    private func run(_ d: StormDesk, until done: () -> Bool) { var n = Date().addingTimeInterval(60); for _ in 0..<20_000 where !done() { n += 60; d.tick(n, 0.25) } }

    func testItIsPlayedAsPracticeInTestCopies() throws {
        let s = store(), m = GameModel(store: s, arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek), "this week it counts")
        m.openCareer(.special(.novemberStorm)); XCTAssertEqual(m.careerKeys(.special(.novemberStorm)).map(\.id), ["back", "go"])
        m.playStorm(isScored: true); XCTAssertNil(m.storm, "it only counts in its own week")
        m.playStorm(isScored: false); let d = try XCTUnwrap(m.storm); XCTAssertEqual(d.page, .intro); d.tick(Date().addingTimeInterval(60), 0.25); XCTAssertEqual(d.clock, StormGame.opens, "time waits for BEGIN")
        d.begin(); XCTAssertEqual(d.rate, .live); d.pressReply(); XCTAssertEqual(d.page, .reply); d.reply(0); XCTAssertEqual(d.page, .log)
        d.give(.plane); let calls = d.messages; m.closeStorm(); XCTAssertNil(m.storm); XCTAssertEqual(m.screen, .career(.special(.novemberStorm)))
        // It waits where it was left, also after the app is closed.
        let again = GameModel(store: s, arguments: []); again.playStorm(isScored: false); let e = try XCTUnwrap(again.storm); XCTAssertEqual(e.messages, calls); XCTAssertEqual(e.page, .log)
        e.give(.suspend); XCTAssertEqual(e.page, .log, "nothing to suspend yet")
    }
    func testAWholeCaseLeavesNoTrace() throws {
        let s = store(), m = GameModel(store: s, arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek))
        m.playStorm(isScored: false); let d = try XCTUnwrap(m.storm); d.begin(); d.give(.plane)
        d.setRate(.fast); d.setRate(.fast)
        run(d) { d.game.asksForArea != nil || d.review != nil }
        XCTAssertEqual(d.game.asksForArea, .plane); d.reply(0); XCTAssertEqual(d.page, .area)
        d.moveArea(to: StormChart.shared.place("Sault Ste. Marie") + Vec(-3000, -8000)); XCTAssertFalse(d.canSendArea); d.moveArea(to: StormGame.lastKnown); d.sendArea(); XCTAssertEqual(d.page, .log)
        XCTAssertEqual(d.game.state.crews[.plane]?.area?.center, StormGame.lastKnown)
        d.give(.suspend); XCTAssertEqual(d.page, .suspend, "it asks first"); d.give(.suspend); let r = try XCTUnwrap(d.review); XCTAssertEqual(d.rate, .paused)
        XCTAssertEqual(r.items.reduce(0) { $0 + $1.outOf }, 100); m.closeStorm()
        XCTAssertNil(s.loadStorm()); XCTAssertTrue(m.career.records.isEmpty); XCTAssertTrue(m.eventLog.tries.isEmpty); XCTAssertEqual(m.screen, .career(.special(.novemberStorm)))
    }
    func testSpeedWaitsForQuestions() throws {
        let m = GameModel(store: store(), arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek)); m.playStorm(isScored: false); let d = try XCTUnwrap(m.storm); d.begin(); d.setRate(.fast)
        let later = Date().addingTimeInterval(600); XCTAssertNotNil(d.prompt); XCTAssertEqual(d.pace(later), .live); d.setRate(.fast); XCTAssertEqual(d.pace(later), .fast, "pressed again, it goes on without the answer"); XCTAssertEqual(d.pace(Date()), .live, "the call is still being read")
        m.leave(); XCTAssertEqual(d.rate, .paused); m.resume(); XCTAssertEqual(d.rate, .fast)
    }
    func testTheChartFillsItsWindow() {
        let c = StormChart.shared
        for s in [CGSize(width: 522, height: 368), CGSize(width: 570, height: 402), CGSize(width: 380, height: 375)] {
            var v = StormView.start(s); XCTAssertTrue(CGRect(origin: .zero, size: s).contains(v.point(StormGame.lastKnown, s))); XCTAssertTrue(CGRect(origin: .zero, size: s).contains(v.point(c.place("Sault Ste. Marie"), s)), "\(s)")
            for m in [1.0, 100, 9999] { for x in [-1e6, 1e6] { v.metres = m; v.center = Vec(x, x); v.settle(s); let a = v.place(.zero, s), b = v.place(CGPoint(x: s.width, y: s.height), s); XCTAssertGreaterThanOrEqual(a.x, -1); XCTAssertLessThanOrEqual(a.y, c.height + 1); XCTAssertLessThanOrEqual(b.x, c.width + 1); XCTAssertGreaterThanOrEqual(b.y, -1) } }
        }
    }
    func testAStormThatCannotBeReadIsSetAside() throws {
        let s = store(), m = GameModel(store: s, arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek)); m.playStorm(isScored: false); m.storm?.begin(); m.closeStorm()
        let f = s.folder.appending(path: "storm.json"); try Data("not a case".utf8).write(to: f); XCTAssertNil(s.loadStorm())
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: s.folder.path).contains { $0.hasPrefix("unread-storm-") })
    }
    /// Only what the player has heard or ordered changes the music.
    func testTheMusicFollowsWhatWasHeard() {
        let g = StormGame(year: 2027); func now(_ since: Double? = nil) -> StormMusic.Cue? { StormMusic.cue(g.state, sinceCut: since) }
        XCTAssertEqual(now(), .init(section: .quiet, level: 1)); g.give(.plane); XCTAssertEqual(now()?.section, .building)
        while !g.state.messages.contains(where: { $0.line == "mayday" }) { g.advance(30) }; XCTAssertEqual(now()?.section, .rising)
        while !g.state.messages.contains(where: { $0.line == "cut" }) { g.advance(30) }; XCTAssertNil(now(2)); XCTAssertEqual(now(30), .init(section: .building, level: 0.5))
        g.give(.suspend); XCTAssertNil(now(30))
    }
}
