import XCTest
@testable import StationCore

final class PhoneTests: XCTestCase {
    /// Plays minute by minute, picking the reply that `choose` names, until `done`.
    private func play(_ seed: UInt64, minutes: Int = 240, choose: (Prompt) -> Int = { _ in 0 }, done: (Game) -> Bool = { _ in false }) -> Game {
        let g = Game(seed: seed, edition: .phone); g.reply(0)
        for _ in 0..<(minutes * 6) where !g.isClosed && !done(g) { g.advance(10); if let p = g.state.prompt { g.reply(choose(p)) } }
        return g
    }
    private func calls(_ g: Game) -> [String] { g.state.messages.filter { $0.speaker == .caller }.map(\.line) }

    func testSomeKayakersCall911AndCanBePutThrough() {
        var called = 0, spoke = 0
        for s in UInt64(1)...40 {
            let g = play(s); if g.state.phone?.calls ?? 0 > 0 { called += 1 }; if !calls(g).isEmpty { spoke += 1 }
            XCTAssertLessThanOrEqual(g.state.phone?.calls ?? 0, Tuning.phoneCalls)
        }
        XCTAssertGreaterThan(called, 12); XCTAssertLessThan(called, 34, "not everyone has a working phone"); XCTAssertGreaterThan(spoke, 8)
    }
    func testCountyCanRelayInstead() {
        var told = 0
        for s in UInt64(1)...40 {
            let g = play(s, choose: { p in p.replies.firstIndex { $0.effect == .relayCall } ?? 0 })
            XCTAssertTrue(calls(g).isEmpty, "you never hear a caller the county keeps")
            if g.state.messages.contains(where: { $0.line == "relaySee" }) { told += 1 }
        }
        XCTAssertGreaterThan(told, 8)
    }
    func testTheCountyNeverSaysHowFarToTrustIt() {
        for l in Script.lines where l.speaker == .county {
            for w in ["lean", "trust", "rely", "rough", "careful", "accurate", "grain of salt"] { XCTAssertFalse(l.template.lowercased().contains(w), l.id) }
        }
    }
    func testNoOneSaysGoodbye() {
        for l in Script.lines where l.speaker == .caller { for w in ["goodbye", "wife", "husband", "tell my", "love"] { XCTAssertFalse(l.template.lowercased().contains(w), l.id) } }
    }
    func testAPhoneCircleIsHonest() {
        // A circle quoted at nine in ten should hold the phone about nine times in ten.
        var inside = 0, all = 0
        for s in UInt64(1)...150 {
            let g = play(s, minutes: 70, done: { !$0.phoneAreas.isEmpty }), t = g.truthForTesting
            guard let a = g.phoneAreas.first, a.toward == nil else { continue }
            let real = t.separation + t.person.displacement(g.state.weather, t.separated, a.time, from: t.separation)
            all += 1; if real.distance(to: a.center) <= a.radius { inside += 1 }
            XCTAssertLessThan(a.time, g.clock + 1)
        }
        XCTAssertGreaterThan(all, 25); XCTAssertGreaterThan(Double(inside) / Double(all), 0.8)
    }
    func testAFixPullsTheSearchInAndThenItSpreads() {
        let s = Game(seed: 5, edition: .phone).state, t = s.truth, now = s.clock
        let real = t.separation + t.person.displacement(s.weather, t.separated, now, from: t.separation)
        func size(_ e: [Evidence], _ later: Double) -> Double { let b = Belief.build(kayak: t.kayakPosition, found: t.kayakFound, now: now + later, weather: s.weather, evidence: e, sweeps: [], seed: 3).summary()!; return b.along * b.across }
        let fix = [Evidence.fix(at: real, radius: 46, time: now)]
        XCTAssertLessThan(size(fix, 60), size([], 60) / 100); XCTAssertGreaterThan(size(fix, 3600), size(fix, 300) * 10, "an old position is worth less")
        let far = [Evidence.fix(at: real, radius: 3219, time: now)]
        XCTAssertLessThan(size(fix + far, 60), size(far, 60), "a rough circle never undoes a tight one")
    }
    func testWhatTheySeeFitsWhereTheyAre() {
        let w = Weather(month: 7, day: 1, speedKnots: .init(repeating: 6, count: 49), fromDegrees: .init(repeating: 200, count: 49), waterC: 20, visibilityNM: 10), noon = 13 * 3600.0
        func odds(_ p: Vec, _ t: Double) -> [Double] { let o = Landmarks.odds(p, w, t); XCTAssertEqual(o.reduce(0, +), 1, accuracy: 1e-9); return o }
        let by = odds(Place.farLight + Vec(-2500, 0), noon), out = odds(Place.farLight + Vec(-24000, 0), noon)
        XCTAssertGreaterThan(by[Landmarks.Sight.bigSableNear.rawValue], 0.4); XCTAssertGreaterThan(out[Landmarks.Sight.onlyWater.rawValue], 0.8)
        XCTAssertGreaterThan(odds(Place.harborEntrance + Vec(-4500, 0), noon)[Landmarks.Sight.breakwater.rawValue], 0.3)
        XCTAssertGreaterThan(odds(Place.farLight + Vec(-5000, 0), 86400)[Landmarks.Sight.flash.rawValue], 0.8, "at night only the light shows")
        for k in ["sees", "seesLate", "seesRelay"] { XCTAssertEqual(Script.lists[k]!.count, Landmarks.Sight.allCases.count) }
    }
    func testTheLocationLinkNeedsANumberFirst() {
        let g = Game(seed: 2, edition: .phone); XCTAssertFalse(g.available(.locate).allowed); g.perform(.locate); XCTAssertFalse(g.state.messages.contains { $0.line == "askLink" })
        var answered = 0, ignored = 0
        for s in UInt64(1)...40 {
            let h = play(s, minutes: 90, done: { $0.phoneAreas.count > 0 }); guard h.available(.locate).allowed else { continue }
            h.perform(.locate); XCTAssertFalse(h.available(.locate).allowed)
            for _ in 0..<40 { h.advance(10) }
            if h.state.messages.contains(where: { $0.line == "linkFix" }) { answered += 1 }; if h.state.messages.contains(where: { $0.line == "linkNone" }) { ignored += 1 }
        }
        XCTAssertGreaterThan(answered, 2); XCTAssertGreaterThan(ignored, 2)
        XCTAssertFalse(Game(seed: 1, edition: .radio).orders.contains(.locate))
    }
    func testAnUnansweredCallIsLost() {
        for s in UInt64(1)...40 {
            let g = Game(seed: s, edition: .phone); g.reply(0)
            for _ in 0..<600 where g.state.phone?.mode != .offered { g.advance(10) }
            guard g.state.phone?.mode == .offered else { continue }
            for _ in 0..<40 { g.advance(10) }
            XCTAssertTrue(g.state.messages.contains { $0.line == "lostCall" }); XCTAssertNotEqual(g.state.phone?.mode, .offered); return
        }
        XCTFail("no call in forty cases")
    }
    func testACaseWithAPhoneSavesAndReloadsMidCall() throws {
        let inCall: (Game) -> Bool = { $0.state.phone?.mode == .direct }
        let g = try XCTUnwrap((UInt64(1)...40).lazy.map { self.play($0, done: inCall) }.first(where: inCall))
        let h = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state)))
        for _ in 0..<120 { for x in [g, h] { x.advance(10); if x.state.prompt != nil { x.reply(0) } } }
        XCTAssertEqual(g.state.messages.map(\.text), h.state.messages.map(\.text))
    }
    /// A case saved by build 2 has none of the new fields.
    func testAnOlderSaveStillOpens() throws {
        let g = Game(seed: 1, edition: .radio); g.reply(0); g.advance(600)
        var o = try JSONSerialization.jsonObject(with: JSONEncoder().encode(g.state)) as! [String: Any]
        o["version"] = nil; o["phone"] = nil; var t = o["truth"] as! [String: Any]; t["phoneUntil"] = nil; o["truth"] = t
        let s = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: o))
        XCTAssertNil(s.version); let h = Game(state: s); h.advance(1200); XCTAssertGreaterThan(h.clock, g.clock)
    }
    func testAutomaticPlayStaysHonestWithPhones() {
        var expected = 0.0, first = 0.0, found = 0; let n = 60; let known = Set(Script.recordings.map(\.name))
        for s in 0..<n {
            let g = Game(seed: UInt64(s) + 300, edition: .phone), r = AutoPlay.run(g)
            XCTAssertTrue(g.isClosed)
            if ![.neverLaunched, .safeAshore].contains(r.outcome) { expected += r.firstChance; if r.plans == 1, r.outcome != .suspended { first += 1 }; if r.outcome != .suspended { found += 1 } }
            for m in g.state.messages where !m.speaker.isSilent { for p in m.pieces { for c in Script.clips(m.speaker, p) { XCTAssertTrue(known.contains(c), p.text) } } }
        }
        XCTAssertEqual(first / Double(n), expected / Double(n), accuracy: 0.22); XCTAssertLessThan(found, n)
    }

    // MARK: Lessons

    func testLessonsAreShortRecordedAndHaveASource() {
        let known = Set(Script.recordings.map(\.name))
        let every = Lesson.all + Lesson.career; XCTAssertEqual(Set(every.map(\.id)).count, every.count)
        for l in every {
            XCTAssertFalse(l.sources.isEmpty, l.id); XCTAssertTrue((1...4).contains(l.steps.count))
            for (i, s) in l.steps.enumerated() {
                XCTAssertLessThan(s.split(separator: " ").count, 42, s)
                for w in ["coast guard", "official"] { XCTAssertFalse(s.lowercased().contains(w), "nothing may suggest an endorsement") }
                let m = l.message(i); XCTAssertEqual(m.text, s); for c in Script.clips(.instructor, m.pieces[0]) { XCTAssertTrue(known.contains(c)) }
            }
        }
    }
    func testTheDatumHasItsOwnLesson() {
        let g = Game(seed: 0, edition: .phone, isFirst: true), l = Lesson.byID("datum")!
        XCTAssertTrue(g.lessons().map(\.id).contains("datum")); XCTAssertTrue(g.note(l)!.contains("north"))
    }
    func testEveryBoatGettingReadyHasACountdown() {
        let g = Game(seed: 0, edition: .phone, isFirst: true); g.reply(0); XCTAssertTrue(g.helperCountdowns.isEmpty)
        g.perform(.patrol); g.perform(.harborOne)
        for _ in 0..<12 where g.helperCountdowns.count < 2 { g.advance(10) }
        XCTAssertEqual(g.helperCountdowns.map(\.owner), [.sheriff, .city])
        let before = g.helperCountdowns[0].seconds; g.advance(30); XCTAssertEqual(g.helperCountdowns[0].seconds, before - 30, accuracy: 0.01)
        for _ in 0..<20 where g.helperCountdowns.contains(where: { $0.owner == .sheriff }) { g.advance(60) }       // a call can cut one short
        XCTAssertFalse(g.helperCountdowns.contains { $0.owner == .sheriff }); XCTAssertTrue(g.helpers.contains { $0.owner == .sheriff })
    }
    func testLessonsFollowTheCase() {
        let g = Game(seed: 0, edition: .phone, isFirst: true), ids = g.lessons().map(\.id)
        XCTAssertEqual(ids.first, "start"); XCTAssertFalse(ids.contains("phone")); XCTAssertFalse(ids.contains("again")); XCTAssertFalse(ids.contains("bearings"))
        XCTAssertEqual(g.lessons(heard: ["start"]).last?.id, "start")
        let h = play(2, done: { !$0.phoneAreas.isEmpty }); XCTAssertEqual(h.lessons().first?.id, "phone")
        for l in h.lessons(for: h.suggestion()?.plan) { XCTAssertNotNil(h.note(l, for: h.suggestion()?.plan), l.id) }
    }
}
