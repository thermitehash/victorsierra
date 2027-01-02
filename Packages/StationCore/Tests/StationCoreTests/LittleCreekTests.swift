import XCTest
@testable import StationCore

/// The Chesapeake Bay posting: its places, its tide and its first case.
final class LittleCreekTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    private var elsewhere: [String] { ["Ludington", "Pentwater", "Manistee", "Mason", "Harbor One", "Lake Michigan", "Sector Lake", "Marquette", "Traverse", "29500", "County", "sheriff", "Muskegon", "breakwater", " lake"] }

    func testThePlacesAreWhereTheyShouldBe() {
        Coast.now = .littlecreek; let m = Coast.littlecreek, c = m.chart
        for p in m.waypoints { XCTAssertGreaterThan(c.depth(p), 3, "\(c.coordinate(p))") }
        for p in Array(m.landings.dropFirst()) + [Place.dock] { XCTAssertTrue(c.isWater(p), "\(c.coordinate(p))") }
        for t in m.towers + [m.hill, m.farLight] { XCTAssertFalse(c.isWater(t), "\(c.coordinate(t))") }
        for s in m.sites { XCTAssertLessThan(c.toLand(s), 700) }
        for l in Landing.allCases {
            XCTAssertNotNil(Router.route(from: m.entrance, to: l.position), l.name); XCTAssertNotNil(Router.route(from: Place.dock, to: l.position), l.name)
            XCTAssertLessThan(Roads.ambulance[l.rawValue].last!.distance(to: l.position), 1700, l.name)
        }
        for (a, b) in zip(Roads.sites, m.sites) { XCTAssertLessThan(a.distance(to: b), 1100) }
        XCTAssertEqual(Place.airStation.distance(to: Place.dock) / Unit.nm, 39, accuracy: 3); XCTAssertEqual(Airfield.mason.name, "Norfolk International Airport")
        XCTAssertLessThan(Airfield.mason.position.distance(to: Place.dock), 4 * Unit.nm)
    }
    func testNothingSaidThereNamesAnotherStation() {
        for l in Script.all where Script.isHeard(l, on: .littlecreek) { for w in elsewhere where !(w == "breakwater" && l.id.hasPrefix("bw")) && !l.id.hasSuffix("@breakwater") { XCTAssertFalse(Script.local(l.template, .littlecreek).contains(w), "\(l.id): \(w)") } }
        // Each coast has as many airports as it has, and nothing picks from that list by number.
        for n in Script.lists.keys where n != "airport" { XCTAssertGreaterThanOrEqual(Script.list(n, .littlecreek).count, Script.list(n, .ludington).count, n) }
        // Its voices are its own, and a line of its own never lands under another station's names.
        let there = Script.recordings(at: .littlecreek); XCTAssertTrue(Set(Script.recordings.map(\.name)).isSuperset(of: there.map(\.name)))
        for r in there where [.rescue29, .county, .sector, .patrol, .harborOne, .family, .witness1, .sailboat].contains(r.speaker) { XCTAssertTrue(r.name.hasPrefix("littlecreek"), r.name) }
        for r in Script.recordings where !r.name.hasPrefix("littlecreek") && r.words.contains("Little Creek") { XCTAssertTrue([.station, .helo, .searchPlane, .pilot, .bridgePolice, .cruiseShip, .sportFisher, .cutter, .coalShip, .boater].contains(r.speaker), r.words) }
    }
    /// The sea rises and falls twice a day, by as much as it does there. The surface current turns with it, but the rivers' water running out on top can
    /// drown a weak flood, so some turns are missing at the smallest tides.
    func testTheTideRisesTwiceADay() {
        Coast.now = .littlecreek; let tide = Coast.littlecreek.tide!, spot = Coast.littlecreek.tidePlace.position, u = Vec.polar(Coast.littlecreek.floodToward, 1)
        for (month, day) in [(1, 15), (4, 9), (7, 4), (12, 4)] {
            let w = Weather(month: month, day: day, speedKnots: Array(repeating: 5, count: 49), fromDegrees: Array(repeating: 0, count: 49), waterC: 15, visibilityNM: 10)
            var turns = 0, highs = 0, most = 0.0, last = 0.0, heights: [Double] = []
            for t in stride(from: 0.0, to: 48 * 3600, by: 300) {
                let m = tide.moment(t, w), v = tide.current(spot, m), a = v.x * u.x + v.y * u.y
                if last != 0, (a > 0) != (last > 0) { turns += 1 }; last = a; most = max(most, v.length / Unit.knot); heights.append(m.height)
            }
            for i in 1..<(heights.count - 1) where heights[i] > heights[i - 1] && heights[i] >= heights[i + 1] { highs += 1 }
            XCTAssertTrue((3...4).contains(highs), "\(highs) highs in two days"); XCTAssertTrue((3...8).contains(turns), "\(month)/\(day): \(turns) turns"); XCTAssertTrue((0.8...3).contains(most), "\(most) knots")
            XCTAssertTrue((0.5...1.4).contains(heights.max()! - heights.min()!), "\(heights.max()! - heights.min()!) m")
        }
    }
    /// The same numbers as NOAA's own forecast for December 20, 2026, read once from its files: east and north, m/s, hour by hour from midnight universal time.
    func testTheTideMatchesNOAA() {
        Coast.now = .littlecreek; let tide = Coast.littlecreek.tide!, p = SeaChart.littlecreek.position(latitude: 36.9745, longitude: -76.109)
        let w = Weather(month: 12, day: 19, speedKnots: Array(repeating: 5, count: 49), fromDegrees: Array(repeating: 0, count: 49), waterC: 10, visibilityNM: 10)
        var off = 0.0
        for (i, x) in Self.december20.enumerated() { let v = tide.current(p, tide.moment(Double(19 + x.0) * 3600, w)) - Vec(x.1, x.2); off += v.x * v.x + v.y * v.y; _ = i }
        XCTAssertLessThan((off / Double(Self.december20.count)).squareRoot(), 0.25)
    }
    func testDriftFollowsTheTideAndRunsBackward() {
        Coast.now = .littlecreek; var r = SeededRandom(seed: 4); let c = SeaChart.littlecreek
        let w = Weather(month: 7, day: 10, speedKnots: Array(repeating: 6, count: 49), fromDegrees: Array(repeating: 200, count: 49), waterC: 26, visibilityNM: 10)
        for (lat, lon) in [(36.975, -76.12), (37.04, -76.08), (36.95, -76.05)] {
            let d = Drifter(.person, current: .zero, &r), p = c.position(latitude: lat, longitude: lon), a = 36000.0, b = a + 3 * 3600
            let there = p + d.displacement(w, a, b, from: p), back = d.origin(of: there, w, a, b)
            XCTAssertLessThan(back.distance(to: p), 250, "the way back leads to the start")
            // Ten minute steps and one minute steps agree.
            var q = p; for k in 0..<180 { q += d.displacement(w, a + Double(k) * 60, a + Double(k + 1) * 60, from: q) }
            XCTAssertLessThan(q.distance(to: there), 150); XCTAssertGreaterThan(there.distance(to: p), 700)
        }
        var still = Drifter(.person, current: .zero, &r); still.isStill = true; XCTAssertEqual(still.displacement(w, 0, 9999, from: Coast.littlecreek.entrance), .zero)
    }
    func testTheStationKnowsTheTideAndTheLakesHaveNone() {
        let g = Game(seed: 3, edition: .phone, kind: .sinking, coast: .littlecreek), t = g.tide!
        XCTAssertTrue(["Slack", "Flooding", "Ebbing"].contains(t.state)); XCTAssertTrue((g.clock...(g.clock + 9 * 3600)).contains(t.slack)); XCTAssertLessThan(t.knots, 3.5)
        XCTAssertEqual(g.currents(at: [Place.harborEntrance]).count, 1)
        XCTAssertNil(Game(seed: 3, edition: .phone, kind: .sinking).tide); XCTAssertNil(Game(seed: 3, edition: .phone, coast: .marquette).tide)
    }
    func testTheFirstCasePlaysOut() {
        var ends: [String: Int] = [:], scores: [Int] = [], pinned = 0, told = 0, unheard = Set<String>()
        for seed in 1...60 {
            let g = Game(seed: UInt64(seed), edition: .phone, kind: .sinking, coast: .littlecreek), s = g.state.story!
            if let p = s.pinned { pinned += 1; XCTAssertGreaterThan(p, g.clock); XCTAssertGreaterThan(s.sinks, p) }
            XCTAssertNotNil(g.datum); XCTAssertNotNil(g.scene, "seed \(seed)")
            let r = AutoPlay.run(g, aircraft: seed % 2 == 0); XCTAssertTrue(g.isClosed, "seed \(seed)")
            ends[r.outcome.rawValue, default: 0] += 1; scores.append(r.score)
            if g.state.messages.contains(where: { $0.line.hasPrefix("skBridge") }) { told += 1 }
            for m in g.state.messages {
                for w in elsewhere { XCTAssertFalse(m.text.contains(w), m.text) }
                if let l = Script.all.first(where: { $0.id == m.line }), !l.speaker.isSilent, !Script.isHeard(l, on: .littlecreek) { unheard.insert(m.line) }
            }
            for i in g.review()?.items ?? [] { for w in elsewhere { XCTAssertFalse("\(i)".contains(w), "\(i)") } }
            let again = Game(state: g.state); XCTAssertEqual(again.state.coast, .littlecreek); XCTAssertEqual(again.state.messages, g.state.messages)
        }
        XCTAssertEqual(unheard, []); XCTAssertGreaterThan(pinned, 15); XCTAssertGreaterThan(told, 5)
        print("ENDS", ends, "pinned", pinned, "told", told, "score", scores.reduce(0, +) / scores.count, scores.sorted())
    }
    private static let december20: [(Double, Double, Double)] = [(-5, -0.19, -0.05), (-4, -0.30, 0.04), (-3, -0.33, 0.09), (-2, -0.30, 0.09), (-1, -0.14, 0.03), (0, 0.08, -0.08), (1, 0.26, -0.17), (2, 0.41, -0.25), (3, 0.61, -0.42), (4, 0.52, -0.39), (5, 0.35, -0.37), (6, 0.08, -0.25), (7, -0.16, -0.10), (8, -0.36, 0.04), (9, -0.42, 0.17), (10, -0.45, 0.25), (11, -0.36, 0.21), (12, -0.21, 0.16), (13, -0.02, 0.10), (14, 0.23, -0.00), (15, 0.43, -0.09), (16, 0.57, -0.19), (17, 0.64, -0.26), (18, 0.56, -0.30)]
}
