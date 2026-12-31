import XCTest
@testable import StationCore

/// "Order of decisions should also play into score." (Heather, build 12)
final class SequenceTests: XCTestCase {
    private func part(_ g: Game) -> Review.Item? { g.review()?.items.first { $0.title == "First things first" } }
    func testSoundPlayGetsAllOfIt() {
        var n = 0
        for k in CaseKind.allCases { for seed in 0..<6 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k), r = AutoPlay.run(g)
            XCTAssertGreaterThanOrEqual(r.score, ServiceRecord.passScore, "\(k) \(seed) \(g.review()!.items.map { "\($0.title) \($0.points)/\($0.outOf)" })")
            guard let i = part(g) else { continue }
            n += 1; XCTAssertEqual(i.points, i.outOf, "\(k) \(seed): \(i.note)")
        } }
        XCTAssertGreaterThan(n, 20)
    }
    func testWrongOrderCostsAndSaysWhy() {
        // The family's case: the phone company first, and the harbor office only later.
        func run(_ first: Order, _ then: Order) -> Game {
            let g = Game(seed: 3, edition: .phone, kind: .overdue); g.perform(first); for _ in 0..<12 { g.advance(10) }; g.perform(then); g.advance(600); g.close(.suspended); return g
        }
        let good = run(.harborOffice, .phoneCompany).inOrder()!, bad = run(.phoneCompany, .harborOffice).inOrder()!
        XCTAssertEqual(good.points, good.outOf); XCTAssertLessThan(bad.points, bad.outOf); XCTAssertTrue(bad.note.contains("Confirm that they left"))
    }
    func testNearlyTogetherIsTogether() {
        let g = Game(seed: 3, edition: .phone, kind: .overdue); g.perform(.phoneCompany); g.advance(10); g.perform(.harborOffice); let i = g.inOrder()!
        XCTAssertEqual(i.points, i.outOf)
    }
    func testASaveWithoutTimesIsNotJudged() {
        let g = Game(seed: 3, edition: .phone, kind: .overdue); g.perform(.phoneCompany); g.state.log.when = nil; XCTAssertNil(g.inOrder())
    }
}
