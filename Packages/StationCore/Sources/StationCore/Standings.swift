import Foundation

/// What the game-wide leaderboards count. Everything is worked out again from the saved record, so there is nothing else to save or lose.
///
/// Rule 14: these read scores, which grade decisions. Nothing here looks at who lived. Practice and test plays are never on the record.
/// A single best score isn't one of them, because it would fill up with ties at 100.
public enum Standings {
    /// The best passing try of each kind of case, in the order the kinds were first passed. Failing often must not add up to anything.
    /// `value` is what a board counts of a case, and nil when an older version didn't keep it.
    public static func passes(_ cases: [(kind: CaseKind?, score: Int, value: Int?)]) -> [Int?] { passes(by: cases.map { (kind: $0.kind ?? .kayak, score: $0.score, value: $0.value) }) }
    /// The same for anything that tells cases apart, for one kind can come at two stations.
    public static func passes<K: Hashable>(by cases: [(kind: K, score: Int, value: Int?)]) -> [Int?] {
        var order: [K] = [], best: [K: Int] = [:]
        for c in cases where c.score >= ServiceRecord.passScore { let k = c.kind; if !order.contains(k) { order.append(k) }; if let v = c.value { best[k] = max(best[k] ?? 0, v) } }
        return order.map { best[$0] }
    }
    /// Rank comes first, then the scores added up. 200,512 is the second rank and 512 points.
    public static func career(rank: Rank, scores: [Int]) -> Int? { scores.isEmpty ? nil : (rank.rawValue + 1) * 100_000 + min(scores.reduce(0, +), 99_999) }
    /// The best six cases one after another, a year of service. A case with no value breaks the row.
    public static func bestYear(_ values: [Int?]) -> Int? {
        let n = ServiceRecord.casesInYear; guard values.count >= n else { return nil }
        return (0...values.count - n).compactMap { i in let six = values[i..<i + n].compactMap { $0 }; return six.count == n ? six.reduce(0, +) : nil }.max()
    }
    /// Points off for each boat, aircraft or team sent. GUESS, checked by `StandingsTests`: small enough that leaving out help a case needs
    /// always costs more in the review than it saves here.
    public static let perAsset = 2
    /// One case for the board that rewards a high score with few assets.
    public static func lean(score: Int, sent: Int) -> Int { max(0, score - perAsset * sent) }
}
extension EventLog {
    /// The scores of a year's weekly events, added up. Only the one play counts, finished while its week was open.
    public func season(_ y: Int) -> Int? { let s = tries.filter { $0.isInTime && Self.year(ofWeek: $0.week) == y }.compactMap(\.score); return s.isEmpty ? nil : s.reduce(0, +) }
}
extension Game {
    /// How many different boats, aircraft and teams were sent. Asking a question or sending a broadcast isn't one, and neither is an ambulance.
    public var assetsSent: Int { [state.log.launched != nil, state.patrol != nil, state.harborOne != nil, state.story?.deputiesAt != nil].filter { $0 }.count + Set((assets.map(\.kind) + neighbors.filter(\.wasSent).map(\.home.kind)).map(\.rawValue)).count }
}
