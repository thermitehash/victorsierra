import XCTest
@testable import StationCore

/// Heather: "When blue heron gets on scene why is our boat auto disregarded. They could go pickup crew or help with fire." and "Same with harbor one it
/// should continue to go fight fire. Also need to arrange tow for boat."
final class FireTests: XCTestCase {
    private func play(_ seed: UInt64, task: Order?, tow: Bool = true, warn: Bool = true, harbor: Bool = true) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: .fire)
        for o in [Order.launch, .broadcast] + (harbor ? [.fireBoat] : []) + [.ambulances] { g.perform(o) }
        while !g.isClosed, g.clock < g.state.opened + 9 * 3600 {
            g.advance(10)
            // Everything except what this player decides for themselves.
            if let p = g.state.prompt, let i = p.replies.firstIndex(where: { ["frOff", "frBringIn", "frVests", "boatTo0"].contains($0.tag ?? "") }) { if p.replies[i].tag != "frBringIn" || task != .relieve || g.more.holder == "boat" || g.clock > (g.story.found ?? 0) + 40 * 60 { g.reply(i) } }
            guard g.wreck != nil else { continue }
            if let task, g.available(task).allowed { g.perform(task) }
            if tow { for o in [Order.towboat, .sheriffTow] where g.available(o).allowed { g.perform(o) } }
            if warn, g.available(.warn).allowed, g.clock > g.story.found! + 300 { g.perform(.warn) }
        }
        return g
    }
    private func lines(_ g: Game) -> [String] { g.state.messages.map { String($0.line.split(separator: "@").first ?? "") } }

    func testNobodyOrdersOurBoatHomeButThePlayer() {
        var other = 0
        for seed in 1...10 as ClosedRange<UInt64> {
            let g = play(seed, task: .standBy), l = lines(g)
            XCTAssertTrue(g.isClosed, "seed \(seed) never ends: \(l.suffix(6)) \(String(describing: g.wreck))"); XCTAssertFalse(l.contains("recall"), "seed \(seed)")
            if g.more.holder != "boat" { other += 1; XCTAssertTrue(l.contains("frGuard") || l.contains("frGuardOut") || l.contains("frSank") || g.wreck?.taken != nil, "seed \(seed): 29500 never got there \(l.suffix(8))") }
            XCTAssertNotNil(g.review()); XCTAssertFalse(l.contains("frSectorAsk") && g.wreck?.taken != nil)
        }
        XCTAssertGreaterThan(other, 3)
    }
    func testOurBoatTakesThePeopleOver() {
        var took = 0, back = 0
        for seed in 1...14 as ClosedRange<UInt64> {
            let g = play(seed, task: .relieve), l = lines(g)
            XCTAssertTrue(g.isClosed, "seed \(seed): \(l.suffix(6))")
            guard g.story.used.contains("frTaken") else { continue }
            took += 1; XCTAssertEqual(g.more.holder, "boat"); XCTAssertNotNil(g.state.handover?.given, "seed \(seed)"); if l.contains("frHarborBack") { back += 1 }
        }
        print("FIRE relieved \(took), harbor back \(back)"); XCTAssertGreaterThan(took, 4)
    }
    func testHarborOneFightsTheFireAndTheBoatIsTowedOrLost() {
        var out = 0, sunk = 0, towed = 0, alone = 0
        for seed in 1...16 as ClosedRange<UInt64> {
            let g = play(seed, task: .standBy), h = play(seed, task: nil, tow: false, warn: false, harbor: false), l = lines(g)
            if g.wreck?.out != nil { out += 1; XCTAssertTrue(l.contains("frPump"), "seed \(seed)") }
            if g.wreck?.sunk != nil { sunk += 1 }; if g.wreck?.taken != nil { towed += 1 }; if h.wreck?.sunk != nil { alone += 1 }
            XCTAssertTrue(h.isClosed, "seed \(seed), nothing arranged: \(lines(h).suffix(6))"); XCTAssertTrue(h.wreck?.isSettled == true)
            XCTAssertNotNil(g.wreckFate)
        }
        print("FIRE out \(out) sunk \(sunk) towed \(towed), alone sunk \(alone) of 16"); XCTAssertGreaterThan(out, 3); XCTAssertGreaterThan(towed, 3); XCTAssertGreaterThan(sunk, 0)
    }
    /// Seen on a picture of the burned boat: Harbor One was still "Taking them aboard", and the ambulance was still waiting, after the medics had everyone.
    func testTheChartKeepsUpWithABurnedBoat() {
        var fought = 0, stood = 0
        for seed in 1...6 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .fire); for o in [Order.launch, .broadcast, .fireBoat, .ambulances] { g.perform(o) }
            while !g.isClosed, g.clock < g.state.opened + 4 * 3600 {
                g.advance(10); if let p = g.state.prompt { g.reply(p.replies.firstIndex { ["frBringIn", "boatTo0"].contains($0.tag ?? "") } ?? 0) }
                if g.state.handover?.given != nil || g.wreck?.ending != nil { XCTAssertFalse(g.landVehicles.contains { $0.kind == .ambulance }, "seed \(seed)") }
                guard g.more.holder == "boat", let a = g.shownAssets.first(where: { $0.kind == .fireBoat && $0.phase == .working }) else { continue }
                let note = g.note(a); XCTAssertNotEqual(note, "Taking them aboard", "seed \(seed)"); if note == "Fighting the fire" { fought += 1 } else if note == "Standing by the boat" { stood += 1 }
            }
            for m in g.state.messages where m.line.hasPrefix("boatTo") { XCTAssertTrue(m.text.contains("survivors"), m.text) }
        }
        XCTAssertGreaterThan(fought, 0); XCTAssertGreaterThan(stood, 0)
    }
    func testTheAircraftIsAlwaysListedWithAReason() {
        var why = Set<String>()
        for k in CaseKind.allCases + CaseKind.littleCreek { for seed in 1...(k == .fire ? 12 : 1) as ClosedRange<UInt64> {
            let coast: Coast.ID = CaseKind.littleCreek.contains(k) ? .littlecreek : .ludington, g = Game(seed: seed, edition: .phone, kind: k, coast: coast)
            if ![.crossing, .squall].contains(k) { XCTAssertTrue(g.orders.contains(.helicopter), "\(k)") }
            if k == .fire { let a = g.available(.helicopter); XCTAssertFalse(a.allowed); why.insert(String(a.note.prefix(8))) }
        } }
        XCTAssertGreaterThan(why.count, 1)
    }
    func testACaseSavedBeforeStillEnds() {
        // Build 21 had no wreck: everyone is off, and the Blue Heron brings them in.
        var tried = 0
        for seed in 1...8 as ClosedRange<UInt64> {
            let h = Game(seed: seed, edition: .phone, kind: .fire); h.perform(.broadcast); while h.story.found == nil, h.clock < h.state.opened + 3600 { h.advance(5) }
            guard h.more.holder == "goodBoat" else { continue }
            tried += 1; h.wreck = nil; while !h.isClosed, h.clock < h.state.opened + 4 * 3600 { h.advance(10); if h.state.prompt != nil { h.reply(0) } }
            XCTAssertTrue(h.isClosed, "seed \(seed) \(h.state.messages.suffix(5).map(\.line))")
        }
        XCTAssertGreaterThan(tried, 2)
    }
}
