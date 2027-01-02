import XCTest
@testable import StationCore

/// The nine cases that only Little Creek has.
final class LittleCreekCasesTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    private static let nine = CaseKind.littleCreek.filter(\.isBay)
    private static let elsewhere = ["Ludington", "Pentwater", "Manistee", "Mason", "Harbor One", "Lake Michigan", "Sector Lake", "Marquette", "Traverse", "29500", "County", "sheriff", "Muskegon", "Coast Guard", "USCG", "—"]
    private func make(_ k: CaseKind, _ seed: UInt64) -> Game { Game(seed: seed, edition: .phone, kind: k, coast: .littlecreek) }
    /// Everything on the screen and on the air, checked for names from other places and for blanks nobody filled in.
    private func check(_ words: [String], _ about: String) {
        for t in words { for w in Self.elsewhere + ["{", "}"] where t.contains(w) { XCTFail("\(about): \(w) in \(t)") } }
    }
    private func screen(_ g: Game) -> [String] {
        g.orders.flatMap { [g.title(of: $0), g.available($0).note] } + (g.state.prompt?.replies.map(\.label) ?? []) + [g.sceneLabel.title, g.sceneLabel.second, g.sceneName]
    }
    func testTheTenCasesOfEachStation() {
        XCTAssertEqual(CaseKind.littleCreek.count, 10); XCTAssertEqual(Set(CaseKind.littleCreek).count, 10); XCTAssertEqual(CaseKind.all(at: .littlecreek), CaseKind.littleCreek)
        for k in CaseKind.allCases { XCTAssertFalse(k.isBay, "\(k) belongs to Little Creek") }
        for k in CaseKind.littleCreek { check([k.title, k.about], "\(k)") }
    }
    func testSoundPlayEndsWellAndNamesNoOtherPlace() {
        for k in Self.nine { var scores: [Int] = []
            for seed in 0..<12 as Range<UInt64> {
                let g = make(k, seed), r = AutoPlay.run(g, aircraft: seed % 3 != 0) ; scores.append(r.score)
                XCTAssertTrue(g.isClosed, "\(k) \(seed)"); XCTAssertGreaterThanOrEqual(r.score, ServiceRecord.passScore, "\(k) \(seed) \(r.outcome)")
                check(g.state.messages.map(\.text) + screen(g) + (g.review()?.items.flatMap { [$0.title, $0.note] } ?? []) + [g.endLabels.start, g.endLabels.startNote, g.endLabels.end], "\(k) \(seed)")
                for m in g.state.messages { if let l = Script.byID[m.line], !l.speaker.isSilent { XCTAssertTrue(Script.isHeard(l, on: .littlecreek) && Script.isPlayed(l, on: .littlecreek), "\(m.line) is not on Little Creek's list") } }
            }
            XCTAssertGreaterThan(scores.reduce(0, +) / scores.count, 88, "\(k) \(scores)")
        }
    }
    /// Any answer and any order at any time, with a save and a reload on the way. Nothing may stop the case, and the saved case goes on just like the first.
    private func tryAnything(_ k: CaseKind, _ seeds: ClosedRange<UInt64> = 1...10) throws {
        for seed in seeds {
            var g = make(k, seed), r = SeededRandom(seed: seed &* 77), twin: Game?
            func both(_ f: (Game) -> Void) { f(g); if let twin { f(twin) } }
            for i in 0..<1500 where !g.isClosed && g.clock < g.state.opened + 12 * 3600 {
                if i == 60 { twin = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state))) }
                if i == 300 { twin = nil; g = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state))) }
                if let p = g.state.prompt, r.chance(0.6) { XCTAssertFalse(p.replies.isEmpty); let n = Int(r.uniform(0, Double(p.replies.count) - 0.01)); both { $0.reply(n) } }
                let able = g.orders.filter { g.available($0).allowed && $0 != .search && $0 != .suspend }
                if r.chance(0.15), let o = able.randomElement(using: &r) { both { $0.perform(o) } }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, r.chance(0.3), let s = g.suggestion() { both { $0.order(s.plan) } }
                if i % 25 == 0 { check(screen(g), "\(k) \(seed)") }
                both { $0.advance(i < 300 ? 20 : 60) }
                if let there = twin, let (a, b) = zip(g.state.messages, there.state.messages).first(where: { $0.text != $1.text }) ?? (g.state.messages.count != there.state.messages.count ? (g.state.messages.last!, there.state.messages.last!) : nil) {
                    // A plan worked out again after a reload may differ in its last digit. The words may not.
                    // The likely area is estimated afresh too, some 20 metres off. An aircraft given that area flies other lanes, and may see them sooner or later.
                    let moved = zip([g.state.story?.brief?.center], [there.state.story?.brief?.center]).contains { x, y in x.flatMap { x in y.map { x.distance(to: $0) > 1 } } ?? false }
                        // The same for a sheriff's boat asked to look around that area: its lanes start from the same estimate.
                        || zip([g.state.patrol], [there.state.patrol]).contains { x, y in x.flatMap { x in y.map { x.path.count != $0.path.count || zip(x.path, $0.path).contains { $0.distance(to: $1) > 1 } } } ?? false }
                    if !moved, a.text.filter({ !$0.isNumber }) != b.text.filter({ !$0.isNumber }) { XCTFail("\(k) \(seed), step \(i): the saved case went another way. First: \(Clock.text(a.time)) \(a.text) Saved: \(Clock.text(b.time)) \(b.text)") }; twin = nil
                }
            }
            if !g.isClosed { g.close(.suspended) }
            check(g.state.messages.map(\.text) + (g.review()?.items.flatMap { [$0.title, $0.note] } ?? []), "\(k) \(seed)")
            XCTAssertNotNil(g.review(), "\(k) \(seed)")
        }
    }
    func testAnythingGoesTheSailboat() throws { try tryAnything(.crossing) }
    func testAnythingGoesTheSquall() throws { try tryAnything(.squall) }
    func testAnythingGoesTheRocks() throws { try tryAnything(.rocks) }
    func testAnythingGoesTheCruiseShip() throws { try tryAnything(.cruise) }
    func testAnythingGoesTheTruck() throws { try tryAnything(.truck) }
    func testAnythingGoesTheKayaker() throws { try tryAnything(.lynnhaven, 1...4) }
    func testAnythingGoesTheRaft() throws { try tryAnything(.offshore) }
    func testAnythingGoesTheSwimmer() throws { try tryAnything(.swimmers) }
    func testAnythingGoesTheCoalShip() throws { try tryAnything(.collier) }
    /// Doing nothing at all is never a pass, and never hangs.
    func testDoingNothingFails() {
        for k in Self.nine { for seed in 1...3 as ClosedRange<UInt64> {
            let g = make(k, seed); for _ in 0..<600 where !g.isClosed { g.advance(60) }
            if !g.isClosed { g.close(.suspended) }
            XCTAssertLessThan(g.review()?.score ?? 0, ServiceRecord.passScore, "\(k) \(seed)")
        } }
    }
    /// Told to sail on, the tired crew ends up in the channel again.
    func testLettingTheSailboatGoBringsItBack() {
        let g = make(.crossing, 4); g.perform(.launch)
        for _ in 0..<800 where !g.isClosed {
            if let p = g.state.prompt { g.reply(p.replies.firstIndex { $0.tag == "letgo" } ?? g.soundReply) }
            g.advance(10)
        }
        let lines = g.state.messages.map(\.line); XCTAssertTrue(lines.contains("lcxGo")); XCTAssertTrue(lines.contains("lcxAgain"), "\(lines.suffix(8))"); XCTAssertTrue(g.isClosed)
    }
    /// Whoever is picked up first at Second Island, everyone is brought in.
    func testNobodyIsLeftOnTheRocks() {
        for seed in 0..<40 as Range<UInt64> { let g = make(.rocks, seed), r = AutoPlay.run(g); XCTAssertTrue(g.state.story!.used.contains("offRocks"), "seed \(seed)"); XCTAssertLessThan(r.minutes, 15 * 60) }
    }
}
