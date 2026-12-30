import Foundation

/// Which call comes in next. The player never picks. Calls start simple and slowly get harder.
/// Heather, December 29: "Player shouldn't be able to pick a case. Should be gradually increasing in complexity."
public enum NextCase {
    /// How far along the player has to be before each kind can come in. GUESS, for pace: the first three kinds come one after
    /// another, then there is a familiar one between each new one.
    static func opens(_ k: CaseKind) -> Int { switch k { case .kayak: 0; case .disabled: 1; case .breakwater: 2; case .sinking: 3; case .overdue: 5; case .ice: 7 } }

    /// How far along the player is: one step for each case with mostly sound decisions, half a step for any other.
    /// It counts decisions and never how a case turned out.
    public static func steps(scores: [Int]) -> Int { scores.reduce(0) { $0 + ($1 >= Review.soundEnough ? 2 : 1) } / 2 }

    /// The easiest kind that is open and hasn't come in yet. After that any open one, the harder ones more often and never the same twice running.
    static func kind(steps: Int, played: [CaseKind], _ r: inout SeededRandom) -> CaseKind {
        let open = CaseKind.allCases.filter { opens($0) <= steps }
        if let new = open.first(where: { !played.contains($0) }) { return new }
        let others = open.filter { $0 != played.last }, bag = (others.isEmpty ? open : others).flatMap { k in Array(repeating: k, count: CaseKind.allCases.firstIndex(of: k)! + 1) }
        return r.pick(bag)
    }

    /// How rough the first hours are: wind, waves, the dark and how far a lookout sees. GUESS for the weights.
    static func roughness(_ s: GameState) -> Double {
        let w = s.weather, t = s.opened + 2 * 3600
        return w.windKnots(t) / 25 + w.seasFeet(t) / 6 + (w.isDark(t) ? 0.5 : 0) + (10 - min(w.visibilityNM, 10)) / 20
    }

    /// The next call. `past` holds the kind and score of every finished case, oldest first.
    public static func game(past: [(kind: CaseKind, score: Int)], edition: Edition, seed: UInt64) -> Game {
        if past.isEmpty { return Game(seed: 0, edition: edition, isFirst: true) }
        var r = SeededRandom(seed: seed)
        let steps = steps(scores: past.map(\.score))
        return draw(kind(steps: steps, played: past.map(\.kind), &r), steps: steps, edition: edition, &r)
    }
    /// Three are drawn: a newer player gets the gentlest weather of them, a seasoned one the roughest.
    static func draw(_ k: CaseKind, steps: Int, edition: Edition, _ r: inout SeededRandom) -> Game {
        let drawn = (0..<3).map { _ in Game(seed: UInt64(r.uniform(1, Double(UInt32.max))), edition: edition, kind: k) }.sorted { roughness($0.state) < roughness($1.state) }
        return drawn[steps < 3 ? 0 : steps < 8 ? 1 : 2]
    }
}
