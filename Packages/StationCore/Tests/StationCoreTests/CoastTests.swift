import XCTest
@testable import StationCore

final class CoastTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    func testMarquetteIsWhereItShouldBe() {
        let m = Coast.marquette, c = m.chart
        for p in [m.entrance] + m.waypoints + m.landings { XCTAssertGreaterThan(c.depth(p), 2, "\(c.coordinate(p))") }
        XCTAssertFalse(c.isWater(m.station)); for t in m.towers + [m.hill] { XCTAssertFalse(c.isWater(t)) }
        let q = c.coordinate(m.breakwaterLight); XCTAssertEqual(q.latitude, 46.53389, accuracy: 1e-6); XCTAssertEqual(q.longitude, -87.37472, accuracy: 1e-6)
        for s in m.sites { XCTAssertLessThan(c.toLand(s), 400) }
        Coast.now = m; XCTAssertNotNil(Router.route(from: m.entrance, to: m.landings[2]), "round the points to Big Bay")
        XCTAssertGreaterThan(c.toLand(c.position(latitude: 46.75, longitude: -87.1)), 20_000)
    }
    func testCasesPlayOutAtMarquette() {
        var ends: [Outcome: Int] = [:], areas: [Double] = []
        for seed in 1...40 {
            let g = Game(seed: UInt64(seed), edition: .phone, coast: .marquette); let t = g.truthForTesting
            XCTAssertTrue(SeaChart.marquette.startsCases(t.kayakPosition)); XCTAssertNotNil(Router.route(from: Coast.now.entrance, to: t.kayakPosition), "seed \(seed) can't be reached")
            areas.append(Double(g.probabilityMap?.columns ?? 0)); XCTAssertNotNil(g.datum)
            g.perform(.launch); g.perform(.patrol)
            XCTAssertGreaterThan(g.patrolPath(nearKayak: false).count, 4, "seed \(seed)")
            for q in g.patrolPath(nearKayak: false) { XCTAssertTrue(SeaChart.marquette.isWater(q)) }
            for _ in 0..<200 where !g.isClosed { _ = g.advance(240) }
            if let o = g.state.outcome { ends[o, default: 0] += 1 }
            XCTAssertEqual(Game(state: g.state).state.coast, .marquette)
        }
        print("ENDS", ends)
    }
    func testACaseGoesBackToItsOwnCoast() {
        let a = Game(seed: 5, edition: .phone, coast: .marquette), b = Game(seed: 5, edition: .phone); XCTAssertEqual(Coast.now.id, .ludington)
        a.advance(10); XCTAssertEqual(Coast.now.id, .marquette); b.advance(10); XCTAssertEqual(Coast.now.id, .ludington); XCTAssertNil(b.state.coast)
    }
}
