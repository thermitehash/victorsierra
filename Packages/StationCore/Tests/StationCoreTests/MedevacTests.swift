import XCTest
@testable import StationCore

/// The civilian medical helicopter that meets the aircraft at an airport.
final class MedevacTests: XCTestCase {
    override func tearDown() { Coast.now = Coast.byID(.ludington) }
    private func lines(_ g: Game) -> [String] { g.state.messages.map(\.line) }
    /// Plays soundly, but sends the aircraft to the nearest airport and asks for both when that is offered.
    private func play(_ k: CaseKind, _ seed: UInt64, _ coast: Coast.ID, takes: Bool, each: (Game) -> Void = { _ in }) -> (g: Game, offered: Bool, hurt: Bool) {
        let g = Game(seed: seed, edition: .phone, kind: k, coast: coast); var offered = false, hurt = false
        for _ in 0..<2500 where !g.isClosed {
            if let l = g.state.flight?.lift, l.worst == 1 { hurt = true }
            if let p = g.state.prompt {
                let both = p.replies.firstIndex { $0.tag == "liftMedicBoth" }
                if both != nil {
                    offered = true; XCTAssertEqual(g.state.flight?.lift?.worst, 1, "only for someone alive and badly off"); XCTAssertNotNil(g.state.flight?.lift?.goal?.medevac)
                }
                g.reply(both.map { takes ? $0 : 0 } ?? p.replies.firstIndex { $0.tag?.hasPrefix("lift") == true } ?? g.soundReply)
            }
            if g.available(.helicopter).allowed, !lines(g).contains("heloAirborne") { g.perform(.helicopter) }
            _ = g.advance(30); each(g)
        }
        return (g, offered, hurt)
    }
    func testItIsRareAndAnswersEveryTime() throws {
        var cases = 0, offers = 0, came = 0, refused = 0, took = 0, shown = 0
        for (coast, k, seeds) in [(Coast.ID.ludington, CaseKind.kayak, 0..<27), (.ludington, .sinking, 10..<20), (.ludington, .overboard, 0..<8), (.ludington, .pier, 24..<26), (.littlecreek, .swimmers, 0..<8)] as [(Coast.ID, CaseKind, Range<UInt64>)] { do { for seed in seeds {
            var seen = false
            let (g, offered, _) = play(k, seed, coast, takes: true) { g in
                guard let v = g.landVehicles.first(where: { $0.kind == .medevac }) else { return }
                seen = true; XCTAssertEqual(v.letter, "H"); XCTAssertTrue(lines(g).contains("flyYes"), "the chart shows only what was said")
            }
            cases += 1; let all = lines(g); guard offered else { XCTAssertFalse(all.contains { $0.hasPrefix("fly") }); continue }
            offers += 1; if seen { shown += 1 }
            guard all.contains("flyAsk") else { continue }
            XCTAssertEqual(all.count { $0 == "flyAsk" }, 1); XCTAssertLessThanOrEqual(all.count { ["flyYes", "flyBusy", "flyWeather"].contains($0) }, 1)
            let listed = g.accounts().contains { $0.who == "MEDICAL HELICOPTER" }; XCTAssertEqual(listed, all.contains("flyYes"), "\(k) \(seed)")
            if all.contains("flyYes") { came += 1 } else if all.contains("flyBusy") || all.contains("flyWeather") { refused += 1 }
            if all.contains("flyHas") { took += 1 }
            XCTAssertEqual(g.review()!.items.reduce(0) { $0 + $1.outOf }, 100)
            let d = try JSONEncoder().encode(g.state); XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: d).flight?.medevac, g.state.flight?.medevac)
        } } }
        print("MEDEVAC cases \(cases) offered \(offers) came \(came) refused \(refused) took \(took) shown \(shown)")
        XCTAssertGreaterThan(offers, 2); XCTAssertLessThan(offers * 3, cases, "it is a rare option"); XCTAssertGreaterThan(came, 0); XCTAssertGreaterThan(refused, 0)
    }
    /// Asking or not asking changes no points.
    func testItIsNotScored() {
        var n = 0
        for k in [CaseKind.kayak, .sinking] { for seed in 8..<19 as Range<UInt64> where n < 4 {
            let a = play(k, seed, .ludington, takes: true); guard a.offered else { continue }
            let b = play(k, seed, .ludington, takes: false); n += 1
            XCTAssertEqual(a.g.review()!.score, b.g.review()!.score, "\(k) \(seed)"); XCTAssertEqual(a.g.state.outcome, b.g.state.outcome)
            XCTAssertEqual(a.g.review()!.items.first { $0.title == "Once the aircraft had them" }?.points, b.g.review()!.items.first { $0.title == "Once the aircraft had them" }?.points, "\(k) \(seed)")
            XCTAssertFalse(lines(b.g).contains { $0.hasPrefix("fly") })
        } }
        XCTAssertGreaterThan(n, 0)
    }
    /// Every airport that has one is in reach, and the time it takes is believable.
    func testWhereItComesFrom() {
        for id in [Coast.ID.ludington, .marquette, .littlecreek] {
            Coast.now = Coast.byID(id)
            let with = Airfield.here.filter { $0.medevac != nil }; XCTAssertFalse(with.isEmpty, "\(id)")
            for f in with { let nm = f.medevac!.base.distance(to: f.position) / Unit.nm; print("MEDEVAC from", id, f.name, Int(nm), "nm", Int(Tuning.medevacReady + nm / Tuning.medevacKnots * 60), "min"); XCTAssertGreaterThan(nm, 15); XCTAssertLessThan(nm, 125) }
        }
    }
    /// When that is the last of the case, it stays open until the medical helicopter has them, and the aircraft waits beside them.
    func testTheCaseWaitsForIt() {
        for seed in [8, 17, 18] as [UInt64] {
            var near = false, waits = false
            let (g, _, _) = play(.kayak, seed, .ludington, takes: true) { g in
                if let v = g.medevacShown, v.position.distance(to: Airfield.mason.position) < 12 * Unit.nm { near = true }
                if g.state.flight?.lift?.handed != nil { waits = true; XCTAssertEqual(g.assets.last { $0.kind == .helicopter }?.phase, .waiting) }
            }
            let all = lines(g); XCTAssertTrue(g.isClosed); XCTAssertTrue(all.contains("flyHas"), "\(seed)"); XCTAssertTrue(near && waits, "\(seed)"); XCTAssertEqual(all.count { $0 == "liftDone" }, 1)
            XCTAssertEqual(g.accounts().first { $0.who == "MEDICAL HELICOPTER" }?.what.hasPrefix("Took one"), true)
            XCTAssertEqual(g.state.flight?.air?.handed, 1)
        }
    }
    /// With the case still open once the survivor is handed over, Sector says when the medical helicopter has them, and then it leaves the chart.
    func testItTakesThemToHospital() {
        let (g, _, _) = play(.kayak, 8, .ludington, takes: true) { g in
            // The case would close here, so it is held open.
            if g.story.medevac != nil, g.story.lift != nil { g.story.lift!.outcome = nil }
        }
        let all = g.state.messages; guard let yes = all.first(where: { $0.line == "flyYes" }), let has = all.first(where: { $0.line == "flyHas" }) else { return XCTFail("\(lines(g))") }
        XCTAssertGreaterThan(has.time - yes.time, 30 * 60); XCTAssertTrue(has.text.contains("Traverse City")); XCTAssertNil(g.medevacShown)
        XCTAssertEqual(g.state.flight?.medevac?.taken, has.time)
    }
}
