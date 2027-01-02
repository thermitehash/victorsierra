import Foundation
import StationCore

/// Writes practice runs of one kind of case as text, to compare before and after a change to the rules: simcase practice kind:truck@littlecreek 4
/// Every call with its time, every order offered with its note whenever that changes, the order times, the outcome and the review.
func practice(_ k: CaseKind, _ coast: Coast.ID, seeds: Int) {
    // The weekly events bring their own weather, without which some can't be made.
    let weeks = coast == .marquette ? (0..<400).filter { WeeklyEvent.on(week: $0).kind == k } : []
    func make(_ i: UInt64) -> Game { coast == .marquette ? WeeklyEvent.on(week: weeks[Int(i)]).game() : Game(seed: i, edition: .phone, isFirst: false, kind: k, coast: coast) }
    for i in 0..<UInt64(min(seeds, coast == .marquette ? weeks.count : seeds)) {
        for (name, without) in [("all", []), ("noboat", [Order.launch]), ("noaircraft", [.helicopter, .broadcast])] {
            let g = make(i); let log = PracticeLog(g, "\(k.rawValue)@\(coast.rawValue) seed \(i) \(name)")
            _ = AutoPlay.run(g, without: without) { log.note($0) }
            log.close(g)
        }
        let g = make(i); let log = PracticeLog(g, "\(k.rawValue)@\(coast.rawValue) seed \(i) wild")
        playWildly(g, i) { log.note($0) }
        log.close(g)
    }
}

final class PracticeLog {
    private var said = 0, offered = ""
    init(_ g: Game, _ title: String) { print("#", title); note(g) }
    func note(_ g: Game) {
        for m in g.state.messages.dropFirst(said) { print(Int(m.time - g.state.opened), m.speaker.rawValue, m.line, "|", m.text) }
        said = g.state.messages.count
        let now = g.orders.map { o in let a = g.available(o); return "  \(o.rawValue)\(a.allowed ? "" : " off") | \(g.title(of: o)) | \(a.note)" }.joined(separator: "\n")
        if now != offered { offered = now; print("orders", Int(g.clock - g.state.opened)); print(now) }
    }
    func close(_ g: Game) {
        note(g); print("outcome", g.state.outcome?.rawValue ?? "open", Int(g.clock - g.state.opened), "boat", g.state.boat.position.x.rounded(), g.state.boat.position.y.rounded())
        let saved = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(g.state))) as? [String: Any], when = (saved?["log"] as? [String: Any])?["when"] as? [String: Double] ?? [:]
        for (k, v) in when.sorted(by: { $0.key < $1.key }) { print("when", k, Int(v - g.state.opened)) }
        if let r = g.review() { print("score", r.score); for x in r.items { print("item", x.points, "/", x.outOf, x.title, "|", x.note) } }
    }
}
