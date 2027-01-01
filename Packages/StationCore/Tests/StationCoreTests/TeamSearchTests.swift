import XCTest
@testable import StationCore

/// Heather: "Do more research on how coast guard boats and air assets work together and coordinate joint searches. Add findings to training".
final class TeamSearchTests: XCTestCase {
    /// The talks come up once the aircraft is on the case, and the first one leads while the boat has nothing to do and the aircraft searches.
    func testTheTalksComeWithTheAircraft() {
        let ids = ["together", "scene"]; var waiting = 0, both = 0
        for k in [CaseKind.overdue, .hoax, .overboard] { for seed in 1...3 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k)
            XCTAssertFalse(g.lessons().contains { ids.contains($0.id) }, "nothing to work with yet")
            for _ in 0..<2200 where !g.isClosed {
                if g.state.prompt != nil { g.reply(0) }
                for o in [Order.harborOffice, .launch, .helicopter] where g.available(o).allowed { g.perform(o) }
                g.advance(10)
                let list = g.lessons(); guard let a = g.aircraftOnCase else { XCTAssertFalse(list.contains { ids.contains($0.id) }); continue }
                for i in ids { let l = list.first { $0.id == i }; XCTAssertNotNil(l); XCTAssertNotNil(l.flatMap { g.note($0) }) }
                guard a.phase == .searching else { continue }
                if g.boatHasNoOrders {
                    waiting += 1; XCTAssertEqual(g.lessons(heard: Set(list.map(\.id)).subtracting(ids)).first?.id, "together")
                    // Sent out after a while, so both search at once.
                    if waiting % 30 == 0, let s = g.suggestion() { g.order(s.plan) }
                } else if g.state.boat.phase == .searching { both += 1 }
            }
        } }
        XCTAssertGreaterThan(waiting, 0); XCTAssertGreaterThan(both, 0)
    }
    func testNobodyIsTaughtThisWithoutASearch() {
        for k in CaseKind.allCases where !Lesson.searches.contains(k) { XCTAssertFalse(Game(seed: 3, edition: .phone, kind: k).lessons().contains { ["together", "scene"].contains($0.id) }) }
    }
}
