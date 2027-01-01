import XCTest
@testable import StationCore

/// Heather: "When boat finds something it cancels current search plan. If ordered to resume search should pickup where it left off or option for new plan."
final class ResumeTests: XCTestCase {
    /// A case with 29500 partway through a search.
    private func searching(_ k: CaseKind, seed: UInt64 = 3, legs: Int = 2) throws -> Game {
        for s in seed..<(seed + 30) {
            let g = Game(seed: s, edition: .phone, kind: k); g.perform(.launch)
            while g.state.boat.phase == .preparing || g.state.boat.phase == .moored, !g.isClosed { g.advance(5) }
            guard !g.isClosed, g.available(.search).allowed, let p = g.suggestion()?.plan, g.order(p) else { continue }
            while !g.isClosed, g.clock < g.state.opened + 3 * 3600, [.transit, .searching].contains(g.state.boat.phase), g.state.boat.leg < legs || g.state.boat.phase == .transit { g.advance(5) }
            if g.state.boat.phase == .searching, g.state.plan != nil, g.state.boat.leg < g.state.plan!.path.count - 1 { g.advance(5); if g.state.boat.phase == .searching { return g } }
        }
        throw XCTSkip("no seed of \(k) got that far")
    }
    private func goBack(_ g: Game, _ name: String) throws {
        let h = try XCTUnwrap(g.state.boat.halted, name), at = g.clock
        XCTAssertTrue(g.planPath.count > 1, name)
        while !g.isClosed, g.clock < at + 3600, g.state.boat.phase != .searching { g.advance(1); if g.state.boat.phase == .investigating { return } }
        XCTAssertEqual(g.state.boat.phase, .searching, name); XCTAssertEqual(g.state.plan, h.plan, name); XCTAssertEqual(g.state.boat.leg, h.leg, name)
        // Where they left it, in the water that has drifted since.
        XCTAssertLessThan(g.state.boat.position.distance(to: g.frame(h.plan, g.clock) + h.offset), 40, name)
        XCTAssertTrue(g.state.messages.contains { $0.line == "resumed" }, name); XCTAssertNil(g.state.boat.resuming, name)
    }
    func testASearchGoesOnWhereItWasLeftAfterAFind() throws {
        let g = try searching(.pier), left = g.state.boat.position
        g.more.countKnown = true; g.groupFound(byBoat: false); XCTAssertNil(g.state.plan); XCTAssertEqual(g.state.boat.phase, .standingBy)
        XCTAssertTrue(g.canResume); XCTAssertEqual(g.orders.firstIndex(of: .resume)! + 1, g.orders.firstIndex(of: .search)!)
        XCTAssertEqual(g.lessons().first?.id, "resume"); XCTAssertNotNil(g.note(Lesson.byID("resume")!))
        g.advance(30); XCTAssertTrue(g.available(.resume).allowed, g.available(.resume).note); g.perform(.resume); XCTAssertFalse(g.canResume, "\(g.state.boat.phase) \(g.state.messages.suffix(3).map(\.line))"); guard g.planPath.count > 0 else { return }; XCTAssertLessThan(g.planPath[0].distance(to: left), 300)
        try goBack(g, "pier")
    }
    func testTheEmptyRaftLeavesTheSearchToComeBackTo() throws {
        let g = try searching(.floatie), before = g.state.plan
        g.emptyToy(at: g.state.boat.position, byAir: true); XCTAssertEqual(g.state.plan, before, "the boat keeps its own search")
        g.emptyToy(at: g.state.boat.position, byAir: false)
        let p = try XCTUnwrap(g.question); XCTAssertEqual(p.replies.map(\.tag), ["resume", "resumeNew"]); g.reply(0); try goBack(g, "floatie")
    }
    func testASearchCanBeTakenUpAfterRefueling() throws {
        let g = try searching(.kayak); g.perform(.recall); XCTAssertFalse(g.canResume)
        while !g.isClosed, g.state.boat.phase != .moored { g.advance(20) }
        guard !g.isClosed else { return }; g.perform(.launch); g.advance(5); XCTAssertTrue(g.canResume)
        if g.available(.resume).allowed { g.perform(.resume); try goBack(g, "kayak") } else { XCTAssertFalse(g.available(.resume).note.isEmpty) }
    }
    func testANewPlanTakesItsPlace() throws {
        let g = try searching(.pier); g.more.countKnown = true; g.groupFound(byBoat: false); XCTAssertTrue(g.canResume)
        let p = try XCTUnwrap(g.suggestion()?.plan); XCTAssertTrue(g.order(p)); XCTAssertFalse(g.canResume); XCTAssertNil(g.state.boat.halted)
        g.advance(5); XCTAssertNotEqual(g.state.boat.resuming, true)
    }
    /// It is kept in the save, and a search that was finished leaves nothing to go back to.
    func testItIsSavedAndAFinishedSearchIsNot() throws {
        let g = try searching(.pier); g.more.countKnown = true; g.groupFound(byBoat: false)
        let again = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state))); XCTAssertTrue(again.canResume); XCTAssertEqual(again.state.boat.halted, g.state.boat.halted)
        let k = try searching(.overboard); while !k.isClosed, k.state.plan != nil, k.clock < k.state.opened + 12 * 3600 { k.advance(20) }
        if k.state.messages.contains(where: { $0.line == "complete" }) { XCTAssertFalse(k.canResume) }
    }
}
