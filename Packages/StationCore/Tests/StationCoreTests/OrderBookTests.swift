import XCTest
@testable import StationCore

/// Heather: "Make order modular so that orders can be added or removed from a case ... a launch station boat order is programatically the same for every station with a boat."
final class OrderBookTests: XCTestCase {
    private func game(_ s: CaseSheet, _ seed: UInt64 = 3) -> Game { Game(seed: seed, edition: .phone, kind: s.kind, coast: s.station) }
    /// Weekly events supply Marquette's weather, and a case there can take forever to make without it, so its sheets are only read.
    private var played: [CaseSheet] { CaseSheet.all.filter { $0.station != .marquette } }

    func testEveryCaseHasASheetThatMakesSense() {
        for (k, c) in CaseKind.allCases.map({ ($0, Coast.ID.ludington) }) + CaseKind.littleCreek.map({ ($0, .littlecreek) }) + [CaseKind.kayak, .sinking, .disabled, .breakwater].map({ ($0, .marquette) }) {
            XCTAssertEqual(CaseSheet.all.filter { $0.kind == k && $0.station == c }.count, 1, "\(k) at \(c)")
        }
        XCTAssertEqual(CaseSheet.all.count, 26)
        for s in CaseSheet.all {
            XCTAssertTrue(s.orders.allSatisfy { $0.order != nil }, "\(s.kind) has an order nobody knows")
            XCTAssertNotNil(s.orders.first { $0.order == .launch }, "\(s.kind)")
            for i in s.orders {
                XCTAssertEqual(i.state == .unlocked, !(i.when + i.also).isEmpty, "\(s.kind) \(i.order!)")
                for l in i.finds + (i.ask.map { [$0.line, $0.roger].compactMap { $0 } } ?? []) { XCTAssertNotNil(Script.byID[l], "\(s.kind) \(i.order!): \(l)") }
                if let a = i.ask { XCTAssertEqual(a.wait.count, 2); XCTAssertLessThan(a.wait[0], a.wait[1]) }
            }
        }
    }
    func testEveryOrderHasOneEntry() {
        for o in Order.allCases { XCTAssertFalse(o.title.isEmpty); for l in o.entry.yes + o.entry.no { XCTAssertNotNil(Script.byID[l], "\(o): \(l)") }; XCTAssertTrue(Set(o.entry.yes).isDisjoint(with: o.entry.no)) }
        for g in played.map({ game($0) }) { for o in g.orders where ![.pattern, .nearbyJob, .updateHelo, .seek, .nearby, .launch, .recall, .helicopter, .searchPlane, .standBy, .relieve].contains(o) { XCTAssertTrue(g.title(of: o).hasPrefix(Script.shown(o.title)), "\(g.state.kind!): \(g.title(of: o))") } }
    }
    /// Boats and aircraft go by their names. Heather, January 2, 2027: "Don't need aircraft 1 labeled just name it".
    func testNoOrderHasANumberForAName() {
        for o in Order.allCases { XCTAssertNil(o.title.range(of: "(boat|aircraft) [0-9]", options: .regularExpression), o.title) }
        for g in played.map({ game($0) }) { for o in Order.allCases { XCTAssertNil(g.title(of: o).range(of: "(boat|aircraft) [0-9]", options: .regularExpression), g.title(of: o)) }
            for (o, r) in [(Order.launch, StationSheet.Role.boat1), (.helicopter, .aircraft1)] { if let n = StationSheet.here.asset(r)?.name { XCTAssertTrue(g.title(of: o).hasSuffix(" " + Script.shown(n)), g.title(of: o)) } }
        }
    }
    func testTheSameOrderAtEveryStation() {
        XCTAssertEqual(Game(seed: 3, edition: .phone, kind: .sinking).title(of: .launch), "Launch 29500")
        XCTAssertEqual(Game(seed: 3, edition: .phone, kind: .sinking, coast: .littlecreek).title(of: .launch), "Launch 45791")
        XCTAssertEqual(Game(seed: 3, edition: .phone, kind: .cruise, coast: .littlecreek).title(of: .surgeon), Game(seed: 3, edition: .phone, kind: .tug).title(of: .surgeon))
        XCTAssertEqual(Game(seed: 3, edition: .phone, kind: .ice).title(of: .iceTeam), "Launch ice team")
        // No station has a second of either, so nobody is offered one.
        for s in played { XCTAssertTrue(Set(game(s).orders).isDisjoint(with: [.launch2, .recall2, .helicopter2]), "\(s.kind)") }
    }

    // MARK: Switches

    /// Every order turned off in every case: it is never offered, never taken, and the case still ends and can be reviewed.
    private func turnOff(_ sheets: [CaseSheet]) {
        for s in sheets { for o in Set(s.orders.compactMap(\.order)).sorted(by: { $0.rawValue < $1.rawValue }) where ![.launch2, .recall2, .helicopter2].contains(o) {
            var s = s; s.turn(o, on: false)
            let g = game(s); g.state.sheet = s; var seen = false
            _ = AutoPlay.run(g, maxHours: 40, each: { g in if g.orders.contains(o) || g.available(o).allowed { seen = true } })
            XCTAssertFalse(seen, "\(s.kind) offered \(o)")
            // The story's own end can need the order. Then the player suspends, or Sector takes the case over.
            if !g.isClosed { g.perform(.suspend) }
            XCTAssertTrue(g.isClosed, "\(s.kind) never ends without \(o)"); XCTAssertNotNil(g.review(), "\(s.kind) without \(o)")
            XCTAssertFalse(g.history.contains { $0.order == o }, "\(s.kind) \(o)")
            XCTAssertTrue(Set(g.review()?.items.map(\.title) ?? []).isDisjoint(with: s.ungraded), "\(s.kind) graded \(o)")
        } }
    }
    private func part(_ i: Int) -> [CaseSheet] { played.enumerated().filter { $0.offset % 6 == i }.map(\.element) }
    func testEachOrderTurnedOffA() { turnOff(part(0)) }
    func testEachOrderTurnedOffB() { turnOff(part(1)) }
    func testEachOrderTurnedOffC() { turnOff(part(2)) }
    func testEachOrderTurnedOffD() { turnOff(part(3)) }
    func testEachOrderTurnedOffE() { turnOff(part(4)) }
    func testEachOrderTurnedOffF() { turnOff(part(5)) }
    func testOnAgainAndSavedWithTheCase() throws {
        var s = CaseSheet.builtIn(.truck, at: .littlecreek); let was = s
        s.turn(.divers, on: false); XCTAssertTrue(s.isOff(.divers)); XCTAssertEqual(s.ungraded, ["Checking the truck"]); XCTAssertTrue(s.isOff(tag: "lctDivers"))
        let g = game(s); g.state.sheet = s
        let back = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state))); XCTAssertFalse(back.orders.contains(.divers))
        s.turn(.divers, on: true); XCTAssertEqual(s, was)
        s.turn(.resume, on: false); s.turn(.resume, on: true); XCTAssertEqual(s, was, "one that waits for something does so again")
    }
    /// A sheet from a later build can name orders and conditions this one doesn't have. They are passed over and never shown too soon.
    func testASheetFromALaterBuild() throws {
        let s = try JSONDecoder().decode(CaseSheet.self, from: Data(#"{"station":"ludington","kind":"kayak","orders":[{"order":"launch"},{"order":"drone"},{"order":"search","state":"unlocked","when":["moonrise"]},{"order":"patrol","state":"unlocked","when":["hasPhones"],"also":["moonrise"]}]}"#.utf8))
        XCTAssertEqual(s.orders.map(\.order), [.launch, nil, nil, nil])
    }

    // MARK: Old cases

    func testTheNamelessOrdersOfOldCases() throws {
        for (k, old, new) in [(CaseKind.crossing, "request1", Order.ambulances), (.truck, "request2", .divers), (.cruise, "request1", .surgeon), (.lynnhaven, "request1", .county), (.offshore, "request1", .beacon), (.collier, "request2", .tide), (.swimmers, "request1", .beachRescue)] {
            var s = Game(seed: 3, edition: .phone, kind: k, coast: .littlecreek).state
            s.log.when = ["order \(old)": s.opened + 60, "order launch": s.opened + 30, "other": 5]
            s.held = [HeldOrder(order: old, plan: nil, since: s.clock, to: .sector, unit: nil)]
            let g = Game(state: s)
            XCTAssertEqual(g.state.log.when, ["order \(new.rawValue)": s.opened + 60, "order launch": s.opened + 30, "other": 5], "\(k)")
            XCTAssertEqual(g.heldOrders.map(\.order), [new.rawValue])
            XCTAssertEqual(g.history.map(\.order), [.launch, new]); XCTAssertEqual(g.history.map(\.at), [30, 60])
        }
    }

    // MARK: History and stats

    func testWhatIsKept() throws {
        let g = Game(seed: 3, edition: .phone, kind: .truck, coast: .littlecreek)
        g.reply(0); g.perform(.launch); g.perform(.divers); g.perform(.divers); g.perform(.helicopter)
        for _ in 0..<240 where !g.isClosed { g.advance(30); if g.state.prompt != nil { g.reply(g.soundReply) } }
        let h = g.history; XCTAssertEqual(h.map(\.order), [.launch, .divers, .helicopter], "an order that can't be given isn't one")
        XCTAssertEqual(h[0].answer, .yes); XCTAssertEqual(h[0].to, .rescue29); XCTAssertEqual(h[0].at, 0, accuracy: 30)
        XCTAssertEqual(h[1].answer, .cameBack); XCTAssertGreaterThan(h[1].answered!, 2000)
        XCTAssertNotNil(h[2].answer); XCTAssertEqual(h[2].to, .sector)
        XCTAssertEqual(try JSONDecoder().decode([GivenOrder].self, from: JSONEncoder().encode(h)), h)
        let later = try JSONDecoder().decode([GivenOrder].self, from: Data(#"[{"order":"drone","at":5,"to":"robot","answer":"maybe"},{"order":"launch","at":9}]"#.utf8))
        XCTAssertEqual(later.map(\.order), [nil, .launch]); XCTAssertNil(later[0].to); XCTAssertNil(later[0].answer)
    }
    func testSearchPlansAreKeptToo() {
        let g = Game(seed: 3, edition: .phone, kind: .overboard); g.perform(.launch)
        for _ in 0..<60 where g.state.plan == nil { if g.state.prompt != nil { g.reply(g.soundReply) }; if let s = g.suggestion(), g.available(.search).allowed { g.order(s.plan) }; g.advance(10) }
        for _ in 0..<4 { g.advance(10) }
        XCTAssertEqual(g.history.filter { $0.order == .search }.map(\.answer), [.yes])
    }
    /// An order that somebody answers has its answer kept, whichever words they used.
    func testAnswersAreKept() {
        var given: [Order: Int] = [:], bare: [Order: Int] = [:]
        for s in played { for seed in 1...3 {
            let g = game(s, UInt64(seed)); _ = AutoPlay.run(g, maxHours: 30)
            let end = g.clock - g.state.opened
            for h in g.history where h.at < end - 900 { guard let o = h.order, !(o.entry.yes + o.entry.no).isEmpty else { continue }; given[o, default: 0] += 1; if h.answer == nil { bare[o, default: 0] += 1 } }
        } }
        for (o, n) in given.sorted(by: { $0.key.rawValue < $1.key.rawValue }) { print("ANSWERS \(o) given \(n) without \(bare[o] ?? 0)") }
        XCTAssertEqual(bare[.search] ?? 0, 0); XCTAssertEqual(bare[.launch] ?? 0, 0)
    }
    func testTheStats() {
        func o(_ x: Order, _ at: Double, _ a: GivenOrder.Answer? = nil) -> GivenOrder { GivenOrder(order: x, at: at, to: nil, answer: a) }
        let s = OrderStats([.init(station: .ludington, kind: .kayak, orders: [o(.launch, 60, .yes), o(.launch, 9000, .yes)]), .init(station: .ludington, kind: .sinking, orders: [o(.launch, 20, .yes), o(.helicopter, 90, .no)]),
                            .init(station: .littlecreek, kind: .truck, orders: [o(.launch, 100, .no), o(.launch2, 30)]), .init(station: .ludington, kind: .ice, orders: [])])
        XCTAssertEqual(s.played.count, 3)
        XCTAssertEqual(s.row(.order(.launch)), .init(cases: 3, times: 4, usual: 60, yes: 3, no: 1, cameBack: 0))
        XCTAssertEqual(s.row(.order(.launch), at: .ludington)?.usual, 40); XCTAssertEqual(s.row(.order(.launch), at: .ludington, kind: .sinking)?.usual, 20)
        XCTAssertEqual(s.row(.anyBoat, at: .littlecreek), .init(cases: 1, times: 2, usual: 30, yes: 0, no: 1, cameBack: 0)); XCTAssertNil(s.row(.order(.tugs)))
        XCTAssertEqual(s.places(.order(.launch)).map(\.kind), [.kayak, .sinking, .truck])
        XCTAssertEqual(s.subjects().first?.subjects.first, .anyBoat); XCTAssertEqual(s.subjects(at: .ludington).first?.subjects, [.order(.launch)])
    }

    // MARK: Speed

    /// The clock asks for the list at every step, also in fast time. It may not work out the search area for that: build 24 first took many times as long
    /// as build 23 here. Measured against one working out of the datum, so a slow machine doesn't matter.
    func testTheListIsQuick() {
        func time(_ n: Int, _ f: () -> Void) -> Double { (0..<3).map { _ in let a = Date(); for _ in 0..<n { f() }; return Date().timeIntervalSince(a) }.min()! }
        for k in [CaseKind.hoax, .sinking, .overboard] {
            let g = Game(seed: 3, edition: .phone, kind: k); g.reply(0); g.perform(.helicopter); g.perform(.launch)
            for _ in 0..<240 where !g.isClosed && !(g.aircraftOnCase?.phase == .searching && g.datum != nil) { g.advance(30); if g.state.prompt != nil { g.reply(0) } }
            XCTAssertEqual(g.aircraftOnCase?.phase, .searching, "\(k)")
            let list = time(300) { _ = g.orders }, area = time(300) { _ = g.datum }
            print("SPEED \(k) list \(list / 300 * 1e6) area \(area / 300 * 1e6) microseconds")
            XCTAssertLessThan(list, area, "\(k)")
        }
    }
    /// The quick answers are the same as the long ones.
    func testTheQuickAnswersAreRight() {
        for s in played { _ = AutoPlay.run(game(s), maxHours: 12) { g in
            XCTAssertEqual(g.hasDatum, g.datum != nil); if g.aircraftOnCase != nil { XCTAssertEqual(g.heloCanSearch, g.heloArea() != nil, "\(s.kind)") }
        } }
    }

    // MARK: Two of everything

    /// A station with two boats, two aircraft and an ice team. Each goes out, searches, goes home and refuels by itself.
    func testTwoOfEverything() {
        StationSheet.testing = .twoOfEverything; defer { StationSheet.testing = nil }
        let none = Game(seed: 11, edition: .phone, kind: .kayak); XCTAssertEqual(none.title(of: .launch2), "Launch 29501"); XCTAssertEqual(none.title(of: .helicopter2), "Ask for Rescue 6035")
        XCTAssertTrue(Game(seed: 3, edition: .phone, kind: .ice).orders.contains(.iceTeam))
        var wentTwice = false, both = false, found = 0, overhead = 0, air = 0, planned = false
        for seed in 0..<14 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: [.kayak, .overboard, .floatie, .hoax][Int(seed % 4)]); var homes = 0, was: [Int: Neighbor.Phase] = [:], sentHome = false
            XCTAssertTrue(Set([.launch, .launch2, .helicopter2]).isSubset(of: g.orders)); XCTAssertFalse(g.orders.contains(.recall2), "not out yet")
            for i in 0..<3000 where !g.isClosed {
                if g.state.prompt != nil { g.reply(g.soundReply) }
                for o in [Order.launch2, .helicopter2] where g.available(o).allowed && i > 3 { g.perform(o) }
                // Boat 1 goes out only in half of them.
                if seed % 2 == 0, g.available(.launch).allowed { g.perform(.launch) }
                if seed % 2 == 0, g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, let s = g.suggestion(), g.available(.search).allowed { g.order(s.plan) }
                if let n = g.neighbors.first(where: { $0.home == .boat2 }), n.phase == .searching, !planned, g.canSearch(.boat2), let s = g.suggestion(for: .boat2) { planned = g.send(s.plan, to: .boat2) != nil }
                if i == 700, g.available(.recall2).allowed { XCTAssertTrue(g.orders.contains(.recall2)); g.perform(.recall2); sentHome = true }
                let boat1 = g.state.boat.phase
                g.advance(20)
                _ = boat1; both = both || g.state.boat.phase == .searching && g.neighbors.contains { $0.home == .boat2 && $0.phase == .searching }
                for n in g.neighbors {
                    if n.phase == .home, was[n.home.rawValue] == .returning { homes += 1; XCTAssertGreaterThan(n.until, g.clock); if g.needsNeighbors { XCTAssertFalse(g.available(n.home == .boat2 ? .launch2 : .helicopter2).allowed, "refueling") } }
                    if was[n.home.rawValue] == .home, n.phase == .preparing { wentTwice = true; XCTAssertEqual(n.gallons, 0); XCTAssertFalse(n.sweeps.isEmpty && sentHome && n.home == .boat2, "what it searched stays searched") }
                    if n.home == .air2, n.phase == .searching { air += 1 }
                    was[n.home.rawValue] = n.phase
                }
                for a in g.shownAssets where [.secondBoat, .secondAircraft].contains(a.kind) { XCTAssertNotNil(g.card(Ship(a.kind))) }
            }
            if g.state.messages.contains(where: { $0.line == "boat2Found" }) { found += 1; XCTAssertTrue(g.isClosed) }
            if g.state.messages.contains(where: { $0.line == "air2Over" }) { overhead += 1 }
            XCTAssertEqual(g.history.filter { $0.order == .launch2 }.first?.answer, g.state.messages.contains { $0.line == "boat2Mustering" } ? .yes : .no)
        }
        XCTAssertTrue(both, "never both at once"); XCTAssertTrue(wentTwice, "never went out again"); XCTAssertTrue(planned); XCTAssertGreaterThan(air, 0); XCTAssertGreaterThan(found, 0, "boat 2 found nobody"); XCTAssertGreaterThan(overhead, 0, "aircraft 2 found nobody")
    }
}
