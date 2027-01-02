import XCTest
@testable import StationCore

final class CareerTests: XCTestCase {
    private func marks(_ share: Double, planning: Double? = nil, _ kind: CaseKind? = nil) -> Marks {
        func p(_ of: Int, _ s: Double) -> Int { Int((Double(of) * s).rounded()) }
        return Marks(Review(items: [.init(title: "Search plans", note: "", points: p(50, planning ?? share), outOf: 50), .init(title: "Getting the boat out", note: "", points: p(25, share), outOf: 25), .init(title: "Finding out more", note: "", points: p(25, share), outOf: 25)]), kind: kind)
    }
    func testRanksFollowTheLaw() {
        XCTAssertEqual(Rank.allCases.map(\.yearsBelow), [0, 1, 2, 3, 4, 4]); XCTAssertEqual(Rank.allCases.map(\.yearsBelow).reduce(0, +), 14)
        XCTAssertNil(Rank.captain.next); XCTAssertLessThan(Rank.ensign, .captain)
    }
    func testInsigniaAreShownOnlyOnceEarned() {
        XCTAssertEqual(ServiceRecord().earned, [.ensign]); var s = ServiceRecord(); for _ in 0..<8 { s.add(Marks(score: 95)) }
        XCTAssertEqual(s.earned, [.ensign, .juniorLieutenant]); XCTAssertEqual(s.rank.insignia, "one silver bar"); XCTAssertEqual(Set(Rank.allCases.map(\.insignia)).count, 6)
        for l in Lesson.career { XCTAssertFalse(l.note(s)!.isEmpty); XCTAssertTrue(Game(seed: 0, edition: .phone).lessons().allSatisfy { $0.id != l.id }, "never offered inside a case") }
        XCTAssertEqual(Lesson.byID("career-insignia")!.note(s), "You wear the silver bar: lieutenant (junior grade).")
        for l in Lesson.career { for i in l.steps.indices { XCTAssertFalse(Script.awaitingVoice.isDisjoint(with: Script.clips(.instructor, l.message(i).pieces[0])), "on the list to record") } }
    }
    func testAGoodFirstYearIsPromoted() {
        var s = ServiceRecord(); XCTAssertEqual(s.casesToBoard, 8)
        for i in 0..<7 { XCTAssertNil(s.add(marks(0.9))); XCTAssertEqual(s.casesToBoard, 7 - i) }
        let l = s.add(marks(0.9)); XCTAssertEqual(l?.isPromoted, true); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertTrue(s.mayMove(isDone: false))
        XCTAssertFalse(l!.helped.isEmpty); XCTAssertTrue(l!.heldBack.isEmpty)
        XCTAssertEqual(l?.opening, "The board has found you fully qualified. You are promoted to Lieutenant (junior grade).")
    }
    /// Heather, January 1, 2027: "No reason not to build all boards even if levels not unlocked. Just can't access anything."
    func testABoardMeetsForEveryRank() {
        var s = ServiceRecord()
        for (r, n) in zip(Rank.allCases.dropFirst(), [8, 12, 18, 24, 24]) {
            XCTAssertEqual(s.casesToBoard, n, r.name); for _ in 1..<n { XCTAssertNil(s.add(marks(0.9)), r.name) }
            let l = s.add(marks(0.9)); XCTAssertEqual(l?.isPromoted, true, r.name); XCTAssertEqual(l?.rank, r); XCTAssertEqual(s.rank, r)
            XCTAssertEqual(l!.opening.contains("best qualified"), r > .juniorLieutenant); XCTAssertTrue(l!.opening.hasSuffix("You are promoted to \(r.name)."))
            // The rank opens its postings, and the ones that aren't built still can't be reached.
            for p in Posting.all where p.rank == r && !p.isBuilt { XCTAssertEqual(s.status(of: p), .later); let at = s.posting; s.move(to: p, isDone: true); XCTAssertEqual(s.posting, at) }
        }
        XCTAssertNil(s.casesToBoard); XCTAssertNil(s.add(marks(1))); XCTAssertNil(s.meet()); XCTAssertEqual(s.rank, .captain); XCTAssertEqual(s.letters.count, 5); XCTAssertEqual(Set(s.letters.map(\.id)).count, 5); XCTAssertFalse(s.waitsForStations)
        XCTAssertEqual(Lesson.byID("career-boards")!.note(s), "You hold the highest rank in the game.")
    }
    func testALaterBoardCanSayNoToo() {
        var s = ServiceRecord(); for k in CaseKind.allCases.prefix(8) { s.add(marks(0.9, k)) }; s.move(to: .byID(.chesapeake))
        for (i, k) in CaseKind.littleCreek.enumerated() { if i < 3 { for _ in 0..<3 { s.add(marks(0.5, planning: 0.2, k)) } }; XCTAssertNil(s.add(marks(0.9, k))) }
        // Little Creek's own cases go back, and nobody leaves until they are passed.
        XCTAssertEqual(s.posting, .chesapeake); s.add(marks(0.9, .floatie)); let l = s.add(marks(0.9, .fire)); XCTAssertEqual(l?.rank, .lieutenant); XCTAssertEqual(l?.isPromoted, false); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.casesToBoard, 2); XCTAssertFalse(s.waitsForStations)
        XCTAssertTrue(s.sentBack.allSatisfy(CaseKind.littleCreek.contains)); XCTAssertEqual(NextCase.kind(past: [], sentBack: s.sentBack, at: .littlecreek), s.sentBack[0]); XCTAssertFalse(s.mayMove(isDone: true))
        for k in CaseKind.littleCreek.prefix(3) { XCTAssertTrue(l!.faults.contains("You failed “\(k.title)” 3 times."), k.title) }
        for k in s.sentBack { s.add(marks(0.9, k)) }; XCTAssertEqual(s.rank, .lieutenant); XCTAssertEqual(s.casesToBoard, 18); XCTAssertTrue(s.mayMove(isDone: false))
    }
    /// The trouble was at Ludington and the board meets at Little Creek, which can't bring Ludington's calls in again.
    func testTroubleAtAnEarlierStationIsMadeUpForHere() {
        var s = ServiceRecord(); for k in CaseKind.allCases.prefix(8) { s.add(marks(0.9, k)) }
        for k in CaseKind.allCases.suffix(4) { for _ in 0..<3 { s.add(marks(0.5, planning: 0.2, k)) }; s.add(marks(0.9, k)) }
        s.move(to: .byID(.chesapeake)); var l: BoardLetter?
        for (i, k) in CaseKind.littleCreek.prefix(8).enumerated() { XCTAssertNil(l); l = s.add(Marks(.sample([(.planning, i == 4 ? 70 : 90, 100)]), at: .chesapeake, kind: k)) }
        XCTAssertEqual(l?.isPromoted, false); XCTAssertEqual(s.sentBack, [CaseKind.littleCreek[4]], "the weakest one here"); XCTAssertEqual(s.casesToBoard, 1); XCTAssertTrue(l!.faults.contains("You failed “Overboard from a ship at night” 3 times."))
        XCTAssertFalse(l!.faults.contains { $0.contains(CaseKind.littleCreek[4].title) }, "it was never failed"); s.add(marks(0.9, CaseKind.littleCreek[4])); XCTAssertEqual(s.rank, .lieutenant)
    }
    /// Someone who passed more than enough while this version's boards didn't exist. Each case counts once, and none is lost.
    func testABoardThatShouldHaveMetMeetsOnUpdate() throws {
        for extra in [11, 12, 14, 31] {
            let t = Self.record.replacingOccurrences(of: #""marks":["#, with: #""marks":["# + String(repeating: Self.mark + ",", count: extra - 2))
            var s = try open(ServiceRecord.self, t), old = s; XCTAssertEqual(s.marks.count, 6 + extra); let l = s.meet()
            XCTAssertEqual(s.marks, old.marks); XCTAssertEqual(s.rank, extra == 11 ? .juniorLieutenant : extra == 31 ? .lieutenantCommander : .lieutenant)
            XCTAssertEqual(l?.atCase, extra == 11 ? nil : extra == 31 ? 36 : 18); XCTAssertEqual(s.casesToBoard, extra == 11 ? 1 : extra == 31 ? 23 : 30 - extra); XCTAssertEqual(s.letters.first, old.letters.first)
            old = s; XCTAssertNil(s.meet(), "only once"); XCTAssertEqual(s, old)
        }
    }
    /// The stations built so far hold 22 cases. Lieutenant comes at 20, and the page says that the next board waits for more.
    func testItSaysWhenCasesRunOut() {
        var s = ServiceRecord(); XCTAssertEqual(s.casesLeft, Posting.all.reduce(0) { $0 + $1.cases.count }); XCTAssertFalse(s.waitsForStations)
        func pass(_ k: CaseKind, at p: Posting.ID) { s.add(Marks(.sample([(.planning, 90, 100)]), at: p, kind: k)) }
        for k in Posting.byID(.ludington).cases { pass(k, at: .ludington) }; XCTAssertEqual(s.casesLeft, 10); XCTAssertEqual(s.casesToBoard, 8); XCTAssertFalse(s.waitsForStations)
        pass(.kayak, at: .ludington); XCTAssertEqual(s.casesLeft, 10, "passing it again uses up nothing")
        for k in Posting.byID(.chesapeake).cases { pass(k, at: .chesapeake) }; XCTAssertEqual(s.casesLeft, 0); XCTAssertEqual(s.rank, .lieutenant); XCTAssertTrue(s.waitsForStations)
        XCTAssertTrue(Lesson.byID("career-boards")!.note(s)!.hasSuffix("That takes new stations, in a later version."))
    }
    func testFailedTriesCostTimeAndNothingElse() {
        var s = ServiceRecord(); var l: BoardLetter?
        for _ in 0..<8 { l = s.add(marks(0.4)) }
        XCTAssertNil(l, "failed tries are no time served"); XCTAssertEqual(s.rank, .ensign); XCTAssertEqual(s.casesToBoard, 8); XCTAssertEqual(s.monthsServed, 0); XCTAssertFalse(s.standing.isEmpty)
        // They are not held against the cases passed later, wherever they come.
        for _ in 0..<7 { XCTAssertNil(s.add(marks(0.85))); XCTAssertNil(s.add(marks(0.3))) }
        l = s.add(marks(0.85)); XCTAssertEqual(l?.isPromoted, true); XCTAssertEqual(l?.average, 85); XCTAssertEqual(s.letters.count, 1); XCTAssertEqual(s.monthsServed, 16)
    }
    func testAHighScoreDoesNotHidePoorSearchPlans() {
        var s = ServiceRecord(); var l: BoardLetter?
        for _ in 0..<8 { l = s.add(marks(0.95, planning: 0.5)) }
        XCTAssertGreaterThan(l!.average, ServiceRecord.passScore); XCTAssertEqual(l?.isPromoted, true, "there would be no case left to make up for it"); XCTAssertTrue(l!.heldBack.contains { $0.contains(Skill.planning.fault) })
    }
    func testEveryoneWhoPassesAYearIsPromotedWithAReason() {
        for a in stride(from: 0.0, through: 1, by: 0.05) { for b in stride(from: 0.0, through: 1, by: 0.05) {
            var s = ServiceRecord(); var l: BoardLetter?
            for _ in 0..<8 { l = s.add(marks(a, planning: b)) }
            guard let l else { XCTAssertFalse(marks(a, planning: b).isPassed); continue }
            XCTAssertTrue(l.isPromoted); XCTAssertFalse(l.helped.isEmpty)
            for w in l.strengths + l.faults + l.advice { XCTAssertFalse(w.contains("point") || w.contains("%"), w) }
        } }
    }
    /// Build 12 could turn someone down for weak search planning. With each case played once, they would wait for ever.
    func testAnEarlierNoIsLookedAtAgain() throws {
        var s = try open(ServiceRecord.self, Self.record.replacingOccurrences(of: #""isPromoted":true"#, with: #""isPromoted":false"#).replacingOccurrences(of: #""promotedAt":6,"rank":1"#, with: #""promotedAt":0,"rank":0"#))
        XCTAssertEqual(s.rank, .ensign); XCTAssertEqual(s.meet()?.isPromoted, true); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertNil(s.meet()); XCTAssertEqual(s.letters.count, 2)
    }
    /// Heather: "Board should take into account failed cases."
    private func year(_ failed: [CaseKind: Int], planning: Double = 0.2) -> ServiceRecord {
        var s = ServiceRecord(); for k in CaseKind.allCases.prefix(8) { for _ in 0..<(failed[k] ?? 0) { XCTAssertNil(s.add(marks(0.5, planning: planning, k))) }; s.add(marks(0.9, k)) }; return s
    }
    func testAFewFailedTriesDoNotSinkAnyone() {
        for f in [[:], [.kayak: 1], [.kayak: 1, .ice: 1], [.kayak: 1, .sinking: 1, .ice: 1], [.breakwater: 2]] as [[CaseKind: Int]] { let s = year(f); XCTAssertEqual(s.rank, .juniorLieutenant, "\(f)"); XCTAssertEqual(s.letters.count, 1); XCTAssertTrue(s.sentBack.isEmpty) }
        XCTAssertTrue(year([.breakwater: 2]).letters[0].faults.contains("You failed “Swept off the breakwater” twice."), "a yes says it too")
        // Different mistakes weigh less than the same one again.
        XCTAssertTrue(year([.breakwater: 4], planning: 0.62).failures.total <= ServiceRecord.failuresAllowed)
    }
    func testRepeatedFailuresAreANoWithAWayBack() throws {
        var s = year([.breakwater: 3, .ice: 1]); let l = s.letters[0]
        XCTAssertFalse(l.isPromoted); XCTAssertEqual(s.rank, .ensign); XCTAssertEqual(s.sentBack, [.breakwater, .ice]); XCTAssertEqual(s.casesToBoard, 2); XCTAssertTrue(l.opening.contains("two more cases"), l.opening)
        XCTAssertTrue(l.faults.contains("You failed “Swept off the breakwater” 3 times.")); XCTAssertTrue(l.faults.contains { $0.hasSuffix(Skill.planning.fault) }); XCTAssertTrue(l.advice[0].contains("Ice fishermen adrift")); XCTAssertTrue(l.advice.contains(Skill.planning.advice))
        XCTAssertEqual(try open(ServiceRecord.self, String(decoding: JSONEncoder().encode(s), as: UTF8.self)), s, "the list outlives the app")
        // Passing something else doesn't count, a failed try doesn't clear it, and the old failures are not read twice.
        XCTAssertNil(s.meet()); s.add(marks(0.9, .kayak)); XCTAssertEqual(s.casesToBoard, 2); s.add(marks(0.5, planning: 0.2, .ice)); XCTAssertEqual(s.sentBack, [.breakwater, .ice])
        XCTAssertNil(s.add(marks(0.9, .ice))); XCTAssertEqual(s.casesToBoard, 1); XCTAssertEqual(s.add(marks(0.9, .breakwater))?.isPromoted, true); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertTrue(s.sentBack.isEmpty)
    }
    func testNobodyIsEverStuck() {
        // Someone who fails every kind five times before each pass still always has a case to play, and gets there once they fail less.
        var s = year(Dictionary(uniqueKeysWithValues: CaseKind.allCases.prefix(8).map { ($0, 5) }))
        for round in 0..<6 { XCTAssertEqual(s.rank, .ensign); let todo = s.sentBack; XCTAssertTrue((1...2).contains(todo.count)); for k in todo { for _ in 0..<(round < 5 ? 5 : 1) { s.add(marks(0.5, planning: 0.2, k)) }; s.add(marks(0.9, k)) } }
        XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.letters.count, 7); XCTAssertEqual(Set(s.letters.map(\.id)).count, 7)
    }
    func testEarlierCasesCount() {
        let s = ServiceRecord(earlier: [94, 81, 70, 77, 90, 88, 60, 85, 79]); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.marks.count, 9); XCTAssertEqual(s.letters.count, 1)
        XCTAssertEqual(ServiceRecord(earlier: []).rank, .ensign)
        let back = try! JSONDecoder().decode(ServiceRecord.self, from: JSONEncoder().encode(s)); XCTAssertEqual(back, s)
    }
    /// Every item a real review can hold belongs somewhere on purpose.
    func testTheReviewFeedsTheRecord() {
        let g = Game(seed: 6, edition: .phone); g.perform(.launch); g.perform(.suspend)
        let m = Marks(g.review()!); XCTAssertEqual(m.possible.values.reduce(0, +), 100); XCTAssertEqual(m.earned.values.reduce(0, +), m.score)
        for k in CaseKind.allCases { for s in 1...6 {
            let g = Game(seed: UInt64(s), edition: .phone, kind: k); _ = AutoPlay.run(g); for i in g.review()!.items { XCTAssertNotNil(Skill.measured[i.title], "\(i.title) has no skill") }
        } }
    }

    /// Files exactly as this version writes them, frozen. Every later version must open them. Never edit them to make a test pass.
    private static let mark = #"{"earned":["response",23,"asking",23,"planning",45],"possible":["response",25,"planning",50,"asking",25],"posting":"ludington","score":91}"#
    private static let record = #"{"arrivedAt":0,"letters":[{"advice":[],"atCase":6,"average":91,"heldBack":[],"helped":["Getting help moving: 92% of the points."],"isPromoted":true,"rank":1}],"marks":["# + Array(repeating: mark, count: 8).joined(separator: ",") + #"],"posting":"ludington","promotedAt":6,"rank":1}"#
    private static let tries = #"{"tries":[{"isInTime":true,"isSent":true,"score":80,"week":2974},{"isInTime":false,"isSent":false,"week":2975}]}"#
    private func open<T: Decodable>(_ t: T.Type, _ s: String) throws -> T { try JSONDecoder().decode(t, from: Data(s.utf8)) }
    func testAnUpdateKeepsRankAndEvents() throws {
        let s = try open(ServiceRecord.self, Self.record); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.marks.count, 8); XCTAssertEqual(s.promotedAt, 6)
        XCTAssertEqual(s.letters.count, 1); XCTAssertEqual(s.letters[0].strengths, ["You got the right help moving without delay."]); XCTAssertEqual(s.average, 91); XCTAssertEqual(s.marks[0].possible[.planning], 50); XCTAssertTrue(s.mayMove(isDone: false))
        let l = try open(EventLog.self, Self.tries); XCTAssertEqual(l[2974]?.score, 80); XCTAssertEqual(l[2974]?.isSent, true); XCTAssertEqual(l.status(of: 2975, now: 2975), .playing)
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys; XCTAssertEqual(String(decoding: try e.encode(l), as: UTF8.self), Self.tries)
    }
    func testOneBadPartDoesNotCostTheRest() throws {
        for (old, new) in [(#""posting":"ludington","promotedAt""#, #""posting":"nowhere","promotedAt""#), (#""isPromoted":true"#, #""isPromoted":"yes""#), (#""asking",23"#, #""juggling",23"#),
                           (#""arrivedAt":0,"#, ""), (#""promotedAt":6"#, #""promotedAt":6,"later":[1]"#), (#""promotedAt":6"#, #""promotedAt":99"#)] {
            let t = Self.record.replacingOccurrences(of: old, with: new); XCTAssertNotEqual(t, Self.record, old)
            let s = try open(ServiceRecord.self, t); XCTAssertEqual(s.rank, .juniorLieutenant, new); XCTAssertEqual(s.marks.map(\.score), Array(repeating: 91, count: 8), new); XCTAssertGreaterThanOrEqual(s.yearsInRank, 0)
        }
        XCTAssertEqual(try open(EventLog.self, Self.tries.replacingOccurrences(of: #""isSent":true,"#, with: ""))[2974]?.score, 80)
        // Without a rank there is nothing to go by, so the file is refused and the app keeps it.
        XCTAssertThrowsError(try open(ServiceRecord.self, Self.record.replacingOccurrences(of: #","rank":1}"#, with: "}").replacingOccurrences(of: #""isPromoted":true,"rank":1"#, with: #""isPromoted":true"#)))
    }
    func testPostingsOpenWithRank() {
        XCTAssertEqual(Set(Posting.all.map(\.id)), Set(Posting.ID.allCases)); XCTAssertEqual(Posting.all.filter(\.isBuilt).map(\.id), [.ludington, .chesapeake])
        for r in Rank.allCases { XCTAssertTrue(Posting.all.contains { $0.rank == r }, r.name) }
        XCTAssertEqual(Set(Posting.all.filter(\.isFinal).map(\.id)), [.alaska, .alabama])
        var s = ServiceRecord(); XCTAssertEqual(s.status(of: .byID(.ludington)), .here); XCTAssertEqual(s.status(of: .byID(.chesapeake)), .locked)
        s.move(to: .byID(.chesapeake), isDone: true); XCTAssertEqual(s.posting, .ludington, "passing every case is not enough without the rank")
        for _ in 0..<8 { s.add(marks(0.9)) }
        XCTAssertEqual(s.status(of: .byID(.chesapeake)), .open); XCTAssertEqual(s.status(of: .byID(.newEngland)), .later); XCTAssertEqual(s.status(of: .byID(.florida)), .locked)
        s.move(to: .byID(.newEngland)); XCTAssertEqual(s.posting, .ludington, "nobody is sent to a place that isn't built")
        s.move(to: .byID(.chesapeake)); XCTAssertEqual(s.posting, .chesapeake); s.move(to: .byID(.ludington)); XCTAssertEqual(s.posting, .chesapeake, "the tour has just begun")
        // Passing everything there is a way back to the cases left at Ludington, however few cases a station has.
        s.move(to: .byID(.ludington), isDone: true); XCTAssertEqual(s.posting, .ludington)
    }
    /// Heather: "Make updates not clear progress." A rank earned when the board met after six cases stays, and so does a board's word about what is left to pass.
    func testMovingTheBoardTakesNothingAway() throws {
        var s = try open(ServiceRecord.self, Self.record); XCTAssertNil(s.meet()); XCTAssertEqual(s.rank, .juniorLieutenant); XCTAssertEqual(s.status(of: .byID(.chesapeake)), .open)
        // A no after six in build 13 said the board meets again after one more. It does, though eight are not passed yet.
        let kinds = CaseKind.allCases.prefix(6).map(\.rawValue)
        let marks = kinds.map { Self.mark.replacingOccurrences(of: #""score":91"#, with: #""kind":"\#($0)","score":91"#) }.joined(separator: ",")
        s = try open(ServiceRecord.self, #"{"arrivedAt":0,"letters":[{"advice":[],"again":["ice"],"atCase":6,"average":91,"heldBack":[],"helped":[],"isPromoted":false,"rank":1}],"marks":[\#(marks)],"posting":"ludington","promotedAt":0,"rank":0}"#)
        XCTAssertNil(s.meet()); XCTAssertEqual(s.casesToBoard, 1); XCTAssertEqual(s.add(self.marks(0.9, .ice))?.isPromoted, true)
    }
    func testEveryBuiltPostingHasItsOwnCases() {
        for p in Posting.all { XCTAssertEqual(p.isBuilt, !p.cases.isEmpty); if let c = p.coast { XCTAssertEqual(Posting.at(c), p.id) } }
        XCTAssertEqual(Posting.byID(.ludington).cases.count, 12); XCTAssertEqual(Posting.byID(.chesapeake).cases, CaseKind.littleCreek); XCTAssertNil(Posting.at(.marquette))
        // The boat taking on water comes at both, and passing one doesn't pass the other.
        XCTAssertEqual(NextCase.kind(past: [], at: .littlecreek), .crossing); let past = CaseKind.littleCreek.dropLast().map { (kind: $0, score: 80) }; XCTAssertEqual(NextCase.kind(past: past, at: .littlecreek), .offshore)
        let g = NextCase.game(past: [], at: .littlecreek, edition: .phone, seed: 4)!; XCTAssertEqual(g.state.kind, .crossing); XCTAssertEqual(g.state.coast, .littlecreek); XCTAssertFalse(g.state.isFirst)
        XCTAssertEqual(Standings.passes(by: [(kind: "a sinking", score: 80, value: 80), (kind: "b sinking", score: 90, value: 90)]), [80, 90])
    }
    func testNothingUsesTheProtectedNames() {
        let words = Posting.all.flatMap { [$0.name, $0.place, $0.assets, $0.work] } + Rank.allCases.map(\.name) + Skill.allCases.flatMap { [$0.name, $0.advice] } + [BoardLetter.closing]
        for w in words { XCTAssertFalse(w.lowercased().contains("coast guard") || w.contains("USCG"), w) }
    }
}

final class WeeklyEventTests: XCTestCase {
    func testTheWeekChangesOnMondayAtEight() {
        let f = ISO8601DateFormatter(), at = { (t: String) in WeeklyEvent.week(day: WeeklyEvent.day(f.date(from: t)!)) }, w = at("2027-01-04T08:00:00Z")
        XCTAssertEqual(at("2027-01-04T07:59:59Z"), w - 1); XCTAssertEqual(at("2027-01-11T07:59:59Z"), w); XCTAssertEqual(WeeklyEvent.on(week: w).closes, f.date(from: "2027-01-11T08:00:00Z")!)
    }
    /// Heather, January 1, 2027: "They should move around the globe each week."
    func testEachWeekIsAtAnotherPlace() {
        let n = WeeklyEvent.stops.count; XCTAssertEqual(Set(WeeklyEvent.coasts).count, n)
        for w in 2970..<3100 {
            XCTAssertEqual(Set((w..<w + n).map { WeeklyEvent.on(week: $0).coast }).count, n, "week \(w)"); let a = WeeklyEvent.on(week: w), b = WeeklyEvent.on(week: w + n)
            XCTAssertEqual(a.kind, b.kind); XCTAssertEqual(a.coast, b.coast); XCTAssertNotEqual(a.record, b.record, "the next turn has other weather")
        }
        for p in Posting.all where p.coast != nil { XCTAssertFalse(WeeklyEvent.coasts.contains(p.coast!), "events are not at a base you can play") }
    }
    /// Seven years of weeks.
    func testEveryWeekHasAFairCase() {
        XCTAssertEqual(WeeklyEvent.weeks.count, 52); XCTAssertFalse(Posting.all.contains { $0.name.contains(WeeklyEvent.on(week: 0).name) }, "events are not at a base you can play")
        let start = WeeklyEvent.week(day: WeeklyEvent.day(Date(timeIntervalSince1970: 1_798_600_000)))
        let all = (start..<start + 364).map { WeeklyEvent.on(week: $0) }; XCTAssertEqual(Set(all.prefix(WeeklyEvent.stops.count).map(\.kind)).count, WeeklyEvent.stops.count)
        for s in WeeklyEvent.stops { let days = all.filter { $0.coast == s.coast }.map { "\($0.record.year) \($0.record.month) \($0.record.day)" }; XCTAssertGreaterThan(Set(days).count, min(days.count * 8 / 10, 40), s.name) }
        // One after the other, because the place in play is one for the whole app.
        for i in 0..<364 {
            let e = WeeklyEvent.on(week: start + i), x = e.weather, d = e.record, g = e.game()
            let real = DateComponents(calendar: Calendar(identifier: .gregorian), year: d.year, month: d.month, day: d.day); XCTAssertTrue(real.isValidDate, "\(d)")
            XCTAssertTrue(e.coast != .marquette || (5...10).contains(x.month)); XCTAssertEqual(x.speedKnots.count, 49); XCTAssertTrue((1...10).contains(x.visibilityNM)); XCTAssertTrue((2...31).contains(x.waterC))
            XCTAssertEqual(g.state.weather, x); XCTAssertEqual(g.state.coast, e.coast); XCTAssertEqual(g.state.kind ?? .kayak, e.kind); XCTAssertFalse(g.isClosed); XCTAssertNotNil(g.state.prompt)
            XCTAssertLessThan(x.windKnots(g.clock), Tuning.boatWindLimitKnots, "the boat can go, week \(e.week)")
        }
    }
    func testTheSameWeekIsTheSameCase() {
        let a = WeeklyEvent.on(week: 2974).game(), b = WeeklyEvent.on(week: 2974).game(); XCTAssertEqual(a.state, b.state)
        for g in [a, b] { g.perform(.launch); g.perform(.county); g.advance(1800) }; XCTAssertEqual(a.state, b.state)
        XCTAssertNotEqual(WeeklyEvent.on(week: 2975).game().state.seed, a.state.seed)
    }
    func testOnePlayAWeek() {
        var l = EventLog(); XCTAssertEqual(l.status(of: 100, now: 100), .ready); XCTAssertNil(l.unsent(now: 100)); XCTAssertTrue(l.start(100, now: 100)); XCTAssertEqual(l.status(of: 100, now: 100), .playing); XCTAssertNil(l.unsent(now: 100))
        XCTAssertFalse(l.start(100, now: 100)); l.finish(100, score: 80, now: 100); l.finish(100, score: 99, now: 100)
        XCTAssertEqual(l.status(of: 100, now: 100), .done(80)); XCTAssertFalse(l.start(100, now: 100))
        XCTAssertEqual(l.status(of: 101, now: 100), .ahead); XCTAssertFalse(l.start(101, now: 100)); XCTAssertEqual(l.status(of: 100, now: 101), .replay); XCTAssertFalse(l.start(100, now: 101))
        XCTAssertNil(l.unsent(now: 101), "last week's board is closed"); XCTAssertEqual(l.unsent(now: 100), 80); l.markSent(100); XCTAssertNil(l.unsent(now: 100))
        // A case finished after its week closed keeps its score, but it never reaches the board.
        _ = l.start(101, now: 101); l.finish(101, score: 90, now: 102); XCTAssertEqual(l[101]?.score, 90); XCTAssertNil(l.unsent(now: 101)); XCTAssertNil(l.unsent(now: 102))
        // Two copies of the log become one, and a score that is there is never lost or replaced.
        var other = EventLog(); _ = other.start(101, now: 101); other.finish(101, score: 1, now: 101); _ = other.start(102, now: 102); other.finish(102, score: 55, now: 102); _ = l.start(102, now: 102)
        let both = l.adding(other); XCTAssertEqual(both.tries.map(\.week), [100, 101, 102]); XCTAssertEqual(both.tries.map(\.score), [80, 90, 55]); XCTAssertEqual(l.adding(l), l)
    }
    // MARK: Special events and the year

    private func day(_ t: String) -> Int { SpecialEvent.dayNumber(t)! }
    func testSpecialEventsKeepToTheirDates() {
        func event(_ o: SpecialEvent.Opens, built: Bool = true) -> SpecialEvent { SpecialEvent(id: .novemberStorm, name: "", place: "", latitude: 0, longitude: 0, opens: o, isBuilt: built) }
        let storm = event(.yearly(month: 11, day: 10))
        for (monday, sunday) in [("2026-11-09", "2026-11-15"), ("2027-11-08", "2027-11-14"), ("2030-11-04", "2030-11-10")] {
            for d in [monday, sunday] { XCTAssertTrue(storm.isOpen(day(d), isTestCopy: false), d) }
            for d in [day(monday) - 1, day(sunday) + 1] { XCTAssertFalse(storm.isOpen(d, isTestCopy: false)); XCTAssertTrue(storm.isOpen(d, isTestCopy: true), "testers can always play") }
        }
        // A yearly date beside New Year opens for one week a year.
        let newYear = event(.yearly(month: 1, day: 1)), start = day("2026-01-05"); XCTAssertEqual(Set((start..<start + 7 * 260).filter(newYear.isInSeason).map { WeeklyEvent.week(day: $0) }).count, 4, "2027 to 2030")
        let once = event(.between("2027-06-01", "2027-06-03")); XCTAssertEqual((day("2027-05-20")...day("2027-06-20")).filter(once.isInSeason), Array(day("2027-06-01")...day("2027-06-03")))
        XCTAssertFalse(event(.between("soon", "later")).isInSeason(day("2027-06-01"))); XCTAssertTrue(event(.always).isInSeason(0))
        XCTAssertEqual(storm.season, "Every year, the week of November 10"); XCTAssertEqual(once.season, "June 1, 2027 to June 3, 2027")
        // What isn't built can't be opened, and players never see it.
        XCTAssertFalse(event(.always, built: false).isOpen(0, isTestCopy: true)); XCTAssertTrue(SpecialEvent.onMap(isTestCopy: false).allSatisfy(\.isBuilt)); XCTAssertEqual(SpecialEvent.onMap(isTestCopy: true).count, SpecialEvent.all.count)
        XCTAssertEqual(Set(SpecialEvent.all.map(\.id)), Set(SpecialEvent.ID.allCases))
        for e in SpecialEvent.all { if case .between(let a, let b) = e.opens { XCTAssertNotNil(SpecialEvent.dayNumber(a)); XCTAssertNotNil(SpecialEvent.dayNumber(b)) } }
    }
    func testEachWeekHoistsAFlag() {
        XCTAssertEqual(SignalFlag.all.count, 40); XCTAssertEqual(Set(SignalFlag.all.map(\.id)).count, 40); XCTAssertEqual(EventYear.goals.last?.flags, 40)
        let first = WeeklyEvent.week(day: day("2027-01-04")); XCTAssertEqual(EventLog.year(ofWeek: first), 2027); XCTAssertEqual(EventLog.year(ofWeek: first - 1), 2026, "December 28 to January 3")
        var l = EventLog(); XCTAssertEqual(l.year(2027, now: first).left, 52); XCTAssertNil(l.year(2027, now: first).newest); XCTAssertEqual(l.years(now: first), [2027]); XCTAssertEqual(l.inARow(now: first), 0)
        func play(_ w: Int, _ score: Int) { _ = l.start(w, now: w); l.finish(w, score: score, now: w) }
        // A poor score earns the same flag, and a case still open earns none yet.
        play(first - 1, 90); play(first, 0); play(first + 1, 100); _ = l.start(first + 2, now: first + 2)
        var y = l.year(2027, now: first + 2); XCTAssertEqual(y.flags.map(\.name), ["Alfa", "Bravo"]); XCTAssertEqual(y.next?.name, "Charlie"); XCTAssertEqual(y.left, 50); XCTAssertEqual(y.goal?.name, "Gun")
        XCTAssertEqual(l.inARow(now: first + 2), 3, "this week can still be played"); XCTAssertEqual(l.inARow(now: first + 3), 0); XCTAssertEqual(l.years(now: first + 2), [2027, 2026])
        XCTAssertEqual(l.year(2026, now: first + 2), EventYear(year: 2026, weeks: [first - 1], left: 0))
        // Twelve weeks can be missed.
        l.finish(first + 2, score: 5, now: first + 3); for w in 15..<52 { play(first + w, 50) }
        y = l.year(2027, now: first + 51); XCTAssertTrue(y.isDressed); XCTAssertNil(y.next); XCTAssertNil(y.goal); XCTAssertEqual(y.newest?.name, "Answering pennant"); XCTAssertEqual(y.left, 0)
        play(first + 52, 50); XCTAssertEqual(l.year(2028, now: first + 52).flags.map(\.name), ["Alfa"], "a new year starts a new line")
    }
}
