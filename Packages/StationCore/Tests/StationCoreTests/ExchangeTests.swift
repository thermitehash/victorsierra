import XCTest
@testable import StationCore

/// Heather: "When issuing ordering during another call need way to keep conversations separate."
final class ExchangeTests: XCTestCase {
    private func tick(_ g: Game, _ s: Int) { for _ in 0..<s { g.advance(1); _ = g.sendHeld() } }
    /// The Stardust is asking something while 29500 waits for orders at sea.
    private func talking() throws -> Game {
        let g = Game(seed: 2, edition: .phone, kind: .fire)
        g.state.boat.phase = .standingBy; g.state.boat.position = Place.harborEntrance; g.state.boat.route = []
        XCTAssertTrue(g.available(.recall).allowed); XCTAssertEqual(g.onTheRadio, .burning); XCTAssertNotNil(g.question); return g
    }
    func testAnOrderToSomeoneElseWaitsForTheRadio() throws {
        let g = try talking(), said = g.state.messages.count
        XCTAssertFalse(g.send(.recall)); XCTAssertEqual(g.heldOrders.count, 1); XCTAssertEqual(g.heldOrders[0].to, .rescue29)
        XCTAssertFalse(g.state.messages.dropFirst(said).contains { $0.line == "recall" }); XCTAssertFalse(g.title(of: g.heldOrders[0]).isEmpty)
                g.reply(g.question!.replies.count - 1); tick(g, 90)
        XCTAssertTrue(g.heldOrders.isEmpty); XCTAssertTrue(g.state.messages.contains { $0.line == "recall" })
    }
    func testItCanBeSentRightAwayOrDropped() throws {
        var g = try talking(); _ = g.send(.recall); g.sendNow(0); XCTAssertTrue(g.heldOrders.isEmpty); XCTAssertTrue(g.state.messages.contains { $0.line == "recall" }); XCTAssertNotNil(g.question, "the caller is still waiting")
        g = try talking(); _ = g.send(.recall); g.dropHeld(0); tick(g, 200); XCTAssertFalse(g.state.messages.contains { $0.line == "recall" })
    }
    func testThePhoneRunsAlongside() throws {
        let g = try talking(); XCTAssertTrue(g.send(.ambulances)); XCTAssertTrue(g.heldOrders.isEmpty)
    }
    func testTheLogKeepsEachConversationTogether() throws {
        let g = try talking(); _ = g.send(.recall); g.sendNow(0); g.reply(0); tick(g, 60)
        let all = Exchange.sorted(g.state.messages), ids = all.flatMap(\.calls)
        XCTAssertEqual(Set(ids), Set(g.state.messages.map(\.id))); XCTAssertEqual(ids.count, g.state.messages.count)
        for e in all where e.calls.count > 1 { for c in e.calls { let m = g.state.messages[c]; XCTAssertTrue(m.speaker == e.with || m.speaker == .station, "\(m.line) under \(e.title)") } }
        XCTAssertTrue(all.contains { $0.with == .rescue29 }); XCTAssertTrue(all.contains { $0.with == .burning })
    }
    func testItSaysHowLongTheyAreTalking() throws {
        let g = try talking(); XCTAssertTrue(g.isTalking); g.reply(0); XCTAssertTrue(g.isTalking, "an answer is on its way")
    }
}
