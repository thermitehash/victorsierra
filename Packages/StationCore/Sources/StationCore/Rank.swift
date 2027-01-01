import Foundation

/// The commissioned ranks, in words only. Insignia are never shown.
public enum Rank: Int, Codable, CaseIterable, Comparable, Sendable {
    case ensign, juniorLieutenant, lieutenant, lieutenantCommander, commander, captain
    public static func < (a: Rank, b: Rank) -> Bool { a.rawValue < b.rawValue }
    public var name: String {
        switch self {
        case .ensign: "Ensign"
        case .juniorLieutenant: "Lieutenant (junior grade)"
        case .lieutenant: "Lieutenant"
        case .lieutenantCommander: "Lieutenant commander"
        case .commander: "Commander"
        case .captain: "Captain"
        }
    }
    /// For the map, where there is little room.
    public var short: String { self == .juniorLieutenant ? "Lieutenant (j.g.)" : self == .lieutenantCommander ? "Lt. commander" : name }
    /// The metal device worn on the collar and shoulder.
    /// SOURCE: Uniform Regulations COMDTINST M1020.6, "Officer Grade Insignia"; described in words in Navy Uniform Regulations article 4103.
    public var insignia: String { ["one gold bar", "one silver bar", "two silver bars", "gold oak leaf", "silver oak leaf", "silver eagle"][rawValue] }
    public var next: Rank? { Rank(rawValue: rawValue + 1) }
    /// Years in the rank below before a board may look at an officer.
    /// SOURCE: 14 U.S.C. 2121 for lieutenant (junior grade), 14 U.S.C. 2113 for the rest.
    public var yearsBelow: Int { [0, 1, 2, 3, 4, 4][rawValue] }
    /// What the law asks a board to find. SOURCE: 14 U.S.C. 2121(c) for lieutenant (junior grade), 14 U.S.C. 2116(a) for every rank above it.
    public var standard: String { self <= .juniorLieutenant ? "fully qualified" : "among the best qualified" }
}

/// What a review measures, whatever kind of case it was.
public enum Skill: String, Codable, CaseIterable, Sendable {
    case planning, response, asking, care
    public var name: String {
        switch self {
        case .planning: "Search planning"
        case .response: "Getting help moving"
        case .asking: "Finding out more"
        case .care: "Care of people"
        }
    }
    /// Every part a review can have, by its title. A test plays all kinds of case and fails if one is missing here.
    static let measured: [String: Skill] = {
        let parts: [Skill: [String]] = [
            .planning: ["Search plans", "Keeping the search moving", "Nobody left waiting", "Knowing when to stop", "Seeing it through"],
            .response: ["Getting the boat out", "Asking for a tow", "Sending the right help", "Tow, or take them off", "Deciding alongside", "Help close by", "Calling for a helicopter",
                        "Asking everyone nearby", "Bringing them home", "Sending help", "Help from the shore", "On the radio", "Keeping the aircraft informed", "First things first"],
            .asking: ["Finding out more", "Sorting out the callers", "Using the last of the radio", "Knowing before going"],
            .care: ["Something that floats", "Keeping them together", "Ready for them ashore", "Meeting the ambulance", "Once the aircraft had them", "The boat they left"],
        ]
        return Skill.allCases.reduce(into: [:]) { all, s in for t in parts[s]! + [s.name] { all[t] = s } }
    }()
    /// What the board says about a year of it, in words. Heather: "Use the word points less if at all."
    var praise: String {
        switch self {
        case .planning: "You planned your searches well."
        case .response: "You got the right help moving without delay."
        case .asking: "You asked the right questions and used the answers."
        case .care: "You took good care of the people in trouble."
        }
    }
    var fault: String {
        switch self {
        case .planning: "Your searches were not planned well enough."
        case .response: "Help was too slow to get moving."
        case .asking: "You acted before finding out enough."
        case .care: "You could have done more for the people in trouble."
        }
    }
    /// A letter written before build 13 gave a share, such as "Search planning: 48% of the points."
    static func inWords(_ line: String, good: Bool) -> String {
        guard line.hasSuffix("% of the points."), let s = allCases.first(where: { line.hasPrefix($0.name + ":") }) else { return line }
        return good ? s.praise : s.fault
    }
    /// What would help next time, for the board's letter.
    var advice: String {
        switch self {
        case .planning: "Take cases with a long search. Put the plan where the drift says they are now, and send the next one before the boat runs out of work."
        case .response: "In your next cases, get the boat and the nearby help moving in the first few minutes, and answer every call at once. You can always turn them around."
        case .asking: "In your next cases, use every source early: the caller, County and a broadcast. Each one can shrink the search."
        case .care: "Once someone is aboard, call County at once and pick the harbor the boat and the ambulance can both reach soonest."
        }
    }
}

/// How well something was done, in a word.
public enum Verdict: String, CaseIterable, Sendable {
    case excellent = "Excellent", good = "Good", fair = "Fair", weak = "Needs work", missed = "Missed"
    /// The board praises from `good` up, and `fair` is the least it accepts for search planning.
    public init(_ share: Double) { self = share >= 0.95 ? .excellent : share >= 0.8 ? .good : share >= ServiceRecord.passPlanning ? .fair : share > 0 ? .weak : .missed }
}

/// One graded case, as the board sees it. How it ended is not here on purpose: the board judges decisions, never luck.
public struct Marks: Codable, Equatable, Sendable {
    public let score: Int
    /// Points earned and points possible for each skill the case tested.
    let earned: [Skill: Int], possible: [Skill: Int]
    /// Where it was served.
    let posting: Posting.ID?
    /// Nil for a case saved before build 13. A board can't hold against anyone what it can't tell apart.
    let kind: CaseKind?
    /// The part that went worst, if any fell short.
    var weakest: Skill? {
        let shares = Skill.allCases.compactMap { s -> (skill: Skill, share: Double)? in let of = possible[s] ?? 0; return of > 0 ? (s, Double(earned[s] ?? 0) / Double(of)) : nil }
        return shares.filter { $0.share < ServiceRecord.passPlanning }.min { $0.share < $1.share }?.skill
    }
    /// Good enough to move on to the next case.
    public var isPassed: Bool { score >= ServiceRecord.passScore }

    public init(_ r: Review, at posting: Posting.ID? = .ludington, kind: CaseKind? = nil) {
        score = r.score; self.posting = posting; self.kind = kind
        earned = r.items.reduce(into: [:]) { $0[$1.skill, default: 0] += $1.points }
        possible = r.items.reduce(into: [:]) { $0[$1.skill, default: 0] += $1.outOf }
    }
    /// A case from before the service record was kept, when only the score was saved.
    public init(score: Int) { self.score = score; earned = [:]; possible = [:]; posting = .ludington; kind = nil }
}

/// What a board decided and why. Kept on the record.
public struct BoardLetter: Codable, Equatable, Identifiable, Sendable {
    public let rank: Rank, isPromoted: Bool
    /// Cases on the record when the board met.
    public let atCase: Int
    public let average: Int
    let helped: [String], heldBack: [String]
    public let advice: [String]
    /// After a no: the kinds of case to pass again. Nil in a letter from before build 13.
    public let again: [CaseKind]?
    public var strengths: [String] { helped.map { Skill.inWords($0, good: true) } }
    public var faults: [String] { heldBack.map { Skill.inWords($0, good: false) } }
    public var id: Int { atCase }

    public var opening: String {
        isPromoted ? "The board has found you \(rank.standard). You are promoted to \(rank.name)."
                   : "You were not selected for \(rank.name) this time." + (again.map { " The board meets again when you have passed \($0.count == 1 ? "one more case" : "two more cases")." } ?? "")
    }
    /// SOURCE: the standard is the law's word for each grade (`Rank.standard`). The rest of the wording is ours.
    public static let closing = "The board read your decisions. It did not count luck, losses or how a case ended."
}

/// An officer's career: what they have done, their rank and where they serve.
public struct ServiceRecord: Codable, Equatable, Sendable {
    public private(set) var rank = Rank.ensign
    public private(set) var marks: [Marks] = []
    /// How many cases were on the record at the last promotion, and on arrival at this posting.
    public private(set) var promotedAt = 0, arrivedAt = 0
    public private(set) var posting = Posting.ID.ludington
    public private(set) var letters: [BoardLetter] = []

    /// Passed cases that make up a year of service: one of each kind. GUESS, to tune in playtests.
    public static let casesInYear = 6
    /// Heather: "After passing 8 of 12." So Ludington's board first meets after eight, and that promotion opens the next station.
    public static let firstBoard = 8
    static func casesNeeded(for r: Rank) -> Int { r == .juniorLieutenant ? firstBoard : r.yearsBelow * casesInYear }
    /// The lowest score that passes a case, the same as "mostly sound decisions". Then the share under which the board names a skill as weak. GUESS.
    public static let passScore = Review.soundEnough
    static let passPlanning = 0.6
    /// A tour lasts this many years. GUESS: about what published change of command notices show.
    static let tourYears = 3

    public init() {}
    /// Carries over cases played before ranks existed. The boards meet as if they had been there all along.
    public init(earlier scores: [Int]) { for s in scores { add(Marks(score: s)) } }

    /// Adds a finished case. Returns the board's letter if a board met because of it.
    @discardableResult
    public mutating func add(_ m: Marks) -> BoardLetter? {
        marks.append(m); return meet()
    }
    /// Holds the board if one is due. Also called when a record is opened, because an earlier version may have turned down someone who has passed enough,
    /// or had no board for the next rank.
    @discardableResult
    public mutating func meet() -> BoardLetter? {
        // Until build 22 no board met above lieutenant (junior grade). One that should have met a while ago meets as of then, so the cases passed since count toward the next.
        if let due = dueAt, due < marks.count {
            let later = marks[due...]; marks.removeSubrange(due...); var l = meet()
            for m in later { l = add(m) ?? l }
            return l
        }
        guard casesToBoard == 0, let next = rank.next else { return nil }
        let l = board(for: next); if letters.last?.atCase == marks.count { letters.removeLast() }       // a no from an earlier version, looked at again
        letters.append(l)
        if l.isPromoted { rank = next; promotedAt = marks.count }
        return l
    }

    /// Every rank held so far, first to latest.
    public var earned: [Rank] { Rank.allCases.filter { $0 <= rank } }
    /// Heather: "Should only play once. But have to replay if you fail until you pass." So only a case that was passed is time served. If failed tries
    /// counted, a board could meet in the middle of them, and with every case played once the next one would never come.
    private func passed(since n: Int) -> [Marks] { marks.dropFirst(n).filter(\.isPassed) }
    public var yearsInRank: Int { passed(since: promotedAt).count / Self.casesInYear }
    /// Months of service, two for each case passed.
    public var monthsServed: Int { passed(since: 0).count * 12 / Self.casesInYear }
    /// How many cases were on the record when enough were passed for the next board, unless an earlier board said no and set its own terms.
    private var dueAt: Int? {
        guard let next = rank.next, letters.last.map({ $0.isPromoted }) ?? true else { return nil }
        let n = Self.casesNeeded(for: next); var passed = 0
        for i in marks.indices.dropFirst(promotedAt) where marks[i].isPassed { passed += 1; if passed == n { return i + 1 } }
        return nil
    }
    /// Cases still to pass at the stations this version has. Each kind is passed once at each station, so the later boards wait for new stations.
    public var casesLeft: Int {
        struct Case: Hashable { let kind: CaseKind, at: Posting.ID? }
        let all = passed(since: 0), known = all.compactMap { m in m.kind.map { Case(kind: $0, at: m.posting) } }
        return max(0, Posting.all.reduce(0) { $0 + $1.cases.count } - Set(known).count - (all.count - known.count))
    }
    /// True when the next board needs more cases than there are. Said plainly, so that nobody goes looking for them.
    public var waitsForStations: Bool { sentBack.isEmpty && (casesToBoard ?? 0) > casesLeft }
    /// Cases left to pass until the next board, or nil at the highest rank. Zero only while one is meeting.
    public var casesToBoard: Int? {
        guard let next = rank.next else { return nil }
        if !sentBack.isEmpty { return sentBack.count }
        if let l = letters.last, !l.isPromoted, l.again != nil { return 0 }        // the letter said it would meet once these were passed
        return max(0, Self.casesNeeded(for: next) - passed(since: promotedAt).count)
    }

    /// The kinds of case a board sent back after a no, easiest first, until each is passed again. With every case played once, a no without
    /// these would leave no way to earn the next board.
    public var sentBack: [CaseKind] {
        guard let l = letters.last, !l.isPromoted, let again = l.again else { return [] }
        let done = Set(passed(since: l.atCase).compactMap(\.kind)); return again.filter { !done.contains($0) }
    }

    /// What failed tries weigh. Heather: "Board should take into account failed cases." GUESS for the numbers: the first failed try of a kind is free,
    /// for that is how anyone learns. Each later one of that kind counts one, and going wrong in the same part as in an earlier failed try counts one more.
    struct Failures { var tries: [CaseKind: Int] = [:], weight: [CaseKind: Int] = [:], repeated: [Skill] = []; var total: Int { weight.values.reduce(0, +) } }
    static let failuresAllowed = 3
    /// The failed tries since the last board. Each board starts afresh.
    var failures: Failures {
        var f = Failures(), wrong = Set<Skill>()
        for m in marks.dropFirst(max(promotedAt, letters.last?.atCase ?? 0)) where !m.isPassed {
            guard let k = m.kind else { continue }
            f.tries[k, default: 0] += 1; if f.tries[k]! > 1 { f.weight[k, default: 0] += 1 }
            if let w = m.weakest, !wrong.insert(w).inserted { f.weight[k, default: 0] += 1; if !f.repeated.contains(w) { f.repeated.append(w) } }
        }
        return f
    }

    /// The passed cases the next board will read: the latest year, and for the first board all of them.
    var underReview: [Marks] { passed(since: promotedAt).suffix(rank == .ensign ? max(Self.firstBoard, passed(since: promotedAt).count) : Self.casesInYear) }
    /// Share of the points earned in the latest year, for each skill that was tested. Until a case is passed it shows the latest tries.
    public var standing: [(skill: Skill, share: Double)] { standing(in: shown) }
    private var shown: [Marks] { let p = passed(since: 0); return !underReview.isEmpty ? underReview : Array((p.isEmpty ? marks : p).suffix(Self.casesInYear)) }
    private func standing(in year: [Marks]) -> [(skill: Skill, share: Double)] {
        Skill.allCases.compactMap { s in
            let of = year.reduce(0) { $0 + ($1.possible[s] ?? 0) }
            return of == 0 ? nil : (s, Double(year.reduce(0) { $0 + ($1.earned[s] ?? 0) }) / Double(of))
        }
    }
    public var average: Int? { let year = shown; return year.isEmpty ? nil : Int((Double(year.reduce(0) { $0 + $1.score }) / Double(year.count)).rounded()) }

    private func board(for next: Rank) -> BoardLetter {
        let skills = standing(in: underReview), avg = average ?? 0, f = failures
        // The passed cases are all good enough, so only the failed tries can turn someone down. Weak planning in a passed case is named in the letter.
        let isPromoted = f.total <= Self.failuresAllowed
        // The two that cost the most go back. Only cases of the station served at can come in again. If the trouble was all at an earlier one, the
        // weakest case passed here goes back instead, or the first case here if none was.
        let here = Posting.byID(posting).cases, costly = here.filter { f.weight[$0] != nil }.sorted { f.weight[$0]! > f.weight[$1]! }.prefix(2)
        let weakest = passed(since: promotedAt).filter { m in m.posting == posting && m.kind.map(here.contains) == true }.min { $0.score < $1.score }?.kind ?? here.first
        let again = isPromoted ? [] : costly.isEmpty ? [weakest].compactMap { $0 } : here.filter(costly.contains)
        let strong = skills.filter { $0.share >= 0.8 }.sorted { $0.share > $1.share }.prefix(2)
        let weak = Array(skills.filter { $0.share < Self.passPlanning }.sorted { $0.share < $1.share }.prefix(2))
        // The failed tries come first, for they weigh the most.
        var held = Posting.everyCase.filter { f.tries[$0] ?? 0 > 1 || f.tries[$0] != nil && again.contains($0) }.map { k in "You failed “\(k.title)” \(f.tries[k]! == 1 ? "once" : f.tries[k]! == 2 ? "twice" : "\(f.tries[k]!) times")." }
        if !isPromoted { for s in f.repeated.prefix(2) { held.append("The same part went wrong more than once. \(s.fault)") } }
        held += weak.map(\.skill.fault).filter { w in !held.contains { $0.hasSuffix(w) } }
        var advice = weak.map(\.skill.advice)
        if !isPromoted {
            for s in f.repeated.prefix(2) where !advice.contains(s.advice) { advice.append(s.advice) }
            advice.insert("Pass \(again.map { "“\($0.title)”" }.joined(separator: " and ")) again. \(again.count == 1 ? "It comes" : "They come") in as new calls, in another place and weather.", at: 0)
        }
        return BoardLetter(rank: next, isPromoted: isPromoted, atCase: marks.count, average: avg,
                           helped: strong.isEmpty && isPromoted ? ["Your decisions were steady all year."] : strong.map(\.skill.praise), heldBack: held, advice: advice, again: isPromoted ? nil : again)
    }

    // MARK: Postings

    /// You may move when a tour ends, after a promotion, or when every case at the station is passed, and may always stay. Not while a board waits for
    /// cases to be passed again, for they come in at this station.
    public func mayMove(isDone: Bool) -> Bool { sentBack.isEmpty && (isDone || marks.count > arrivedAt && (promotedAt > arrivedAt || passed(since: arrivedAt).count >= Self.tourYears * Self.casesInYear)) }
    public func status(of p: Posting) -> Posting.Status {
        p.id == posting ? .here : rank < p.rank ? .locked : p.isBuilt ? .open : .later
    }
    public mutating func move(to p: Posting, isDone: Bool = false) {
        guard mayMove(isDone: isDone), status(of: p) == .open else { return }
        posting = p.id; arrivedAt = marks.count
    }
}

/// Reviews made by hand, for pictures and tests.
extension Review { public static func sample(_ parts: [(skill: Skill, points: Int, outOf: Int)]) -> Review { Review(items: parts.map { .init(title: $0.skill.name, note: "", points: $0.points, outOf: $0.outOf) }) } }

// MARK: Reading what an earlier or later version saved

/// Heather: "Make updates not clear progress." A part that is new, missing or changed keeps its usual value, so it never costs the
/// player the rest. Rank and cases have no usual value: without them the whole record fails, and the app sets the file aside.
extension KeyedDecodingContainer {
    func either<T: Decodable>(_ k: Key, _ usual: T) -> T { (try? decodeIfPresent(T.self, forKey: k)) ?? usual }
    /// The items of a list that can be read.
    func each<T: Decodable>(_ t: T.Type, _ k: Key) -> [T] { either(k, [Readable<T>]()).compactMap(\.value) }
}
private struct Readable<T: Decodable>: Decodable { let value: T?; init(from d: Decoder) { value = try? T(from: d) } }

extension Marks {
    private enum CodingKeys: String, CodingKey { case score, earned, possible, posting, kind }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); score = try c.decode(Int.self, forKey: .score)
        // Without both, the case still counts, but with no detail.
        let e = c.either(.earned, [Skill: Int]()), p = c.either(.possible, [Skill: Int]()), whole = !e.isEmpty && !p.isEmpty
        earned = whole ? e : [:]; possible = whole ? p : [:]; posting = c.either(.posting, nil); kind = c.either(.kind, nil)
    }
}
extension ServiceRecord {
    private enum CodingKeys: String, CodingKey { case rank, marks, promotedAt, arrivedAt, posting, letters }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); self.init()
        rank = try c.decode(Rank.self, forKey: .rank); marks = try c.decode([Marks].self, forKey: .marks)
        promotedAt = min(max(c.either(.promotedAt, 0), 0), marks.count); arrivedAt = min(max(c.either(.arrivedAt, 0), 0), marks.count)
        posting = c.either(.posting, .ludington); letters = c.each(BoardLetter.self, .letters)
    }
}
extension EventLog {
    // Not private: the type is in another file, and the compiler can stop on keys it cannot reach from there.
    enum CodingKeys: String, CodingKey { case tries }
    public init(from d: Decoder) throws { self.init(); tries = try d.container(keyedBy: CodingKeys.self).decode([Try].self, forKey: .tries) }
}
extension EventLog.Try {
    enum CodingKeys: String, CodingKey { case week, score, isInTime, isSent }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); self.init(week: try c.decode(Int.self, forKey: .week))
        score = c.either(.score, nil); isInTime = c.either(.isInTime, false); isSent = c.either(.isSent, false)
    }
}
