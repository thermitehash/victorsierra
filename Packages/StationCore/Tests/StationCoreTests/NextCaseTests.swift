import XCTest
@testable import StationCore

final class NextCaseTests: XCTestCase {
    private func career(_ n: Int, score: Int, seed: UInt64) -> [CaseKind] {
        var r = SeededRandom(seed: seed), played: [CaseKind] = []
        for i in 0..<n { played.append(NextCase.kind(steps: NextCase.steps(scores: Array(repeating: score, count: i)), played: played, &r)) }
        return played
    }
    func testNewKindsComeInEasiestFirst() {
        for seed in 1...50 as ClosedRange<UInt64> {
            let c = career(30, score: 80, seed: seed); var met: [CaseKind] = []; for k in c where !met.contains(k) { met.append(k) }
            XCTAssertEqual(met, CaseKind.allCases); XCTAssertEqual(Array(c.prefix(4)), [.kayak, .disabled, .breakwater, .sinking])
            XCTAssertFalse(zip(c, c.dropFirst()).contains { $0 == $1 }, "never the same twice running")
        }
    }
    func testPoorDecisionsSlowItDownButNeverStopIt() {
        let good = career(30, score: 80, seed: 5), poor = career(30, score: 20, seed: 5)
        XCTAssertLessThan(good.firstIndex(of: .ice)!, poor.firstIndex(of: .ice)!)
    }
    func testARecordFromBeforeBuild10MeetsTheNewKindsInOrder() {
        var past = (0..<12).map { _ in (kind: CaseKind.kayak, score: 90) }, met: [CaseKind] = []
        for i in 0..<5 { let g = NextCase.game(past: past, edition: .phone, seed: UInt64(i) + 9); met.append(g.state.kind ?? .kayak); past.append((met.last!, 90)) }
        XCTAssertEqual(met, [.disabled, .breakwater, .sinking, .overdue, .ice])
    }
    func testTheWeatherGetsRougherAndTheSeasonsFit() {
        for k in CaseKind.allCases {
            func mean(_ steps: Int) -> Double {
                (1...8).map { i in
                    var r = SeededRandom(seed: UInt64(i)); let g = NextCase.draw(k, steps: steps, edition: .phone, &r)
                    XCTAssertTrue((k == .ice ? 1...3 : 5...10).contains(g.state.weather.month), "\(k)"); return NextCase.roughness(g.state)
                }.reduce(0, +) / 8
            }
            XCTAssertLessThan(mean(1), mean(5), "\(k)"); XCTAssertLessThan(mean(5), mean(9), "\(k)")
        }
        let first = NextCase.game(past: [], edition: .phone, seed: 3); XCTAssertTrue(first.state.isFirst); XCTAssertNil(first.state.kind)
    }
}
