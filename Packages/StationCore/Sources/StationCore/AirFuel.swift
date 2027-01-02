import Foundation

// The airports near each station: where Rescue 6033 can take on fuel and come back, and where an ambulance can meet it.
//
// Heather, January 1, 2027: "Could rescue refuel closer like at Ludington airport?" and "Always add closer airports like this as an option game wide. Both for
// refuel and EMS". So a new station lists its closer airports in `Airfield.here`, with hours from a published source.
//
// SOURCES, all in docs/SOURCES.md under "Airports near the stations". Fuel may come from "commercial facilities" and "airports along the route", and planners
// must make sure it will be there (Air Operations Manual M3710.1F, A.2.a). The hours and fuels are each airport's own, from airnav.com. No published case of a
// crew refueling at these airports was found, so that they do is a GUESS, and so is the time it takes.

extension Airfield {
    /// The airports of the coast in play, without the air station.
    static var here: [Airfield] {
        switch Coast.now.id {
        case .ludington: [.mason, .manistee, .muskegon, .manitowoc, .frankfort]
        case .marquette: [.mason, .munising]
        case .littlecreek: [.mason, .accomack, .newportNews]
        default: Coast.now.event!.airports.count > 1 ? [.mason, .farther] : [.mason]
        }
    }
    /// Jet fuel. Frankfort sells only gasoline for small airplanes, and Munising's grass field sells none.
    var hasJetFuel: Bool { if let e = Coast.now.event, self != .traverse { return e.airports[self == .farther ? 1 : 0].hasJetFuel }; return ![.frankfort, .munising, .traverse].contains(self) }
    /// Nobody clears the snow at Munising (airnav.com/airport/5Y7), so an ambulance is met there only from May through October. The months are a GUESS.
    func meetsAmbulance(_ w: Weather) -> Bool { self != .munising || (5...10).contains(w.month) }
    /// Whether someone is there to pump fuel. Some answer a telephone at night, but nobody publishes how soon they come, so that doesn't count.
    func isStaffed(_ w: Weather, _ t: Double) -> Bool {
        // Wisconsin is an hour behind Michigan.
        let t = self == .manitowoc ? t - 3600 : t
        let later = Int((t / 86400).rounded(.down)), h = (t - Double(later) * 86400) / 3600, d = Game.date(w, later), day = Game.dayOfWeek(w, later), weekend = day > 5
        func open(_ a: Double, _ b: Double) -> Bool { h >= a && h < b }
        if let e = Coast.now.event, self != .traverse { return e.airports[self == .farther ? 1 : 0].hours.contains { open($0.lowerBound, $0.upperBound) } }
        switch self {
        case .mason where Coast.now.id == .marquette: return !open(0.5, 4.5)
        case .mason where Coast.now.id == .littlecreek: return true
        case .mason:
            let summer = (d.month, d.day) >= (4, 16) && (d.month, d.day) <= (10, 15)
            return (summer || !weekend) && open(9, 17)
        case .manistee: return open(8, [6, 7, 8].contains(d.month) ? 20 : [5, 9].contains(d.month) ? 19 : [4, 10].contains(d.month) ? 18 : 17)
        case .muskegon: return (4...10).contains(d.month) ? open(5, weekend ? 20 : 21) : open(6, weekend ? 21 : 22)
        case .manitowoc: return day == 7 ? false : open(7, day == 6 ? 13 : 17)
        case .accomack: return open(8.5, 17.5)
        case .newportNews: return open(6, 22.5)
        case .frankfort, .munising, .traverse, .farther: return false
        }
    }
    /// The closer ones have recordings of their own. The others share lines that take any name.
    var isFar: Bool { ![.mason, .traverse].contains(self) }
}

extension Story {
    /// The aircraft is low on fuel. Added after build 22.
    struct Fuel: Codable, Equatable {
        /// When the crew last brought it up on this tank. Nil again once the tank is full.
        var asked: Double?
        /// Where it is going for fuel, when it landed there, and when it will be done.
        var field: Airfield?, landed: Double?, until = 0.0
        var stops = 0, ground = 0.0
    }
}

extension Tuning {
    /// How long before it has to leave the crew asks. GUESS.
    static let fuelNotice = 15 * 60.0
    /// On the ground for fuel: landing, the truck, and taking off again. GUESS. Hot refueling, with an engine running, would be quicker, but it needs pressure
    /// equipment ("Gravity feed hot refueling is prohibited", M3710.1F, B.4), and an airport like these isn't taken to have it.
    static let fuelMinutes = 30.0
    /// SOURCE: helicopters with two pilots are scheduled for no more than 8 hours of flying (M3710.1F, table 3-2).
    static let crewFlyingHours = 8.0
    /// Less time than this over the search isn't worth a stop. GUESS.
    static let worthFuel = 45 * 60.0
}

extension Game {
    private func flight(_ a: Vec, _ b: Vec) -> Double { a.distance(to: b) / (Tuning.heloKnots * Unit.knot) }
    /// When the crew has flown as long as it may, and has to start home. Time on the ground for fuel doesn't count.
    func crewLeaves(_ a: Asset) -> Double {
        let up = state.messages.last { $0.line.hasPrefix("heloAirborne") }?.time ?? a.since ?? state.clock
        return up + Tuning.crewFlyingHours * 3600 + (story.fuel?.ground ?? 0) - flight(a.position, Tuning.heloHome)
    }
    /// The airports with jet fuel that are closer than the air station, nearest first.
    private func fuelStops(_ a: Asset) -> [Airfield] {
        let home = a.position.distance(to: Tuning.heloHome)
        return Airfield.here.filter { $0.hasJetFuel && a.position.distance(to: $0.position) < home }.sorted { a.position.distance(to: $0.position) < a.position.distance(to: $1.position) }
    }
    private func canFuel(_ f: Airfield, _ a: Asset, wait: Double) -> Bool {
        let down = state.clock + flight(a.position, f.position)
        return f.isStaffed(state.weather, down) && f.isStaffed(state.weather, down + wait + Tuning.fuelMinutes * 60)
    }
    /// Whether the crew would have enough flying time left for it to be worth the stop.
    private func isWorthFuel(_ f: Airfield, _ a: Asset) -> Bool {
        crewLeaves(a) + Tuning.fuelMinutes * 60 - (state.clock + 2 * flight(a.position, f.position) + Tuning.fuelMinutes * 60) >= Tuning.worthFuel
    }
    private func fuelReply(_ f: Airfield, _ a: Asset, from back: Vec) -> Reply {
        let m = (flight(a.position, f.position) + flight(f.position, back)) / 60 + Tuning.fuelMinutes
        return Reply(label: "Refuel at \(f.name), back in about \(Int((m / 5).rounded()) * 5) min", line: "fuelGo", effect: .story, tag: "fuelGo\(f.rawValue)")
    }

    /// One tick of searching. A quarter of an hour before it has to leave, the crew asks. With no answer it goes home, as it always did.
    func noteFuel(_ a: Asset) {
        guard story.lift == nil, story.release == nil, story.fuel?.asked == nil, state.clock > heloLeaves(a) - Tuning.fuelNotice else { return }
        var s = story.fuel ?? .init(); s.asked = state.clock; story.fuel = s
        let near = fuelStops(a).filter { isWorthFuel($0, a) }
        guard let first = near.first else { return }
        guard let f = near.first(where: { canFuel($0, a, wait: Tuning.fuelNotice) }) else { say("fuelNone", ["airport": first.spoken]); return }
        let id = say("fuelAsk", ["airport": f.spoken])
        ask(id, [fuelReply(f, a, from: a.position), Reply(label: "Search on and then go home", line: "fuelHome", effect: .story, tag: "fuelHome")]); holdOpen(id)
    }
    private func takeBackFuel() { takeBack { $0.replies.contains { $0.tag?.hasPrefix("fuel") == true } && !$0.replies.contains { $0.tag == "airRelease" } } }
    /// It has to go now.
    func fuelIsOut(_ a: inout Asset) {
        takeBackFuel(); say((story.fuel?.stops ?? 0) > 0 && state.clock > crewLeaves(a) ? "fuelCrew" : "heloFuel"); a.phase = .leaving
    }
    func fuelReply(_ tag: String) {
        guard let i = story.assets.lastIndex(where: { $0.kind == .helicopter }) else { return }
        if tag == "fuelHome" { say(tag); later("fuelHomeRoger", in: answerTime()); return }
        guard let f = Int(tag.dropFirst("fuelGo".count)).flatMap(Airfield.init), [.coming, .searching].contains(story.assets[i].phase) || story.release?.isDown == true else { return }
        say("fuelGo", ["airport": f.spoken]); later("fuelRoger", in: answerTime())
        var s = story.fuel ?? .init(); s.field = f; s.landed = nil; story.fuel = s; story.release = nil
        story.assets[i].phase = .leaving; story.assets[i].plan = nil; story.assets[i].route = [f.position]
    }
    func fuelEvent(_ tag: String) {
        if tag == "fuelHomeRoger" { say("liftStayRoger") } else if let f = story.fuel?.field { say(tag, ["airport": f.spoken]) }
    }
    /// One tick of going for fuel or taking it on. True when it has done the aircraft's moving.
    func moveFuel(_ a: inout Asset, _ dt: Double) -> Bool {
        guard var s = story.fuel else { return false }
        let t = state.clock
        guard let f = s.field else {
            // Someone has been found or it was let go, so the question is over. It comes up again if it goes back to searching.
            if s.asked != nil, a.phase == .working { takeBackFuel(); story.fuel!.asked = nil } else if [.waiting, .leaving, .gone].contains(a.phase) { takeBackFuel() }
            return false
        }
        if story.release?.freed != nil { story.fuel!.field = nil; return false }
        guard let down = s.landed else {
            a.route = [f.position]
            if Self.step(&a, Tuning.heloKnots, dt) {
                s.landed = t; s.until = t + Tuning.fuelMinutes * 60; a.phase = .waiting; a.speedKnots = 0; story.fuel = s
                say("fuelDown", ["airport": f.spoken, "eta": Self.longEta(Tuning.fuelMinutes * 60)])
            }
            return true
        }
        guard t >= s.until else { return true }
        s.field = nil; s.landed = nil; s.asked = nil; s.stops += 1; s.ground += t - down; story.fuel = s; a.since = nil
        if isLooking { say("liftBack"); a.phase = .coming; backFromFuel(); a.plan = nil } else { standBy(&a, down: true) }
        return true
    }
    /// On the ground after handing people over, with someone still missing and too little fuel to go back: the same airport may have some.
    var deckFuel: Reply? {
        guard story.release?.isDown == true, isLooking, state.handover == nil, let f = story.air?.field, f.hasJetFuel, let a = story.assets.last(where: { $0.kind == .helicopter }), a.position.distance(to: f.position) < 100,
              state.clock > heloLeaves(a), canFuel(f, a, wait: 0), isWorthFuel(f, a) else { return nil }
        return fuelReply(f, a, from: datum ?? a.position)
    }
    /// Going for fuel or taking it on, and coming back.
    var isAwayForFuel: Bool { state.flight?.fuel?.field != nil }
    /// On the ground with the truck beside it.
    public var isRefueling: Bool { state.flight?.fuel?.landed != nil }
}

extension Lesson {
    static let fuel = Lesson(id: "fuel", title: "When the aircraft runs low", steps: [
        "Bingo fuel is a pilot's word. It means there is just enough left to get home with some to spare. When they say it, they leave, whatever they are doing.",
        "An airport near your search can save most of the flight home and back. But someone has to be there to pump the fuel, and small airports keep short hours.",
        "So think ahead. While the aircraft is away, your boat is the only one looking. Have it search the best water.",
        "A crew can only fly so long in one day, about eight hours. One stop for fuel usually uses that up.",
    ], sources: ["Air Operations Manual M3710.1F, A.2.a and table 3-2", "airnav.com, each airport's hours"], kinds: Set(CaseKind.allCases).subtracting([.tug, .disabled, .cruise]), priority: { g, _ in
        guard let s = g.state.flight, let a = s.assets.last(where: { $0.kind == .helicopter && $0.isOut }) else { return 0 }
        return s.fuel?.field != nil || a.phase == .searching && g.clock > g.heloLeaves(a) - 1800 ? 88 : 12
    }, here: { g, _ in
        guard let s = g.state.flight, let a = s.assets.last(where: { $0.kind == .helicopter && $0.phase == .searching }) else { return nil }
        let m = Int(((g.heloLeaves(a) - g.clock) / 300).rounded()) * 5; return m > 0 ? "Rescue 6033 can search for about \(m) more minutes." : nil
    }, isUnvoiced: true)
}
