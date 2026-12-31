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
        sentBack.first ?? CaseKind.all(at: coast).first { k in !past.contains { $0.kind == k && isPassed($0.score) } }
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
    /// Three are drawn. The first kinds get the gentlest weather of them and the last ones the roughest.
    static func draw(_ k: CaseKind, passed: Int, at coast: Coast.ID = .ludington, edition: Edition, _ r: inout SeededRandom) -> Game {
        let drawn = (0..<3).map { _ in Game(seed: UInt64(r.uniform(1, Double(UInt32.max))), edition: edition, kind: k, coast: coast) }.sorted { roughness($0.state) < roughness($1.state) }
        return drawn[passed < 2 ? 0 : passed < 4 ? 1 : 2]
    }
}
