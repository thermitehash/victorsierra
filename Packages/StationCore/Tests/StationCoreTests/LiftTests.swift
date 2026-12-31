import XCTest
@testable import StationCore

/// Rescue 6033 once it has someone, and how a case closes out (Heather, builds 10 and 11).
final class LiftTests: XCTestCase {
    /// Plays soundly, choosing replies whose words match `pick`, else the first. Nil leaves the question unanswered.
    private func play(_ k: CaseKind, _ seed: UInt64, helo: Bool = true, boat: Bool = true, pick: (Game, Reply) -> Bool, leave: (Game) -> Bool = { _ in false }, each: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: k)
        for _ in 0..<6000 where !g.isClosed {
            if let p = g.state.prompt, !leave(g) { g.reply(p.replies.firstIndex { pick(g, $0) } ?? 0) }
            if boat, g.available(.launch).allowed { g.perform(.launch) }
            if helo, g.available(.helicopter).allowed { g.perform(.helicopter) }
            if g.available(.broadcast).allowed, k != .overdue { g.perform(.broadcast) }
            if k == .overdue { for o in [Order.harborOffice, .county, .phoneCompany] where g.state.prompt == nil && g.available(o).allowed { g.perform(o) } }
            if boat, g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { _ = g.order(s.plan) }
            _ = g.advance(10); each(g)
        }
        if !g.isClosed { g.perform(.suspend) }      // the player has the last word on a search that finds nobody
        return g
    }
    private func lines(_ g: Game) -> [String] { g.state.messages.map(\.line) }

    /// Build 10 flew home the moment someone was aboard. Now it always asks first, and never starts for home with anyone on it.
    func testTheAircraftNeverLeavesWithSomeoneBeforeAsking() {
        var asked = 0, handed = 0
        for k in [CaseKind.kayak, .sinking, .ice, .breakwater, .overdue] { for seed in 0..<14 as Range<UInt64> {
            let g = play(k, seed, boat: k != .ice, pick: { _, r in r.tag == "swimIn" }) { g in
                if let l = g.state.story?.lift, let a = g.assets.last(where: { $0.kind == .helicopter }), l.goal == nil { XCTAssertNotEqual(a.phase, .leaving, "\(k) \(seed)"); XCTAssertNotEqual(a.phase, .gone) }
            }
            let all = lines(g); XCTAssertTrue(g.isClosed, "\(k) \(seed) \(g.state.boat.phase) \(lines(g).suffix(14)) \(g.shownAssets.map { "\($0.kind) \($0.phase)" })")
            if all.contains("liftTo") { asked += 1; XCTAssertTrue(all.contains("liftCounty") || all.contains("liftSector"), "\(k) \(seed) \(all.suffix(12))") }
            if let a = g.state.story?.air, a.handed > 0 { handed += 1; XCTAssertTrue(all.contains("liftDone")); XCTAssertTrue(a.chose); XCTAssertNil(g.state.story?.lift) }
            XCTAssertLessThanOrEqual(g.review()?.score ?? 0, 100); XCTAssertEqual(g.review()?.items.reduce(0) { $0 + $1.outOf }, 100, "\(k) \(seed)")
        } }
        print("asked", asked, "handed", handed); XCTAssertGreaterThan(asked, 8); XCTAssertGreaterThan(handed, 8)
    }
    /// No answer: the pilot says where it is going, goes to the airport nearby, and the ambulance can still be sent.
    func testWithoutAnAnswerThePilotSaysSo() {
        var seen = 0
        for seed in 0..<10 as Range<UInt64> {
            let g = play(.ice, seed, boat: false, pick: { _, _ in false }, leave: { $0.state.prompt?.replies.contains { $0.tag == "lift0" } == true })
            guard g.state.story?.lift != nil || g.state.story?.air != nil else { continue }
            let m = g.state.messages, up = m.last { $0.line == "heloAll" }!.time, goes = m.last { $0.line == "liftGoes" }
            XCTAssertNotNil(goes); XCTAssertGreaterThanOrEqual(goes!.time - up, 170, "a fair time to answer"); XCTAssertEqual(g.state.story?.air?.field, .mason)
            XCTAssertTrue(lines(g).contains("liftCounty"), "the ambulance could still be sent"); XCTAssertEqual(g.state.story?.air?.chose, false); seen += 1
        }
        XCTAssertGreaterThan(seen, 4)
    }
    func testHoldingBringsTheBoatToThem() {
        var held = 0, met = 0
        for k in [CaseKind.kayak, .sinking, .breakwater] { for seed in 0..<25 as Range<UInt64> {
            let g = play(k, seed, pick: { _, r in r.tag == "swimHold" }), all = lines(g)
            guard all.contains("heloHold") else { continue }
            if !g.isClosed { XCTAssertNil(g.state.flight?.hold, "\(k) \(seed) \(all.suffix(8))") }       // others may still be missing
            held += 1; if !all.contains("heloGoes") { met += 1 }
        } }
        print("held", held, "met", met); XCTAssertGreaterThan(held, 3); XCTAssertGreaterThan(met, 1)
    }
    /// 29500 and the aircraft can each have someone. The case stays open until both have been met.
    func testBothSidesAreHandedOver() {
        var both = 0
        for seed in 0..<60 as Range<UInt64> {
            let g = play(.sinking, seed, pick: { _, r in r.tag == "swimIn" || r.tag == "earlyStay" }), s = g.state.story!
            if g.state.outcome != .suspended, g.state.outcome != .relieved { XCTAssertNil(s.lift, "seed \(seed) \(lines(g).suffix(10))") }
            if let a = s.air, a.handed > 0, let h = g.state.handover, h.boat == 0 { both += 1; XCTAssertNotNil(h.given) }
        }
        print("both", both); XCTAssertGreaterThan(both, 0)
    }
    func testEveryCaseSaysWhatBecameOfTheBoat() {
        let boats: [CaseKind: String] = [.disabled: "LAZY DAZE", .sinking: "SILVER LINING", .overdue: "WINDROSE", .kayak: "THE KAYAK", .pier: "EARLY RISER", .fire: "STARDUST"]
        for k in CaseKind.allCases { for seed in 0..<5 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); _ = AutoPlay.run(g)
            let all = g.review()?.accounts ?? []
            if let b = boats[k] { XCTAssertTrue(all.contains { $0.who == b }, "\(k)") }
            for a in all { XCTAssertFalse(a.what.isEmpty); XCTAssertNil(a.what.range(of: "Coast Guard|USCG", options: .regularExpression)) }
            if g.state.outcome == .takenOff { XCTAssertTrue(lines(g).contains("closeAdrift") || lines(g).contains("closeSunk")) }
        } }
    }
}
