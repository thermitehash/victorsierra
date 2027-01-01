import XCTest
@testable import StationCore

/// Heather: "They have flir which works in fog and night sun. Make both in game. But keep to realism first."
final class NightSearchTests: XCTestCase {
    private func air(_ wind: Double = 5, see: Double = 10, hour: Double = 2, _ k: Target = .person, jacket: Double = 1) -> Double {
        let w = Weather(month: 7, day: 1, speedKnots: Array(repeating: wind, count: 49), fromDegrees: Array(repeating: 90, count: 49), waterC: 18, visibilityNM: see)
        return Spotting.sweepWidth(w, hour * 3600, k, lifeJacket: jacket, air: true) / Unit.nm
    }
    func testPublishedTableAtNight() {
        // Table H-32, lit, with a life jacket: 0.6, with no moon 0.9, seas under 3 feet 1.2, no whitecaps 1.1.
        XCTAssertEqual(air(), 0.6 * 0.9 * 1.15, accuracy: 0.01)
        XCTAssertGreaterThan(air(), 3 * air(jacket: 0), "reflective tape is what the light finds")
        XCTAssertGreaterThan(air(), air(hour: 13), "a life jacket shows better in the light than by day, as in the tables")
        XCTAssertLessThan(air(hour: 2, .raft), air(hour: 13, .raft)); XCTAssertLessThan(air(hour: 2, .sailboat), air(hour: 13, .sailboat))
        XCTAssertLessThan(air(20), air(5))
    }
    func testFogStopsLightAndCamera() {
        for k in [Target.person, .raft, .powerboat] {
            var last = 0.0
            for see in [0.1, 0.25, 0.4, 0.66, 1, 2, 5, 10] { let now = air(see: see, k); XCTAssertGreaterThanOrEqual(now, last - 1e-9, "\(k) \(see)"); last = now }
            XCTAssertLessThan(air(see: 0.15, k), air(see: 10, k) * 0.35, "\(k)"); XCTAssertLessThan(air(see: 0.15, k), 0.3); XCTAssertGreaterThan(air(see: 0.15, k), 0.02)
        }
        XCTAssertEqual(NightSearch.heatReach(0.2), 0.2, accuracy: 1e-9); XCTAssertGreaterThan(NightSearch.heatReach(0.66), 1.3)
    }
    func testClearDayIsUnchanged() { XCTAssertEqual(air(hour: 13, jacket: 0), 0.1, accuracy: 0.001); XCTAssertEqual(air(hour: 13), 0.4, accuracy: 0.001); XCTAssertEqual(air(hour: 13, .raft), 2.2, accuracy: 0.001) }
    /// The light and the heat picture say nothing the crew hasn't called in, and the page says what is on.
    func testLookInACase() throws {
        var lit = 0, found = 0
        for seed in 1...12 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .overboard); g.perform(.helicopter)
            for _ in 0..<2200 where !g.isClosed {
                g.advance(10); guard let a = g.assets.last(where: { $0.kind == .helicopter }) else { continue }
                if a.phase == .searching { XCTAssertNil(g.heatSubject); let l = try XCTUnwrap(g.look(of: a)); XCTAssertEqual(g.card(.helicopter)?.look, l.words); if l.light { lit += 1; XCTAssertTrue(g.state.weather.isDark(g.clock)) } }
                if a.phase == .working, a.sighted != nil { XCTAssertNotNil(g.heatSubject); found += 1 }
                if [.coming, .leaving].contains(a.phase) { XCTAssertNil(g.look(of: a)) }
            }
        }
        XCTAssertGreaterThan(lit, 0); XCTAssertGreaterThan(found, 0)
    }
    /// It flies to where its search starts. It used to appear there, up to 17 miles away.
    func testTheAircraftNeverJumps() {
        for k in [CaseKind.overboard, .overdue] { for seed in 1...4 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); g.perform(.harborOffice); var last: Asset?
            for _ in 0..<2200 where !g.isClosed {
                if g.state.prompt != nil { g.reply(0) }; if g.available(.helicopter).allowed { g.perform(.helicopter) }; g.advance(10)
                let a = g.assets.last { $0.kind == .helicopter }
                if let a, let b = last, a.phase == .searching, [.coming, .searching].contains(b.phase) { XCTAssertLessThan(a.position.distance(to: b.position), Tuning.heloKnots * Unit.knot * 10 * 1.1, "\(k) \(seed)") }
                last = a
            }
        } }
    }
}
