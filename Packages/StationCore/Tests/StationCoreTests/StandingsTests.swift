import XCTest
@testable import StationCore

final class StandingsTests: XCTestCase {
    func testWhatTheBoardsCount() {
        XCTAssertNil(Standings.career(rank: .ensign, scores: [])); XCTAssertEqual(Standings.career(rank: .juniorLieutenant, scores: [90, 80]), 200_170)
        XCTAssertGreaterThan(Standings.career(rank: .juniorLieutenant, scores: [1])!, Standings.career(rank: .ensign, scores: Array(repeating: 100, count: 5000))!, "rank comes first")
        XCTAssertNil(Standings.bestYear([90, 90, 90, 90, 90])); XCTAssertEqual(Standings.bestYear([10, 90, 90, 90, 90, 90, 90, 20]), 540)
        XCTAssertNil(Standings.bestYear([90, 90, 90, nil, 90, 90, 90]), "an older case with no count breaks the row"); XCTAssertEqual(Standings.lean(score: 97, sent: 4), 89); XCTAssertEqual(Standings.lean(score: 3, sent: 4), 0)
    }
    func testOnlyTheBestPassOfEachKindCounts() {
        let all: [(CaseKind?, Int, Int?)] = [(nil, 40, 40), (nil, 70, 70), (.disabled, 64, 64), (.kayak, 90, 90), (.disabled, 65, nil), (.breakwater, 20, 20)]
        XCTAssertEqual(Standings.passes(all.map { (kind: $0.0, score: $0.1, value: $0.2) }), [90, nil]); XCTAssertEqual(Standings.passes([]), [])
        let six = CaseKind.allCases.prefix(6).map { (kind: Optional($0), score: 80, value: Optional(80)) }; XCTAssertEqual(Standings.bestYear(Standings.passes(six + six)), 480)
    }
    func testASeasonCountsTheOnePlayInTime() {
        let w = WeeklyEvent.week(day: WeeklyEvent.day(Date(timeIntervalSince1970: 1_799_100_000))); XCTAssertEqual(EventLog.year(ofWeek: w), 2027); XCTAssertEqual(EventLog.year(ofWeek: w - 1), 2026)
        // A week that crosses New Year counts toward one season only, the year its Thursday is in.
        for year in 2027...2040 {
            let first = Date(timeIntervalSince1970: Calendar(identifier: .gregorian).date(from: DateComponents(timeZone: TimeZone(identifier: "UTC"), year: year, month: 1, day: 1, hour: 12))!.timeIntervalSince1970), k = WeeklyEvent.week(day: WeeklyEvent.day(first))
            var l = EventLog(); _ = l.start(k, now: k); l.finish(k, score: 70, now: k)
            XCTAssertEqual([year - 1, year].compactMap { l.season($0) }, [70])
        }
        var e = EventLog(); XCTAssertNil(e.season(2027))
        for (k, now) in [(w - 1, w - 1), (w, w), (w + 1, w + 1), (w + 2, w + 3)] { _ = e.start(k, now: k); e.finish(k, score: 80, now: now) }
        XCTAssertEqual(e.season(2027), 160); XCTAssertEqual(e.season(2026), 80); XCTAssertNil(e.season(2028))
    }
    /// Rule 14: holding back help must never pay. Sound play, which keeps the aircraft informed, then the same case without one thing the review looks for.
    func testHoldingBackHelpNeverPays() {
        let needed: [(CaseKind, [Order])] = [(.kayak, [.launch]), (.kayak, [.helicopter]), (.breakwater, [.launch]), (.breakwater, [.patrol, .harborOne]), (.breakwater, [.deputies]), (.sinking, [.launch]), (.sinking, [.helicopter]), (.ice, [.helicopter]), (.ice, [.airboat]), (.ice, [.iceTeam])]
        func play(_ k: CaseKind, without: [Order]) -> Double {
            let all = (1...12).map { i in let g = Game(seed: UInt64(i), edition: .phone, kind: k); let r = AutoPlay.run(g, without: without) { $0.perform(.updateHelo) }; return Standings.lean(score: r.score, sent: g.assetsSent) }
            return Double(all.reduce(0, +)) / Double(all.count)
        }
        var sound: [CaseKind: Double] = [:]
        for (k, o) in needed { let s = sound[k] ?? play(k, without: []); sound[k] = s; XCTAssertGreaterThan(s, play(k, without: o), "\(k) without \(o)") }
    }
}
