import Foundation

/// A player who follows the station's advice. Used by tests and the balance tool.
public enum AutoPlay {
    public struct Result: Sendable { public let outcome: Outcome, minutes: Double, plans: Int, searched: Double, score: Int, firstChance: Double }
    /// `each` runs after every minute of game time.
    public static func run(_ g: Game, maxHours: Double = 30, each: (Game) -> Void = { _ in }) -> Result {
        g.reply(0)
        g.perform(.launch); g.perform(.broadcast); g.perform(.county)
        while !g.isClosed, g.clock < g.state.opened + maxHours * 3600 {
            g.advance(60); each(g)
            if g.state.prompt != nil { g.reply(0) }
            g.perform(.locate)
            if g.state.boat.phase == .moored { g.perform(.launch) }
            let w = g.survivalWindow
            if g.searched > 0.9 && w.hoursInWater.lowerBound > w.survival.lowerBound || w.hoursInWater.lowerBound > w.survival.upperBound * 1.1 || g.clock > g.state.opened + 14 * 3600 { g.perform(.suspend); continue }
            if g.state.boat.phase == .standingBy, g.state.plan == nil { if let s = g.suggestion() { g.order(s.plan) } else { g.perform(.recall) } }
        }
        return Result(outcome: g.state.outcome ?? .suspended, minutes: (g.clock - g.state.opened) / 60, plans: g.state.log.plans.count, searched: g.searched, score: g.review()?.score ?? 0, firstChance: g.state.log.plans.first?.chance ?? 0)
    }
}
