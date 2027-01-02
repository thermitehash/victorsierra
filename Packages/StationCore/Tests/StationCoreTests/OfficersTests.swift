import XCTest
@testable import StationCore

/// Heather: "Show deputies or other Leo on map like the ambulance if relevant." Whoever is said to be on the way is on the chart, and nobody else.
final class OfficersTests: XCTestCase {
    private typealias Case = (coast: Coast.ID, kind: CaseKind, seeds: ClosedRange<UInt64>)
    /// What sends them, and how long after it they are there or have called back.
    private static let calls: Set<String> = ["countyRoger", "bwDeputiesRoger", "prDeputiesRoger", "hxCountyWait", "hxDeputiesRoger", "rgRoger", "lcvRampWait", "lcqBeach", "lcrReport", "lctWhere", "skBridgeSeen"]
    private static let medics: Set<String> = ["lcxMedic", "lcqBeach"]
    /// Plays a case by chance, asking for every officer there is, and looks at the chart every ten seconds.
    private func play(_ c: Case, _ seed: UInt64, _ look: (Game, [LandVehicle]) -> Void) {
        let g = Game(seed: seed, edition: .phone, kind: c.kind, coast: c.coast); var r = SeededRandom(seed: seed)
        while !g.isClosed, g.clock < g.state.opened + 1.2 * 3600 {
            if let p = g.question { g.reply(Int(r.uniform(0, Double(p.replies.count) - 0.01))) }
            for o in g.orders where ![.suspend, .recall, .assist, .search, .pattern].contains(o) && g.available(o).allowed && (o != .launch || g.clock > g.state.opened + 900) { g.perform(o); break }
            g.advance(10); if !g.isClosed { look(g, g.landVehicles) }
        }
    }
    private func check(_ cases: [Case], sees wanted: Set<String>) {
        var seen: Set<String> = []
        for c in cases { for seed in c.seeds {
            var last: [String: Vec] = [:], handled = 0
            play(c, seed) { g, all in
                let name = "\(c.coast) \(c.kind) \(seed)", officers = all.filter { $0.kind != .ambulance }, told = Set(g.state.messages.map(\.line))
                if !officers.isEmpty { XCTAssertFalse(told.isDisjoint(with: Self.calls.union(["car"])), name) }
                for m in g.state.messages.dropFirst(handled) where g.state.handover == nil {
                    if Self.calls.contains(m.line), m.id >= g.state.messages.count - 4 { seen.insert(m.line); XCTAssertFalse(officers.isEmpty, "\(name) after \(m.line)") }
                    if Self.medics.contains(m.line), m.id >= g.state.messages.count - 4 { seen.insert(m.line); XCTAssertTrue(all.contains { $0.kind == .ambulance }, "\(name) after \(m.line)") }
                }
                handled = g.state.messages.count
                for v in all {
                    XCTAssertTrue(Coast.now.chart.contains(v.position), name); XCTAssertFalse(v.title.isEmpty || v.second.isEmpty, name); XCTAssertEqual(v.letter.count, 1)
                    // Nobody jumps: at most sixty miles an hour between two looks, for those still on the way.
                    let k = "\(v.title) \(v.second)"; if v.kind != .ambulance, !v.road.isEmpty || !v.foot.isEmpty, let p = last[k] { XCTAssertLessThan(p.distance(to: v.position), 280, "\(name) \(k)") }; last[k] = v.position
                }
            }
        } }
        XCTAssertEqual(wanted.subtracting(seen), [])
    }
    func testDeputiesAtLudingtonAreOnTheChart() {
        check([(.ludington, .kayak, 1...3), (.ludington, .breakwater, 1...3), (.ludington, .pier, 1...2), (.ludington, .hoax, 1...3), (.ludington, .floatie, 1...2)], sees: ["countyRoger", "bwDeputiesRoger", "prDeputiesRoger", "hxCountyWait", "hxDeputiesRoger", "rgRoger"])
    }
    func testDeputiesAtMarquetteAreOnTheChart() { check([(.marquette, .kayak, 1...2)], sees: ["countyRoger"]) }
    func testPoliceAtLittleCreekAreOnTheChart() {
        check([(.littlecreek, .lynnhaven, 1...2), (.littlecreek, .squall, 1...3), (.littlecreek, .rocks, 1...1), (.littlecreek, .truck, 1...2), (.littlecreek, .crossing, 1...1), (.littlecreek, .sinking, 1...2)], sees: ["lcvRampWait", "lcrReport", "lctWhere"])
    }
    /// The weekly events are the only place where a swimmer is lost off Marquette's breakwater.
    func testDeputiesAtMarquettesBreakwaterAreOnTheChart() {
        let w = (0..<60).map { WeeklyEvent.on(week: $0) }.first { $0.kind == .breakwater }!, g = w.game(); var seen = false
        while !g.isClosed, g.clock < g.state.opened + 2400, !seen {
            if let p = g.question { g.reply(p.replies.firstIndex { ($0.tag ?? "").hasPrefix("deputies") } ?? 0) } else if g.orders.contains(.deputies), g.available(.deputies).allowed { g.perform(.deputies) }
            g.advance(5); if g.state.messages.contains(where: { $0.line == "bwDeputiesRoger" }) { seen = true; XCTAssertTrue(g.landVehicles.contains { $0.kind == .officers && $0.letter == "D" }) }
        }
        XCTAssertTrue(seen)
    }
    /// The deputy's way round the beaches is the same whatever beach the kayak left from, so it can't be read as a hint.
    func testTheWayRoundTheBeachesGivesNothingAway() {
        for c in [Coast.ID.ludington, .marquette, .littlecreek] {
            var starts = Set<Int>(), ways = Set<String>()
            for seed in 1...12 as ClosedRange<UInt64> {
                let g = Game(seed: seed, edition: .phone, coast: c); XCTAssertTrue(g.landVehicles.isEmpty); g.perform(.county); let from = g.clock
                while !g.isClosed, g.clock < from + 60, !g.state.messages.contains(where: { $0.line == "countyRoger" }) { g.advance(1) }
                let v = g.landVehicles; XCTAssertEqual(v.count, 1); starts.insert(g.state.truth.launchSite); ways.insert("\(v[0].road.count) \(v[0].title) \(v[0].second)")
            }
            XCTAssertEqual(ways.count, 1, "\(c)"); XCTAssertGreaterThan(starts.count, 1)
            for s in Roads.sites { XCTAssertLessThan(Roads.beaches.map { $0.distance(to: s) }.min()!, 30) }
        }
    }
    /// Walks stay on the wall or on land, and roads stay on land.
    func testTheyWalkAndDriveWherePeopleCan() {
        for c in [Coast.ludington, .marquette] {
            Coast.now = c; let b = Roads.toBreakwater; XCTAssertLessThan(b.foot.last!.distance(to: Place.breakwaterLight), 200); XCTAssertEqual(b.foot.first!.distance(to: b.road.last!), 0, accuracy: 0.1)
            XCTAssertLessThan(Roads.length(b.foot), 1700); XCTAssertGreaterThan(Roads.length(b.foot), 300)
        }
        Coast.now = .ludington; let l = Roads.bigSable; XCTAssertLessThan(l.foot.last!.distance(to: Coast.ludington.farLight), 60)
        for i in 0...40 { XCTAssertFalse(Coast.ludington.chart.isWater(Roads.along(l.foot, Double(i) / 40)), "\(i)") }
    }
}
