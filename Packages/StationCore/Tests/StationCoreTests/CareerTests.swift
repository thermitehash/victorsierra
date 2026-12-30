import XCTest
@testable import StationCore

final class CareerTests: XCTestCase {
    private func marks(_ share: Double, planning: Double? = nil) -> Marks {
        func p(_ of: Int, _ s: Double) -> Int { Int((Double(of) * s).rounded()) }
        return Marks(Review(items: [.init(skill: .planning, title: "Search plans", note: "", points: p(50, planning ?? share), outOf: 50), .init(skill: .response, title: "Getting the boat out", note: "", points: p(25, share), outOf: 25), .init(skill: .asking, title: "Finding out more", note: "", points: p(25, share), outOf: 25)]))
    }
    func testRanksFollowTheLaw() {
        XCTAssertEqual(Rank.allCases.map(\.yearsBelow), [0, 1, 2, 3, 4, 4]); XCTAssertEqual(Rank.allCases.map(\.yearsBelow).reduce(0, +), 14)
        XCTAssertNil(Rank.captain.next); XCTAssertLessThan(Rank.ensign, .captain)
    }
    func testAGoodFirstYearIsPromoted() {
        var s = ServiceRecord(); XCTAssertEqual(s.casesToBoard, 6)
        for i in 0..<5 { XCTAssertNil(s.add(marks(0.9))); XCTAssertEqual(s.casesToBoard, 5 - i) }
        let l = s.add(marks(0.9)); XCTAssertEqual(l?.isPromoted, true); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertTrue(s.mayMove)
        XCTAssertFalse(l!.helped.isEmpty); XCTAssertTrue(l!.heldBack.isEmpty)
        // No further board in this version, but time still counts.
        XCTAssertNil(s.casesToBoard); for _ in 0..<12 { XCTAssertNil(s.add(marks(1))) }; XCTAssertEqual(s.yearsInRank, 2); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.monthsServed, 36)
    }
    func testBeingPassedOverCostsAYearAndSaysWhy() {
        var s = ServiceRecord(); var l: BoardLetter?
        for _ in 0..<6 { l = s.add(marks(0.4)) }
        XCTAssertEqual(l?.isPromoted, false); XCTAssertEqual(s.rank, .ensign); XCTAssertEqual(s.casesToBoard, 6); XCTAssertFalse(l!.heldBack.isEmpty); XCTAssertFalse(l!.advice.isEmpty)
        // The bad year is not held against a better one.
        for _ in 0..<5 { XCTAssertNil(s.add(marks(0.85))) }
        XCTAssertEqual(s.add(marks(0.85))?.isPromoted, true); XCTAssertEqual(s.letters.count, 2)
    }
    func testAHighScoreDoesNotHidePoorSearchPlans() {
        var s = ServiceRecord(); var l: BoardLetter?
        for _ in 0..<6 { l = s.add(marks(0.95, planning: 0.5)) }
        XCTAssertGreaterThan(l!.average, ServiceRecord.passScore); XCTAssertEqual(l?.isPromoted, false); XCTAssertTrue(l!.heldBack.contains { $0.contains("Search planning") })
    }
    func testEveryRefusalGivesAReason() {
        for a in stride(from: 0.0, through: 1, by: 0.05) { for b in stride(from: 0.0, through: 1, by: 0.05) {
            var s = ServiceRecord(); var l: BoardLetter?
            for _ in 0..<6 { l = s.add(marks(a, planning: b)) }
            if !l!.isPromoted { XCTAssertFalse(l!.heldBack.isEmpty); XCTAssertFalse(l!.advice.isEmpty) } else { XCTAssertFalse(l!.helped.isEmpty) }
        } }
    }
    func testEarlierCasesCount() {
        let s = ServiceRecord(earlier: [94, 81, 70, 77, 90, 88, 60]); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.marks.count, 7); XCTAssertEqual(s.letters.count, 1)
        XCTAssertEqual(ServiceRecord(earlier: []).rank, .ensign)
        let back = try! JSONDecoder().decode(ServiceRecord.self, from: JSONEncoder().encode(s)); XCTAssertEqual(back, s)
    }
    /// Every item a real review can hold belongs somewhere on purpose.
    func testTheReviewFeedsTheRecord() {
        let g = Game(seed: 6, edition: .phone); g.perform(.launch); g.perform(.suspend)
        let m = Marks(g.review()!); XCTAssertEqual(m.possible.values.reduce(0, +), 100); XCTAssertEqual(m.earned.values.reduce(0, +), m.score)
        XCTAssertEqual(m.possible[.planning], 56)
    }

    func testPostingsOpenWithRank() {
        XCTAssertEqual(Set(Posting.all.map(\.id)), Set(Posting.ID.allCases)); XCTAssertEqual(Posting.all.filter(\.isBuilt).map(\.id), [.ludington])
        for r in Rank.allCases { XCTAssertTrue(Posting.all.contains { $0.rank == r }, r.name) }
        XCTAssertEqual(Set(Posting.all.filter(\.isFinal).map(\.id)), [.alaska, .alabama])
        var s = ServiceRecord(); XCTAssertEqual(s.status(of: .byID(.ludington)), .here); XCTAssertEqual(s.status(of: .byID(.chesapeake)), .locked)
        for _ in 0..<6 { s.add(marks(0.9)) }
        XCTAssertEqual(s.status(of: .byID(.chesapeake)), .later); XCTAssertEqual(s.status(of: .byID(.florida)), .locked)
        s.move(to: .byID(.chesapeake)); XCTAssertEqual(s.posting, .ludington, "nobody is sent to a place that isn't built")
    }
    func testNothingUsesTheProtectedNames() {
        let words = Posting.all.flatMap { [$0.name, $0.place, $0.assets, $0.work] } + Rank.allCases.map(\.name) + Skill.allCases.flatMap { [$0.name, $0.advice] } + [BoardLetter.closing]
        for w in words { XCTAssertFalse(w.lowercased().contains("coast guard") || w.contains("USCG"), w) }
    }
}

final class WeeklyEventTests: XCTestCase {
    func testTheDayChangesAtEight() {
        let f = ISO8601DateFormatter()
        let monday = WeeklyEvent.day(f.date(from: "2027-01-04T08:00:00Z")!); XCTAssertEqual(monday % 7, 0, "weeks start on Monday")
        XCTAssertEqual(WeeklyEvent.day(f.date(from: "2027-01-04T07:59:59Z")!), monday - 1); XCTAssertEqual(WeeklyEvent.closes(monday), f.date(from: "2027-01-05T08:00:00Z")!)
        XCTAssertEqual(WeeklyEvent.on(day: monday).days, monday..<monday + 7); XCTAssertEqual(WeeklyEvent.on(day: monday + 6).week, WeeklyEvent.on(day: monday).week)
    }
    func testDatesOfTheWeather() {
        for w in 0..<52 { let e = WeeklyEvent.on(day: w * 7)
            for d in e.days { let x = e.weather(d); XCTAssertTrue((5...10).contains(x.month)); XCTAssertTrue((1...31).contains(x.day)); XCTAssertEqual(x.speedKnots.count, 49); XCTAssertTrue((1...10).contains(x.visibilityNM)); XCTAssertTrue((2...24).contains(x.waterC)) }
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "EEEE, MMMM d, yyyy"
            for d in e.days { XCTAssertNotNil(f.date(from: e.date(d))); XCTAssertEqual(f.string(from: f.date(from: e.date(d))!), e.date(d)) }
        }
    }
    /// Two years of days, so every recorded day is used with two different cases.
    func testEveryDayHasAFairCase() {
        XCTAssertEqual(WeeklyEvent.weeks.count, 52); XCTAssertFalse(Posting.all.contains { $0.name.contains(WeeklyEvent.on(day: 0).name) }, "events are not at a base you can play")
        let start = WeeklyEvent.day(Date(timeIntervalSince1970: 1_798_600_000)) / 7 * 7
        DispatchQueue.concurrentPerform(iterations: 104) { w in
            let e = WeeklyEvent.on(day: start + w * 7)
            for d in e.days {
                let g = e.game(d); XCTAssertEqual(g.state.weather, e.weather(d)); XCTAssertEqual(g.state.coast, .marquette); XCTAssertFalse(g.isClosed); XCTAssertNotNil(g.state.prompt)
                XCTAssertLessThan(g.state.weather.windKnots(g.clock), Tuning.boatWindLimitKnots, "the boat can go, day \(d)")
            }
        }
    }
    func testTheSameDayIsTheSameCase() {
        let d = 20817, a = WeeklyEvent.on(day: d).game(d), b = WeeklyEvent.on(day: d).game(d); XCTAssertEqual(a.state, b.state)
        for g in [a, b] { g.perform(.launch); g.perform(.county); g.advance(1800) }; XCTAssertEqual(a.state, b.state)
        XCTAssertNotEqual(WeeklyEvent.on(day: d + 1).game(d + 1).state.seed, a.state.seed)
    }
    func testOneScoredTryADay() {
        var l = EventLog(); XCTAssertEqual(l.status(of: 700, today: 700), .ready); XCTAssertTrue(l.start(700, today: 700)); XCTAssertEqual(l.status(of: 700, today: 700), .playing)
        XCTAssertFalse(l.start(700, today: 700)); l.finish(700, score: 80, today: 700); l.finish(700, score: 99, today: 700)
        XCTAssertEqual(l.status(of: 700, today: 700), .done(80)); XCTAssertFalse(l.start(700, today: 700))
        XCTAssertEqual(l.status(of: 701, today: 700), .ahead); XCTAssertFalse(l.start(701, today: 700)); XCTAssertEqual(l.status(of: 700, today: 701), .replay); XCTAssertFalse(l.start(700, today: 701))
        XCTAssertEqual(l.unsent(today: 700).daily, 80); XCTAssertEqual(l.unsent(today: 700).weekly, 80)
        l.markSent(daily: 700); l.markSent(weekly: 80, today: 700); XCTAssertNil(l.unsent(today: 700).daily); XCTAssertNil(l.unsent(today: 700).weekly)
        // The week adds up. A day finished after it closed counts for nothing.
        _ = l.start(701, today: 701); l.finish(701, score: 70, today: 701); XCTAssertEqual(l.total(week: 100), 150); XCTAssertEqual(l.unsent(today: 701).weekly, 150)
        _ = l.start(702, today: 702); l.finish(702, score: 90, today: 703); XCTAssertEqual(l.total(week: 100), 150); XCTAssertNil(l.unsent(today: 703).daily); XCTAssertEqual(l.status(of: 702, today: 703), .replay)
        XCTAssertNil(l.unsent(today: 707).weekly, "last week's board is closed")
    }
}
