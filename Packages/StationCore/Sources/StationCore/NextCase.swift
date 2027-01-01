import Foundation

/// Which call comes in next. The player never picks. Each kind is played until it is passed, the easiest first, and then never again.
/// Heather, December 29: "Player shouldn't be able to pick a case. Should be gradually increasing in complexity."
/// Heather, December 30: "Should only play once. But have to replay if you fail until you pass sorted by difficulty"
public enum NextCase {
    /// Passing means mostly sound decisions. It never looks at how the case turned out.
    public static func isPassed(_ score: Int) -> Bool { score >= ServiceRecord.passScore }

    /// The easiest kind that isn't passed yet, or nil when all of them are. A kind passed in any earlier build stays passed.
    /// A promotion board that said no names the kinds it wants to see again, and those come first (Heather: "Board should take into
    /// account failed cases").
    public static func kind(past: [(kind: CaseKind, score: Int)], sentBack: [CaseKind] = [], at coast: Coast.ID = .ludington) -> CaseKind? {
        sentBack.first { CaseKind.all(at: coast).contains($0) } ?? CaseKind.all(at: coast).first { k in !past.contains { $0.kind == k && isPassed($0.score) } }
    }

    /// How rough the first hours are: wind, waves, the dark and how far a lookout sees. GUESS for the weights.
    static func roughness(_ s: GameState) -> Double {
        let w = s.weather, t = s.opened + 2 * 3600
        return w.windKnots(t) / 25 + w.seasFeet(t) / 6 + (w.isDark(t) ? 0.5 : 0) + (10 - min(w.visibilityNM, 10)) / 20
    }

    /// The next call, or nil when every kind is passed. A kind that comes in again has another place, time and weather, so an answer
    /// can't be learned by heart. `past` holds the kind and score of every case finished at this station, oldest first. Only Ludington opens with
    /// the first case that teaches the game.
    public static func game(past: [(kind: CaseKind, score: Int)], sentBack: [CaseKind] = [], at coast: Coast.ID = .ludington, edition: Edition, seed: UInt64) -> Game? {
        if past.isEmpty, coast == .ludington { return Game(seed: 0, edition: edition, isFirst: true) }
        guard let k = kind(past: past, sentBack: sentBack, at: coast) else { return nil }
        var r = SeededRandom(seed: seed); return draw(k, passed: Set(past.filter { isPassed($0.score) }.map(\.kind)).count, at: coast, edition: edition, &r)
    }
    /// A kind to play again for practice, once everything at the station is passed. Like any case that comes in again, it has another place, time
    /// and weather. Heather: "Once all cases passed allow click any to replay."
    public static func replay(_ k: CaseKind, at coast: Coast.ID, edition: Edition, seed: UInt64) -> Game {
        var r = SeededRandom(seed: seed); return draw(k, passed: CaseKind.all(at: coast).count, at: coast, edition: edition, &r)
    }
    /// Three are drawn. The first kinds get the gentlest weather of them and the last ones the roughest.
    static func draw(_ k: CaseKind, passed: Int, at coast: Coast.ID = .ludington, edition: Edition, _ r: inout SeededRandom) -> Game {
        let drawn = (0..<3).map { _ in Game(seed: UInt64(r.uniform(1, Double(UInt32.max))), edition: edition, kind: k, coast: coast) }.sorted { roughness($0.state) < roughness($1.state) }
        return drawn[passed < 2 ? 0 : passed < 4 ? 1 : 2]
    }
}

/// One of a station's cases on the screen between them. Heather, December 31: "Have station screen showing progress. Case scores. Type of case once
/// run. Otherwise mystery." So a kind that was never played is only a number here, and nothing about it can be asked for.
public struct StationCase: Equatable, Sendable, Identifiable {
    /// Its place in the station's list, from 1.
    public let number: Int
    public var id: Int { number }
    /// Nil until it has been played.
    public let kind: CaseKind?
    /// The best score, and how often it was played for the record.
    public let best: Int?, tries: Int
    /// What the screen shows in place of a score. Practice counts here too.
    public let mastery: Mastery?
    /// A promotion board asked to see it again.
    public let isSentBack: Bool
    public var isPassed: Bool { best.map(NextCase.isPassed) ?? false }

    public static func all(past: [(kind: CaseKind, score: Int)], sentBack: [CaseKind] = [], drills: [Drill] = [], at coast: Coast.ID = .ludington) -> [StationCase] {
        CaseKind.all(at: coast).enumerated().map { i, k in
            let scores = past.filter { $0.kind == k }.map(\.score)
            let mastery = scores.max().flatMap { Mastery(tries: Drill.tries(record: scores, drills: drills.filter { $0.kind == k && $0.coast == coast }), isPassed: NextCase.isPassed($0)) }
            return StationCase(number: i + 1, kind: scores.isEmpty ? nil : k, best: scores.max(), tries: scores.count, mastery: mastery, isSentBack: !scores.isEmpty && sentBack.contains(k))
        }
    }
}
