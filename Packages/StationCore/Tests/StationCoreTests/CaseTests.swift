import XCTest
@testable import StationCore

final class CaseTests: XCTestCase {
    func testACaseReplaysTheSameAtAnySpeed() {
        func play(_ step: Double) -> GameState {
            let g = Game(seed: 5, edition: .radio); g.reply(0); g.perform(.launch); g.perform(.county)
            while g.clock < g.state.opened + 5400, !g.isClosed {
                g.advance(min(step, g.state.opened + 5400 - g.clock))
            }
            return g.state
        }
        let a = play(0.35), b = play(47)
        XCTAssertEqual(a.truth.position, b.truth.position); XCTAssertEqual(a.boat.position, b.boat.position)
        XCTAssertEqual(a.messages.map(\.text), b.messages.map(\.text))
    }
    func testSaveAndReload() throws {
        let g = Game(seed: 2, edition: .kayak); g.reply(0); g.perform(.launch)
        for _ in 0..<40 { g.advance(60) }
        if g.state.boat.phase == .standingBy, let s = g.suggestion() { g.order(s.plan) }
        for _ in 0..<15 { g.advance(60) }
        let data = try JSONEncoder().encode(g.state), h = Game(state: try JSONDecoder().decode(GameState.self, from: data))
        XCTAssertEqual(g.state.messages, h.state.messages)
        for _ in 0..<30 { g.advance(60); h.advance(60) }
        XCTAssertEqual(g.state.messages.map(\.text), h.state.messages.map(\.text)); XCTAssertEqual(g.state.boat.position, h.state.boat.position)
        XCTAssertEqual(g.searched, h.searched, accuracy: 0.12, "the rebuilt picture credits the same searching")
        XCTAssertLessThan(data.count, 2_000_000)
    }
    func testTruthStaysHiddenUntilTheCaseCloses() {
        let g = Game(seed: 3, edition: .kayak)
        XCTAssertNil(g.revealed); XCTAssertNil(g.review())
        for _ in 0..<30 { g.advance(60) }
        XCTAssertNil(g.revealed)
        // Moving the hidden person must not change anything the player can see.
        let before = (g.datum!, g.suggestion()!.plan)
        g.truthForTesting.position += Vec(-3000, 2000)
        let h = Game(state: g.state)
        XCTAssertLessThan(before.0.distance(to: h.datum!), 400); XCTAssertEqual(g.datum!, before.0)
        g.perform(.suspend)
        XCTAssertNotNil(g.revealed); XCTAssertNotNil(g.review())
    }
    func testSearchingLowersTheOddsButNeverProvesEmpty() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true)
        g.truthForTesting.position = SeaChart.ludington.position(latitude: 44.0, longitude: -86.9)   // out of the way
        g.truthForTesting.person.current = .zero
        g.perform(.launch); for _ in 0..<13 { g.advance(60) }
        let plan = g.suggestion()!.plan
        XCTAssertEqual(plan.kind, .victorSierra, "the first case teaches Victor Sierra first")
        XCTAssertEqual(g.searched, 0, accuracy: 0.03)
        XCTAssertTrue(g.order(plan))
        while g.state.plan != nil, !g.isClosed { g.advance(60) }
        XCTAssertGreaterThan(g.searched, 0.15); XCTAssertLessThan(g.searched, 0.98)
    }
    func testLearningShrinksTheSearchArea() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true)
        func size() -> Double { let m = g.probabilityMap!; return Double(m.values.filter { $0 > m.level90 }.count) * m.cell * m.cell }
        let before = size(); g.reply(0); g.perform(.county); g.perform(.broadcast)
        for _ in 0..<45 { g.advance(60) }
        XCTAssertTrue(g.state.messages.contains { $0.line == "car" }); XCTAssertNotNil(g.lastSeen)
        XCTAssertLessThan(size(), before * 1.1, "despite 45 more minutes of drift")
    }
    func testCrewRefusesBadOrders() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true)
        g.perform(.launch); for _ in 0..<13 { g.advance(60) }
        let land = SearchPlan(kind: .victorSierra, center: Place.harborEntrance + Vec(1500, 0), reference: g.clock, heading: 0, spacing: 1500)
        XCTAssertNotNil(g.objection(to: land)); XCTAssertFalse(g.order(land)); XCTAssertNil(g.state.plan)
        XCTAssertEqual(g.state.messages.last?.line, "refuseShoal")
        let far = SearchPlan(kind: .parallelTrack, center: SeaChart.ludington.position(latitude: 44, longitude: -86.75), reference: g.clock, heading: 0, spacing: 300, length: 14000, width: 9000)
        XCTAssertFalse(g.order(far)); XCTAssertEqual(g.state.messages.last?.line, "refuseHours")
        g.state.boat.gallons = 80
        let long = SearchPlan(kind: .parallelTrack, center: g.kayak.position + Vec(-9000, 0), reference: g.clock, heading: 0, spacing: 400, length: 5000, width: 3000)
        XCTAssertFalse(g.order(long)); XCTAssertEqual(g.state.messages.last?.line, "refuseFuel")
    }
    func testBoatComesHomeOnReserveFuel() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.perform(.launch)
        for _ in 0..<(9 * 60) { g.advance(60) }
        XCTAssertTrue(g.state.messages.contains { $0.line == "crewLimit" || $0.line == "fuel" || $0.line == "weather" })
        XCTAssertFalse(g.state.boat.isOut)
    }
    func testBearingsNarrowTheSearch() {
        let g = Game(seed: 11, edition: .radio)
        for _ in 0..<20 { g.advance(60) }
        let s = g.state, w = Belief.build(kayak: s.truth.kayakPosition, found: s.truth.kayakFound, now: g.clock, weather: s.weather, evidence: [], sweeps: [], seed: 1)
        let target = w.summary()!.center
        let e = Evidence.bearing(from: Place.southTower, degrees: Place.southTower.bearing(to: target), time: g.clock - 60, error: 2)
        let n = Belief.build(kayak: s.truth.kayakPosition, found: s.truth.kayakFound, now: g.clock, weather: s.weather, evidence: [e], sweeps: [], seed: 1)
        XCTAssertLessThan(n.summary()!.along * n.summary()!.across, w.summary()!.along * w.summary()!.across * 0.6)
    }
    func testRadioFadesWithDistance() {
        let near = RadioPath.quality(from: Place.harborEntrance + Vec(-2000, 0), height: 4, watts: 25, seed: 0)
        let far = RadioPath.quality(from: Place.harborEntrance + Vec(-60000, 0), height: 0.5, watts: 5, seed: 0)
        XCTAssertGreaterThan(near, 0.4); XCTAssertLessThan(far, 0.1)
    }
    func testGarbledCallsCanBeRepeated() throws {
        for seed in 1...60 {
            let g = Game(seed: UInt64(seed), edition: .radio)
            guard let p = g.state.prompt, let i = p.replies.firstIndex(where: { $0.effect == .sayAgain }) else { continue }
            XCTAssertTrue(g.state.messages[0].text.contains("...")); g.reply(i); g.advance(20)
            XCTAssertEqual(g.state.messages.filter { $0.line == "report" }.count, 2); return
        }
        throw XCTSkip("No garbled first call in 60 seeds")
    }
    func testEveryClipTheGameAsksForIsInTheRecordingList() {
        let known = Set(Script.recordings.map(\.name))
        XCTAssertEqual(known.count, Script.recordings.count)
        for seed in 0..<16 {
            let g = Game(seed: UInt64(seed), edition: .radio, isFirst: seed == 0); _ = AutoPlay.run(g)
            for m in g.state.messages where !m.speaker.isSilent {
                for p in m.pieces { for c in Script.clips(m.speaker, p) { XCTAssertTrue(known.contains(c), "\(m.speaker): \(p.text)") } }
            }
        }
    }
    func testManyCasesPlayToAFairEnd() {
        var expected = 0.0, first = 0.0, found = 0; let n = 40
        for seed in 0..<n {
            let g = Game(seed: UInt64(seed) + 100, edition: .kayak), r = AutoPlay.run(g, aircraft: false)       // the odds are for the boat's plan alone
            XCTAssertTrue(g.isClosed, "seed \(seed)"); XCTAssertTrue((0...100).contains(r.score))
            XCTAssertFalse(r.outcome == .safeAshore || r.outcome == .neverLaunched, "those endings arrive with the radio")
            expected += r.firstChance; if r.plans == 1, r.outcome != .suspended { first += 1 }; if r.outcome != .suspended { found += 1 }
        }
        // The odds shown to the player must be honest.
        XCTAssertEqual(first / Double(n), expected / Double(n), accuracy: 0.22)
        XCTAssertGreaterThan(found, n * 4 / 10); XCTAssertLessThan(found, n)
    }
    func testGoodDecisionsScoreWellWhateverTheLuck() {
        let good = AutoPlay.run(Game(seed: 7, edition: .kayak)).score
        let g = Game(seed: 7, edition: .kayak); g.perform(.suspend)
        XCTAssertGreaterThan(good, 80); XCTAssertLessThan(g.review()!.score, 30)
    }
    /// Seeds are how players share a case, so a seed must keep giving the same case. If this fails on purpose, note it in the docs.
    func testFirstCaseIsStable() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true)
        XCTAssertEqual(g.state.messages.count, 1); XCTAssertEqual(g.state.weather.month, 9)
        XCTAssertEqual(Clock.text(g.state.opened), Clock.text(Game(seed: 0, edition: .radio, isFirst: true).state.opened))
    }
    func testThePaddlersRadioGivesBearingsButNotForever() {
        let g = Game(seed: 1, edition: .radio); g.reply(0); g.perform(.launch)
        for _ in 0..<150 where !g.isClosed { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        let calls = g.state.messages.filter { $0.speaker == .paddler }
        XCTAssertGreaterThan(calls.count, 1, "seed 1 has a radio"); XCTAssertLessThanOrEqual(calls.count, Tuning.paddlerCalls)
        XCTAssertGreaterThan(g.bearings.count, 1); XCTAssertTrue(g.state.messages.contains { $0.line == "rogerPaddler" }, "the talk ends with help is coming")
    }
    func testABrokenCallCanBeRepeated() {
        var found = false
        for seed in UInt64(1)...40 where !found {
            let g = Game(seed: seed, edition: .radio); g.reply(0); g.perform(.launch); g.perform(.broadcast)
            for _ in 0..<70 where !g.isClosed && !found {
                g.advance(60)
                guard let p = g.state.prompt else { continue }
                if let i = p.replies.firstIndex(where: { $0.line == "sayAgain" }) {
                    let broken = g.state.messages[p.messageID]
                    XCTAssertFalse(broken.lost.isEmpty); XCTAssertTrue(broken.text.contains("..."))
                    g.reply(i); for _ in 0..<3 { g.advance(30) }
                    let again = g.state.messages.last { $0.line == broken.line }!
                    XCTAssertGreaterThan(again.id, broken.id); XCTAssertGreaterThanOrEqual(again.quality, broken.quality); found = true
                } else { g.reply(0) }
            }
        }
        XCTAssertTrue(found, "some call in forty cases breaks up")
    }
}
