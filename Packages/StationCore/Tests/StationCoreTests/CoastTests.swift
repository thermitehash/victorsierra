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
    /// Names that belong to Ludington.
    private var elsewhere: [String] { ["Ludington", "Pentwater", "Manistee", "Stearns", "Buttersville", "Big Sable", "Lake Michigan", "Mason", "Harbor One", "Wolverine"] }
    func testNothingSaidAtMarquetteNamesLudington() {
        for l in Script.lines where Script.isHeard(l, on: .marquette) { for w in elsewhere { XCTAssertFalse(Script.local(l.template, .marquette).contains(w), l.id) } }
        for n in Script.lists.keys { XCTAssertEqual(Script.list(n, .marquette).count, Script.list(n, .ludington).count, n) }
        Coast.now = .marquette
        for l in Landing.allCases { XCTAssertLessThan(Roads.ambulance[l.rawValue].last!.distance(to: l.position), 1700, l.name) }
        for (a, b) in zip(Roads.sites, Coast.marquette.sites) { XCTAssertLessThan(a.distance(to: b), 1100) }
    }
    func testCasesPlayOutAtMarquette() {
        var ends: [Outcome: Int] = [:], areas: [Double] = []
        for seed in 1...40 {
            let g = Game(seed: UInt64(seed), edition: .phone, coast: .marquette); let t = g.truthForTesting
            XCTAssertTrue(SeaChart.marquette.startsCases(t.kayakPosition)); XCTAssertNotNil(Router.route(from: Coast.now.entrance, to: t.kayakPosition), "seed \(seed) can't be reached")
            areas.append(Double(g.probabilityMap?.columns ?? 0)); XCTAssertNotNil(g.datum)
            g.perform(.launch); g.perform(.patrol); g.perform(.helicopter); g.perform(.harborOne); XCTAssertTrue(g.assets.isEmpty); XCTAssertNil(g.state.harborOne)
            XCTAssertTrue(Game.onlyLudington.isDisjoint(with: g.orders)); XCTAssertNil(g.ferry); XCTAssertTrue(g.passing.isEmpty)
            XCTAssertGreaterThan(g.patrolPath(nearKayak: false).count, 4, "seed \(seed)")
            for q in g.patrolPath(nearKayak: false) { XCTAssertTrue(SeaChart.marquette.isWater(q)) }
            for _ in 0..<200 where !g.isClosed { _ = g.advance(240) }
            if let o = g.state.outcome { ends[o, default: 0] += 1 }
            let again = Game(state: g.state); XCTAssertEqual(again.state.coast, .marquette); XCTAssertEqual(again.state.messages, g.state.messages)
            for m in g.state.messages { for w in elsewhere { XCTAssertFalse(m.text.contains(w), m.text) } }
            for r in g.review()?.items ?? [] { for w in elsewhere { XCTAssertFalse("\(r)".contains(w), "\(r)") } }
        }
        print("ENDS", ends)
    }
    func testACaseGoesBackToItsOwnCoast() {
        let a = Game(seed: 5, edition: .phone, coast: .marquette), b = Game(seed: 5, edition: .phone); XCTAssertEqual(Coast.now.id, .ludington)
        a.advance(10); XCTAssertEqual(Coast.now.id, .marquette); b.advance(10); XCTAssertEqual(Coast.now.id, .ludington); XCTAssertNil(b.state.coast)
    }
}
