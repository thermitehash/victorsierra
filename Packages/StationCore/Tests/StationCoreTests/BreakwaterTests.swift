import XCTest
@testable import StationCore

/// Up close the chart shows the real breakwaters, so nothing may sail or drift through them.
final class BreakwaterTests: XCTestCase {
    func testNobodyCrossesABreakwater() {
        let c = SeaChart.ludington; var sides = [0, 0], closed = 0, planned = 0
        XCTAssertNotNil(Router.route(from: Place.harborEntrance, to: Story.beside(Place.breakwaterLight, along: 300, out: -40)))
        for seed in 0..<30 {
            let g = Game(seed: UInt64(seed), edition: .phone, kind: .breakwater), s = g.state.story!
            sides[s.isLakeSide ? 1 : 0] += 1
            let from = Story.beside(Place.breakwaterLight, along: 240, out: s.isLakeSide ? 60 : -40)
            XCTAssertFalse(c.crossesBreakwater(from, g.state.truth.position), "seed \(seed) starts on the wrong side")
            g.reply(0); g.perform(.launch)
            var last = g.state.boat.position, person = g.state.truth.position
            for _ in 0..<720 where !g.isClosed {
                g.advance(5)
                if g.state.boat.phase == .standingBy, let p = g.suggestion()?.plan { planned += 1; XCTAssertNil(g.objection(to: p)); _ = g.order(p) }
                let b = g.state.boat.position, q = g.state.truth.position
                if last.distance(to: b) < 400 { XCTAssertFalse(c.crossesBreakwater(last, b), "seed \(seed): the boat ran over the breakwater, \(g.state.boat.phase) \(Place.c.coordinate(last)) \(Place.c.coordinate(b)) \(g.state.boat.route.map { Place.c.coordinate($0) })") }
                XCTAssertFalse(c.crossesBreakwater(person, q), "seed \(seed): the swimmer drifted through")
                last = b; person = q
            }
            if g.isClosed { closed += 1 }
        }
        XCTAssertGreaterThan(sides.min()!, 8); XCTAssertGreaterThan(planned, 10)
        print("sides", sides, "closed", closed, "plans", planned)
    }
}
