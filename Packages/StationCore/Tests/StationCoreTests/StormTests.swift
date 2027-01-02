import XCTest
@testable import StationCore

final class StormTests: XCTestCase {
    /// Gives every sensible order the moment it is offered, answers at once, and keeps every crew over the best water.
    private func playBest(until stop: Double = 86400 + 30 * 3600) -> StormGame {
        let g = StormGame(year: 2027); var told: [StormUnit: Double] = [:]
        while !g.isClosed {
            while let p = g.prompt, p.replies[0].act != .giveArea { g.reply(0) }
            for o in g.orders where o.isOpen && ![.drift, .suspend, .callAgain, .lifeboat].contains(o.order) { g.give(o.order) }
            if g.state.clock > StormGame.cutAt { for u in g.searchers where g.state.clock - (told[u] ?? 0) > 3 * 3600 || g.asksForArea == u { told[u] = g.state.clock; g.give(.drift); g.assign(StormArea(center: g.state.drift!.center, side: 12 * Unit.nm), to: u) } }
            if g.state.clock > stop { g.give(.suspend) } else { g.advance(60) }
        }
        return g
    }
    func testTheBestGameIsHonestAndStillTooLate() {
        let g = playBest(), r = g.review!
        // Every aircraft and ship that was ordered did what it said, on its own times.
        for u in [StormUnit.plane, .helo1, .helo2] {
            let on = g.state.messages.first { $0.line == "\(u.rawValue)On" }!.time; XCTAssertEqual(on, u.leaves(orderedAt: StormGame.opens) + u.transit, accuracy: 120, u.rawValue)
            XCTAssertGreaterThan(on, StormGame.cutAt, "nobody can be there before she is lost")
        }
        XCTAssertEqual(StormGame.words(g.state.messages.first { $0.line == "planeOn" }!.time).time, "8:08 PM")
        for u in StormUnit.allCases where ![.ship3, .lifeboat].contains(u) { XCTAssertTrue(g.state.searched.contains { $0.unit == u }, "\(u) was sent and never searched") }
        XCTAssertGreaterThanOrEqual(r.score, 90); XCTAssertEqual(r.items.reduce(0) { $0 + $1.outOf }, 100)
        XCTAssertEqual(g.state.finds.count, 2); print("BEST", r.score, r.items.map { "\($0.title) \($0.points)/\($0.outOf) \($0.note)" }.joined(separator: "\n  "), g.covered, g.state.finds.map { StormGame.words($0.time) })
    }
    func testLeftAloneItStillEnds() {
        let g = StormGame(year: 2027); while !g.isClosed { g.advance(3600) }
        let r = g.review!; XCTAssertTrue(g.state.wasStopped); XCTAssertLessThan(r.score, 35); print("IDLE", r.score, r.items.map { "\($0.title) \($0.points)/\($0.outOf) \($0.note)" }.joined(separator: "\n  "))
        XCTAssertEqual(StormGame.words(g.state.closed!).time, "10:12 PM"); XCTAssertEqual(StormGame.words(g.state.closed!).date, "November 13"); XCTAssertEqual(g.state.finds.count, 0)
    }
    /// The real wreckage went about 9 miles east in 13 hours. What the desk expects has to come out near it.
    func testTheDriftMatchesTheRecord() {
        let g = StormGame(year: 2027), t = 86400 + 8 * 3600 + 7 * 60.0
        for w in StormGame.wreck { XCTAssertEqual(w.share, StormGame.share, accuracy: 0.007); XCTAssertLessThan(abs(w.turn), 40) }
        XCTAssertEqual(StormGame.from(StormGame.lastKnown, StormGame.wreckage(0, t)), "9 miles east of the last known position")
        while g.state.clock < 20.5 * 3600 { g.advance(60) }; g.give(.drift); XCTAssertLessThan(g.state.drift!.center.distance(to: StormGame.lastKnown), 4 * Unit.nm)
        let run = StormWeather.run(StormGame.cutAt, t) * StormGame.share; print("DRIFT", run.length / Unit.nm, Vec.zero.bearing(to: run), StormGame.wreck.map { ($0.share, $0.turn) })
        XCTAssertLessThan((StormGame.lastKnown + run).distance(to: StormGame.wreckage(0, t)), 6 * Unit.nm)
        for i in 0..<2 { for h in 19..<94 { XCTAssertTrue(StormChart.shared.isLake(StormGame.wreckage(i, Double(h) * 3600)), "wreck \(i) ashore at hour \(h)") } }
    }
    func testThePlaces() {
        let c = StormChart.shared; XCTAssertTrue(c.isLake(StormGame.lastKnown)); for n in ["Michipicoten Island", "Caribou Island", "Grand Marais"] { XCTAssertFalse(c.isLake(c.place(n)), n) }
        // She is lost some miles from where the real ship lies.
        XCTAssertGreaterThan(StormGame.lastKnown.distance(to: c.position(latitude: 46.9985, longitude: -85.11)), 4 * Unit.nm)
        // Everything on the lake stays on the lake.
        let g = playBest()
        let h = StormGame(year: 2027); var wet = true
        h.advance(900); for o in [StormOrder.ships, .naugatuck, .patrolBoat] { h.give(o) }
        while h.state.clock < 86400 + 20 * 3600 { if let p = h.prompt { _ = p; h.reply(0) }; if h.orders.contains(where: { $0.order == .ships && $0.isOpen }) { h.give(.ships) }; h.advance(300)
            for u in [StormUnit.tolliver, .ship1, .ship2, .ship3, .naugatuck, .patrolBoat] { if let p = h.position(u), p.distance(to: c.place("Sault Ste. Marie")) > 12 * Unit.nm, !c.isLake(p) { wet = false; print("ASHORE", u, c.coordinate(p), StormGame.words(h.state.clock)) } } }
        XCTAssertTrue(wet); _ = g
    }
    func testRefusalsComeFirst() {
        let g = StormGame(year: 2027); g.reply(0); g.give(.lifeboat); g.advance(20); XCTAssertEqual(g.state.messages.last!.line, "lifeboatNo")
        XCTAssertEqual(g.state.crews[.lifeboat]!.phase, .base)
        func answer(_ a: StormReply.Act) { for _ in 0..<20 { if let p = g.prompt, let i = p.replies.firstIndex(where: { $0.act == a }), p.who == .lifeboat { g.reply(i); return }; if g.prompt?.who == nil, g.prompt != nil { g.reply(0) } else { g.advance(10) } }; XCTFail("never asked") }
        answer(.press); g.advance(25); XCTAssertEqual(g.state.crews[.lifeboat]!.phase, .base, "said twice before it goes"); answer(.press); XCTAssertEqual(g.state.crews[.lifeboat]!.phase, .preparing)
        while g.state.clock < 21 * 3600 { g.advance(60) }; XCTAssertTrue(g.state.messages.contains { $0.line == "lifeboatLost" }); g.give(.suspend)
        XCTAssertEqual(g.review!.items.first { $0.title == "Protecting the rescuers" }!.points, 0)
        // Nothing in the review counts the dead.
        let said = g.review!.items.map(\.note).joined().lowercased(); for w in ["died", "dead", "killed", "lives"] { XCTAssertFalse(said.contains(w)) }
    }
    func testItPlaysTheSameAtAnySpeedAndAfterSaving() throws {
        func run(_ s: Double, saving: Bool) throws -> StormState {
            var g = StormGame(year: 2030); g.give(.plane); g.give(.helo1)
            while g.state.clock < 86400 + 9 * 3600 {
                g.advance(min(s, 86400 + 9 * 3600 - g.state.clock)); if saving { let d = try JSONEncoder().encode(g.state); g = StormGame(state: try JSONDecoder().decode(StormState.self, from: d)) } }
            return g.state
        }
        let a = try run(7, saving: false), b = try run(600, saving: true); XCTAssertEqual(a.messages.map { "\($0.time) \($0.line)" }, b.messages.map { "\($0.time) \($0.line)" }); XCTAssertEqual(a.finds, b.finds); XCTAssertEqual(a.worth, b.worth, accuracy: 1e-6)
    }
    func testTheWords() {
        for (k, l) in StormScript.lines { for w in ["coast guard", "uscg", "fitzgerald", "kobayashi"] { XCTAssertFalse(l.1.lowercased().contains(w), k) } }
        let page = StormWords.history.map(\.text).joined(separator: " "); XCTAssertTrue(page.contains("sent no distress call")); XCTAssertFalse(page.lowercased().contains("coast guard"))
        for y in 2027...2040 { XCTAssertEqual(Set(StormScript.ships(year: y)).count, 3) }; XCTAssertNotEqual(StormScript.ships(year: 2027), StormScript.ships(year: 2028))
        let spoken = StormScript.lines.values.filter { !$0.0.isNote }; print("CHARACTERS", spoken.reduce(0) { $0 + $1.1.count }, Dictionary(grouping: spoken, by: \.0).mapValues { $0.reduce(0) { $0 + $1.1.count } })
        for u in StormUnit.allCases { XCTAssertFalse(u.what.isEmpty) }
    }
    /// Plays a whole case at the screen's pace, and writes down every part of the music that is heard.
    private func music(speed: Double) -> (heard: [(section: StormScore.Section, at: Double, level: Double, ends: Double)], cut: Double, mayday: Double, find: Double, closed: Double, end: Double) {
        let g = StormGame(year: 2027); var score = StormScore(), now = 100.0, quiet = now, read = 0, ids: [StormScore.Part] = [], all: [Int: StormScore.Part] = [:], t: [String: Double] = [:]
        func note() { for m in g.state.messages[read...] { quiet = max(quiet, now) + Double(m.text.split(separator: " ").count) / 3 + 1; if t[m.line] == nil { t[m.line] = now } }; read = g.state.messages.count }
        note(); var ordered = false
        while t["closed"] == nil || !score.parts.isEmpty {
            if t["closed"] == nil {
                _ = g.advance(0.05 * (now < quiet ? 1 : speed)); note()
                if now > quiet, let p = g.prompt, p.replies.first?.act != .giveArea { g.reply(0); note() }
                if !ordered, now > 140 { ordered = true; for o in [StormOrder.plane, .helo1, .panAll, .watch] { g.give(o) }; note() }
                if g.state.drift == nil, g.state.clock > 20.5 * 3600 { g.give(.drift); note() }
                for u in g.searchers where g.state.crews[u]?.area == nil { g.assign(StormArea(center: g.state.drift?.center ?? StormGame.lastKnown, side: StormArea.sides[2]), to: u); note() }
                if !g.state.finds.isEmpty, t["find"] == nil { t["find"] = now }
                if let f = t["find"], now > f + 60, g.state.closed == nil { g.give(.suspend) }
                if g.state.closed != nil { t["closed"] = now }
            }
            _ = score.follow(g.state, now: now).map { ids.append($0) }; for p in score.parts { all[p.id] = p }
            now += 0.05
        }
        XCTAssertEqual(ids.count, Set(ids.map(\.id)).count, "nothing starts twice")
        let heard = all.values.filter { !($0.fadesAt == $0.start && $0.fade == 0) }.sorted { $0.start < $1.start }.map { (section: $0.section, at: $0.start, level: $0.level, ends: min($0.end, $0.fadesAt ?? .infinity)) }
        return (heard, t["cut"]!, t["mayday"]!, t["find"]!, t["closed"]!, now)
    }
    /// Only what the player has heard or ordered changes the music, always on a bar, and at every speed all five parts are heard.
    func testTheMusicFollowsTheStory() {
        for speed in [60.0, 240] {
            let m = music(speed: speed), h = m.heard, name = "\(Int(speed)) times"
            var order: [StormScore.Section] = []; for p in h where order.last != p.section { order.append(p.section) }
            XCTAssertEqual(order, [.quiet, .building, .rising, .peak, .aftermath, .building, .aftermath], name)
            for (a, b) in zip(h, h.dropFirst()) where !(a.section == .aftermath && b.section == .building) { XCTAssertEqual(a.ends, b.at, accuracy: 0.001, name); let bars = (b.at - a.at) / StormScore.bar; XCTAssertEqual(bars, bars.rounded(), accuracy: 0.001, name) }
            func first(_ s: StormScore.Section, after t: Double) -> Double { h.first { $0.section == s && $0.at > t }!.at - t }
            XCTAssertLessThan(first(.rising, after: m.mayday), 4.4, name); XCTAssertLessThan(first(.aftermath, after: m.cut), 4.4, name); XCTAssertLessThan(first(.aftermath, after: m.find), 4.4, name)
            XCTAssertEqual(h.filter { $0.section == .rising }.count, 1, "once, and then the peak goes round")
            let dying = h.first { $0.section == .aftermath }!, search = h.first { $0.section == .building && $0.at > dying.at }!
            XCTAssertEqual(search.at - dying.at, 11.3, accuracy: 0.2, "three seconds dying away and eight of nothing"); XCTAssertEqual(search.level, 0.5); XCTAssertEqual(dying.level, 0.71)
            XCTAssertLessThan(m.end - m.closed, 5, "none on the history page")
            if ProcessInfo.processInfo.environment["MUSIC"] != nil { for p in h { print("MUSIC", Int(speed), p.section.rawValue, p.at, p.level, p.ends) }; print("EVENTS", Int(speed), m.mayday, m.cut, m.find, m.closed) }
        }
    }
    func testTheMusicOfACaseOpenedAgain() {
        let g = StormGame(year: 2027); XCTAssertEqual(StormScore.cue(g.state), .init(.quiet)); g.give(.plane); XCTAssertEqual(StormScore.cue(g.state), .init(.building))
        while g.state.clock < 20 * 3600 { g.advance(30) }
        var s = StormScore(); XCTAssertEqual(s.follow(g.state, now: 5).map(\.section), [.building], "her silence is long past"); XCTAssertEqual(s.parts[0].level, 0.5)
        s.stop(); XCTAssertTrue(s.parts.isEmpty); XCTAssertEqual(s.follow(g.state, now: 9).count, 1)
        // The phone was busy for a while: back in on a bar.
        let late = s.follow(g.state, now: 9.3 + 33.5 - 1); XCTAssertEqual(late.first.map { ($0.start - 9.3).truncatingRemainder(dividingBy: 4) } ?? 1, 0, accuracy: 0.001)
        g.give(.suspend); XCTAssertNil(StormScore.cue(g.state))
    }
}
