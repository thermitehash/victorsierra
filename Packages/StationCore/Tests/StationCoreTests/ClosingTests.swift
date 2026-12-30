import XCTest
@testable import StationCore

/// Heather, playing build 12: "Script at end of this case needs cleaned up depending on event order." Every order the ending can happen in.
final class ClosingTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    /// The first case on this coast in which 29500 gets someone aboard.
    private func aboard(_ coast: Coast) throws -> GameState {
        for seed in UInt64(1)...60 {
            let g = Game(seed: seed, edition: .phone, coast: coast.id); var found: GameState?
            _ = AutoPlay.run(g, aircraft: false) { if found == nil, $0.state.handover?.boat == 0, $0.state.handover?.course == nil, $0.state.handover?.asked == nil { found = $0.state } }
            if let found { return found }
        }
        throw XCTSkip("nobody came aboard")
    }
    private func pick(_ g: Game, _ line: String) { if let i = g.state.prompt?.replies.firstIndex(where: { $0.line == line }) { g.reply(i) } }
    /// What is said from here to the end, without the calls that have nothing to do with it.
    private func end(_ s: GameState, _ orders: [(after: Double, line: String)]) -> [String] {
        let g = Game(state: s), from = s.messages.count, start = s.clock; var left = orders
        for _ in 0..<3000 where !g.isClosed {
            while let o = left.first, g.state.clock >= start + o.after { left.removeFirst(); pick(g, o.line) }
            g.advance(10)
        }
        XCTAssertTrue(g.isClosed); XCTAssertLessThan(g.state.boat.position.distance(to: Place.dock), 1, "the boat is at the dock when it says so")
        return g.state.messages.dropFirst(from).map(\.line)
    }
    func testEachCallSaysOnlyWhatIsNew() throws {
        for coast in [Coast.ludington, .marquette] {
            let s = try aboard(coast)
            for gap in [0.0, 10, 20, 30, 60, 300] { for medicFirst in [true, false] {
                let o = [(0.0, medicFirst ? "medicAsk" : "boatTo"), (gap, medicFirst ? "boatTo" : "medicAsk")]
                let said = end(s, o), name = "\(coast.id) \(medicFirst ? "ambulance" : "boat") first, \(Int(gap)) s apart: \(said)"
                for l in Set(said) { XCTAssertEqual(said.filter { $0 == l }.count, 1, name) }
                // Orders given together get one answer: never two answers in a row, and nothing left unanswered.
                let talk = said.filter { ["boatTo", "boatToMedic", "medicTell", "medicRoger", "medicHeard"].contains($0) }, answers = Set(["medicRoger", "medicHeard"])
                for (a, b) in zip(talk, talk.dropFirst()) { XCTAssertFalse(answers.contains(a) && answers.contains(b), name) }
                XCTAssertTrue(answers.contains(talk.last ?? ""), name)
                // It is moored once, and the ambulance is reported once.
                XCTAssertEqual(said.filter { ["dockWaits", "dockNone", "handover"].contains($0) }.count, 1, name)
                XCTAssertEqual(said.last, said.contains { ["dockWaits", "dockNone"].contains($0) } ? "handoverThen" : "handover", name)
                XCTAssertFalse(said.contains("dockWaits") && said.contains("medicThere"), name)
            } }
            // Late, and never.
            let late = end(s, [(0, "boatTo"), (3600, "medicAsk")]); XCTAssertTrue(late.contains("dockNone") && late.contains("medicYes"), "\(late)"); XCTAssertEqual(late.last, "handoverThen")
            let never = end(s, []); XCTAssertEqual(never.last, "handoverThen", "\(never)"); XCTAssertEqual(never.filter { $0 == "medicYes" }.count, 1)
        }
    }
    func testMarquettesHarbor() {
        let m = Coast.marquette, c = m.chart; Coast.now = m
        XCTAssertGreaterThan(c.depth(Place.dock), 2.5); XCTAssertLessThan(Place.dock.distance(to: m.station), 400)
        XCTAssertTrue(c.crossesBreakwater(m.entrance, Place.dock)); let way = Router.route(from: m.entrance, to: Place.dock)!
        for (a, b) in zip([m.entrance] + way, way) { XCTAssertTrue(c.isClear(from: a, to: b)) }
        for p in m.waypoints + m.landings { XCTAssertNotNil(Router.route(from: Place.dock, to: p)); XCTAssertNotNil(Router.route(from: p, to: Place.dock)) }
    }
}
