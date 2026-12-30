import Foundation

/// How the player's decisions are graded. Luck is left out: nothing here looks at whether the person was found alive.
public struct Review: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable { public let title: String, note: String, points: Int, outOf: Int }
    public struct Account: Codable, Equatable, Sendable { public let who: String, what: String }
    public let items: [Item]
    /// What became of every boat, raft and aircraft. Added in build 11.
    public var accounts: [Account]?
    public var score: Int { items.reduce(0) { $0 + $1.points } }
    /// The least that counts as mostly sound decisions.
    static let soundEnough = 65
    public var summary: String { Self.summary(score) }
    public static func summary(_ score: Int) -> String { score >= 85 ? "Sound decisions" : score >= soundEnough ? "Mostly sound decisions" : score >= 40 ? "Some decisions to rethink" : "Decisions to rethink" }
}

extension Game {
    func gradedReview() -> Review? {
        if state.story != nil { return storyReview() }
        guard isClosed, let end = state.closed, let outcome = state.outcome else { return nil }
        let l = state.log, start = state.opened
        func minutes(_ t: Double?) -> Double? { t.map { ($0 - start) / 60 } }
        func fade(_ m: Double?, _ full: Double, _ none: Double, _ out: Int) -> Int { guard let m else { return 0 }; return Int((Double(out) * min(max(1 - (m - full) / (none - full), 0), 1)).rounded()) }
        var items: [Review.Item] = []
        let m = minutes(l.launched)
        items.append(.init(title: "Getting the boat out", note: m.map { $0 < 1 ? "You launched right away." : "You launched after \(Int($0.rounded())) minute\(Int($0.rounded()) == 1 ? "" : "s")." } ?? "You never launched the boat.", points: fade(m, 5, 30, 20), outOf: 20))
        let short = (end - start) / 60 < 25
        let asks: [(String, Double?)] = [("the kayak check", l.kayakChecked), ("County", l.county), ("the broadcast", l.broadcast)] + (state.edition == .kayak ? [] : [("a helicopter", l.helo)]), each = 24 / asks.count
        let missed = asks.filter { $0.1 == nil }.map(\.0)
        items.append(.init(title: "Finding out more", note: missed.isEmpty ? "You used the finders, County, the broadcast and the aircraft to narrow it down." : "You didn't use \(missed.joined(separator: " or ")). Each one can shrink the search area.",
                           points: asks.reduce(0) { $0 + (short && $1.1 == nil ? each * 3 / 4 : fade(minutes($1.1), 12, 60, each)) }, outOf: 24))
        let ratio = l.plans.isEmpty ? 0 : l.plans.reduce(0) { $0 + min(1, $1.best > 0.001 ? $1.chance / $1.best : 1) } / Double(l.plans.count)
        let aloft = handing(), whole = aloft == nil ? 36 : 28
        if let aloft { items.append(aloft) }
        let early = l.plans.isEmpty && (outcome == .safeAshore || outcome == .neverLaunched)
        items.append(.init(title: "Search plans", note: early ? "The case closed before a search was needed." : l.plans.isEmpty ? "You never sent a search plan." : "\(l.plans.count) plan\(l.plans.count == 1 ? "" : "s"), on average \(Int((ratio * 100).rounded()))% as good as the best one available at the time. \(l.plans.count == 1 ? "It" : "They") had a \(l.plans.prefix(4).map { "\(Int(($0.chance * 100).rounded()))%" }.joined(separator: ", ")) chance of finding someone in the water." + (l.refusals > 0 ? " The crew turned down \(l.refusals)." : ""),
                           points: early ? whole : max(0, Int((Double(whole) * min(1, ratio / 0.9)).rounded()) - 3 * l.refusals), outOf: whole))
        items.append(.init(title: "Keeping the search moving", note: l.idle < 600 ? "The boat was rarely left waiting." : "The boat waited \(Int(l.idle / 60)) minutes for orders.", points: fade(l.idle / 60, 8, 60, 10), outOf: 10))
        if let s = l.suspended {
            let pastWindow = s.hoursInWater > s.windowHours, thorough = s.unseen < 0.25
            let pts = pastWindow && thorough ? 10 : pastWindow || thorough ? 6 : 0
            items.append(.init(title: "Knowing when to stop", note: "You stopped with \(Int(((1 - s.unseen) * 100).rounded()))% of the likely water searched, \(pastWindow ? "after" : "before") the published survival window closed." + (pts == 0 ? " There was still reason to keep looking." : ""), points: pts, outOf: 10))
        } else if let h = state.handover {
            // Only the choices count, never how the person was.
            let idle = max(0, ((h.ordered ?? (h.boat == 0 ? h.found + 360 : h.found)) - h.found) / 60), stood = max(0, ((h.ambulance ?? 0) - (h.moored ?? 1e12)) / 60)
            let wait = h.asked.map { ($0 - h.found) / 60 }, late = max(0, ((h.picked ?? 0) - (h.best ?? 0)) / 60)
            let where_ = h.landing.map(\.name) ?? ""
            items.append(.init(title: "Meeting the ambulance", note: wait == nil ? "You never called County, so the crew called for an ambulance from the dock." : "You called County \(Int(wait!.rounded())) minutes after they were aboard. " + (late < 3 ? "\(where_) was the quickest place to meet." : "Another harbor would have been about \(Int(late.rounded())) minutes quicker than \(where_).") + (stood > 1 ? " The boat stood at the dock for \(Int(stood.rounded())) minutes waiting for it." : "") + (idle > 4 ? " The crew waited \(Int(idle.rounded())) minutes to hear where to bring them." : ""),
                               points: wait == nil ? 0 : fade(max(wait!, idle), 4, 20, 5) + fade(max(late, stood), 3, 20, 5), outOf: 10))
        } else {
            items.append(.init(title: "Knowing when to stop", note: "You kept the case open until it was resolved.", points: 10, outOf: 10))
        }
        return Review(items: items)
    }
}
