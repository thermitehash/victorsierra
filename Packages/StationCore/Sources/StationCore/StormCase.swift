import Foundation

// The November storm, a special event. The player holds a search desk, not a boat station, so it has a clock, orders and a review of its own and leaves the other cases alone.
//
// Nobody can win it, and nothing cheats to make that so. Every order does what it says. The ship goes down at about 7:12 PM, too suddenly for anyone to get clear, and the first
// plane ordered at the first call arrives at 8:08. `StormTests` plays the best game there is and checks this.

public enum StormOrder: String, Codable, CaseIterable, Sendable {
    case watch, panAll, relay, callAgain, plane, helo1, helo2, canada, ships, tolliverBack, woodrush, naugatuck, patrolBoat, lifeboat, guardPlane, eastPlane, drift, suspend
    public var title: String {
        switch self {
        case .watch: "Ask the Warren Tolliver to keep watch"
        case .panAll: "Tell all ships about the Aiden Marsh"
        case .relay: "Relay the Mayday to all ships"
        case .callAgain: "Call the Aiden Marsh"
        case .plane: "Launch the plane, Traverse City"
        case .helo1: "Launch the searchlight helicopter"
        case .helo2: "Launch the second helicopter"
        case .canada: "Ask Canada for a plane"
        case .ships: "Ask ships at anchor to go out"
        case .tolliverBack: "Ask the Warren Tolliver to go back"
        case .woodrush: "Send the cutter Woodrush, Duluth"
        case .naugatuck: "Send the tug Naugatuck"
        case .patrolBoat: "Send the 40-foot patrol boat"
        case .lifeboat: "Send the Grand Marais lifeboat"
        case .guardPlane: "Ask the Air National Guard for a plane"
        case .eastPlane: "Ask Elizabeth City for a plane"
        case .drift: "Work out the drift"
        case .suspend: "Suspend the search"
        }
    }
    public var unit: StormUnit? { switch self { case .tolliverBack: .tolliver; default: StormUnit(rawValue: rawValue) } }
}

/// Everything about the storm case in progress. This is its save file. Anything added later must be optional.
public struct StormState: Codable, Equatable, Sendable {
    var version = 1
    public let year: Int
    public internal(set) var clock = StormGame.opens
    public internal(set) var messages: [StormMessage] = []
    public internal(set) var prompts: [StormPrompt] = []
    public internal(set) var crews: [StormUnit: StormCrew] = [:]
    var queue: [Due] = []
    /// When each order was first given, and the other choices the review looks at.
    public internal(set) var given: [String: Double] = [:]
    var pressed: [String] = []
    /// Water searched and who searched it, for the chart, and how thoroughly.
    public internal(set) var searched: [Searched] = []
    /// The chance, for each guess of where a raft could be, that it has not been seen yet.
    var unseen: [Double] = []
    /// How much each piece of wreckage has been searched for, and when and where it was found.
    var near = [0.0, 0.0]
    public internal(set) var finds: [Find] = []
    /// The last time the drift was worked out.
    public internal(set) var drift: Worked?
    /// Hour by hour while searching: the share of the best that each crew's water was worth.
    var worth = 0.0, worthOf = 0.0
    public internal(set) var closed: Double?, wasStopped = false
    var tolliverIsIn = false

    struct Due: Codable, Equatable, Sendable { var at: Double, what: String, unit: StormUnit? }
    public struct Searched: Codable, Equatable, Sendable { public let unit: StormUnit, area: StormArea, from: Double; public internal(set) var to: Double }
    public struct Find: Codable, Equatable, Sendable { public let time: Double, position: Vec, by: StormUnit? }
    public struct Worked: Codable, Equatable, Sendable { public let time: Double, center: Vec, radius: Double }
}

public final class StormGame {
    /// 6:30 PM on November 10. Seconds after midnight that day, Eastern time.
    public static let opens = 18.5 * 3600
    static let maydayAt = 18 * 3600 + 52 * 60.0, cutAt = 19 * 3600 + 12 * 60.0
    /// SOURCE: the real active search ended at 10:12 PM on November 13.
    static let latest: Double = 339_120
    public internal(set) var state: StormState
    /// Bumped by every call that comes in, so the screen can drop to normal speed.
    private var calls = 0
    /// The next moment the desk checks the searches.
    private static let step = 300.0

    public init(year: Int) {
        state = StormState(year: year)
        for u in StormUnit.allCases { state.crews[u] = StormCrew() }
        state.unseen = Array(repeating: 1, count: Self.guesses.count)
        say("pan"); ask([.init(.askHelp, "Ask what help they need"), .init(.callBack, "Ask them to call if it gets worse")], expires: Self.opens + 120)
        later("mayday", at: Self.maydayAt)
    }
    public init(state: StormState) { self.state = state }

    // MARK: Places

    static let chart = StormChart.shared
    private static func off(_ miles: Double, _ bearing: Double) -> Vec { chart.place("Whitefish Point") + Vec.polar(bearing, miles * Unit.nm) }
    /// The last position anyone heard: 18 miles northwest. It is a few miles from where the real ship lies, which the game never marks.
    public static let lastKnown = off(18, 320)
    /// Where the Aiden Marsh said she was. Under way until the engine failed, then drifting.
    private static func marsh(_ t: Double) -> Vec {
        func mix(_ a: Double, _ b: Double, _ from: Double, _ to: Double) -> Double { from + (to - from) * min(max((t - a) / (b - a), 0), 1) }
        return off(t < maydayAt ? mix(opens, maydayAt, 22, 19) : mix(maydayAt, cutAt, 19, 18), 320)
    }
    /// Her latest reported place, and when.
    public var reported: (position: Vec, time: Double) {
        let t = state.clock >= Self.cutAt ? Self.cutAt : state.clock >= Self.maydayAt ? Self.maydayAt : Self.opens; return (Self.marsh(t), t)
    }
    /// The Warren Tolliver: ten miles behind, at the position at 8:05, and inside Whitefish Point by about 10:30. SOURCE for the times after: GUESS, at 7 knots.
    private static let atPosition = 20 * 3600 + 5 * 60.0, inBay = 22 * 3600 + 40 * 60.0
    private static let bay = off(7, 165)
    private static func passing(_ t: Double) -> Vec {
        let start = marsh(18 * 3600 + 35 * 60) + Vec.polar(310, 10 * Unit.nm), turn = off(4, 50)
        if t < atPosition { return start + (lastKnown - start) * min(max((t - opens) / (atPosition - opens), 0), 1) }
        let k = min((t - atPosition) / (inBay - atPosition), 1), a = lastKnown.distance(to: turn), b = turn.distance(to: bay), d = k * (a + b)
        return d < a ? lastKnown + (turn - lastKnown) * (d / a) : turn + (bay - turn) * ((d - a) / b)
    }
    static func base(_ u: StormUnit) -> Vec {
        switch u {
        case .plane, .helo1, .helo2: chart.position(latitude: 44.741, longitude: -85.582)
        case .canada: chart.position(latitude: 46.9, longitude: -80); case .guardPlane, .eastPlane: chart.position(latitude: 44.5, longitude: -84)
        case .woodrush: chart.position(latitude: 47.2, longitude: -89); case .naugatuck, .patrolBoat: chart.place("Sault Ste. Marie"); case .lifeboat: chart.place("Grand Marais")
        case .tolliver: bay; case .ship1: off(13, 168); case .ship2: off(14, 172); case .ship3: off(15, 166)
        }
    }
    /// Ships go by water: round Whitefish Point.
    private static func way(_ u: StormUnit, to p: Vec) -> [Vec] {
        let b = base(u); if u.isAircraft || u == .woodrush { return [b, p] }
        if u == .naugatuck || u == .patrolBoat { return [b, chart.position(latitude: 46.475, longitude: -84.58), chart.position(latitude: 46.55, longitude: -84.72), off(4, 50), p] }
        return [b, off(4, 50), p]
    }
    /// Where the desk plots a unit now: worked out from its last report. Nil while it isn't out.
    public func position(_ u: StormUnit) -> Vec? {
        let t = state.clock, c = state.crews[u]!
        if u == .tolliver, !c.isOrdered || c.phase == .watching || c.phase == .preparing { return Self.passing(t) }
        switch c.phase {
        case .enroute:
            let w = Self.way(u, to: c.area?.center ?? Self.lastKnown), all = zip(w, w.dropFirst()).map { $0.distance(to: $1) }, k = c.until.map { 1 - ($0 - t) / max($0 - c.since, 1) } ?? 1
            var d = min(max(k, 0), 1) * all.reduce(0, +)
            for (i, l) in all.enumerated() { if d <= l { return w[i] + (w[i + 1] - w[i]) * (l > 0 ? d / l : 0) }; d -= l }
            return w.last
        case .searching:
            guard let a = c.area else { return Self.lastKnown }
            // Back and forth across its water, in eight lanes.
            let v = u.searchKnots * Unit.knot, lanes = 8.0, lap = a.side * lanes, d = (v * (t - (c.areaSince ?? c.since))).truncatingRemainder(dividingBy: 2 * lap), f = d < lap ? d : 2 * lap - d
            let lane = min((f / a.side).rounded(.down), lanes - 1), x = f - lane * a.side, along = Int(lane) % 2 == 0 ? x : a.side - x
            return Vec(a.center.x - a.side / 2 + along, a.center.y + a.side / 2 - (lane + 0.5) * a.side / lanes)
        case .base, .out, .preparing, .refueling, .watching: return [.ship1, .ship2, .ship3].contains(u) ? Self.base(u) : nil
        }
    }
    public func name(_ u: StormUnit) -> String {
        let s = StormScript.ships(year: state.year)
        return switch u {
        case .plane: "Rescue 7290"; case .helo1: "Rescue 1480"; case .helo2: "Rescue 1483"; case .canada: "Canadian plane"; case .guardPlane: "Guard plane"; case .eastPlane: "Elizabeth City plane"
        case .woodrush: "Woodrush"; case .naugatuck: "Naugatuck"; case .patrolBoat: "Sault patrol boat"; case .lifeboat: "Grand Marais lifeboat"; case .tolliver: "Warren Tolliver"
        case .ship1: s[0]; case .ship2: s[1]; case .ship3: s[2]
        }
    }
    public func name(_ s: StormSpeaker) -> String {
        switch s {
        case .station: "STATION SAULT STE. MARIE"; case .marsh: "AIDEN MARSH"; case .tolliver: "WARREN TOLLIVER"; case .airStation: "TRAVERSE CITY"; case .plane: "RESCUE 7290"; case .helo1: "RESCUE 1480"; case .helo2: "RESCUE 1483"
        case .trenton: "TRENTON"; case .c130: "RESCUE PLANE"; case .cutters: "BY TELEPHONE"; case .lifeboatStation: "GRAND MARAIS"; case .ship1: name(StormUnit.ship1).uppercased(); case .ship2: name(StormUnit.ship2).uppercased(); case .ship3: name(StormUnit.ship3).uppercased(); case .desk: "DESK"
        }
    }

    // MARK: Drift

    /// A guess of where a raft or a lifeboat could be: where it began, the share of the wind it takes, and how far it goes off to one side. Always the same ones, so everyone's case is the same.
    struct Guess { let start: Vec, share: Double, turn: Double }
    /// The share of the wind that what was left afloat really took. SOURCE: pieces of both lifeboats were seen 13 hours later, 9 miles east and 4 miles south of that. 2% of the
    /// wind, downwind, comes out between the two. The spread is a GUESS.
    static let share = 0.019, shareSpread = 0.005, turnSpread = 18.0
    static let guesses: [Guess] = {
        var r = SeededRandom(seed: 1975_1110)
        return (0..<600).map { _ in Guess(start: lastKnown + Vec(r.gaussian(0, 1.2), r.gaussian(0, 1.2)) * Unit.nm, share: max(0.005, r.gaussian(share, shareSpread)), turn: r.gaussian(0, turnSpread)) }
    }()
    static func place(_ g: Guess, _ t: Double) -> Vec { g.start + (StormWeather.run(cutAt, max(t, cutAt)) * g.share).rotated(clockwise: g.turn) }
    /// Both pieces of wreckage, fitted to the record: at 8:07 AM and 9:05 AM.
    static let wreck: [Guess] = [(487.0, Vec(9, 0)), (545.0, Vec(9, -4))].map { (minutes: Double, miles: Vec) -> Guess in
        let run: Vec = StormWeather.run(cutAt, 86400 + minutes * 60), to: Vec = miles * Unit.nm
        return Guess(start: lastKnown, share: to.length / run.length, turn: angleDifference(Vec.zero.bearing(to: to), Vec.zero.bearing(to: run)))
    }
    static func wreckage(_ i: Int, _ t: Double) -> Vec { place(wreck[i], t) }

    /// How much each guess counts, with what has been found so far.
    private func weights() -> [Double] {
        Self.guesses.map { g in state.finds.reduce(1.0) { w, f in let d = Self.place(g, f.time).distance(to: f.position) / (3 * Unit.nm); return w * exp(-d * d / 2) } }
    }
    /// Where they all are at one moment. How much has been searched already is left out: this judges whether an area is over the drifting water, and `covered` judges the rest.
    private func cloud(_ t: Double) -> [(at: Vec, weight: Double)] { let w = weights(); return Self.guesses.indices.map { (Self.place(Self.guesses[$0], t), w[$0]) } }
    /// The middle of where they could be, and the circle that holds four in five of the guesses.
    private func likely(_ t: Double) -> StormState.Worked {
        let w = weights(), all = Self.guesses.indices.map { (Self.place(Self.guesses[$0], t), w[$0]) }, sum = all.reduce(0) { $0 + $1.1 }
        let c = all.reduce(Vec.zero) { $0 + $1.0 * ($1.1 / sum) }; var left = sum * 0.8, r = 0.0
        for (d, k) in all.map({ ($0.0.distance(to: c), $0.1) }).sorted(by: { $0.0 < $1.0 }) { left -= k; r = d; if left <= 0 { break } }
        return .init(time: t, center: c, radius: r)
    }
    /// The chance that a search of some water for an hour finds something that is still out there, and the best any square would do.
    private func chance(_ a: StormArea, _ u: StormUnit, _ c: [(at: Vec, weight: Double)], sum: Double) -> Double {
        let miles = a.side / Unit.nm, p = 1 - exp(-u.searchKnots * u.sweep(state.clock) / (miles * miles)); return c.reduce(0) { $0 + (a.holds($1.at) ? $1.weight : 0) } / sum * p
    }
    private func best(_ u: StormUnit, _ c: [(at: Vec, weight: Double)], sum: Double) -> Double {
        let m = c.reduce(Vec.zero) { $0 + $1.at * ($1.weight / sum) }; var top = 0.0
        for s in StormArea.sides { for x in -2...2 { for y in -2...2 { top = max(top, chance(StormArea(center: m + Vec(Double(x), Double(y)) * (s / 4), side: s), u, c, sum: sum)) } } }
        return top
    }
    /// The share of the likely water searched so far. It never proves that nobody is there.
    public var covered: Double { let w = weights(), s = w.reduce(0, +); return 1 - zip(w, state.unseen).reduce(0) { $0 + $1.0 * $1.1 } / s }

    // MARK: Time

    public var isClosed: Bool { state.closed != nil }
    /// "7:12 PM" and "November 10".
    public static func words(_ t: Double) -> (time: String, date: String) {
        let m = Int(t / 60), h = m / 60 % 24; return ("\((h + 11) % 12 + 1):\(String(format: "%02d", m % 60)) \(h < 12 ? "AM" : "PM")", "November \(10 + m / 1440)")
    }
    /// Moves the case on. Returns true if a call came in, so the screen can drop to normal speed.
    @discardableResult public func advance(_ seconds: Double) -> Bool {
        let end = state.clock + seconds, before = calls
        while state.clock < end, !isClosed {
            let tick = ((state.clock / Self.step).rounded(.down) + 1) * Self.step, due = state.queue.map(\.at).filter { $0 > state.clock }.min() ?? .infinity
            let crew = state.crews.values.compactMap(\.until).filter { $0 > state.clock }.min() ?? .infinity
            state.clock = min(end, tick, due, crew, Self.latest, state.prompts.map(\.expires).filter { $0 > state.clock }.min() ?? .infinity)
            if state.clock == tick { search() }
            while let i = state.queue.indices.filter({ state.queue[$0].at <= state.clock }).min(by: { state.queue[$0].at < state.queue[$1].at }), !isClosed { let d = state.queue.remove(at: i); happen(d.what, d.unit) }
            for p in state.prompts where p.expires <= state.clock { letGo(p) }
            move()
            if state.clock >= Self.latest, !isClosed { say("ordered"); close(stopped: true) }
            if calls != before { return true }
        }
        return calls != before
    }
    private func later(_ what: String, in s: Double = 0, at t: Double? = nil, _ u: StormUnit? = nil) { state.queue.append(.init(at: t ?? state.clock + s, what: what, unit: u)) }
    private func say(_ line: String, _ words: [String: String] = [:], as who: StormSpeaker? = nil) {
        let l = StormScript.lines[line]!; var t = l.1
        for u in [StormUnit.ship1, .ship2, .ship3] { t = t.replacingOccurrences(of: "{\(u.rawValue)}", with: name(u)) }
        for (k, v) in words { t = t.replacingOccurrences(of: "{\(k)}", with: v) }
        state.messages.append(.init(id: state.messages.count, time: state.clock, speaker: who ?? l.0, line: line, text: t))
        if (who ?? l.0) != .station { calls += 1 }
    }
    private func ask(_ r: [StormReply], _ u: StormUnit? = nil, expires: Double = .infinity) { state.prompts.append(.init(message: state.messages.count - 1, replies: r, who: u, expires: expires == .infinity ? state.clock + 1e9 : expires)) }

    // MARK: What happens by itself

    private func happen(_ what: String, _ u: StormUnit?) {
        switch what {
        case "anyVessel":
            say(what); ask((state.given["watch"] == nil ? [.init(.keepWatch, "Ask the Warren Tolliver to keep watch")] : []) + [.init(.holdOn, "Tell them to stay on this channel")], expires: state.clock + 180)
        case "mayday":
            state.prompts.removeAll { $0.who == nil }; say(what); ask([.init(.mayday, "Answer their Mayday")], expires: state.clock + 60)
            later("rising", at: 19 * 3600 + 3 * 60); later("cut", at: Self.cutAt); later("offRadar", at: 19 * 3600 + 20 * 60); later("stillNothing", at: 19 * 3600 + 35 * 60)
            later("atPosition", at: Self.atPosition); later("inBay", at: Self.inBay); later("newDay", at: 86400 + StormWeather.firstLight)
        case "help":
            let isComing = state.crews[.plane]!.isOrdered || state.crews[.helo1]!.isOrdered
            ask(isComing ? [.init(.onTheWay, "Tell them an aircraft is coming")] : [.init(.sendPlane, "Launch the plane and tell them"), .init(.standBy, "Tell them to stand by")], expires: state.clock + 240)
        case "rising": state.prompts.removeAll { $0.who == nil }; say(what); ask([.init(.understood, "Tell them you're listening")], expires: state.clock + 90)
        case "cut": state.prompts.removeAll { $0.who == nil }; say(what); ask([.init(.callAgain, "Call the Aiden Marsh")], expires: state.clock + 60)
        case "offRadar": state.prompts.removeAll { $0.who == nil }; if state.given["watch"] == nil { say("watchLate") } else { say(what) }; ask([.init(.keepLooking, "Ask them to keep looking")], expires: state.clock + 300)
        case "inBay": state.tolliverIsIn = true; say(what)
        case "watchYes": say(what)
        case "ship3No": say(what); ask([.init(.acceptRefusal, "Accept the decision"), .init(.press, "Ask them again")], .ship3, expires: state.clock + 900)
        case "ship2Turn":
            guard state.crews[.ship2]!.phase == .searching else { return }
            state.crews[.ship2]!.phase = .out; say("ship2Back"); ask([.init(.acceptRefusal, "Accept the decision"), .init(.press, "Ask them to hold on")], .ship2, expires: state.clock + 900)
        case "lifeboatNo", "naugatuckNo", "lifeboatStill":
            say(what); ask([.init(.acceptRefusal, u == .lifeboat ? "Keep the boat in" : "Wait until morning"), .init(.press, what == "lifeboatStill" ? "Order the boat out" : u == .lifeboat ? "Tell them to launch" : "Tell them to go tonight")], u, expires: state.clock + 1800)
        case "lifeboatLost": state.crews[.lifeboat]!.phase = .out; say(what)
        case "wreck2By": if state.finds.count == 1 { find(1, by: nil) }
        case "wreck1By": if state.finds.isEmpty { find(0, by: nil) }
        default: say(what)
        }
    }
    /// A question nobody answered. The radio watch sees to what can't wait.
    private func letGo(_ p: StormPrompt) {
        state.prompts.removeAll { $0 == p }
        guard let first = p.replies.first else { return }
        switch first.act {
        case .mayday: state.given["lateMayday"] = state.clock; act(.mayday, p.who)
        case .callAgain: act(.callAgain, p.who)
        case .askHelp: later("anyVessel", in: 30)
        case .acceptRefusal: act(.acceptRefusal, p.who)
        default: break
        }
    }
    /// Crews that are ready, arrive, run low or come back.
    private func move() {
        for u in StormUnit.allCases {
            guard let end = state.crews[u]!.until, end <= state.clock, !isClosed else { continue }
            let t = state.clock; var c = state.crews[u]!
            func go(_ p: StormCrew.Phase, for s: Double?) { c.phase = p; c.since = t; c.until = s.map { t + $0 } }
            switch c.phase {
            case .preparing, .refueling:
                if u.isAircraft, StormWeather.grounded.contains(t) { c.until = StormWeather.grounded.upperBound + 60; state.crews[u] = c; if state.given["cloud"] == nil { state.given["cloud"] = t; say("lowCloud"); later("cloudLifts", at: StormWeather.grounded.upperBound) }; continue }
                go(.enroute, for: c.phase == .refueling ? 30 * 60 : u.transit)
                if u == .lifeboat { c.until = nil; later("lifeboatLost", in: 600) }
            case .enroute:
                go(.searching, for: u.sortie?.search); c.areaSince = c.area == nil ? nil : t
                if !c.asked {
                    c.asked = true; let line = "\(u.rawValue == "patrolBoat" ? "patrol" : u.rawValue)On"
                    if StormScript.lines[line] != nil { say(line); if c.area == nil { ask([.init(.giveArea, "Give them a search area")], u) } }
                }
                if u == .ship2 { later("ship2Turn", in: 25 * 60) }        // SOURCE: one ship turned back after 20 to 30 minutes
            case .searching:
                go(.refueling, for: (u.sortie?.away ?? 0) - 30 * 60); let line = "\(u.rawValue)Back"; if StormScript.lines[line] != nil { say(line) }
                state.prompts.removeAll { $0.who == u && $0.replies.first?.act == .giveArea }
            default: c.until = nil
            }
            state.crews[u] = c
        }
    }
    /// Five minutes of everybody's searching.
    private func search() {
        let t = state.clock; guard t > Self.cutAt else { return }
        var spots: [Vec]?, cloudNow: [(at: Vec, weight: Double)]?, sum = 0.0
        for u in StormUnit.allCases where state.crews[u]!.phase == .searching {
            var c = state.crews[u]!
            // Left without orders, a crew starts at the last known position.
            if c.area == nil, t - c.since > 600 { c.area = StormArea(center: Self.lastKnown, side: 12 * Unit.nm); c.areaSince = t; state.crews[u] = c; state.prompts.removeAll { $0.who == u && $0.replies.first?.act == .giveArea } }
            guard let a = c.area else { continue }
            if let i = state.searched.lastIndex(where: { $0.unit == u }), state.searched[i].area == a, t - state.searched[i].to <= Self.step { state.searched[i].to = t } else { state.searched.append(.init(unit: u, area: a, from: t, to: t)) }
            let miles = a.side / Unit.nm, rate = u.searchKnots * u.sweep(t) * Self.step / 3600 / (miles * miles)
            if spots == nil { spots = Self.guesses.map { Self.place($0, t) } }
            for i in spots!.indices where a.holds(spots![i]) { state.unseen[i] *= exp(-rate) }
            if t.truncatingRemainder(dividingBy: 3600) < 1 {
                if cloudNow == nil { cloudNow = cloud(t); sum = max(cloudNow!.reduce(0) { $0 + $1.weight }, 1e-9) }
                let top = best(u, cloudNow!, sum: sum), k = u.isAircraft ? 1.0 : 0.3
                if top > 0 { state.worth += k * min(chance(a, u, cloudNow!, sum: sum) / top, 1); state.worthOf += k }
            }
            // Broken pieces low in the water are far harder to see than a raft, and by night nobody could tell what they were.
            for i in 0..<2 where state.finds.count == i && a.holds(Self.wreckage(i, t)) { state.near[i] += rate * (StormWeather.isDark(t) ? 0.1 : 1); if state.near[i] > 0.6 { find(i, by: u) } }
        }
    }
    private func find(_ i: Int, by u: StormUnit?) {
        let p = Self.wreckage(i, state.clock); state.finds.append(.init(time: state.clock, position: p, by: u))
        say(i == 0 ? "wreck1" : "wreck2", ["who": u.map(name) ?? "A passing ship", "where": Self.from(Self.lastKnown, p)])
        if i == 0 { later("wreck2By", in: 5 * 3600) }
    }
    /// "9 miles east of the last known position"
    public static func from(_ a: Vec, _ b: Vec) -> String {
        let n = Int((a.distance(to: b) / Unit.nm).rounded()); guard n > 0 else { return "at the last known position" }
        return "\(n) mile\(n == 1 ? "" : "s") \(["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"][Int((a.bearing(to: b) / 45).rounded()) % 8]) of the last known position"
    }

    // MARK: Answers

    /// The question on the screen. A crew that waits for its water lets a caller go first.
    public var prompt: StormPrompt? { state.prompts.first { $0.replies.first?.act != .giveArea } ?? state.prompts.first }
    public func reply(_ i: Int) { guard let p = prompt, p.replies.indices.contains(i) else { return }; if p.replies[i].act != .giveArea { state.prompts.removeAll { $0 == p } }; act(p.replies[i].act, p.who) }
    /// Who is waiting to be told where to search, if that is the question on the screen.
    public var asksForArea: StormUnit? { prompt.flatMap { $0.replies.first?.act == .giveArea ? $0.who : nil } }
    private func act(_ a: StormReply.Act, _ u: StormUnit?) {
        switch a {
        case .askHelp: note("askHelp"); say("panHelp"); later("anyVessel", in: 60)
        case .callBack: say("panCallBack"); later("anyVessel", in: 60)
        case .keepWatch: give(.watch)
        case .holdOn, .understood: say("stay")
        case .mayday: note("mayday"); say("maydayRoger"); later("help", in: 5)
        case .sendPlane: say("aircraftSending"); note("told"); give(.plane)
        case .onTheWay: say("aircraftComing"); note("told")
        case .standBy: say("maydayStandBy")
        case .callAgain: note("callAgain"); say("callAgain"); later("nothing", in: 20)
        case .keepLooking: say("keepLooking")
        case .acceptRefusal: if let u, StormScript.lines["\(u.rawValue)Accept"] != nil { say("\(u.rawValue)Accept") }
        case .press:
            guard let u else { return }
            let n = state.pressed.filter { $0 == u.rawValue }.count; state.pressed.append(u.rawValue)
            if u == .lifeboat, n > 0 { say("lifeboatOrder"); state.crews[.lifeboat]!.phase = .preparing; state.crews[.lifeboat]!.since = state.clock; state.crews[.lifeboat]!.until = StormUnit.lifeboat.leaves(orderedAt: state.clock) }
            else { say("\(u.rawValue)Press"); later("\(u.rawValue)Still", in: 20, u) }
        case .giveArea: break        // the screen opens the chart for it
        }
    }
    private func note(_ k: String) { if state.given[k] == nil { state.given[k] = state.clock } }

    // MARK: Orders

    /// What can be ordered now, and a word about each.
    public var orders: [(order: StormOrder, isOpen: Bool, note: String)] {
        StormOrder.allCases.compactMap { o in
            let t = state.clock, isLost = t >= Self.cutAt, isDistress = t >= Self.maydayAt, was = state.given[o.rawValue]
            switch o {
            case .watch: return isLost || was != nil ? nil : (o, true, "An ore ship about 10 miles behind them")
            case .panAll: return isDistress ? nil : (o, was == nil, was == nil ? "Ships nearby can keep a lookout" : "Done")
            case .relay: return !isDistress || t > Self.cutAt + 3 * 3600 ? nil : (o, was == nil, was == nil ? "Ships that can help will answer" : "Done")
            case .callAgain: return isLost && t < Self.cutAt + 2 * 3600 ? (o, true, "No answer since \(Self.words(Self.cutAt).time)") : nil
            case .ships: return !isDistress ? nil : (o, was == nil, was == nil ? "Three ore ships in Whitefish Bay. Each captain decides." : "Asked")
            case .tolliverBack: return state.tolliverIsIn ? (o, was == nil, was == nil ? "They know the water, and they've just come through it" : status(.tolliver)) : nil
            case .drift: return isLost ? (o, true, state.drift.map { "Last worked out for \(Self.words($0.time).time)" } ?? "Where a raft could be by now") : nil
            case .suspend: return isLost ? (o, true, "The active search stops and the case closes") : nil
            case .canada, .guardPlane, .eastPlane: return !isDistress ? nil : (o, was == nil, was == nil ? o.unit!.what : status(o.unit!))
            case .plane, .helo1, .helo2, .woodrush, .naugatuck, .patrolBoat, .lifeboat: return (o, was == nil, was == nil ? o.unit!.what : status(o.unit!))
            }
        }
    }
    public func status(_ u: StormUnit) -> String {
        let c = state.crews[u]!, at = c.until.map { Self.words($0).time }
        switch c.phase {
        case .base: return u == .lifeboat ? "Staying in" : "Not ordered"
        case .preparing: return at.map { "Getting ready. Under way about \($0)" } ?? "Getting ready"
        case .enroute: return at.map { "On the way. There about \($0)" } ?? "On the way"
        case .searching: return at.map { "Searching until about \($0)" } ?? "Searching"
        case .refueling: return at.map { "Refueling. Leaves again about \($0)" } ?? "Refueling"
        case .watching: return "Keeping watch"
        case .out: return u == .lifeboat ? "Lost in the harbor mouth" : "Back in the bay"
        }
    }
    public func give(_ o: StormOrder) {
        guard let x = orders.first(where: { $0.order == o }), x.isOpen, !isClosed else { return }
        if state.given[o.rawValue] == nil { state.given[o.rawValue] = state.clock }
        func send(_ u: StormUnit, _ line: String, _ answer: String?) {
            say(line); if let answer { later(answer, in: 15) }
            state.crews[u]!.phase = .preparing; state.crews[u]!.since = state.clock; state.crews[u]!.until = u.leaves(orderedAt: state.clock)
        }
        switch o {
        case .watch: say("watchAsk"); later("watchYes", in: 40); state.prompts.removeAll { $0.replies.first?.act == .keepWatch }
        case .panAll, .relay: say(o.rawValue)
        case .callAgain: state.prompts.removeAll { $0.replies.first?.act == .callAgain }; act(.callAgain, nil)
        case .plane, .helo1, .helo2, .canada, .woodrush: send(o.unit!, "\(o.rawValue)Ask", "\(o.rawValue)Yes")
        case .guardPlane: send(.guardPlane, "guardAsk", "guardYes")
        case .eastPlane: send(.eastPlane, "eastAsk", "eastYes")
        case .patrolBoat: send(.patrolBoat, "patrolAsk", "patrolWait")
        case .naugatuck: send(.naugatuck, "naugatuckAsk", nil); if state.clock < 86400 + 6 * 3600 { later("naugatuckNo", in: 15, .naugatuck) }
        case .lifeboat: say("lifeboatAsk"); later("lifeboatNo", in: 20, .lifeboat)
        case .ships: say("shipsAsk"); start(.ship1, .ship2); later("ship1Yes", in: 30); later("ship2Yes", in: 75); later("ship3No", in: 120, .ship3)
        case .tolliverBack: send(.tolliver, "backAsk", "backYes")
        case .drift: state.drift = likely(state.clock)
        case .suspend: say("suspend"); close(stopped: false)
        }
    }
    private func start(_ all: StormUnit...) { for u in all { state.crews[u]!.phase = .preparing; state.crews[u]!.since = state.clock; state.crews[u]!.until = u.leaves(orderedAt: state.clock) } }
    /// Everyone who has been sent and can be given water, whether there yet or not.
    public var searchers: [StormUnit] { StormUnit.allCases.filter { u in u.canSearch && [.preparing, .enroute, .searching, .refueling].contains(state.crews[u]!.phase) } }
    public func assign(_ a: StormArea, to u: StormUnit) {
        guard searchers.contains(u), !isClosed, state.crews[u]!.area != a else { return }
        state.crews[u]!.area = a; state.crews[u]!.areaSince = state.clock; state.crews[u]!.chosen = true; note("area")
        say("areaAsk", ["who": name(u), "side": "\(Int((a.side / Unit.nm).rounded()))", "where": Self.from(Self.lastKnown, a.center)])
        state.prompts.removeAll { $0.who == u && $0.replies.first?.act == .giveArea }
    }
    private func close(stopped: Bool) { state.closed = state.clock; state.wasStopped = stopped; state.queue = []; state.prompts = [] }
}
