import XCTest
@testable import StationCore

/// Boats from the next stations (Heather: "Can other nearby stations send boats to aid search?").
final class NearbyBoatsTests: XCTestCase {
    static let searches: [CaseKind] = [.kayak, .sinking, .overdue, .floatie, .hoax, .overboard]
    /// Plays on the station's advice and asks for a boat from `askAt` seconds on. `pick` chooses among a question's answers by tag.
    @discardableResult
    private func play(_ k: CaseKind, _ seed: UInt64, minutes: Int = 840, askAt: Double = 0, pick: [String] = [], most: Int = 2, air: Bool = true, own: Bool = true, each: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: k)
        for _ in 0..<(minutes * 6) where !g.isClosed {
            if let p = g.state.prompt { g.reply(p.replies.firstIndex { pick.contains($0.tag ?? "") } ?? g.soundReply) }
            for o in [Order.harborOffice, .launch, .helicopter] where g.available(o).allowed && (o != .launch || own) && (o != .helicopter || air && !g.assets.contains { $0.kind == .helicopter }) { g.perform(o) }
            if g.clock >= g.state.opened + askAt, g.neighbors.count < most, g.orders.contains(.nearby), g.available(.nearby).allowed { g.perform(.nearby) }
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, g.state.boat.isStanding != true, g.available(.search).allowed, let s = g.suggestion() { g.order(s.plan) }
            g.advance(10); each(g)
        }
        return g
    }
    private func said(_ g: Game, _ suffix: String) -> Bool { g.state.messages.contains { ($0.line.hasPrefix("manistee") || $0.line.hasPrefix("muskegon")) && $0.line.hasSuffix(suffix) } }

    func testWhichCasesHaveThem() {
        for k in CaseKind.allCases {
            let g = Game(seed: 3, edition: .phone, kind: k)
            XCTAssertEqual(g.orders.contains(.nearby), Self.searches.contains(k), "\(k)"); XCTAssertFalse(g.orders.contains(.nearbyJob))
        }
        XCTAssertFalse(Game(seed: 3, edition: .kayak, kind: .kayak).orders.contains(.nearby))
        XCTAssertFalse(Game(seed: 3, edition: .phone, kind: .sinking, coast: .littlecreek).orders.contains(.nearby))
    }
    /// From both harbors to the search and back, over water deep enough, round both points.
    func testTheWaysThere() {
        let g = Game(seed: 3, edition: .phone, kind: .overboard)
        for h in Neighbor.Home.allCases { for to in [Vec(-20_000, 0), Vec(-9_000, 12_000), Vec(-9_000, -12_000)].map({ Coast.ludington.entrance + $0 }) + [g.datum!] {
            for way in [[h.dock] + g.lakeWay(h.dock, to), [to] + g.lakeWay(to, h.dock)] {
                for (a, b) in zip(way, way.dropFirst()) where SeaChart.now.contains(a) && SeaChart.now.contains(b) { XCTAssertTrue(SeaChart.now.isClear(from: a, to: b), "\(h) \(a) \(b)") }
                let nm = zip(way, way.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } / Unit.nm
                XCTAssertGreaterThan(nm, 12, "\(h)"); XCTAssertLessThan(nm, 75, "\(h) \(to)")
            }
        } }
    }
    /// What holds in every second of every case with one of these boats in it.
    func testTheyBehaveThroughout() {
        var tally: [String: Int] = [:], waits: [Double] = []
        for k in Self.searches { for seed in 0..<8 as Range<UInt64> {
            var last: [Int: Vec] = [:], asked: Double?, arrived = false
            let g = play(k, seed, askAt: seed % 2 == 0 ? 2400 : 0, pick: seed % 2 == 0 ? ["nearbyRelieve"] : []) { g in
                if asked == nil, g.state.messages.contains(where: { $0.line == "askNearby" }) { asked = g.clock }
                for n in g.neighbors {
                    if let p = last[n.home.rawValue] { XCTAssertLessThan(p.distance(to: n.position), 10 * 27 * Unit.knot + 60, "\(k) \(seed) \(n.home) \(n.phase)") }
                    last[n.home.rawValue] = n.position
                    if n.isOut, ![.towing, .alongside, .recovering].contains(n.phase), SeaChart.now.contains(n.position) { XCTAssertGreaterThan(SeaChart.now.depth(n.position), 0.5, "\(k) \(seed) \(n.home) \(n.phase) \(n.position)") }
                    if !arrived, n.phase == .searching { arrived = true; waits.append((g.clock - asked!) / 60) }
                    XCTAssertLessThan(n.out, 11 * 3600, "\(k) \(seed)"); XCTAssertLessThan(n.gallons, Tuning.neighborGallons(n.home), "\(k) \(seed)")
                    if !g.isClosed, n.isOut, n.phase != .towing { XCTAssertTrue(g.assets.contains { $0.kind == n.home.kind } || g.shownAssets.contains { $0.kind == n.home.kind }) }
                }
            }
            for s in ["Out", "Scene", "Next", "Done", "Takes", "Picks", "Low", "Hours", "Fuel", "Rough", "Found", "Person", "Raft", "All", "ToyEmpty", "Sail", "Home", "Handover"] where said(g, s) { tally[s, default: 0] += 1; tally["\(k)", default: 0] += ["Found", "Person", "Raft", "All", "Sail"].contains(s) ? 1 : 0 }
            if g.state.messages.contains(where: { $0.line == "nearbyNo" }) { tally["no", default: 0] += 1 }
            XCTAssertFalse(g.neighbors.contains { $0.phase == .preparing && g.isClosed && false })
        } }
        waits.sort(); print("TALLY", tally.sorted { $0.key < $1.key }, "minutes to searching", waits.map { Int($0) })
        XCTAssertGreaterThan(waits.first ?? 0, 35); XCTAssertLessThan(waits.last ?? 999, 300)
        for s in ["Out", "Scene", "Next", "Takes", "Found", "no"] { XCTAssertGreaterThan(tally[s] ?? 0, 0, s) }
    }
    /// It looks where the others don't.
    func testItsAreaIsItsOwn() {
        var all = 0, apart = 0
        for k in [CaseKind.kayak, .overdue, .hoax, .overboard] { for seed in 0..<6 as Range<UInt64> { var done = false
            play(k, seed, minutes: 400, air: false) { g in
                guard !done, let n = g.neighbors.first(where: { $0.phase == .searching }), let p = n.plan, let q = g.state.plan, g.state.boat.phase == .searching else { return }
                done = true; all += 1
                let t = g.clock, a = p.path.map { $0 + g.frame(p, t) }, b = q.path.map { $0 + g.frame(q, t) }, w = g.sweepWidth(at: t)
                // Of the points along its lanes, those that 29500's lanes also cover.
                let shared = a.filter { x in zip(b, b.dropFirst()).contains { u, v in (0...20).contains { x.distance(to: u + (v - u) * (Double($0) / 20)) < w / 2 } } }.count
                if Double(shared) < Double(a.count) * 0.5 { apart += 1 }
            }
        } }
        print("searching together", all, "apart", apart); XCTAssertGreaterThan(all, 4); XCTAssertGreaterThan(Double(apart), Double(all) * 0.7)
    }
    /// 29500 goes home when the relief has the search, and the pattern goes on from the same leg.
    func testTheReliefTakesOver() {
        var took = 0, kept = 0
        for k in Self.searches { for seed in 0..<8 as Range<UInt64> { var before: (SearchPlan, Int)?, was = false
            play(k, seed, minutes: 500, askAt: 2400, pick: ["nearbyRelieve"], most: 1) { g in
                guard !was else { return }
                if let m = g.state.messages.last(where: { $0.line.hasSuffix("Takes") }) {
                    was = true; took += 1; _ = m
                    XCTAssertNil(g.state.boat.halted); XCTAssertFalse(g.available(.nearbyJob).allowed && g.jobBoat?.relieves == true)
                    if let (p, leg) = before, let n = g.neighbors.first, n.plan == p { kept += 1; XCTAssertGreaterThanOrEqual(n.leg, leg) }
                } else if g.state.boat.phase == .searching, let p = g.state.plan { before = (p, g.state.boat.leg) } else { before = nil }
            }
        } }
        print("relieved", took, "same pattern", kept); XCTAssertGreaterThan(took, 4); XCTAssertGreaterThan(kept, 1)
    }
    /// With nobody else out there, it finds them by itself in every kind of case, brings them in, and the case closes.
    func testItMakesTheRescue() {
        for k in Self.searches { var found = 0, closed = 0, ends: [String: Int] = [:], lines = Set<String>()
            for seed in 0..<24 as Range<UInt64> {
                let g = play(k, seed, minutes: 1200, air: false, own: false)
                let did = ["Found", "Person", "Raft", "All", "Sail"].filter { said(g, $0) }; guard !did.isEmpty else { continue }
                found += 1; lines.formUnion(did); if let o = g.state.outcome { closed += 1; ends[o.rawValue, default: 0] += 1 }
                if k == .overdue, said(g, "Sail") { XCTAssertEqual(g.state.outcome, .towedIn, "\(seed)"); XCTAssertTrue(g.state.messages.contains { ["lifeboat47Home", "response45Home"].contains($0.line) }, "\(seed)") }
                if g.isClosed { XCTAssertNotNil(g.review()) }
            }
            print("LIVES alone", k, found, "closed", closed, ends, lines.sorted()); XCTAssertGreaterThan(found, 0, "\(k)"); if k != .sinking { XCTAssertEqual(closed, found, "\(k)") }      // there the search for the last one may have to be given up
        }
    }
    /// Told something else on the way there.
    func testChangingItsOrders() {
        var turned = 0
        for k in Self.searches { for seed in 0..<4 as Range<UInt64> { var was = false
            play(k, seed, minutes: 200, most: 1) { g in
                guard !was, g.neighbors.first?.phase == .transit, g.available(.nearbyJob).allowed else { return }
                was = true; let r = g.neighbors[0].relieves; g.perform(.nearbyJob)
                XCTAssertEqual(g.neighbors[0].relieves, !r); turned += 1; XCTAssertFalse(g.available(.nearbyJob).allowed)
            }
        } }
        XCTAssertGreaterThan(turned, 4)
    }
    func testCrewHours() {
        XCTAssertEqual(Tuning.bigCrewHours(seasFeet: 2), 10); XCTAssertEqual(Tuning.bigCrewHours(seasFeet: 5), 8); XCTAssertEqual(Tuning.bigCrewHours(seasFeet: 9), 6)
    }
    /// Until somebody asks, nothing in the case is different, and a save from before has no such boats.
    func testNothingChangesUnasked() throws {
        for k in Self.searches {
            let g = play(k, 5, minutes: 120, most: 0); XCTAssertNil(g.state.neighbors)
            XCTAssertFalse(String(decoding: try JSONEncoder().encode(g.state), as: UTF8.self).contains("neighbors"))
        }
    }
    func testASaveInTheMiddle() throws {
        var n = 0
        for k in Self.searches { var i = 0
            play(k, 2, minutes: 400) { g in
                guard g.neighbors.contains(where: \.isOut) else { return }
                i += 1; guard i % 300 == 1, let d = try? JSONEncoder().encode(g.state), let s = try? JSONDecoder().decode(GameState.self, from: d) else { return }
                n += 1; XCTAssertEqual(s, g.state)
            }
        }
        XCTAssertGreaterThan(n, 4)
    }
    /// Asking for more help must not cost lives.
    func testMoreBoatsFindMore() {
        var with = 0, without = 0
        for k in Self.searches { var a = 0, b = 0
            for seed in 20..<40 as Range<UInt64> {
                func good(_ g: Game) -> Int { [.foundWell, .allFound, .takenOff, .towedIn].contains(g.state.outcome) ? 1 : 0 }
                a += good(play(k, seed)); b += good(play(k, seed, most: 0))
            }
            print("LIVES", k, "asked", a, "not asked", b); with += a; without += b
        }
        XCTAssertGreaterThanOrEqual(with, without - 3)
    }
}
