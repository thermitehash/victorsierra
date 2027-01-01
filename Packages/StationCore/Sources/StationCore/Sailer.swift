import Foundation

// The sailing vessel that may report something: Kestrel at Ludington, Halcyon at Marquette, Sandpiper at Little Creek. Through build 19
// she was a voice with no boat. Heather, playing build 19: "When halycon reports cushions and oil location of that vessel and sighting
// should show on map. Vessel and other normal traffic should probably already show."
// She is out in every case where she could call, whether or not she will, so seeing her tells the player nothing (rule 3).
// SOURCE, yachts on AIS: 33 CFR 164.46 doesn't ask them to send it. Many do. GUESSES: that she does, her speed, and how near she must be.

struct Sailer: Codable, Equatable { var position: Vec, heading: Double, home: Vec, goal: Vec? = nil, leg = 0, waited = 0 }

extension Tuning {
    static let sailerKnots = 6.0, sailerRoam = 2500.0...5000.0, sailerWaits = 30, sailerKayakWaits = 75
    /// How near she must be to see cushions, an empty kayak, a raft with a flare, and a swamped boat in the waves. GUESSES, in metres.
    static func sailerSees(_ tag: String) -> Double { switch tag { case "lcfHeard": 1400; case "hxGlint": 900; default: 200 } }
}

extension Game {
    private static let sailerCalls = ["skDebris", "lcvKayak", "lcfHeard", "hxGlint"]
    private var mayReport: Bool { [.kayak, .sinking, .hoax, .lynnhaven, .offshore].contains(state.kind ?? .kayak) }
    private func sails(_ a: Vec, _ b: Vec) -> Bool {
        let c = SeaChart.now
        return c.contains(b) && c.isClear(from: a, to: b, minDepth: 4) && Coast.now.trestle(from: a, to: b) == nil
    }
    private func near(_ c: Vec, _ name: String, _ range: ClosedRange<Double>, from: Vec? = nil) -> Vec? {
        for i in 0..<40 {
            let q = c + Vec.polar(r("\(name)Way\(i)").uniform(0, 360), r("\(name)Far\(i)").uniform(range.lowerBound, range.upperBound))
            if sails(from ?? c, q) { return q }
        }
        return nil
    }
    /// Where she is when the case opens. In the kayak case she has sailed on from where she passed the paddler.
    func putOutSailer() {
        guard mayReport, state.sailer == nil, !isClosed else { return }
        let onward = min(max(state.clock - state.truth.seenTime, 0) * Tuning.sailerKnots * Unit.knot, 9000)
        let c = state.story == nil ? state.truth.seenPoint : state.kind == .lynnhaven ? kayakWaters : kayak.position, range = state.story == nil ? onward * 0.6...max(onward, 1500) : Tuning.sailerRoam
        // Where the first place given is close to shore, she is out in deeper water.
        let centers = [c] + [1500.0, 3000, 4500].map { c + Vec(Coast.now.seaward * $0, 0) }
        for (i, m) in centers.enumerated() {
            guard let p = near(m, "sailer\(i)", range) else { continue }
            state.sailer = Sailer(position: p, heading: (r("sailerHeading").uniform(0, 360)), home: m); steerSailer(); if let g = state.sailer!.goal { state.sailer!.heading = p.bearing(to: g) }; return
        }
    }
    /// Where an empty kayak from the inlet would be by now, from the time he left and the wind and tide alone. The station could work out as much.
    private var kayakWaters: Vec {
        let k = kayak, p = k.position + Vec.polar(0, 2000), q = p + Drifter.expectedDrift(.toy, state.weather, k.time, state.clock, from: p)
        return SeaChart.now.contains(q) && SeaChart.now.isWater(q) ? q : p
    }
    /// She sails from place to place around the same waters.
    private func steerSailer() {
        guard let s = state.sailer else { return }
        state.sailer!.leg += 1
        state.sailer!.goal = near(s.home, "leg\(s.leg)", 500...Tuning.sailerRoam.upperBound, from: s.position)
    }
    /// What she is going to come upon, while the report is still ahead.
    private func sailerTarget(_ tag: String) -> Vec {
        let v = state.truth, t = state.clock
        return switch tag {
        case "skDebris": v.separation + Drifter.waterDrift(state.weather, v.separated, t, from: v.separation, extra: v.person.current)
        case "lcvKayak": v.separation + v.kayak.displacement(state.weather, v.separated, t, from: v.separation)
        case "hxGlint": place(of: .powerboat)
        default: v.position
        }
    }
    func moveSailer(_ dt: Double) {
        if state.sailer == nil { putOutSailer() }        // also for a case saved before build 20
        guard var s = state.sailer else { return }
        let speed = Tuning.sailerKnots * Unit.knot
        // Only as the time comes near does her way lead there.
        if let q = state.queue.filter({ Self.sailerCalls.contains($0.tag ?? "") }).min(by: { $0.time < $1.time }) {
            let p = sailerTarget(q.tag!), far = s.position.distance(to: p), sees = Tuning.sailerSees(q.tag!)
            if far > sees * 0.8, (far - sees * 0.8) / speed + 180 > q.time - state.clock, let way = Router.route(from: s.position, to: p) { s.goal = way.first } else if far <= sees * 0.8 { s.goal = s.position + Vec.polar(s.heading, 500) }
        }
        if s.goal == nil || s.position.distance(to: s.goal!) < 120 { state.sailer = s; steerSailer(); s = state.sailer! }
        guard let goal = s.goal else { return }
        s.heading = normalizedDegrees(s.heading + min(max(angleDifference(s.position.bearing(to: goal), s.heading), -25), 25))
        let n = s.position + Vec.polar(s.heading, speed * dt)
        if SeaChart.now.isClear(from: s.position, to: n, minDepth: 2), SeaChart.now.contains(n) { s.position = n } else { s.goal = nil }
        state.sailer = s
    }
    /// False while she hasn't come near enough to see it. She calls a little later then. An empty kayak that has gone too far she never comes upon.
    func sailerIsThere(_ tag: String) -> Bool {
        guard let s = state.sailer, s.position.distance(to: sailerTarget(tag)) > Tuning.sailerSees(tag) else { return true }
        guard s.waited < (tag == "lcvKayak" ? Tuning.sailerKayakWaits : Tuning.sailerWaits) else { return tag != "lcvKayak" }
        state.sailer!.waited += 1; later(tag, in: 60); return false
    }
    /// What another vessel reports, marked where it said. One of ours still being looked at stays the newest.
    func reported(_ what: String, at p: Vec) {
        var all = contacts; let k = Contact(boat: 9, time: state.clock, position: p, what: what)
        if let l = all.last, l.what == nil { all.insert(k, at: all.count - 1) } else { all.append(k) }
        state.contacts = all
    }
    var sailerPassing: Passing? {
        guard let s = state.sailer, !isClosed, SeaChart.now.contains(s.position) else { return nil }
        return Passing(id: Traffic.sailer, kind: .sail, name: Script.shown("KESTREL"), position: s.position, heading: s.heading, speedKnots: Tuning.sailerKnots, note: "Under way")
    }
}
