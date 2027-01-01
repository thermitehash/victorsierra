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
        let whole = zip(FerryTimes.route, FerryTimes.route.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
        XCTAssertEqual(FerryTimes.seconds(to: whole) / 3600, 4, accuracy: 0.35)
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
                if let a = last, a.isInbound, f.position.distance(to: FerryTimes.dock) < 900 { XCTAssertLessThan(a.position.distance(to: f.position), 60); turned += angleDifference(f.heading, a.heading); notes.insert(f.note) }
                if notes.contains("Backing into its dock"), f.note == "At its dock", f.speedKnots == 0 { XCTAssertEqual(turned, 230, accuracy: 15); XCTAssertEqual(f.position, FerryTimes.dock); XCTAssertTrue(notes.contains("Dropping anchor to turn")); return }
                last = f
            }
        }
        XCTFail("it never came in")
    }
    /// Heather: "Need to show it realistically docking and spinning on anchor." It loses its way turning in, swings about its anchor and not about thin air,
    /// backs straight along its keel, and never jumps or spins faster than a long ship can.
    func testItDocksLikeAShip() {
        typealias F = FerryTimes; let all = F.docking, knot = Unit.knot
        XCTAssertEqual(all.last!.position, F.dock); XCTAssertEqual(all[0].ahead, F.slow, accuracy: 0.01)
        XCTAssertEqual(angleDifference(all.last!.heading, F.point(F.turnAt + 1, inbound: true).heading + 180) + 360, 230, accuracy: 6)
        for (a, b) in zip(all, all.dropFirst()) {
            let d = b.position - a.position, h = (a.heading + b.heading) / 2 * .pi / 180, along = d.x * sin(h) + d.y * cos(h), turn = b.heading - a.heading
            XCTAssertLessThan(d.length, 7.2 * knot); XCTAssertTrue((0...1.75).contains(turn), "\(turn)")
            // Whatever it moves sideways comes from swinging about a point between its middle and its bow.
            XCTAssertEqual(along, (a.ahead + b.ahead) / 2, accuracy: 0.12, a.note); XCTAssertLessThan(abs(d.x * cos(h) - d.y * sin(h)), (F.arm + 1) * turn * .pi / 180 + 0.02, a.note)
        }
        let swing = all.filter { $0.note == "Swinging on its anchor" }, drop = all.firstIndex { $0.note == "Dropping anchor to turn" }!
        for s in swing { XCTAssertEqual(s.position.distance(to: F.anchor), F.arm, accuracy: 0.1) }
        // SOURCE: 10 to 15 minutes from the anchor to the dock (Mason County Press).
        XCTAssertTrue((600...900).contains(all.count - drop), "\(all.count - drop) seconds")
        // In and out meet the turn and the dock without a jump.
        XCTAssertLessThan(F.point(F.turnAt, inbound: true).position.distance(to: F.turnPoint), 3)
        var last = F.point(F.along(0))
        for t in 1..<1200 { let p = F.point(F.along(Double(t))); XCTAssertLessThan(p.position.distance(to: last.position), F.along(Double(t)) <= F.clearAt ? 3.9 : 7.3, "\(t)"); XCTAssertLessThan(abs(angleDifference(p.heading, last.heading)), 1.2, "\(t)"); last = p }
        for s in stride(from: 0, to: F.clearAt, by: 50) { XCTAssertEqual(F.along(F.seconds(to: s)), s, accuracy: 0.01) }
    }
    func testAskingItToWaitOpensTheChannel() {
        let (s, k) = Self.met; print("FERRY met", s, k)
        let asked = play(s, k, answer: "ferryWait"), alone = play(s, k, answer: nil)
        for m in asked.state.messages.filter({ $0.line.hasPrefix("ferry") }) { print("FERRY", Clock.text(m.time), m.text) }
        for m in alone.state.messages.filter({ $0.line.hasPrefix("ferry") }) { print("ALONE", Clock.text(m.time), m.text) }
        XCTAssertTrue(lines(asked).contains { ["ferryWaits", "ferryStays", "ferryNoRoom", "ferryNoWind"].contains($0) })
        if asked.state.ferry!.agreed { XCTAssertLessThanOrEqual(asked.state.ferry!.waited, alone.state.ferry!.waited) }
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
