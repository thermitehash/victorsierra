import XCTest
@testable import StationCore

final class FerryTests: XCTestCase {
    /// Plays a case the same simple way until something has been asked about the Wolverine, or time runs out.
    private static func play(_ seed: UInt64, _ kind: CaseKind, wait: Double = 0, answer: String?, hours: Double = 5, step: Double = 10) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: kind), start = g.clock
        func one(_ s: Double) {
            g.advance(s)
            guard let p = g.state.prompt else { return }
            if let i = p.replies.firstIndex(where: { $0.tag?.hasPrefix("ferry") == true }) {
                if let answer { g.reply(p.replies.firstIndex { $0.tag == answer } ?? i) } else { g.reply(p.replies.count - 1) }
            } else { g.reply(0) }
        }
        while g.clock < start + wait, !g.isClosed { one(step) }
        g.perform(.launch)
        while g.clock < start + hours * 3600, !g.isClosed {
            one(step)
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, g.available(.search).allowed, let s = g.suggestion() { g.order(s.plan) }
        }
        return g
    }
    private func play(_ s: UInt64, _ k: CaseKind, wait: Double = 0, answer: String?, hours: Double = 5, step: Double = 10) -> Game { Self.play(s, k, wait: wait, answer: answer, hours: hours, step: step) }
    private func lines(_ g: Game) -> [String] { g.state.messages.map(\.line) }
    /// The first case where a plain launch meets the Wolverine and the player is asked about it.
    private static let met: (seed: UInt64, kind: CaseKind) = {
        for k in [CaseKind.breakwater, .disabled, .sinking, .overdue, .kayak] { for s in 0..<120 {
            let g = Game(seed: UInt64(s), edition: .phone, kind: k); guard g.ferryTimesForTesting.contains(where: { $0 > g.clock + 600 && $0 < g.clock + 5400 }) else { continue }
            if play(UInt64(s), k, answer: "ferryWait").state.messages.contains(where: { ["ferryWaits", "ferryStays", "ferryNoRoom", "ferryNoWind"].contains($0.line) }) { return (UInt64(s), k) }
        } }
        fatalError("no case meets the Wolverine")
    }()

    func testTimetable() {
        func times(_ m: Int, _ d: Int) -> [String] { FerryTimes.movements(month: m, day: d).filter { $0.time < 86_400 }.map { Clock.text($0.time) + ($0.inbound ? " in" : " out") } }
        XCTAssertEqual(times(5, 13), []); XCTAssertEqual(times(5, 14), ["0900 out", "1900 in"]); XCTAssertEqual(times(10, 10), ["0900 out", "1900 in"]); XCTAssertEqual(times(10, 11), [])
        XCTAssertEqual(times(7, 4), ["0630 in", "0900 out", "1900 in", "2045 out"]); XCTAssertEqual(times(8, 21), ["0630 in", "0900 out", "1900 in"])
        // About four hours to Manitowoc.
        XCTAssertEqual(FerryTimes.crossing / 3600, 4, accuracy: 0.35)
    }
    func testOutOfSeasonItIsLaidUp() {
        for s in 0..<4 {
            let g = Game(seed: UInt64(s), edition: .phone, kind: .ice)
            for _ in 0..<120 where !g.isClosed { g.advance(60); XCTAssertEqual(g.ferry?.speedKnots, 0); XCTAssertEqual(g.ferry?.position, FerryTimes.dock) }
            XCTAssertFalse(lines(g).contains { $0.hasPrefix("ferry") })
        }
    }
    func testItMovesSmoothlyAndCallsFirst() {
        // Twelve hours of an untouched overdue case in season takes in one arrival or departure at least.
        for s in 0..<30 {
            let g = Game(seed: UInt64(s), edition: .phone, kind: .overdue); guard (5...9).contains(g.state.weather.month) else { continue }
            var last: Ferry?, seen = 0
            while g.clock < g.state.opened + 14 * 3600, !g.isClosed {
                g.advance(10); let f = g.ferry
                if let a = last, let b = f, a.isInbound == b.isInbound { seen += 1; XCTAssertLessThan(a.position.distance(to: b.position), 14.5 * Unit.knot * 20, "\(Clock.text(g.clock)) \(a) \(b)") }
                last = f
            }
            guard seen > 0, !g.isClosed else { continue }
            XCTAssertTrue(lines(g).contains("ferryIn") || lines(g).contains("ferryOut")); return
        }
        XCTFail("the Wolverine never came")
    }
    /// It comes in along the channel, swings 230 degrees to starboard on its anchor, and backs in.
    func testItSwingsOnItsAnchorAndBacksIn() {
        for s in 0..<40 {
            let g = Game(seed: UInt64(s), edition: .phone, kind: .overdue); guard (5...9).contains(g.state.weather.month) else { continue }
            var last: Ferry?, turned = 0.0, notes: Set<String> = []
            while g.clock < g.state.opened + 14 * 3600, !g.isClosed {
                g.advance(10); let f = g.ferry!
                if let a = last, a.isInbound, f.position.distance(to: FerryTimes.dock) < 900 { XCTAssertLessThan(a.position.distance(to: f.position), 75); turned += angleDifference(f.heading, a.heading); notes.insert(f.note) }
                if notes.contains("Backing into its dock"), f.note == "At its dock", f.speedKnots == 0 { XCTAssertEqual(turned, 205, accuracy: 15); XCTAssertEqual(f.position, FerryTimes.dock); XCTAssertTrue(notes.contains("Dropping anchor to turn")); return }
                last = f
            }
        }
        XCTFail("it never came in")
    }
    /// Heather: "Need to show it realistically docking and spinning on anchor", then "Can you check real ais data". It follows the real ship's tracks:
    /// it loses its way turning in, swings about its bow, backs along its keel, and never jumps or spins faster than a long ship can.
    func testItMovesLikeTheRealShip() {
        typealias F = FerryTimes; let knot = Unit.knot
        func run(_ r: ClosedRange<Int>, inbound: Bool) -> [F.Spot] { r.map { F.at(Double($0), inbound: inbound) } }
        let into = run(-600...1120, inbound: true), out = run(0...1200, inbound: false)
        XCTAssertLessThan(into.last!.position.distance(to: F.dock), 1); XCTAssertEqual(into.last!.heading, F.dockHeading, accuracy: 0.5)
        XCTAssertEqual(out[0].position, F.dock); XCTAssertEqual(out[0].heading, F.dockHeading, accuracy: 0.01)
        for (name, all) in [("in", into), ("out", out)] { for (i, (a, b)) in zip(all, all.dropFirst()).enumerated() {
            let d = b.position - a.position, turn = angleDifference(b.heading, a.heading), h = (a.heading + turn / 2) * .pi / 180, side = abs(d.x * cos(h) - d.y * sin(h))
            XCTAssertLessThan(d.length, 14.2 * knot, "\(name) \(i)"); XCTAssertLessThan(abs(turn), 1.1, "\(name) \(i)")
            // Sideways it goes only as its stern swings round, with a little of the skid every ship has in a turn.
            XCTAssertLessThan(side, 1.5, "\(name) \(i)"); if abs(turn) < 0.05, i > 700 { XCTAssertLessThan(side, 0.6, "\(name) \(i)") }
            XCTAssertLessThan(abs(b.ahead - a.ahead), 0.25, "\(name) \(i)")
        } }
        // Around ten minutes from the anchor to the dock. SOURCE: 10 to 15 in the Mason County Press, a median of 11 in the tracks.
        let drop = into.firstIndex { $0.note == "Dropping anchor to turn" }!, fast = into.firstIndex { $0.position.distance(to: F.dock) < 15 }!
        XCTAssertTrue((420...900).contains(fast - drop), "\(fast - drop) seconds")
        // Real speeds at the breakwaters: about 12 knots in, and 10 out.
        XCTAssertEqual(into.first { $0.position.x > F.dock.x - 1300 }!.ahead / knot, 11.8, accuracy: 1); XCTAssertEqual(out.first { $0.position.x < F.dock.x - 1300 }!.ahead / knot, 10, accuracy: 1)
        XCTAssertTrue(into.allSatisfy { $0.note != "Backing into its dock" || $0.ahead < 0.05 })
        // Small boats keep out of the channel for a few minutes each time.
        for c in [F.inChannel, F.outChannel] { XCTAssertTrue((240...600).contains(c.upperBound - c.lowerBound), "\(c)") }
    }
    func testAskingItToWaitOpensTheChannel() {
        let (s, k) = Self.met; print("FERRY met", s, k)
        let asked = play(s, k, answer: "ferryWait"), alone = play(s, k, answer: nil)
        for m in asked.state.messages.filter({ $0.line.hasPrefix("ferry") }) { print("FERRY", Clock.text(m.time), m.text) }
        for m in alone.state.messages.filter({ $0.line.hasPrefix("ferry") }) { print("ALONE", Clock.text(m.time), m.text) }
        XCTAssertTrue(lines(asked).contains { ["ferryWaits", "ferryStays", "ferryNoRoom", "ferryNoWind"].contains($0) })
        // While it waits the channel is open. What 29500 does later in the case is its own affair.
        if let m = asked.state.messages.first(where: { ["ferryWaits", "ferryStays"].contains($0.line) }) {
            XCTAssertFalse(asked.state.messages.contains { ["ferryClear", "ferryInside"].contains($0.line) && $0.time > m.time && $0.time < m.time + 19 * 60 })
            XCTAssertTrue(alone.state.messages.contains { ["ferryClear", "ferryInside"].contains($0.line) && $0.time < m.time + 19 * 60 }, "without asking, it has to keep clear in that time")
        }
        XCTAssertFalse(lines(alone).contains("ferryWaits") || lines(alone).contains("ferryStays"))
    }
    func testACrewReadyToLeaveWaitsAtTheDock() {
        // Launch so that 29500 is ready just as the Wolverine is in the channel.
        for s in 0..<200 {
            let g = Game(seed: UInt64(s), edition: .phone, kind: .disabled)
            guard let m = g.ferryChannelForTesting.first(where: { $0 > g.clock + 1800 && $0 < g.clock + 5 * 3600 }) else { continue }
            let h = play(UInt64(s), .disabled, wait: m - Tuning.launchMinutes * 60 - g.clock, answer: nil, hours: m / 3600 + 0.3 - g.clock / 3600)
            guard lines(h).contains("ferryInside") else { continue }
            XCTAssertGreaterThan(h.state.ferry!.waited, 60); return
        }
        XCTFail("no crew ever had to wait")
    }
    func testNothingChangesWhenItIsNotThere() {
        // A case that closes before the Wolverine calls has none of it in the save.
        let g = Game(seed: 3, edition: .phone, kind: .ice); _ = AutoPlay.run(g); XCTAssertNil(g.state.ferry); XCTAssertEqual(g.review()?.items.map(\.outOf).reduce(0, +), 100)
    }
    func testReplaysTheSameAndSaves() throws {
        let (s, k) = Self.met
        func run(_ step: Double, save: Bool) throws -> GameState {
            var g = Game(seed: s, edition: .phone, kind: k); g.reply(0); g.perform(.launch); let end = g.state.opened + 9000
            while g.clock < end, !g.isClosed {
                g.advance(min(step, end - g.clock))
                if save { g = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state))) }
            }
            return g.state
        }
        let a = try run(0.7, save: false), b = try run(600, save: true)
        XCTAssertEqual(a.messages.map(\.text), b.messages.map(\.text)); XCTAssertEqual(a.boat.position, b.boat.position); XCTAssertEqual(a.truth.position, b.truth.position)
    }
    func testReviewStillAddsUp() throws {
        let (s, k) = Self.met, g = play(s, k, answer: "ferryWait", hours: 1); if !g.isClosed { g.close(.relieved) }
        let r = try XCTUnwrap(g.review()); XCTAssertEqual(r.items.map(\.outOf).reduce(0, +), 100); XCTAssertEqual(r.score, g.gradedReview()?.score)
        if g.state.ferry?.agreed == true { XCTAssertTrue(r.items.last!.note.contains("Wolverine waited")) }
    }
    func testWords() {
        for l in Script.ferryLines { XCTAssertNil(l.template.range(of: "coast guard|uscg|—", options: [.regularExpression, .caseInsensitive]), l.id) }
    }
}
