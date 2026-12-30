import Foundation
import StationCore

/// How far apart good, ordinary and careless play score, in every kind of case. Usage: simcase spread [cases] [kind:name ...]
/// `wait` is how long an answer or an order takes, in seconds; `forgets` the share of orders never thought of; `wrong` the share of
/// questions answered with something other than the first choice; `off` how far a search plan is moved from the suggested one.
struct Habits { let name: String, wait: ClosedRange<Double>, forgets: Double, wrong: Double, off: Double, plans: Bool, acts: Bool }
let habits = [Habits(name: "best", wait: 5...15, forgets: 0, wrong: 0, off: 0, plans: true, acts: true), Habits(name: "good", wait: 30...90, forgets: 0.1, wrong: 0.12, off: 400, plans: true, acts: true),
              Habits(name: "average", wait: 90...300, forgets: 0.3, wrong: 0.35, off: 1200, plans: true, acts: true), Habits(name: "careless", wait: 400...1200, forgets: 0.6, wrong: 0.6, off: 3500, plans: true, acts: true),
              Habits(name: "nothing", wait: 1e9...1e9, forgets: 1, wrong: 0, off: 0, plans: false, acts: false)]

/// How the searches that were given up stood, printed under each row.
nonisolated(unsafe) var stops: [String] = []
func playthrough(_ g: Game, _ h: Habits, seed: UInt64) -> Review? {
    var r = SeededRandom(seed: seed &* 977 &+ 5), planAt: Double?, answerAt: Double?, asked: Int?
    let first: [Order] = switch g.state.kind {
    case nil: [.launch, .broadcast, .county, .helicopter, .locate]
    case .disabled: [.callBack, .forecast, .assist, .towboat, .sheriffTow, .launch]
    case .breakwater: [.launch, .deputies, .callBack, .harborOne, .patrol, .broadcast]
    case .sinking: [.launch, .helicopter, .broadcast]
    case .overdue: [.harborOffice, .county, .phoneCompany, .broadcast, .helicopter, .launch, .callBack]
    case .tug: [.callBack, .surgeon, .helicopter, .forecast, .meet, .ambulances]
    case .pier: [.launch, .callBack, .broadcast, .deputies, .manifest]
    case .floatie: [.launch, .callBack, .helicopter, .lookout, .patrol, .harborOne, .broadcast]
    case .fire: [.callBack, .broadcast, .launch, .fireBoat, .ambulances]
    case .hoax: [.launch, .replay, .broadcast, .county, .deputies, .helicopter]
    case .overboard: [.callBack, .retrace, .launch, .helicopter, .broadcast]
    default: [.helicopter, .callBack, .iceTeam, .airboat, .ambulances]
    }
    let useful = first + [.updateHelo]
    var due: [Order: Double] = [:], at = g.clock
    for o in useful { at += r.uniform(h.wait.lowerBound, h.wait.upperBound) * 0.6; due[o] = r.chance(h.forgets) ? .infinity : at }
    let end = g.clock + 16 * 3600
    while !g.isClosed, g.clock < end {
        if h.acts {
            if let p = g.state.prompt {
                if asked != p.messageID { asked = p.messageID; answerAt = g.clock + r.uniform(h.wait.lowerBound, h.wait.upperBound) }
                if g.clock >= answerAt! { let c = p.replies.indices.filter { p.replies[$0].label != "Say again" }; let good = g.soundReply; g.reply(c.count > 1 && r.chance(h.wrong) ? r.pick(c.filter { $0 != good }) : good); asked = nil }
            } else {
                for o in useful where g.clock >= due[o]! && g.state.prompt == nil && g.available(o).allowed {
                    // Nobody sends boats or aircraft for a sailboat that may never have left, except the careless.
                    if g.state.kind == .overdue, [.launch, .helicopter].contains(o), !g.knowsTheySailed, h.wrong < 0.5, g.clock < g.state.opened + 5400 { continue }
                    if g.state.kind == .disabled, o == .launch, h.wrong < 0.2, g.clock < g.state.opened + 900 { continue }
                    g.perform(o); due[o] = o == .callBack || o == .updateHelo ? g.clock + max(20, r.uniform(h.wait.lowerBound, h.wait.upperBound)) : g.clock + 1500
                }
            }
            if g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed {
                if planAt == nil { planAt = g.clock + r.uniform(h.wait.lowerBound, h.wait.upperBound) }
                if g.clock >= planAt!, let s = g.suggestion() { var p = s.plan; p.center += Vec(r.gaussian(0, h.off), r.gaussian(0, h.off)); if !g.order(p) { _ = g.order(s.plan) }; planAt = nil }
            }
            let hours = (g.clock - g.state.opened) / 3600
            if g.available(.suspend).allowed, hours > 14 || g.searched > 0.85 && hours > 5 || h.wrong > 0.5 && hours > 3 { g.perform(.suspend) }
        }
        g.advance(10)
    }
    if !g.isClosed { g.perform(.suspend) }
    if let s = g.stopped { stops.append(String(format: "%.1fh/%.0f%% ashore/%.0f%% unseen/%.1fh in water of %.1f", s.hours, s.ashore * 100, s.unseen * 100, s.inWater, s.window)) }
    return g.review()
}

func spread(_ n: Int, _ kinds: [CaseKind]) {
    for k in kinds {
        for h in habits {
            var all: [Int] = [], parts: [String: (Int, Int)] = [:], order: [String] = []; stops = []
            for i in 1...n { if let v = playthrough(Game(seed: UInt64(i), edition: .phone, kind: k), h, seed: UInt64(i)) { all.append(v.score); for x in v.items { if parts[x.title] == nil { order.append(x.title) }; let o = parts[x.title] ?? (0, 0); parts[x.title] = (o.0 + x.points, o.1 + x.outOf) } } }
            all.sort(); guard !all.isEmpty else { continue }
            func at(_ q: Double) -> Int { all[min(all.count - 1, Int(Double(all.count) * q))] }
            print(k.rawValue.padding(toLength: 11, withPad: " ", startingAt: 0), h.name.padding(toLength: 9, withPad: " ", startingAt: 0), "low", at(0.1), "middle", at(0.5), "high", at(0.9), "100s", all.filter { $0 == 100 }.count, "of", all.count, "|", order.map { "\($0) \(parts[$0]!.0 * 100 / max(1, parts[$0]!.1))" }.joined(separator: ", "))
            if !stops.isEmpty { print("            given up", stops.count, "|", stops.prefix(12).joined(separator: ", ")) }
        }
    }
}
