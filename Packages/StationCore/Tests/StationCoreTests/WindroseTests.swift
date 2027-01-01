import XCTest
@testable import StationCore

/// The overdue sailboat after the aircraft finds it (Heather, build 10).
final class WindroseTests: XCTestCase {
    private func found(_ seed: UInt64, launch: Bool = false) -> Game? {
        let g = Game(seed: seed, edition: .phone, kind: .overdue); guard g.state.story!.harbor == nil else { return nil }
        g.perform(.harborOffice); if launch { g.perform(.launch) }
        for _ in 0..<4000 where !g.isClosed && g.state.story?.sail == nil {
            g.advance(10); if let p = g.state.prompt { g.reply(p.replies.count - 1) }
            if g.available(.helicopter).allowed, g.clock > g.state.opened + 300 { g.perform(.helicopter) }
        }
        // Some nights nobody finds her, and then there is nothing to choose.
        return g.isClosed || g.state.story?.sail == nil ? nil : g
    }
    private func lines(_ g: Game) -> [String] { g.state.messages.map(\.line) }
    private func play(_ g: Game, _ pick: String, each: (Game) -> Void = { _ in }) {
        for _ in 0..<9000 where !g.isClosed { if let p = g.state.prompt { g.reply(p.replies.firstIndex { $0.tag == pick } ?? 0) }; g.advance(10); each(g) }
    }
    func testEveryChoiceEndsWithEveryoneAccountedFor() {
        var n = 0
        for seed in 0..<12 as Range<UInt64> { for pick in ["wrHoist", "wrHold", "wrRelease"] { for help in [Order.launch, .towboat] {
            guard let g = found(seed) else { continue }
            n += 1
            XCTAssertTrue(g.available(.launch).allowed && g.orders.contains(.launch)); XCTAssertTrue(g.available(.towboat).allowed && g.orders.contains(.towboat))
            g.perform(help); if help == .towboat { for _ in 0..<12 { g.advance(10) }; if g.available(.launch).allowed, !g.shownAssets.contains(where: { $0.kind == .towboat }), !g.assetCountdowns.contains(where: { $0.kind == .towboat }) { g.perform(.launch) } }
            var left: Double?, reached: Double?
            play(g, pick) { g in
                if reached == nil, g.state.story?.found != nil { reached = g.clock }
                if left == nil, g.state.story?.sail != nil, !(g.state.story!.assets.contains { $0.kind == .helicopter && $0.phase == .working }) { left = g.clock }
            }
            let all = lines(g); XCTAssertTrue(all.contains("wrHail")); XCTAssertTrue(all.contains("heloSailAsk")); XCTAssertTrue(["towedIn", "takenOff"].contains("\(g.state.outcome!)"), "\(seed) \(pick) \(help) \(g.state.outcome!)")
            if pick == "wrHold", !all.contains("heloSailFuel") { XCTAssertGreaterThanOrEqual(left ?? .infinity, reached ?? 0, "it waited for the boat"); XCTAssertTrue(all.contains("heloSailDone")) }
            if pick == "wrHoist" { XCTAssertTrue(all.contains("liftDone") || all.contains("farDone")); XCTAssertEqual(g.state.outcome, .takenOff) }
            XCTAssertEqual(g.review()!.items.reduce(0) { $0 + $1.outOf }, 100)
        } } }
        XCTAssertGreaterThan(n, 30)
    }
    func testTheTurnedBoatSaysSo() {
        var n = 0
        for seed in 0..<12 as Range<UInt64> { guard let g = found(seed, launch: true), g.state.boat.phase == .standingBy else { continue }
            for _ in 0..<12 { g.advance(10) }; n += 1; XCTAssertTrue(lines(g).contains { $0.hasPrefix("divert") }) }
        XCTAssertGreaterThan(n, 3)
    }
    /// "Unknown area circle began to grow as they departed though. Shouldn't that be gone?"
    func testNoLikelyAreaOnceEveryoneIsInHand() {
        for k in CaseKind.allCases { for seed in 0..<5 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k)
            for _ in 0..<3000 where !g.isClosed {
                if g.state.prompt != nil { g.reply(0) }
                for o in [Order.launch, .harborOffice, .helicopter] where g.orders.contains(o) && g.available(o).allowed { g.perform(o) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, g.courseAhead.isEmpty, let s = g.suggestion() { g.order(s.plan) }
                g.advance(10)
                if g.state.handover != nil && k != .sinking && k != .pier || g.state.story?.isSecured == true || [.disabled, .overdue].contains(k) && g.state.story?.found != nil { XCTAssertNil(g.probabilityMap, "\(k) \(seed)"); XCTAssertTrue(g.isReached) }
                if k == .sinking, let s = g.state.story, s.found != nil, s.raftFound == nil, !g.isClosed, !g.isInSight { XCTAssertNotNil(g.probabilityMap) }
            }
        } }
    }
}
