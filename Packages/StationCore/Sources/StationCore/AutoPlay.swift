import Foundation

/// A player who follows the station's advice. Used by tests and the balance tool.
public enum AutoPlay {
    public struct Result: Sendable { public let outcome: Outcome, minutes: Double, plans: Int, searched: Double, score: Int, firstChance: Double }
    /// `each` runs after every minute of game time. `without` leaves some orders out, to see what they are worth.
    public static func run(_ g: Game, maxHours: Double = 30, aircraft: Bool = true, without: [Order] = [], each: (Game) -> Void = { _ in }) -> Result {
        if g.state.kind != nil { return story(g, maxHours: maxHours, without: without, each: each) }
        g.reply(0)
        for o in [Order.launch, .broadcast, .county] + (aircraft ? [.helicopter] : []) where !without.contains(o) { g.perform(o) }
        while !g.isClosed, g.clock < g.state.opened + maxHours * 3600 {
            g.advance(60); each(g)
            if g.state.prompt != nil { g.reply(0) }
            g.perform(.locate)
            if g.state.boat.phase == .moored, !without.contains(.launch) { g.perform(.launch) }
            let w = g.survivalWindow
            if g.searched > 0.9 && w.hoursInWater.lowerBound > w.survival.lowerBound || w.hoursInWater.lowerBound > w.survival.upperBound * 1.1 || g.clock > g.state.opened + 14 * 3600 { g.perform(.suspend); continue }
            if g.state.boat.phase == .standingBy, g.state.plan == nil { if let s = g.suggestion() { g.order(s.plan) } else { g.perform(.recall) } }
        }
        return Result(outcome: g.state.outcome ?? .suspended, minutes: (g.clock - g.state.opened) / 60, plans: g.state.log.plans.count, searched: g.searched, score: g.review()?.score ?? 0, firstChance: g.state.log.plans.first?.chance ?? 0)
    }
    /// Sound play in the newer kinds of case: every question, every useful order, then the station's own search plans.
    private static func story(_ g: Game, maxHours: Double, without: [Order], each: (Game) -> Void) -> Result {
        func answer() { if g.state.prompt != nil { g.reply(g.soundReply) } }
        answer()
        while !g.isClosed, g.clock < g.state.opened + maxHours * 3600 {
            let first: [Order] = switch g.state.kind! {
            case .disabled: [.assist, .towboat, .sheriffTow, .launch]
            case .breakwater: [.launch, .deputies, .harborOne, .patrol, .broadcast]
            case .sinking: [.launch, .helicopter, .broadcast]
            case .overdue: [.harborOffice, .county, .phoneCompany, .broadcast]
            case _ where g.isBay: g.bayFirst
            case .tug: [.surgeon] + (g.more.advice == true ? [.helicopter] : g.more.advice == false ? [.ambulances] : []) + (g.more.advice != nil && g.more.course == nil ? [.meet] : [])
            case .pier: [.launch, .broadcast, .deputies, .manifest]
            case .floatie: [.launch, .helicopter, .lookout, .patrol, .harborOne, .broadcast]
            case .fire: g.wreck == nil ? [.launch, .broadcast, .fireBoat, .ambulances] : [.fireBoat, .warn, .towboat, .sheriffTow]
            case .hoax: [.launch, .replay, .broadcast, .county, .deputies, .helicopter]
            case .overboard: [.launch, .retrace, .helicopter, .broadcast]
            default: [.helicopter, .iceTeam, .airboat, .ambulances]
            }
            for o in first where !without.contains(o) && (g.state.prompt == nil || o == .launch && g.state.kind != .disabled) { if o == .patrol ? g.state.patrol == nil : o == .harborOne ? g.state.harborOne == nil : true { g.perform(o) } }
            if g.state.kind == .overdue, g.clock > g.state.opened + 30 * 60 { if !g.assets.contains(where: { $0.kind == .helicopter }) { g.perform(.helicopter) }; g.perform(.launch) }
            g.advance(30); each(g); answer()
            if g.state.prompt == nil, !g.isClosed { g.perform(.callBack); answer() }
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, g.available(.search).allowed, g.state.kind != .disabled {
                if let s = g.suggestion() { g.order(s.plan) } else { g.perform(.recall) }
            }
            if g.searched > 0.92 && g.clock > g.state.opened + 5 * 3600 || g.clock > g.state.opened + 14 * 3600 { g.perform(.suspend) }
        }
        return Result(outcome: g.state.outcome ?? .suspended, minutes: (g.clock - g.state.opened) / 60, plans: g.state.log.plans.count, searched: g.searched, score: g.review()?.score ?? 0, firstChance: g.state.log.plans.first?.chance ?? 0)
    }
}
