import XCTest
@testable import StationCore

/// The long-range search plane. Heather: "Add ice team, air boat, and c-130 to game and card if appropriate".
final class HerculesTests: XCTestCase {
    override func tearDown() { Coast.goHome() }
    private func overdue(_ s: UInt64) -> Game { Game(seed: s, edition: .phone, kind: .overdue) }
    private func offshore(_ s: UInt64) -> Game { Game(seed: s, edition: .phone, kind: .offshore, coast: .littlecreek) }
    private func lines(_ g: Game) -> [String] { g.state.messages.compactMap(\.line) }
    private func plane(_ g: Game) -> Neighbor? { g.neighbors.first { $0.home == .plane } }
    /// Plays with nothing but the plane looking: the boat and the others stay home.
    private func run(_ g: Game, hours: Double = 9, boat: Bool = false, each: (Game) -> Void = { _ in }) {
        for _ in 0..<Int(hours * 120) where !g.isClosed {
            if g.state.prompt != nil { g.reply(g.soundReply) }
            for o in [Order.harborOffice, .county, .phoneCompany] where g.orders.contains(o) && g.available(o).allowed { g.perform(o) }
            if g.orders.contains(.searchPlane), g.available(.searchPlane).allowed { g.perform(.searchPlane) }
            if boat, g.available(.launch).allowed { g.perform(.launch) }
            g.advance(30); each(g)
        }
    }

    /// Only where a published source makes it plausible.
    func testWhichCasesHaveIt() {
        for s in CaseSheet.all { XCTAssertEqual(s.orders.contains { $0.order == .searchPlane }, s.station == .ludington && s.kind == .overdue || s.station == .littlecreek && s.kind == .offshore, "\(s.station) \(s.kind)") }
    }
    /// SOURCE: tables H-27 and H-11.
    func testTheWidthsAreThePublishedOnes() {
        let nm = Unit.nm
        XCTAssertEqual(PlaneSearch.radar(.raft, windKnots: 7.5), 8.6 * nm, accuracy: 1); XCTAssertEqual(PlaneSearch.radar(.sailboat, windKnots: 30), 14.9 * nm, accuracy: 1)
        XCTAssertEqual(PlaneSearch.radar(.raft, windKnots: 20), 0); XCTAssertEqual(PlaneSearch.radar(.person, windKnots: 0), 0, "no published width for one person"); XCTAssertEqual(PlaneSearch.radar(.sailboat, windKnots: 80), 0)
        for k in [Target.raft, .sailboat, .powerboat] { for w in stride(from: 0.0, to: 70, by: 1) { XCTAssertGreaterThanOrEqual(PlaneSearch.radar(k, windKnots: w), PlaneSearch.radar(k, windKnots: w + 1)) } }
    }
    /// Both ways of searching are used, and the crew says which and why.
    func testItPicksRadarOrEyesAndSaysWhy() {
        var radar = 0, eye = 0, seen = 0, echoes = 0, found = 0, clear = 0, none = 0
        for s in 1...16 as ClosedRange<UInt64> { for g in [offshore(s), overdue(s)] {
            run(g, boat: s % 2 == 0) { g in
                guard let p = self.plane(g) else { return }
                if p.isOut, !g.isClosed { XCTAssertNotNil(g.card(.searchPlane), "on the chart, so it has a card") }
                // Nothing tells the player that an echo is the one before the crew has looked.
                for c in g.contacts where c.boat == 15 && c.what == nil { XCTAssertFalse(c.isPaddler) }
                XCTAssertLessThan(p.position.length, 3_000_000)
            }
            let l = lines(g); if l.contains("planeNo") { none += 1 }
            for m in g.state.messages where m.line == "planeScene" { if m.text.contains("by radar") { radar += 1 }; if m.text.contains("by eye") || m.text.contains("goggles") { eye += 1 } }
            echoes += l.filter { $0 == "planeNotThem" }.count; seen += l.filter { ["planeContact", "planeSees"].contains($0) }.count
            if l.contains("planeOver") || l.contains("planeOverSail") { found += 1 }; if l.contains("planeClear") { clear += 1 }
        } }
        print("PLANE radar \(radar) eye \(eye) contacts \(seen) others \(echoes) found \(found) clear \(clear) refused \(none)")
        XCTAssertGreaterThan(radar, 0); XCTAssertGreaterThan(echoes, 0); XCTAssertGreaterThan(found, 0); XCTAssertGreaterThan(clear, 0); XCTAssertGreaterThan(none, 0)
    }
    /// A life raft is lost among the waves above about 15 knots of wind, and then the lookouts do the work.
    func testItLooksByEyeWhenTheSeaIsUp() {
        var eye = 0, radar = 0
        for s in 1...60 as ClosedRange<UInt64> {
            let g = offshore(s); var done = false
            for _ in 0..<240 where !done && !g.isClosed {
                if g.state.prompt != nil { g.reply(g.soundReply) }; if g.available(.searchPlane).allowed { g.perform(.searchPlane) }
                g.advance(30); if lines(g).contains("planeNo") { done = true }
                guard let m = g.state.messages.first(where: { $0.line == "planeScene" }) else { continue }
                done = true; let l = PlaneSearch.look(.raft, g.state.weather, m.time), said = m.text.contains("by radar"); XCTAssertEqual(said, l.byRadar)
                if said { radar += 1 } else { eye += 1; XCTAssertGreaterThan(g.state.weather.windKnots(m.time), 12); XCTAssertTrue(m.text.contains("too much sea for radar")) }
            }
        }
        print("PLANE offshore radar \(radar) eye \(eye)"); XCTAssertGreaterThan(eye, 0); XCTAssertGreaterThan(radar, 0)
    }
    /// It can't pick anyone up, so finding them is never the end of the case.
    func testItOnlyGuidesTheOthers() {
        var checked = 0
        for s in 1...14 as ClosedRange<UInt64> {
            let g = overdue(s); var over: Double?
            run(g) { g in if over == nil, self.lines(g).contains("planeOverSail") { over = g.clock; XCTAssertFalse(g.isClosed); XCTAssertNil(g.story.found)
                XCTAssertTrue(g.story.isLocated); XCTAssertEqual(g.contacts.last { $0.boat == 15 }?.isPaddler, true); XCTAssertFalse(g.available(.searchPlane).allowed) } }
            guard let over else { continue }; checked += 1
            XCTAssertTrue(g.clock > over + 600 || g.isClosed)
            XCTAssertNotEqual(plane(g)?.phase, .towing)
        }
        XCTAssertGreaterThan(checked, 0)
    }
    /// The player can give it a pattern, and it says no to a Victor Sierra.
    func testItTakesAPattern() throws {
        var sent = false
        for s in 1...20 as ClosedRange<UInt64> where !sent {
            let g = overdue(s)
            run(g) { g in
                guard !sent, g.canSearch(.plane), self.plane(g)?.phase == .searching, let a = g.suggestion(for: .plane) else { return }
                XCTAssertEqual(a.plan.kind, .parallelTrack); XCTAssertGreaterThanOrEqual(a.plan.spacing, Tuning.planeLane * 0.9); XCTAssertNil(g.objection(to: a.plan, for: .plane))
                var v = a.plan; v.kind = .victorSierra; v.spacing = 3 * Unit.nm
                XCTAssertEqual(g.objection(to: v, for: .plane)?.contains("Victor Sierra"), true)
                var close = a.plan; close.spacing = 0.5 * Unit.nm; if g.objection(to: close, for: .plane) == nil { XCTAssertNotNil(g.caution(close, for: .plane)) }
                XCTAssertNotNil(g.send(a.plan, to: .plane)); sent = true; g.advance(60)
                XCTAssertTrue(self.lines(g).contains { $0 == "planePlanRoger" || $0 == "planePlanNear" }); XCTAssertNotNil(g.pattern(of: .plane))
            }
        }
        XCTAssertTrue(sent)
    }
    /// A case saved at any point with the plane out opens again and goes on the same way.
    func testItIsSaved() throws {
        for g in [offshore(2), offshore(3), overdue(4)] {
            var opened = 0
            run(g, hours: 5, boat: true) { g in
                guard let p = self.plane(g), p.isOut, opened < 6, Int(g.clock) % 1200 == 0 else { return }
                opened += 1; guard let d = try? JSONEncoder().encode(g.state), let back = try? JSONDecoder().decode(GameState.self, from: d) else { return XCTFail("not saved") }
                XCTAssertEqual(back.neighbors, g.state.neighbors)
            }
        }
    }
    func testWhatItSaysIsWhole() {
        let ids = Script.planeLines.map(\.id); XCTAssertEqual(Set(ids).count, ids.count)
        for l in Script.planeLines { XCTAssertFalse(l.template.contains("Coast Guard")); XCTAssertTrue(l.template.hasSuffix("Over.") || l.template.hasSuffix("Out."), l.id) }
        Coast.now = .littlecreek; let words = Script.pieces("planeClear", [:]).1.map(\.text).joined(); XCTAssertTrue(words.contains("Station Little Creek"), words)
    }
}
