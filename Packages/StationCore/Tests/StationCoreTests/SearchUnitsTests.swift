import XCTest
@testable import StationCore

/// Search patterns for everyone (Heather: "Allow user to set search patterns for all boats and aircraft. They are ic.").
final class SearchUnitsTests: XCTestCase {
    @discardableResult
    private func play(_ k: CaseKind, _ seed: UInt64, minutes: Int = 500, boats: Bool = true, patrol: Bool = false, each: (Game) -> Void) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: k)
        for _ in 0..<(minutes * 6) where !g.isClosed {
            if let p = g.state.prompt { g.reply(g.soundReply); _ = p }
            for o in [Order.harborOffice, .launch, .helicopter] where g.available(o).allowed && !(o == .helicopter && g.assets.contains { $0.kind == .helicopter }) { g.perform(o) }
            if boats, g.neighbors.count < 2, g.orders.contains(.nearby), g.available(.nearby).allowed { g.perform(.nearby) }
            if patrol { for o in [Order.patrol, .harborOne] where g.orders.contains(o) && g.available(o).allowed && g.state[keyPath: (o == .patrol ? Patrol.Owner.sheriff : .city).place] == nil { g.perform(o) } }
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, g.state.boat.isStanding != true, g.available(.search).allowed, let s = g.suggestion() { g.order(s.plan) }
            g.advance(10); each(g)
        }
        return g
    }
    private func position(_ u: Searcher, _ g: Game) -> Vec { u == .aircraft ? g.aircraftOnCase!.position : g.neighbors.first { $0.home == u.home }!.position }

    /// Everyone runs the pattern they were given, whatever its kind, reads it back first, and goes on by themselves afterwards.
    func testEachRunsThePatternItWasGiven() {
        var took: [Searcher: Set<PatternKind>] = [:], finished: [Searcher: Int] = [:], on = 0
        for (i, k) in [CaseKind.kayak, .overdue, .overboard, .hoax, .floatie, .sinking].enumerated() { for seed in 0..<4 as Range<UInt64> {
            var given: [Searcher: SearchPlan] = [:]
            let g = play(k, seed) { g in
                for u in g.searchers where u != .boat && given[u] == nil {
                    guard g.orders.contains(.pattern), let s = g.suggestion(for: u) else { continue }
                    XCTAssertNil(g.objection(to: s.plan, for: u), "\(k) \(seed) \(u)")
                    var p = SearchPlan(kind: PatternKind.allCases[(i + Int(seed)) % 3], center: s.plan.center, reference: g.clock, heading: 40, spacing: u == .aircraft ? 1500 : 900, length: 5000, width: 4000)
                    if u != .aircraft, g.objection(to: p, for: u) != nil { p = s.plan }
                    guard g.assign(p, to: u) else { continue }
                    given[u] = g.state.assigned!.first { $0.to == u }!.plan; XCTAssertEqual(g.state.messages.last?.line, u.line + "Plan")
                }
                for (u, p) in given where g.canSearch(u) && g.pattern(of: u) == p {
                    took[u, default: []].insert(p.kind); XCTAssertTrue(g.state.messages.contains { [u.line + "PlanRoger", u.line + "PlanNear"].contains($0.line) })
                    let leg = u == .aircraft ? g.aircraftOnCase!.plan == nil ? 0 : g.aircraftOnCase!.leg : g.neighbors.first { $0.home == u.home }!.phase == .searching ? g.neighbors.first { $0.home == u.home }!.leg : 0
                    guard leg > 0, leg < p.path.count else { continue }
                    let q = position(u, g) - g.frame(p, g.clock), a = p.path[leg - 1], b = p.path[leg], l = max(a.distance(to: b), 1), d = b - a
                    let off = abs((q - a).x * d.y - (q - a).y * d.x) / l
                    if off < 200 { on += 1 } else { XCTFail("\(k) \(seed) \(u) is \(Int(off)) m off leg \(leg)") }
                }
            }
            for u in given.keys where g.state.messages.contains(where: { $0.line == (u == .aircraft ? "heloPlanDone" : u.line + "Next") || $0.line == u.line + "Done" }) { finished[u, default: 0] += 1 }
        } }
        print("took", took.mapValues(\.count), "finished", finished, "on it", on)
        XCTAssertEqual(took[.aircraft]?.count, 3); XCTAssertGreaterThan(took[.manistee]?.count ?? 0, 1); XCTAssertGreaterThan(took[.muskegon]?.count ?? 0, 0)
        XCTAssertGreaterThan(finished[.aircraft] ?? 0, 3); XCTAssertGreaterThan((finished[.manistee] ?? 0) + (finished[.muskegon] ?? 0), 3); XCTAssertGreaterThan(on, 1000)
    }
    /// A crew says no to shoal water, to more than it has time for, and to a Victor Sierra on top of another boat's.
    func testCrewsTurnDownWhatTheyCannotDo() {
        var no = Set<String>()
        for seed in 0..<6 as Range<UInt64> { var asked = false
            play(.overdue, seed, minutes: 300) { g in
                guard !asked, let u = g.searchers.first(where: { $0.home != nil }), let s = g.suggestion(for: u) else { return }
                asked = true
                func refuses(_ p: SearchPlan, _ suffix: String) {
                    guard let why = g.objection(to: p, for: u) else { return XCTFail("took \(suffix)") }
                    XCTAssertFalse(why.isEmpty); let n = g.state.log.refusals
                    XCTAssertFalse(g.assign(p, to: u)); let said = g.state.messages.last!.line.dropFirst(u.line.count)
                    // A search that takes half a day may drift onto a shoal too.
                    XCTAssertTrue(said == suffix || suffix == "TooLong" && said == "Shoal", "\(said)"); XCTAssertEqual(g.state.log.refusals, n + 1); no.insert(String(said))
                }
                refuses(SearchPlan(kind: .expandingSquare, center: Place.station, reference: g.clock, heading: 0, spacing: 500, width: 3000), "Shoal")
                refuses(SearchPlan(kind: .parallelTrack, center: s.plan.center + Vec(-20_000, 0), reference: g.clock, heading: 0, spacing: 200, length: 15_000, width: 15_000), "TooLong")
                if let b = g.state.plan, g.state.boat.isOut, g.state.boat.phase != .returning {
                    var vs = b; vs.kind = .victorSierra; vs.spacing = 1500; vs.passes = nil; vs.around = nil; g.state.plan = vs
                    refuses(vs, "Sectors"); g.state.plan = b
                }
                XCTAssertNil(g.state.assigned)
            }
        }
        print("turned down", no); XCTAssertEqual(no.count, 3)
    }
    /// The order waits while the station talks with somebody else, and a save keeps it, the pattern and the area.
    func testItWaitsForTheRadioAndIsSaved() throws {
        var held = 0, saved = 0
        for seed in 0..<10 as Range<UInt64> { var was = false
            play(.overdue, seed, minutes: 240) { g in
                guard g.canSearch(.aircraft), let s = g.suggestion(for: .aircraft) else { return }
                if g.pattern(of: .aircraft) != nil || g.state.assigned != nil, saved < 20, let d = try? JSONEncoder().encode(g.state) {
                    saved += 1; let back = try! JSONDecoder().decode(GameState.self, from: d); XCTAssertEqual(back.assigned, g.state.assigned); XCTAssertEqual(back.story?.brief?.plan, g.state.story?.brief?.plan)
                }
                guard !was else { return }; was = true
                g.state.called = Called(who: .charter, until: g.clock + 60)        // somebody else has the radio
                let out = g.send(s.plan, to: .aircraft)
                if out == false { held += 1; XCTAssertEqual(g.heldOrders.last?.unit, .aircraft); XCTAssertTrue(g.title(of: g.heldOrders.last!).contains("6059")); g.sendNow(g.heldOrders.count - 1) }
                XCTAssertNotNil(g.state.assigned)
            }
        }
        print("held", held, "saved", saved); XCTAssertGreaterThan(held, 0); XCTAssertGreaterThan(saved, 5)
    }
    /// The sheriff's and the city's boats are asked in plain words, before they leave and out there.
    func testMarinePatrolIsAskedToSearchAPlace() {
        var went: [String: Int] = [:]
        for seed in 0..<12 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .kayak); var asks = 0
            for _ in 0..<1200 where !g.isClosed {
                if let p = g.state.prompt {
                    if let i = p.replies.firstIndex(where: { $0.tag?.hasSuffix(".breakwater") == true }), seed % 3 == 0 || p.replies[0].line != "patrolBeach" {
                        let o = Patrol.Owner(rawValue: p.replies[i].tag!.contains("area.1") ? 1 : 0)!; g.reply(i)
                        let q = g.state[keyPath: o.place]!; XCTAssertEqual(q.where_, .breakwater)
                        if q.isOut { went[o.line, default: 0] += 1; XCTAssertEqual(q.phase, .transit); XCTAssertGreaterThan(q.path.count, 5)
                            XCTAssertTrue(q.path.allSatisfy { $0.distance(to: Place.harborEntrance) < 4000 || $0 == q.path[0] })
                            for (a, b) in zip([q.position] + q.path, q.path) { XCTAssertFalse(SeaChart.now.crossesBreakwater(a, b), "\(seed)") } }
                    } else { g.reply(p.replies.firstIndex { $0.line == "patrolBeach" } ?? g.soundReply) }
                }
                for (o, w) in [(Order.patrol, Patrol.Owner.sheriff), (.harborOne, .city)] where g.available(o).allowed {
                    let q = g.state[keyPath: w.place]; if q == nil || q!.phase == .searching && q!.where_ != .breakwater && asks < 12 && g.onTheRadio == nil { asks += 1; g.perform(o) }
                }
                g.advance(10)
            }
        }
        print("went", went); XCTAssertGreaterThan(went["patrol"] ?? 0, 1); XCTAssertGreaterThan(went["harbor"] ?? 0, 1)
    }
    /// With nobody else out there is nothing to plan for, and 29500's own planning is as it was.
    func testOnlyThoseWhoAreOutAreListed() {
        let g = Game(seed: 3, edition: .phone, kind: .kayak); XCTAssertEqual(g.searchers, []); XCTAssertFalse(g.orders.contains(.pattern))
        g.perform(.launch); g.advance(900); g.advance(300); XCTAssertEqual(g.searchers, [.boat]); XCTAssertFalse(g.orders.contains(.pattern))
        let s = g.suggestion()!; XCTAssertEqual(g.suggestion(for: .boat)?.plan, s.plan); XCTAssertEqual(g.estimate(s.plan, for: .boat).onScene, g.estimate(s.plan).onScene)
    }

    /// Calling Marine Patrol again and again gets one answer and one question at a time.
    func testMarinePatrolAnswersBeforeItIsAskedAgain() {
        for seed in 1...20 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .kayak)
            while !g.isClosed, g.state.patrol?.phase != .searching, g.clock < g.state.opened + 7200 { if g.state.prompt != nil { g.reply(g.soundReply) }; if g.state.patrol == nil { g.perform(.patrol) }; g.advance(10) }
            guard !g.isClosed, g.state.patrol?.phase == .searching, g.available(.patrol).allowed else { continue }
            g.perform(.patrol); XCTAssertFalse(g.available(.patrol).allowed)
            for _ in 0..<5 { g.advance(10) }
            func open() -> Int { ([g.state.prompt].compactMap { $0 } + (g.state.waiting ?? [])).filter { $0.replies.first?.tag?.hasPrefix("area.") == true }.count }
            XCTAssertEqual(open(), 1); XCTAssertTrue(g.available(.patrol).allowed)
            g.perform(.patrol); for _ in 0..<5 { g.advance(10) }
            XCTAssertEqual(open(), 1); return
        }
        XCTFail("Marine Patrol never searched")
    }

    /// Nobody says they are "still searching" before they are where they search. Sent somewhere else, they are on their way again.
    func testAHelperOnItsWaySaysSo() {
        var ways = 0, searches = 0, resent = 0
        for seed in 1...8 as ClosedRange<UInt64> { for (o, w) in [(Order.patrol, Patrol.Owner.sheriff), (.harborOne, .city)] {
            let g = Game(seed: seed, edition: .phone, kind: .kayak); var start: Vec?, last: Patrol.Area?
            for _ in 0..<700 where !g.isClosed {
                if let p = g.state.prompt { g.reply(p.replies.firstIndex { $0.tag?.hasPrefix("area.") == true && $0.tag?.hasSuffix(".on") == false && resent < 8 } ?? g.soundReply) }
                if let q = g.state[keyPath: w.place], q.isOut {
                    if last != q.where_ { if last != nil { resent += 1; XCTAssertTrue(q.isOnTheWay) }; last = q.where_ }
                    if let n = q.outbound { start = q.path[n - 1] } else if let s = start, q.phase == .searching { XCTAssertLessThan(q.position.distance(to: s), 1500, "\(seed)"); start = nil }
                }
                let was = g.state.messages.count, before = g.state[keyPath: w.place]
                if g.orders.contains(o), g.available(o).allowed { g.perform(o) }
                g.advance(10); let after = g.state[keyPath: w.place]
                guard let a = before, let b = after, a.isOnTheWay == b.isOnTheWay, a.where_ == b.where_, a.phase == .searching, b.phase == .searching else { continue }
                for m in g.state.messages.dropFirst(was) {
                    if m.line == w.line + "Way" { ways += 1; XCTAssertTrue(a.isOnTheWay); XCTAssertEqual(g.card(w == .sheriff ? .sheriff : .city)?.state, "On the way to the search") }
                    if m.line == w.line + "Status" { searches += 1; XCTAssertFalse(a.isOnTheWay) }
                }
            }
        } }
        print("ways", ways, "searches", searches, "resent", resent); XCTAssertGreaterThan(ways, 3); XCTAssertGreaterThan(searches, 3); XCTAssertGreaterThan(resent, 1)
    }
}
