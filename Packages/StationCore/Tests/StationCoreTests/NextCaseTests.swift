import XCTest
@testable import StationCore

final class NextCaseTests: XCTestCase {
    func testEachKindIsPlayedUntilItIsPassedAndThenNeverAgain() {
        for fails in 0...2 {
            var past: [(kind: CaseKind, score: Int)] = [], met: [CaseKind] = []
            while let g = NextCase.game(past: past, edition: .phone, seed: UInt64(past.count) + 5) {
                let k = g.state.kind ?? .kayak; met.append(k); past.append((k, past.filter { $0.kind == k }.count < fails ? 64 : 65))
                guard past.count < 40 else { return XCTFail("never ends") }
            }
            XCTAssertEqual(met, CaseKind.allCases.flatMap { Array(repeating: $0, count: fails + 1) }, "easiest first")
        }
    }
    /// "Board should take into account failed cases." A board that says no picks what comes in next.
    func testWhatTheBoardWantsToSeeComesFirst() {
        let all = CaseKind.allCases.map { (kind: $0, score: 80) }
        XCTAssertEqual(NextCase.kind(past: all, sentBack: [.breakwater, .ice]), .breakwater); XCTAssertEqual(NextCase.kind(past: [(.kayak, 80)], sentBack: [.kayak]), .kayak)
        let g = NextCase.game(past: all, sentBack: [.ice], edition: .phone, seed: 5); XCTAssertEqual(g?.state.kind, .ice); XCTAssertNil(NextCase.game(past: all, edition: .phone, seed: 5))
    }
    /// Heather: "Case scores. Type of case once run. Otherwise mystery."
    func testTheStationScreenKeepsUnplayedCasesAMystery() {
        XCTAssertTrue(StationCase.all(past: []).allSatisfy { $0.kind == nil && $0.best == nil && $0.tries == 0 && !$0.isPassed })
        let all = StationCase.all(past: [(.kayak, 50), (.kayak, 82), (.disabled, 64), (.kayak, 70)], sentBack: [.kayak, .ice])
        XCTAssertEqual(all.map(\.number), Array(1...CaseKind.allCases.count)); XCTAssertEqual(all.map(\.kind), [.kayak, .disabled] + Array(repeating: nil, count: CaseKind.allCases.count - 2))
        XCTAssertEqual(all[0].best, 82); XCTAssertEqual(all[0].tries, 3); XCTAssertTrue(all[0].isPassed); XCTAssertTrue(all[0].isSentBack)
        XCTAssertEqual(all[1].best, 64); XCTAssertFalse(all[1].isPassed); XCTAssertFalse(all[1].isSentBack)
        XCTAssertFalse(all.contains { $0.kind == nil && $0.isSentBack }, "a board never names a case that wasn't played")
        XCTAssertEqual(StationCase.all(past: [(.crossing, 90)], at: .littlecreek).count, 10); XCTAssertEqual(StationCase.all(past: [(.crossing, 90)], at: .littlecreek).filter(\.isPassed).count, 1)
    }
    /// The levels Heather approved: 40, 65 and 85, with passing where a coxswain begins.
    func testTheFourLevels() {
        XCTAssertEqual([0, 39, 40, 64, 65, 84, 85, 100].map(Mastery.init(score:)), [.trainee, .trainee, .crew, .crew, .coxswain, .coxswain, .surfman, .surfman])
        XCTAssertEqual(Mastery.allCases.map(\.name), ["Trainee", "Crew member", "Coxswain", "Surfman"]); XCTAssertNil(Mastery(tries: [], isPassed: false))
        XCTAssertEqual(Mastery(score: ServiceRecord.passScore), .coxswain); XCTAssertLessThan(Mastery(score: ServiceRecord.passScore - 1), .coxswain)
    }
    /// The example Heather was shown.
    func testRepeatedTries() {
        let t = [35, 58, 72, 90, 80]
        XCTAssertEqual((1...5).map { Mastery.mark(Array(t.prefix($0))) }, [35, 50, 64, 81, 80])
        XCTAssertEqual((1...5).map { n in Mastery(tries: Array(t.prefix(n)), isPassed: t.prefix(n).contains { NextCase.isPassed($0) }) }, [.trainee, .crew, .coxswain, .coxswain, .coxswain], "72 passed, so it shows as passed")
    }
    /// Practice moves the level, and nothing else about the case.
    func testPracticeCountsTowardTheLevelOnly() {
        func ice(_ s: [Int]) -> StationCase { StationCase.all(past: [(.ice, 60), (.ice, 70)], drills: s.map { Drill(kind: .ice, coast: .ludington, score: $0, after: 2) } + [Drill(kind: .ice, coast: .littlecreek, score: 0, after: 0)]).first { $0.kind == .ice }! }
        XCTAssertEqual(ice([]).mastery, .coxswain); XCTAssertEqual(ice([98]).mastery, .surfman); XCTAssertEqual(ice([98, 0]).mastery, .coxswain)
        XCTAssertEqual(ice([98]).best, 70); XCTAssertEqual(ice([98]).tries, 2)
        XCTAssertEqual(Drill.tries(record: [1, 3], drills: [Drill(kind: .ice, coast: .ludington, score: 2, after: 1), Drill(kind: .ice, coast: .ludington, score: 4, after: 9)]), [1, 2, 3, 4])
    }
    func testAReplayIsAnotherCase() {
        for k in CaseKind.allCases {
            var past = CaseKind.allCases.prefix { $0 != k }.map { (kind: $0, score: 80) }; past.append((k, 20))
            let a = NextCase.game(past: past, edition: .phone, seed: 8)!, b = NextCase.game(past: past, edition: .phone, seed: 9)!
            XCTAssertEqual(a.state.kind ?? .kayak, k); XCTAssertNotEqual(a.state.seed, b.state.seed); XCTAssertNotEqual(a.state.weather, b.state.weather); XCTAssertNotEqual(a.state.opened, b.state.opened); XCTAssertFalse(a.state.isFirst)
        }
    }
    func testAnyKindCanBeReplayed() {
        for c in [Coast.ID.ludington, .littlecreek] { for k in CaseKind.all(at: c) {
            let a = NextCase.replay(k, at: c, edition: .phone, seed: 3), b = NextCase.replay(k, at: c, edition: .phone, seed: 4)
            XCTAssertEqual(a.state.kind ?? .kayak, k); XCTAssertEqual(a.state.coast ?? .ludington, c); XCTAssertNotEqual(a.state.seed, b.state.seed); XCTAssertFalse(a.state.isFirst)
        } }
    }
    /// What an earlier build saved still counts, in any order and with repeats.
    func testAnEarlierRecordKeepsWhatWasPassed() {
        XCTAssertEqual(NextCase.kind(past: (0..<12).map { _ in (.kayak, 90) }), .disabled)
        XCTAssertEqual(NextCase.kind(past: [(.kayak, 90), (.disabled, 40), (.breakwater, 70), (.kayak, 30), (.sinking, 90)]), .disabled)
        XCTAssertNil(NextCase.kind(past: CaseKind.allCases.map { ($0, 70) } + [(.ice, 10)]))
    }
    func testTheReviewSaysWhetherItWasPassed() {
        let good = Review.sample([(.planning, 40, 50), (.asking, 30, 50)]), poor = Review.sample([(.planning, 10, 50), (.asking, 50, 50)])
        XCTAssertTrue(good.verdict.hasPrefix("Passed.")); XCTAssertEqual(poor.verdict, "Not passed yet. This kind of case will come in again, in another place. Work on: search planning.")
    }
    func testTheWeatherGetsRougherAndTheSeasonsFit() {
        for k in CaseKind.allCases {
            func mean(_ passed: Int) -> Double {
                (1...8).map { i in
                    var r = SeededRandom(seed: UInt64(i)); let g = NextCase.draw(k, passed: passed, edition: .phone, &r)
                    XCTAssertTrue((k == .ice ? 1...3 : 5...10).contains(g.state.weather.month), "\(k)"); return NextCase.roughness(g.state)
                }.reduce(0, +) / 8
            }
            XCTAssertLessThan(mean(1), mean(3), "\(k)"); XCTAssertLessThan(mean(3), mean(5), "\(k)")
        }
        let first = NextCase.game(past: [], edition: .phone, seed: 3)!; XCTAssertTrue(first.state.isFirst); XCTAssertNil(first.state.kind)
    }
}
