import XCTest
@testable import StationCore

final class StoryTests: XCTestCase {
    static let kinds = CaseKind.allCases.filter { $0 != .kayak }

    private func check(_ g: Game, _ who: String) {
        let k = g.state.kind!.rawValue
        XCTAssertTrue(g.isClosed, "\(who) \(k) seed \(g.state.seed) never ends")
        guard let v = g.review() else { return XCTFail("\(who) \(k) has no review") }
        XCTAssertTrue((0...100).contains(v.score)); XCTAssertEqual(v.items.map(\.outOf).reduce(0, +), 100, "\(who) \(k)")
        for m in g.state.messages {
            XCTAssertFalse(m.text.contains("{") || m.text.contains("}"), "\(k): \(m.text)")
            XCTAssertNil(m.text.range(of: "coast guard|uscg|kayak|paddler", options: [.regularExpression, .caseInsensitive]), "\(k): \(m.text)")
        }
        for i in v.items { XCTAssertNil((i.title + i.note).range(of: "kayak|paddler", options: [.regularExpression, .caseInsensitive]), "\(k): \(i.note)") }
    }
    func testSoundPlayEndsWell() {
        for k in Self.kinds {
            var good = 0
            for seed in 0..<12 {
                let g = Game(seed: UInt64(seed), edition: .phone, kind: k), r = AutoPlay.run(g); check(g, "sound")
                if r.score >= 80 { good += 1 }
            }
            XCTAssertGreaterThanOrEqual(good, 10, k.rawValue)
        }
    }
    /// Someone who picks anything the game allows must never get stuck or crash it.
    func testAnyPlayEnds() {
        for k in Self.kinds {
            var ends: [String: Int] = [:]
            for seed in 0..<16 {
                let g = Game(seed: UInt64(100 + seed), edition: .phone, kind: k); var d = SeededRandom(seed: UInt64(seed) &* 7919)
                while !g.isClosed, g.clock < g.state.opened + 40 * 3600 {
                    if let p = g.state.prompt, d.chance(0.6) { g.reply(Int(d.uniform(0, Double(p.replies.count) - 0.001))) }
                    let o = Order.allCases.filter { g.available($0).allowed && $0 != .suspend }
                    if d.chance(0.25), let x = o.isEmpty ? nil : o[Int(d.uniform(0, Double(o.count) - 0.001))] {
                        if x == .search { if let s = g.suggestion() { g.order(s.plan) } } else { g.perform(x) }
                    }
                    g.advance(d.uniform(20, 400))
                }
                if !g.isClosed { print("OPEN", k, seed, g.state.boat.phase, g.state.messages.suffix(5).map(\.text)) }
                check(g, "random"); ends[g.state.outcome?.rawValue ?? "open", default: 0] += 1
            }
            print(k, ends)
        }
    }
    /// Doing nothing ends the case too, and is graded that way.
    func testNoPlayEnds() {
        for k in Self.kinds {
            var ends: [String: Int] = [:], scores = 0
            for seed in 0..<8 {
                let g = Game(seed: UInt64(200 + seed), edition: .phone, kind: k)
                while !g.isClosed, g.clock < g.state.opened + 40 * 3600 { g.advance(300) }
                if !g.isClosed { print("OPEN", k, seed, g.state.messages.suffix(4).map(\.text)) }
                check(g, "idle"); ends[g.state.outcome?.rawValue ?? "open", default: 0] += 1; scores += g.review()?.score ?? 0
            }
            print(k, ends, "score", scores / 8); XCTAssertLessThan(scores / 8, 45, k.rawValue)
        }
    }
    func testReplaysTheSameAtAnySpeedAndAfterASave() throws {
        for k in Self.kinds {
            func play(_ step: Double, save: Bool) throws -> GameState {
                var g = Game(seed: 11, edition: .phone, kind: k); g.reply(0); g.perform(.launch); g.perform(.helicopter)
                if save { g = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state))) }
                while g.clock < g.state.opened + 5400, !g.isClosed { g.advance(min(step, g.state.opened + 5400 - g.clock)) }
                return g.state
            }
            let a = try play(0.35, save: false), b = try play(47, save: true)
            XCTAssertEqual(a.truth.position, b.truth.position, k.rawValue); XCTAssertEqual(a.messages.map(\.text), b.messages.map(\.text), k.rawValue)
        }
    }
    func testTruthStaysHidden() {
        for k in Self.kinds {
            let g = Game(seed: 4, edition: .phone, kind: k); XCTAssertNil(g.revealed); XCTAssertNil(g.review())
            for _ in 0..<5 { g.advance(60) }
            if !g.isClosed { XCTAssertNil(g.revealed) }
        }
    }
}
