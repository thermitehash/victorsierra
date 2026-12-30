import Foundation

/// How the player's decisions are graded. Luck is left out: nothing here looks at whether the person was found alive.
public struct Review: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public let title: String, note: String, points: Int, outOf: Int
        /// What a promotion board counts it as. It follows from the title, so reports saved by any build have one.
        public var skill: Skill { Skill.measured[title] ?? .response }
    }
    public struct Account: Codable, Equatable, Sendable { public let who: String, what: String }
    public let items: [Item]
    /// What became of every boat, raft and aircraft. Added in build 11.
    public var accounts: [Account]?
    public var score: Int { items.reduce(0) { $0 + $1.points } }
    /// The least that counts as mostly sound decisions.
    static let soundEnough = 65
    public var summary: String { Self.summary(score) }
    /// For a station's own case: whether it is passed, and if not, what to work on first.
    public var verdict: String {
        if NextCase.isPassed(score) { return "Passed. A harder case comes next." }
        let weak = items.filter { $0.outOf > 0 && $0.points < $0.outOf }.sorted { Double($0.outOf - $0.points) > Double($1.outOf - $1.points) }.prefix(2).map { $0.title.prefix(1).lowercased() + $0.title.dropFirst() }
        return "Not passed yet. This kind of case will come in again, in another place." + (weak.isEmpty ? "" : " Work on: \(weak.joined(separator: "; ")).")
    }
    public static func summary(_ score: Int) -> String { score >= 85 ? "Sound decisions" : score >= soundEnough ? "Mostly sound decisions" : score >= 40 ? "Some decisions to rethink" : "Decisions to rethink" }
}

extension Game {
    func gradedReview() -> Review? {
        if state.story != nil { return storyReview() }
        guard isClosed, let end = state.closed, state.outcome != nil else { return nil }
        let l = state.log, start = state.opened; var g = Grading(state)
        func minutes(_ t: Double?) -> Double? { t.map { ($0 - start) / 60 } }
        let m = minutes(l.launched), length = (end - start) / 60
        if m != nil || length > 6 {
            g.add("Getting the boat out", m.map { ($0 < 1 ? "You launched right away." : "You launched after \(Int($0.rounded())) minute\(Int($0.rounded()) == 1 ? "" : "s").") + ($0 > 2.5 ? " An empty kayak is reason enough to send the boat first and ask questions while the crew gets ready." : "") } ?? "You never launched the boat.", g.fade(m, 2, 20, 20), 20)
        }
        // Something there was no time for is left out.
        let asks = ([("the kayak check", l.kayakChecked), ("County", l.county), ("the broadcast", l.broadcast)] + (state.edition == .kayak || Coast.now.id != .ludington ? [] : [("a helicopter", l.helo)])).filter { $0.1 != nil || length > 25 }
        if !asks.isEmpty {
            let missed = asks.filter { $0.1 == nil }.map(\.0), late = asks.filter { (minutes($0.1) ?? 0) > 8 }
            var note = missed.isEmpty ? "You used the finders, County\(asks.count > 3 ? ", the broadcast and the aircraft" : " and the broadcast") to narrow it down." : "You didn't use \(missed.joined(separator: " or ")). Each one can shrink the search area."
            if let x = late.max(by: { $0.1! < $1.1! }) { note += " You asked for \(x.0) only after \(Int(minutes(x.1)!.rounded())) minutes. The area grows the whole time." }
            g.add("Finding out more", note, asks.reduce(0) { $0 + g.fade(minutes($1.1), 5, 45, 6) }, 6 * asks.count)
        }
        let aloft = handing()
        if let aloft { g.add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
        let plans = aloft == nil ? 36 : 28
        if l.plans.isEmpty { if l.launched != nil, length > 45 { g.add("Search plans", "You never sent a search plan.", 0, plans) } }
        else { g.plans(plans, " \(l.plans.count == 1 ? "It" : "They") had a \(l.plans.prefix(4).map { "\(Int(($0.chance * 100).rounded()))%" }.joined(separator: ", ")) chance of finding someone in the water.") }
        if l.launched != nil { g.add("Keeping the search moving", l.idle < 300 ? "The boat was rarely left waiting." : "The boat waited \(Int(l.idle / 60)) minutes for orders. Have the next plan ready before it finishes.", g.fade(l.idle / 60, 3, 35, 10), 10) }
        g.informed(8); g.watch(12)
        if let s = l.suspended {
            let pastWindow = s.hoursInWater > s.windowHours, thorough = s.unseen < 0.25
            let pts = pastWindow && thorough ? 10 : pastWindow || thorough ? 6 : 0
            g.add("Knowing when to stop", "You stopped with \(Int(((1 - s.unseen) * 100).rounded()))% of the likely water searched, \(pastWindow ? "after" : "before") the published survival window closed." + (pts == 0 ? " There was still reason to keep looking." : ""), pts, 10)
        } else if let h = state.handover {
            // Only the choices count, never how the person was.
            let idle = max(0, ((h.ordered ?? (h.boat == 0 ? h.found + 360 : h.found)) - h.found) / 60), stood = max(0, ((h.ambulance ?? 0) - (h.moored ?? 1e12)) / 60)
            let wait = h.asked.map { ($0 - h.found) / 60 }, late = max(0, ((h.picked ?? 0) - (h.best ?? 0)) / 60)
            let where_ = h.landing.map(\.name) ?? ""
            g.add("Meeting the ambulance", wait == nil ? "You never called County, so the crew called for an ambulance from the dock." : "You called County \(Int(wait!.rounded())) minutes after they were aboard. " + (late < 3 ? "\(where_) was the quickest place to meet." : "Another harbor would have been about \(Int(late.rounded())) minutes quicker than \(where_).") + (stood > 1 ? " The boat stood at the dock for \(Int(stood.rounded())) minutes waiting for it." : "") + (idle > 4 ? " The crew waited \(Int(idle.rounded())) minutes to hear where to bring them." : ""),
                               wait == nil ? 0 : g.fade(max(wait!, idle), 2, 15, 5) + g.fade(max(late, stood), 2, 15, 5), 10)
        }
        if g.items.isEmpty { g.add("Getting the boat out", "It was over before there was anything to decide.", 10, 10) }
        return g.review()
    }
}
