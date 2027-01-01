import XCTest
@testable import StationCore

/// Everything that moves on the chart goes the way it is pointing.
final class MotionTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    /// Heather, playing build 19: the Dorothy Kane "slides sideways instead of turning". Any vessel or aircraft that keeps moving more than 40 degrees off
    /// its bow for more than a minute is sliding. The people and things adrift are left out: they are meant to.
    func testNothingSlidesSideways() {
        var moved: Set<String> = []
        for (coast, kinds) in [(Coast.ludington, CaseKind.all(at: .ludington)), (.marquette, [.kayak, .disabled, .sinking]), (.littlecreek, CaseKind.all(at: .littlecreek))] { for k in kinds { for seed in 0..<2 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k, coast: coast.id); var last: [String: Vec] = [:], off: [String: Int] = [:], bad: Set<String> = []
            func look(_ n: String, _ p: Vec, _ h: Double, _ knots: Double) {
                defer { last[n] = p }
                guard let q = last[n], knots > 1 else { off[n] = 0; return }
                let d = p.distance(to: q); guard d > 0.5 * knots * Unit.knot * Tuning.tick, d < 400 else { off[n] = 0; return }
                moved.insert(n)
                if abs(angleDifference(q.bearing(to: p), h)) > 40 { off[n, default: 0] += 1 } else { off[n] = 0 }
                if off[n]! > 6 { bad.insert(n) }
            }
            for o in [Order.launch, .helicopter, .patrol] where g.available(o).allowed { g.perform(o) }
            while !g.isClosed, g.clock < g.state.opened + 5 * 3600 {
                if g.state.prompt != nil { g.reply(g.soundReply) }
                g.advance(Tuning.tick)
                if Int(g.clock - g.state.opened) % 600 < Int(Tuning.tick) { for o in [Order.surgeon, .helicopter, .search, .towboat, .assist, .harborOffice] where g.state.prompt == nil && g.orders.contains(o) && g.available(o).allowed { g.perform(o) } }
                look("29500", g.state.boat.position, g.state.boat.heading, g.state.boat.speedKnots)
                for a in g.shownAssets { look(a.name, a.position, a.heading, a.speedKnots) }
                for p in g.passing { look(p.name, p.position, p.heading, p.speedKnots) }
                if let p = g.state.patrol { look("patrol", p.position, p.heading, p.speedKnots) }
                if let p = g.state.harborOne { look("harborOne", p.position, p.heading, p.speedKnots) }
                if let t = g.tugOnChart { look("tug", t.position, t.heading, t.speedKnots) }
                if let t = g.shipOnChart { look(t.name, t.position, t.heading, t.speedKnots) }
                if let f = g.ferry, !f.note.contains("dock") { look("ferry", f.position, f.heading, f.speedKnots) }
            }
            XCTAssertTrue(bad.isEmpty, "\(k) \(seed): \(bad.sorted())")
        } } }
        XCTAssertTrue(moved.isSuperset(of: ["29500", "RESCUE 6033", "tug", "OCEAN LARK"]), "\(moved.sorted())")
    }
    /// From wherever she is, whichever way she was going, she comes round bow first, gets a berth, slows for the harbor and ties up at the wharf.
    func testTheTugComesInLikeAShip() {
        for seed in 0..<12 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .tug); g.advance(5)
            guard !g.more.grave else { continue }
            var told = false, turning = 0.0, fast = 0.0
            while !g.isClosed, g.clock < g.state.opened + 12 * 3600 {
                if let p = g.state.prompt { g.reply(p.replies.firstIndex { $0.tag == "tgIn" } ?? g.soundReply) }
                if !told, g.available(.meet).allowed { g.perform(.meet); told = true }
                let before = g.more.heading, at = g.state.truth.position; g.advance(Tuning.tick)
                turning = max(turning, abs(angleDifference(g.more.heading, before)) / Tuning.tick)
                if Harbor.contains(at) { fast = max(fast, at.distance(to: g.state.truth.position) / Tuning.tick / Unit.knot) }
            }
            let said = g.state.messages.map(\.line)
            XCTAssertLessThanOrEqual(turning, Tuning.tugTurn + 0.01); XCTAssertLessThan(fast, Harbor.slowKnots + 0.1)
            XCTAssertLessThan(g.state.truth.position.distance(to: Harbor.wharf), 5, "seed \(seed)")
            XCTAssertLessThan(abs(angleDifference(g.more.heading, 192)), 6, "lies along the wall, seed \(seed) \(g.more.heading)")
            let order = ["tgCall", "tgHere", "tgInTell", "tgInRoger", "tgHail", "tgShift", "tgShiftRoger", "tgBerth", "tgMoored", "tgDone"].map { said.firstIndex(of: $0) ?? -1 }
            XCTAssertEqual(order, order.sorted(), "seed \(seed) \(order)"); XCTAssertFalse(order.contains(-1), "seed \(seed) \(order)")
        }
    }
    /// She doesn't guess the order before it is given.
    func testNobodyAnswersAnOrderBeforeItIsGiven() {
        let words = Script.all.first { $0.id == "tgHere" }!.template
        XCTAssertTrue(words.hasSuffix("Go ahead. Over.")); XCTAssertNil(words.range(of: "Ludington.*(heading|come|turn|make for)", options: .regularExpression))
    }
}
