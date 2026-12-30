import XCTest
@testable import StationCore

/// "Helicopter clears itself once boat found. Should be cleared by station. Time left idle should count against player score." (Heather, build 12)
final class WaitingTests: XCTestCase {
    /// Plays a case soundly, but never lets the aircraft go unless `frees`.
    private func play(_ k: CaseKind, _ seed: UInt64, frees: Bool, each: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: k); var n = 0
        while !g.isClosed, n < 4000 {
            n += 1
            if let p = g.state.prompt {
                let i = g.soundReply
                if !["airRelease", "wrRelease"].contains(p.replies[i].tag) || p.replies.count > 1 || frees { g.reply(i) }
            }
            for o in [Order.harborOffice, .launch, .helicopter] where g.available(o).allowed && !(o == .helicopter && g.assets.contains { $0.kind == .helicopter }) && !(k == .overdue && o != .harborOffice && g.clock < g.state.opened + 600) { g.perform(o) }
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
            g.advance(10); each(g)
        }
        return g
    }
    private let ownWord: Set = ["heloBingo", "heloFuel", "heloSailFuel"]
    func testOnlyTheStationOrTheFuelSendsTheAircraftHome() {
        var let_go = 0, waited = 0, fuel = 0
        for k in CaseKind.allCases { for seed in 0..<5 as Range<UInt64> { for frees in [true, false] {
            var before: Asset.Phase?
            let g = play(k, seed, frees: frees) { g in
                guard let a = g.assets.last(where: { $0.kind == .helicopter }) else { return }
                defer { before = a.phase }
                if !g.isClosed, a.phase == .waiting, g.state.flight?.release != nil { waited += 1; XCTAssertTrue(g.canRelease || g.state.flight?.release?.freed != nil) }
                guard a.phase == .leaving, before != nil, before != .leaving, g.state.flight?.lift == nil else { return }
                let said = Set(g.state.messages.map(\.line))
                XCTAssertTrue(said.contains("tellRelease") || !said.isDisjoint(with: self.ownWord), "\(k) \(seed): it left without a word from the station")
                if said.contains("tellRelease") { let_go += 1 } else { fuel += 1 }
            }
            let said = g.state.messages.map(\.line)
            XCTAssertFalse(said.contains("heloHome") || said.contains("heloLeavesNow"))
            if let i = said.firstIndex(of: "heloFreed") { XCTAssertTrue(said[..<i].contains("tellRelease")) }
            XCTAssertLessThanOrEqual(said.filter { $0 == "heloFreed" }.count, 1, "\(k) \(seed)")
        } } }
        XCTAssertGreaterThan(let_go, 5); XCTAssertGreaterThan(waited, 5); print("let go \(let_go), fuel \(fuel), waited \(waited)")
    }
    func testTheOrderPanelReleasesItToo() {
        var n = 0
        for k in [CaseKind.kayak, .overdue, .sinking, .breakwater] { for seed in 0..<6 as Range<UInt64> {
            var done = false
            _ = play(k, seed, frees: false) { g in
                guard !done, g.canRelease else { return }
                done = true; n += 1
                XCTAssertTrue(g.orders.contains(.updateHelo), "\(k)"); XCTAssertEqual(g.title(of: .updateHelo), "Release Rescue 6033"); XCTAssertTrue(g.available(.updateHelo).allowed)
                g.perform(.updateHelo); XCTAssertFalse(g.canRelease); XCTAssertFalse(g.state.isAskedAnywhere("airRelease"))
                g.advance(60); if !g.isClosed { XCTAssertEqual(g.assets.last { $0.kind == .helicopter }?.phase, .leaving, "\(k) \(seed)") }
            }
        } }
        XCTAssertGreaterThan(n, 3)
    }
    func testIdleTimeCosts() {
        // The same case, with a boat that never gets a plan.
        func run(_ idle: Bool) -> Game {
            let g = Game(seed: 4, edition: .phone); g.perform(.launch)
            while !g.isClosed, g.clock < g.state.opened + 3 * 3600 {
                if g.state.prompt != nil { g.reply(0) }
                if !idle, g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
                g.advance(10)
            }
            g.perform(.suspend); g.advance(600); return g
        }
        let slow = run(true), quick = run(false)
        XCTAssertGreaterThan(slow.state.log.idleBy?["boat"] ?? 0, 1800); XCTAssertLessThan(quick.state.log.idleBy?["boat"] ?? 0, 300)
        XCTAssertNotNil(slow.state.log.idleBy)
    }
    /// Whoever acts at once is never charged, and waiting that the game forces doesn't count.
    func testSoundPlayIsNeverChargedForWaiting() {
        for k in CaseKind.allCases { for seed in 0..<6 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); _ = AutoPlay.run(g)
            guard let i = g.review()?.items.first(where: { $0.title == "Nobody left waiting" }) else { continue }
            XCTAssertGreaterThanOrEqual(Double(i.points), 0.85 * Double(i.outOf), "\(k) \(seed) \(i.note) \(g.state.log.idleBy ?? [:])")
        } }
    }
    func testPausedTimeCannotCount() {
        let g = Game(seed: 4, edition: .phone); g.perform(.launch); let a = g.state; for _ in 0..<100 { g.advance(0) }; XCTAssertEqual(a.log, g.state.log)
    }
}
