import Foundation

/// How well the player knows one kind of case, shown on the station screen in place of a score. Heather, December 31: "Instead of score maybe
/// divide scores into four groups mastery grading wise", and "Come up with level names that fit coast guard learning."
///
/// The names are real boat crew roles, each harder to earn than the last, and Heather approved them. The cutoffs are the ones the review already
/// uses for its words, so passing a case is where a coxswain begins. Sources are in docs/SOURCES.md.
public enum Mastery: Int, CaseIterable, Comparable, Sendable {
    case trainee, crew, coxswain, surfman
    public static func < (a: Mastery, b: Mastery) -> Bool { a.rawValue < b.rawValue }

    public init(score: Int) { self = score >= Review.soundest ? .surfman : score >= Review.soundEnough ? .coxswain : score >= Review.someSound ? .crew : .trainee }
    /// From every try at a kind of case, oldest first. Nil until there is one. A kind that was passed never shows less than a coxswain,
    /// because passing takes one good try and stays passed.
    public init?(tries: [Int], isPassed: Bool) {
        guard let m = Self.mark(tries) else { return nil }
        self = max(Mastery(score: m), isPassed ? .coxswain : .trainee)
    }
    public var name: String { switch self { case .trainee: "Trainee"; case .crew: "Crew member"; case .coxswain: "Coxswain"; case .surfman: "Surfman" } }
    /// From 1 to 4.
    public var step: Int { rawValue + 1 }

    /// A decaying average: the newest try counts for 65% and the result so far for 35%.
    static let newest = 0.65
    static func mark(_ tries: [Int]) -> Int? {
        guard let first = tries.first else { return nil }
        var m = Double(first)
        for t in tries.dropFirst() { m = newest * Double(t) + (1 - newest) * m }
        return Int(m.rounded())
    }
}

/// A finished practice case. It counts toward the level on the station screen and toward nothing else: no rank, record or leaderboard.
public struct Drill: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID, kind: CaseKind, coast: Coast.ID, score: Int
    /// How many plays of this kind were on the record before it, which puts the tries in order.
    public let after: Int
    public init(kind: CaseKind, coast: Coast.ID, score: Int, after: Int) { id = UUID(); self.kind = kind; self.coast = coast; self.score = score; self.after = after }

    /// Every try at one kind, oldest first.
    static func tries(record: [Int], drills: [Drill]) -> [Int] {
        var all: [Int] = []
        for i in 0...record.count {
            for d in drills where min(d.after, record.count) == i { all.append(d.score) }
            if i < record.count { all.append(record[i]) }
        }
        return all
    }
}
