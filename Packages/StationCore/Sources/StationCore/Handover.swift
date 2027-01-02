import Foundation

/// Where a boat can meet an ambulance. All are real harbors with road access.
/// SOURCE: an ambulance met the boat at Station Ludington in a 2018 rescue (content.govdelivery.com/accounts/USDHSCG/bulletins/1f98199).
/// Pentwater and Manistee as other choices, and five minutes for a crew to set off, are GUESSES.
public enum Landing: Int, Codable, CaseIterable, Sendable {
    case ludington, pentwater, manistee
    public var name: String { let all = switch Coast.now.id { case .ludington: ["Station Ludington", "Pentwater", "Manistee"]; case .marquette: ["Station Marquette", "Presque Isle Harbor", "Big Bay"]; case .littlecreek: ["Station Little Creek", "Lynnhaven Inlet", "Cape Charles"]; default: Coast.now.event!.landings }; return all[rawValue] }
    /// The way it is said on the radio.
    var spoken: String { Script.list("landing")[rawValue] }
    /// The station's own dock, or the entrance of the other harbors.
    public var position: Vec { self == .ludington ? Place.dock : Coast.now.landings[rawValue] }
    /// From County's call until it is at the dock.
    var ambulanceMinutes: Double { 5 + driveMinutes }
    /// By the roads in `Roads`, at an ordinary speed for each class of road.
    var driveMinutes: Double { Coast.now.driveMinutes[rawValue] }
}

/// From the moment someone is aboard until the medics have them.
/// SOURCE: crews tell the station the patient's condition, and the station calls the local emergency services (Boat Crew Seamanship
/// Manual, COMDTINST M16114.5C, chapter 5, A.1). The order of the calls is a GUESS.
public struct Handover: Codable, Equatable, Sendable {
    /// 0 is 29500, 1 the Marine Patrol, 2 Harbor One, 3 the boat from Manistee, 4 the one from Muskegon.
    public let boat: Int
    let found: Double, condition: Int, call: Int
    public internal(set) var landing: Landing?
    /// Where 29500 has been told to bring them, and when. Asking for an ambulance never moves the boat, and bringing the boat in never
    /// calls one (Heather). Added in build 11.
    public internal(set) var course: Landing?
    var ordered: Double?
    /// When the player called County, and when the ambulance gets to the dock.
    public internal(set) var asked: Double?, ambulance: Double?
    var isThere = false, moored: Double?
    /// 29500 knows that an ambulance is coming, and has said that it is at the dock without one. Added in build 13.
    var told: Bool?, waited: Bool?
    /// When the medics took over, if the case is still open because of others. Added in build 11.
    var given: Double?
    /// The fastest meeting the player could have picked, and the one they did pick, as clock times.
    var best: Double?, picked: Double?
    /// The two local boats always come to the station. The others say where they are.
    var namesPlace: Bool { boat == 0 || boat > 2 }
}

extension Game {
    /// Minutes of first aid on scene before the boat runs in, and at the dock before the crew signs off. GUESS.
    private static let aboard = 3.0 * 60, atDock = 3.0 * 60
    /// How long the crew waits to be told where to go, and then at the dock before it calls an ambulance itself. GUESSES.
    private static let patience = 6.0 * 60, dockPatience = 2.0 * 60

    /// Someone is aboard. The crew says how they are, and the player is asked where to send the ambulance.
    func begin(_ boat: Int, _ condition: Int, call: Int) {
        state.handover = Handover(boat: boat, found: state.clock, condition: condition, call: call)
        state.phone?.mode = .over; state.queue = []; state.prompt = nil; state.waiting = nil; state.talk = nil
        if boat != 0 { state.handover!.course = .ludington }        // the local boats go home by themselves
        // A boat from another station goes to whichever landing it reaches first.
        if boat > 2, let near = Landing.allCases.compactMap({ l in runIn(to: l).map { (l, $0) } }).min(by: { $0.1 < $1.1 }) { state.handover!.course = near.0 }
        // Everyone else can stop looking.
        if boat != 0 {
            boatIsFree()
        }
        state.plan = nil
        for (i, o) in [(1, Patrol.Owner.sheriff), (2, .city)] where i != boat {
            guard let p = state[keyPath: o.place], p.isOut || [.asked, .preparing].contains(p.phase) else { continue }
            state[keyPath: o.place]!.route = Router.route(from: p.position, to: o.dock) ?? [o.dock]
            state[keyPath: o.place]!.phase = p.isOut ? .returning : .home
        }
        // An ambulance already waiting for the first ones found meets the last as well.
        if let due = state.story?.early, boat == 0 {
            state.handover!.landing = .ludington; state.handover!.asked = state.clock; state.handover!.ambulance = max(due, state.clock + 60)
        }
        askLanding()
    }
    /// 29500 can go where it is told. The two local boats run home.
    func landings() -> [(landing: Landing, arrives: Double)] {
        guard let h = state.handover else { return [] }
        let all = Landing.allCases.compactMap { l in runIn(to: l).map { (landing: l, arrives: $0) } }
        if h.boat > 2 { return all.filter { $0.landing == h.course ?? .ludington } }
        guard let home = all.first else { return [(.ludington, state.clock)] }
        guard h.boat == 0, let other = all.dropFirst().min(by: { $0.arrives < $1.arrives }) else { return [home] }
        return [home, other]
    }
    private func runIn(to l: Landing) -> Double? {
        guard let h = state.handover else { return nil }
        let from = position(of: h.boat), seas = state.weather.seasFeet(state.clock), speed = carrierSpeed(h.boat) ?? (h.boat == 0 ? transitKnots(seasFeet: seas) : smallKnots(seasFeet: seas)) * Unit.knot
        guard let r = Router.route(from: from, to: l.position) else { return nil }
        return max(state.clock, h.found + Self.aboard) + Router.time(from: from, r, speed: speed)
    }
    /// Where the boat with the patient is, as the chart draws it.
    public var rescuer: Vec? { state.handover.map { h in h.boat == 0 ? shownBoat.position : h.boat > 2 ? position(of: h.boat) : shownHelpers.first { $0.owner == (h.boat == 1 ? .sheriff : .city) }?.position ?? position(of: h.boat) } }
    /// When the ambulance is expected at the landing, from County, and whether it is there.
    public var ambulance: (landing: Landing, due: Double, isThere: Bool)? { state.handover.flatMap { h in h.landing.flatMap { l in h.ambulance.map { (l, $0, h.isThere) } } } }
    private func position(of boat: Int) -> Vec { boat == 0 ? state.boat.position : boat > 2 ? carrier(boat).map { neighbors[$0].position } ?? state.boat.position : (boat == 1 ? state.patrol : state.harborOne)?.position ?? state.boat.position }
    /// Two separate orders, on one list until both are given.
    func askLanding(boat: Bool = true, medic: Bool = true) {
        guard let h = state.handover else { return }
        let now = state.clock, all = landings(), l = h.landing ?? h.course, open = l.map { l in all.filter { $0.landing == l } } ?? all
        func minutes(_ s: Double) -> Int { max(1, Int((s / 60).rounded())) }
        var r: [Reply] = []
        if medic, h.ambulance == nil {
            r += (open.isEmpty ? Array(all.prefix(1)) : open).map { Reply(label: "Ambulance to \($0.landing.name), there in \(minutes($0.landing.ambulanceMinutes * 60)) min", line: "medicAsk", effect: [.ludington, .pentwater, .manistee][$0.landing.rawValue]) }
        }
        if boat, h.boat == 0, h.course == nil {
            r += open.map { Reply(label: "Bring them to \($0.landing.name), \(minutes($0.arrives - now)) min", line: "boatTo", effect: .story, tag: "boatTo\($0.landing.rawValue)") }
        }
        guard !r.isEmpty else { return }
        ask(h.call, r); holdOpen(h.call)
    }
    func medicAvailable() -> (allowed: Bool, note: String) {
        guard let h = state.handover else { return (false, "Nobody is aboard.") }
        guard let l = h.landing, let at = h.ambulance else { return (true, h.moored == nil ? "It meets the boat where you say." : "The boat is at the dock, waiting for one.") }
        return (false, h.isThere ? "The ambulance is at \(l.name)." : h.asked == nil ? "The crew called one from the dock." : "Going to \(l.name). There by about \(Clock.text(at)).")
    }
    func bringInAvailable() -> (allowed: Bool, note: String) {
        guard let h = state.handover, h.boat == 0 else { return (false, "The other boat has them.") }
        return h.course.map { (false, h.moored == nil ? "Heading for \($0.name)." : "At \($0.name).") } ?? (true, "Pick where. An ambulance is a separate order.")
    }
    func boatReply(_ r: Reply) {
        guard let h = state.handover, h.course == nil, let l = Landing(rawValue: Int(String(r.tag!.last!)) ?? 0) else { return }
        // Orders given together get one answer (Heather). County's yes goes out with the order when it is already in, and an answer still owed is part of this one.
        let coming = h.landing != nil && h.asked != nil && h.told != true && state.messages.contains { $0.line == "medicYes" && $0.time >= h.asked! }
        if coming { state.queue.removeAll { $0.event == .medicTell }; state.handover!.told = true }
        state.queue.removeAll { $0.event == .medicRoger }
        say(coming ? "boatToMedic" : "boatTo", ["landing": l.spoken]); state.handover!.ordered = state.clock; head(for: l); later("boatToRoger", in: answerTime()); askLanding()
    }
    private func head(for l: Landing) {
        state.handover!.course = l; state.boat.route = Router.route(from: state.boat.position, to: l.position) ?? [l.position]
    }
    func callAmbulance(to l: Landing) {
        guard var h = state.handover, h.asked == nil, h.ambulance == nil else { return }
        let t = state.clock, choices = landings()
        func meets(_ c: (landing: Landing, arrives: Double)) -> Double { max(c.arrives, t + c.landing.ambulanceMinutes * 60) }
        let boat = choices.first { $0.landing == l }
        h.landing = l; h.asked = t; h.ambulance = t + l.ambulanceMinutes * 60 + 30
        h.best = choices.map(meets).min(); h.picked = boat.map(meets)
        state.handover = h
        say("medicAsk", ["landing": l.spoken, "state": Script.list("state")[h.condition], "eta": Self.eta((boat?.arrives ?? t) - t)])
        schedule(.medicYes, in: answerTime()); askLanding()
    }
    /// The nearest thing a watchstander would say.
    static func eta(_ seconds: Double) -> String {
        let m = [5.0, 10, 20, 30, 45, 60, 90], i = m.indices.min { abs(m[$0] - seconds / 60) < abs(m[$1] - seconds / 60) }!
        return Script.list("eta")[i]
    }
    func handleMedic(_ e: Scheduled.Event) {
        guard let h = state.handover, let l = h.landing else { return }
        switch e {
        case .medicYes: say("medicYes", ["landing": l.spoken]); schedule(.medicTell, in: 8)
        case .medicTell:
            guard h.told != true, h.given == nil else { return }
            // One order at a time: 29500 answers the last one first.
            if h.boat == 0, state.queue.contains(where: { $0.tag == "boatToRoger" }) { schedule(.medicTell, in: 5); return }
            state.handover!.told = true; say(["medicTell", "patrolMedic", "harborMedic", "manisteeMedic", "muskegonMedic", "boat2Medic"][h.boat], h.namesPlace ? ["landing": l.spoken] : [:]); if h.boat == 0 { schedule(.medicRoger, in: answerTime()) }
        default: say("medicHeard")
        }
    }
    /// Runs the boat in, brings the ambulance, and closes the case once the medics have the patient.
    func moveHandover(_ dt: Double) {
        guard var h = state.handover else { return }
        let t = state.clock
        if let at = h.ambulance, t >= at, !h.isThere {
            // Once the boat is alongside, its crew sees the ambulance for itself and County has nothing new to say.
            h.isThere = true; state.handover = h; if h.moored == nil { say("medicThere", ["landing": h.landing!.spoken]) }
        }
        guard t >= h.found + Self.aboard else { return }
        if h.course == nil {
            // Told nothing, the crew takes them to the ambulance, or home.
            guard t >= h.found + Self.patience else { return }
            let l = h.landing ?? .ludington; say("boatGoes", ["landing": l.spoken]); head(for: l); h = state.handover!; askLanding()
        }
        if h.moored == nil, sail(h, dt) {
            h.moored = t
            if h.ambulance == nil || h.ambulance! > t + 60 {
                h.waited = true; say((h.ambulance == nil ? ["dockNone", "patrolNone", "harborNone", "manisteeNone", "muskegonNone", "boat2None"] : ["dockWaits", "patrolWaits", "harborWaits", "manisteeWaits", "muskegonWaits", "boat2Waits"])[h.boat], h.namesPlace ? ["landing": h.course!.spoken] : [:])
            }
            state.handover = h
        }
        // Nobody called County, so the crew does it from the dock.
        if let m = h.moored, h.ambulance == nil, t >= m + Self.dockPatience {
            h.landing = h.course ?? .ludington; h.ambulance = t + h.landing!.ambulanceMinutes * 60; state.handover = h
            takeBack { $0.replies.contains { $0.line == "medicAsk" } }; say("medicYes", ["landing": h.landing!.spoken])
        }
        guard h.given == nil, let m = h.moored, h.isThere, t >= max(m, h.ambulance!) + Self.atDock else { return }
        // A boat that has said it is moored doesn't say so again.
        if h.waited == true { say(["handoverThen", "patrolThen", "harborThen", "manisteeThen", "muskegonThen", "boat2Then"][h.boat]) } else { say(["handover", "patrolHandover", "harborHandover", "manisteeHandover", "muskegonHandover", "boat2Handover"][h.boat], h.namesPlace ? ["landing": h.landing!.spoken] : [:]) }
        let o: Outcome = isBay ? bayOutcome(max(h.condition, state.kind == .rocks ? story.worst ?? 0 : 0)) : state.kind?.hasTwoSearches == true || state.kind == .fire || state.kind == .hoax ? (state.story?.worst == 2 ? .someLost : .allFound) : [.foundWell, .foundPoor, .foundDeceased][h.condition]
        state.handover!.given = t; finish(o)
    }
    /// One step toward the landing. True once it is there.
    private func sail(_ h: Handover, _ dt: Double) -> Bool {
        let goal = (h.course ?? h.landing ?? .ludington).position, open = smallKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot
        if h.boat == 0 {
            if state.boat.route.isEmpty { state.boat.route = Router.route(from: state.boat.position, to: goal) ?? [goal] }
            guard follow(open * dt, speed: open) else { return false }
            state.boat.speedKnots = 0; return true
        }
        if h.boat > 2 { return sailNeighbor(h.boat, to: goal, dt) }
        let place = (h.boat == 1 ? Patrol.Owner.sheriff : .city).place
        guard var p = state[keyPath: place] else { return true }
        let speed = Harbor.speed(open, at: p.position, goingIn: true)
        let way = Router.route(from: p.position, to: goal)?.first ?? goal, d = p.position.distance(to: way), step = speed * dt
        if d > 1 { p.heading = p.position.bearing(to: way) }
        p.speedKnots = speed / Unit.knot; p.gallons -= dt / 3600 * Tuning.patrolGallonsPerHour(p.speedKnots)
        p.position = d <= step ? way : p.position + (way - p.position) * (step / d)
        let there = p.position.distance(to: goal) < 1; if there { p.speedKnots = 0 }
        state[keyPath: place] = p; return there
    }
}
