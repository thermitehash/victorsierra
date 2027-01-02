import Foundation

// What Rescue 6033 does once it has found someone: who goes in to get them, where it takes them, and the ambulance that meets it there.

/// Where the aircraft hands people over.
/// SOURCES: it takes survivors to the nearest airport, where an ambulance waits: Pellston in July 2025 (dvidshub.net/news/544074) and
/// Menominee (nbc26.com, "man from Lake Michigan after sailboat capsizes"). Patients flown to its own field went on to the hospital in
/// Traverse City by ambulance (USDHSCG bulletins 189a20e and 18e5b32). Mason County Airport: 43.9625 north, 86.4079 west, two miles
/// northeast of Ludington, runways of 5,003 and 3,503 feet (airnav.com/airport/KLDM). The Ludington hospital has a pad, but it is 44 feet
/// across (airnav.com/airport/3MI4) and this aircraft's rotor is wider than that, so it isn't offered.
public enum Airfield: Int, Codable, CaseIterable, Sendable {
    /// The first stands for the airport nearest the station at every coast. Saved by number, so new ones go at the end.
    case mason, traverse, manistee, muskegon, manitowoc, frankfort, munising, accomack, newportNews
    /// The second airport near a place that only weekly events use.
    case farther
    public var name: String { Script.shown(["Mason County Airport", "Traverse City", "Manistee airport", "Muskegon airport", "Manitowoc airport", "Frankfort airport", "Munising airfield", "Accomack airport", "Newport News airport", Coast.now.event?.airports.last?.name ?? ""][rawValue]) }
    var spoken: String { self == .manistee ? Script.list("fields")[2] : isFar ? Script.list("airport")[Self.here.firstIndex(of: self)!] : Script.list("airfield")[rawValue] }
    public var position: Vec {
        switch self {
        case .mason: break
        case .traverse: return Place.airStation
        case .manistee: return Self.blacker
        case .muskegon: return Self.muskegonCounty
        case .manitowoc: return Self.manitowocCounty
        case .frankfort: return Self.dowMemorial
        case .munising: return Self.hanley
        case .accomack: return Self.accomackCounty
        case .newportNews: return Self.williamsburg
        case .farther: return Coast.now.event?.airports.last?.position ?? Place.airStation
        }
        return switch Coast.now.id { case .ludington: Self.masonCounty; case .marquette: Self.sawyer; case .littlecreek: Self.norfolk; default: Coast.now.event!.airports[0].position }
    }
    /// SOURCE: Manistee County-Blacker Airport, three miles northeast of Manistee, runways of 5,501 and 2,721 feet (airnav.com/airport/KMBL).
    private static let blacker = Place.c.position(latitude: 44.2725, longitude: -86.2469)
    private static let masonCounty = Place.c.position(latitude: 43.9625, longitude: -86.4079)
    /// SOURCE: Sawyer International Airport, south of Marquette, one runway of 12,366 feet (airnav.com/airport/KSAW).
    private static let sawyer = SeaChart.marquette.position(latitude: 46.3536, longitude: -87.3954)
    /// SOURCE: Norfolk International Airport, 36.8946 north, 76.2012 west (airnav.com/airport/KORF). Real crews often fly patients straight to a hospital in
    /// Norfolk. The airport is used here so that an ambulance still has to be asked for. GUESS.
    private static let norfolk = SeaChart.littlecreek.position(latitude: 36.8946, longitude: -76.2012)
    // SOURCE for the next six: airnav.com, KMKG, KMTW, KFKS, 5Y7, KMFV and KPHF.
    private static let muskegonCounty = Place.c.position(latitude: 43.1677, longitude: -86.2354), manitowocCounty = Place.c.position(latitude: 44.1288, longitude: -87.6806), dowMemorial = Place.c.position(latitude: 44.6252, longitude: -86.2009)
    private static let hanley = SeaChart.marquette.position(latitude: 46.3541, longitude: -86.6210)
    private static let accomackCounty = SeaChart.littlecreek.position(latitude: 37.6469, longitude: -75.7610), williamsburg = SeaChart.littlecreek.position(latitude: 37.1319, longitude: -76.4930)
    /// Five minutes to set off, as at the docks (GUESS), and the drive by the roads in `Roads`. Traverse City's and Norfolk's drives are GUESSES.
    var ambulanceMinutes: Double { 5 + driveMinutes }
    /// The six newest are GUESSES: a town ambulance a few miles away.
    var driveMinutes: Double { if let e = Coast.now.event, self != .traverse { return e.airports[self == .farther ? 1 : 0].driveMinutes }; return rawValue > 2 ? [.munising: 8, .accomack: 12][self] ?? 7 : self == .mason ? [.ludington: 6, .marquette: 19, .littlecreek: 3][Coast.now.id]! : self == .traverse ? 6 : 4 }
}

extension Story {
    /// The aircraft is over someone, and the station is asked whether the swimmer goes in now or it holds for 29500.
    struct Hold: Codable, Equatable { var asked: Double, isHolding = false, until: Double }
    /// People aboard the aircraft.
    struct Lift: Codable, Equatable {
        var count: Int, worst: Int
        /// When the question of where to take them was put to the player, and where they are going.
        var asked: Double?, goal: Airfield?, stays = false, landed: Double?
        /// When the ambulance gets there.
        var medic: Double?
        /// How the case ends once they are handed over.
        var outcome: Outcome?
        /// When the ambulance crew took over, with the aircraft staying until the medical helicopter has been.
        var handed: Double?
    }
    /// What the review and the closing list need to know about it afterwards.
    struct Air: Codable, Equatable { var chose = true, held = false, cutShort = false, wait: Double?, handed: Int = 0, field: Airfield?, at: Double? }
}

extension Tuning {
    /// How long the crew waits for an answer before it decides. GUESSES. With someone in a bad way it waits half as long.
    static let swimmerAnswer = 75.0, airfieldAnswer = 180.0
    /// The longest it holds over someone for a boat, and how long before their strength goes that the pilot stops waiting. GUESSES.
    static let longestHold = 25 * 60.0, weakBefore = 5 * 60.0
    static let airfieldTurnover = 3 * 60.0
}

extension Game {
    // MARK: Swimmer, or hold for the boat

    /// SOURCE: "The decision to deploy a rescue swimmer is initiated by the pilot-in-command, but the rescue swimmer has the authority to
    /// decline" (SAR Addendum M16130.2D, 5.8.1.2). So the station says what it would like, and the pilot can overrule it for a survivor
    /// who can't wait. SOURCE for the swimmer going to people in the water day or night: the same, 5.8.1.
    private func isWeak(_ t: Target) -> Bool { t == .person && state.clock > state.truth.exhaustion - Tuning.weakBefore }
    /// Minutes until 29500 could be there. Nil when it can't come.
    func boatMinutes(to p: Vec) -> Double? {
        let b = state.boat, knots = transitKnots(seasFeet: state.weather.seasFeet(state.clock))
        guard state.handover == nil, let r = Router.route(from: b.isOut ? b.position : Place.dock, to: p) else { return nil }
        let run = Router.time(from: b.isOut ? b.position : Place.dock, r, speed: knots * Unit.knot) / 60
        switch b.phase {
        case .transit, .searching, .standingBy, .investigating: return run
        case .preparing: return run + max(0, b.until - state.clock) / 60
        case .moored: return available(.launch).allowed ? run + 10 : nil
        default: return nil
        }
    }
    /// True when the player is asked. Someone weak is not left waiting for an answer.
    func askSwimmer(_ t: Target, at p: Vec) -> Bool {
        guard [.person, .raft, .toy].contains(t), !isWeak(t) else { return false }
        story.hold = .init(asked: state.clock, until: state.clock + Tuning.swimmerAnswer)
        say(t == .raft ? "heloAskRaft" : "heloAskPerson", place(p)); putSwimmer(t, p); return true
    }
    private func putSwimmer(_ t: Target, _ p: Vec) {
        guard let id = state.messages.last(where: { $0.line == "heloAskRaft" || $0.line == "heloAskPerson" })?.id else { return }
        var r = [Reply(label: "Deploy the swimmer", line: "heloDeploy", effect: .story, tag: "swimIn")]
        if let m = boatMinutes(to: p) { r.append(Reply(label: "\(state.boat.isOut ? "Hold over them" : "Launch and hold") for 29500, \(Int(max(1, m).rounded())) min", line: "heloHold", effect: .story, tag: "swimHold")) }
        ask(id, r); holdOpen(id)
    }
    func swimmerReply(_ tag: String) {
        guard let i = story.assets.lastIndex(where: { $0.kind == .helicopter && $0.phase == .working }), let t = story.assets[i].sighted, story.hold != nil else { return }
        if tag == "swimIn" { say("heloDeploy"); later("swimRoger", in: answerTime()); var a = story.assets[i]; hoist(&a, t); story.assets[i] = a; return }
        say("heloHold"); later("holdRoger", in: answerTime())
        if state.boat.phase == .moored { perform(.launch) }
        story.hold!.isHolding = true; story.hold!.until = state.clock + Tuning.longestHold; story.air = story.air ?? .init(); story.air!.held = true
    }
    private func hoist(_ a: inout Asset, _ t: Target) {
        story.hold = nil; takeBack { $0.replies.contains { $0.tag == "swimIn" } }
        a.until = state.clock + (3 + Tuning.hoistMinutes * Double(t == .raft ? raftCount : 1)) * 60
    }
    /// One tick of holding overhead. The aircraft guides 29500 straight to them.
    func moveHold(_ a: inout Asset, _ t: Target) {
        guard let h = story.hold else { return }
        let now = state.clock; a.position = place(of: t); a.speedKnots = 0
        if t == .raft ? story.raftFound != nil : state.isRescued || state.handover != nil { story.hold = nil; a.sighted = nil; a.phase = .searching; a.plan = nil; return }
        let lost = h.isHolding && [.returning, .moored, .recovering].contains(state.boat.phase)
        if isWeak(t) || now >= h.until || lost { if h.isHolding { story.air?.cutShort = isWeak(t) }; say("heloGoes"); hoist(&a, t); return }
        guard h.isHolding else { return }
        guideBoat(to: t, at: a.position)
    }
    /// The aircraft holds over someone and brings 29500 straight to them.
    func guideBoat(to t: Target, at p: Vec) {
        leadBoat(to: p)
        guard [.standingBy, .transit, .searching].contains(state.boat.phase) || state.boat.phase == .investigating && state.falseSighting else { return }
        takeBackTeam(); story.lead = .init(time: state.clock - Tuning.leadPause + 20)
        state.plan = nil; state.boat.sighted = t; state.falseSighting = false; state.boat.spot = p; state.boat.leftOff = nil; state.boat.phase = .investigating
        state.boat.until = state.clock + max(60, (boatMinutes(to: p) ?? 5) * 60)
        state.contacts = contacts + [Contact(boat: 0, time: state.clock, position: p)]
    }

    // MARK: Where to take them

    /// People are aboard the aircraft. Build 10 sent it home on the next tick, before anyone could say where the ambulance would be.
    func takeUp(_ n: Int, _ how: Int, _ end: Outcome? = nil) {
        var l = story.lift ?? .init(count: 0, worst: 0)
        l.count += n; l.worst = max(l.worst, how); l.stays = false; l.goal = nil; l.asked = nil; l.outcome = end ?? l.outcome
        story.lift = l; story.air = story.air ?? .init()
    }
    private var someoneMissing: Bool { state.kind?.hasTwoSearches == true && (story.found == nil || story.raftFound == nil) }
    private var liftCall: Int { state.messages.last { $0.speaker == .helo }?.id ?? state.messages.last!.id }
    private func flying(to f: Airfield, from a: Asset) -> Double { a.position.distance(to: f.position) / (Tuning.heloKnots * Unit.knot) }
    private func putLift(_ a: Asset) {
        guard let l = story.lift else { return }
        func by(_ f: Airfield) -> Int { Int(max(1, (flying(to: f, from: a) / 60).rounded())) }
        func to(_ f: Airfield) -> Reply { Reply(label: "\(f.name), \(by(f)) min", line: "liftTo", effect: .story, tag: "lift\(f.rawValue)") }
        // The nearest airport, and the next one when it is only a few minutes more.
        let near = closest(a), next = near.dropFirst().filter { by($0) <= by(near[0]) + 5 }.prefix(1)
        var r = state.kind == .tug ? isMasonShut ? [] : [to(.mason)] : [to(near[0])] + next.map(to)
        // With the nearest one under low cloud, the next one along the coast.
        if state.kind == .tug { r.append(Reply(label: "\(Airfield.manistee.name), \(by(.manistee)) min", line: "liftTo", effect: .story, tag: "lift2")) }
        // Marquette has the big hospital of its region itself. The long way round is only for someone who needs the bigger hospital.
        if l.worst > 0, Coast.now.id == .ludington { r.append(Reply(label: "Traverse City, bigger hospital. \(Int(max(1, (flying(to: .traverse, from: a) / 60).rounded()))) min", line: "liftTo", effect: .story, tag: "lift1")) }
        if l.worst == 0, someoneMissing { r.append(Reply(label: "Keep them aboard and search on", line: "liftStay", effect: .story, tag: "liftStay")) }
        ask(liftCall, r); holdOpen(liftCall)
    }
    /// The airports where an ambulance can come, the nearest to the aircraft first.
    private func closest(_ a: Asset) -> [Airfield] { Airfield.here.filter { $0.meetsAmbulance(state.weather) }.sorted { a.position.distance(to: $0.position) < a.position.distance(to: $1.position) } }
    /// A line about an airport. Those without recordings of their own share one that takes any name.
    private func sayLift(_ line: String, _ f: Airfield, _ values: [String: String] = [:]) {
        let far = f.isFar && state.kind != .tug
        say(far ? "far" + line.dropFirst(4) : line, values.merging([far ? "airport" : "airfield": f.spoken]) { $1 })
    }
    func liftReply(_ tag: String) {
        guard story.lift != nil, let i = story.assets.lastIndex(where: { $0.kind == .helicopter }) else { return }
        if tag == "liftStay" { say("liftStay"); story.lift!.stays = true; later("liftStayRoger", in: answerTime()); return }
        if tag == "liftMedic" || tag == "liftMedicBoth" {
            if let g = story.lift!.goal { ambulance(to: g, story.assets[i]); if tag == "liftMedicBoth", offersMedevac(g) { askMedevac(g) } }
            return
        }
        let f = Int(tag.dropFirst(4)).flatMap(Airfield.init) ?? .mason
        sayLift("liftTo", f); later("liftRoger", in: answerTime()); var a = story.assets[i]; go(&a, f); story.assets[i] = a; askAirMedic()
    }
    /// Sending the aircraft somewhere never calls an ambulance, and calling one never moves the aircraft (Heather).
    func askAirMedic() {
        guard let l = story.lift, let g = l.goal, l.medic == nil else { return }
        let second = state.handover != nil || story.early != nil
        // With two answers each has to fit on one line.
        let both = offersMedevac(g), what = "Send \(second ? "a second" : "an") ambulance"
        var all = [Reply(label: both ? what : "\(what) to \(g.name)", line: "liftCounty", effect: .story, tag: "liftMedic")]
        if both { all.append(Reply(label: "Add a medical helicopter", line: "liftCounty", effect: .story, tag: "liftMedicBoth")) }
        ask(liftCall, all); holdOpen(liftCall)
    }
    var needsAirMedic: Bool { state.flight?.lift.map { $0.goal != nil && $0.medic == nil } ?? false }
    private func go(_ a: inout Asset, _ f: Airfield) { story.lift!.goal = f; story.air?.field = f; a.phase = .leaving; a.plan = nil; a.route = [f.position] }
    /// Mason County's dispatcher sends the one at Ludington. The one at Traverse City goes through Sector.
    private func ambulance(to f: Airfield, _ a: Asset) {
        guard let l = story.lift, l.medic == nil else { return }
        story.lift!.medic = state.clock + (f.ambulanceMinutes + 0.5) * 60
        let second = state.handover != nil || story.early != nil
        later(f == .traverse ? "liftSector" : f.isFar && state.kind != .tug ? "liftFarSector" : "liftCounty" + (second ? "2" : ""), in: 1)
    }
    /// Radio and telephone calls that follow. They carry on while 29500 is running in with somebody else.
    func liftEvent(_ tag: String) {
        guard let l = story.lift else { if tag == "swimRoger" || tag == "holdRoger" { say(tag) }; return }
        let a = story.assets.last { $0.kind == .helicopter }, f = l.goal ?? .mason, eta = Self.eta(a.map { flying(to: f, from: $0) } ?? 300)
        switch tag {
        case "liftRoger": sayLift(tag, f)
        // Another county's ambulance. Sector passes it on.
        case "liftFarSector": say("farSector", ["eta": eta, "airport": f.spoken]); later("liftFarSectorYes", in: answerTime() + 2)
        case "liftFarSectorYes": say("farSectorYes")
        case "liftCounty", "liftCounty2": say("liftCounty", ["which": Script.list("which")[tag == "liftCounty" ? 0 : 1], "eta": eta, "airfield": f.spoken]); later("liftCountyYes", in: answerTime() + 2)
        case "liftSector": say(tag, ["eta": eta]); later("liftSectorYes", in: answerTime() + 2)
        default: say(tag)
        }
    }
    /// One tick with people aboard. True when it has done the aircraft's moving.
    func moveLift(_ a: inout Asset, _ dt: Double) -> Bool {
        guard var l = story.lift, a.phase != .working else { return false }
        let t = state.clock
        if let f = l.goal {
            guard let down = l.landed else {
                if f == .mason, isMasonShut, a.position.distance(to: f.position) > 4 * Unit.nm {
                    // Below minimums before it got there, so it has to be sent somewhere else, and so does the ambulance.
                    more.diverted = true; l.goal = nil; l.medic = nil; l.asked = nil; story.lift = l; a.route = []; a.speedKnots = 0
                    takeBack { $0.replies.contains { $0.tag == "liftMedic" } }; say("tgDivert"); return true
                }
                if Self.step(&a, Tuning.heloKnots, dt) {
                    l.landed = t; a.phase = .waiting; a.speedKnots = 0
                    // Nobody sent one, so it is called from the field.
                    if l.medic == nil { l.medic = t + f.ambulanceMinutes * 60; takeBack { $0.replies.contains { $0.tag == "liftMedic" } } }
                    story.air?.wait = max(0, l.medic! - t); story.lift = l
                    if l.medic! > t + 60 { sayLift("liftWaits", f) }
                }
                return true
            }
            guard t >= max(down, l.medic ?? down) + Tuning.airfieldTurnover else { return true }
            if l.handed == nil { sayLift("liftDone", f, ["count": String(l.count)]); story.air?.handed += l.count; story.air?.at = t }
            // With nothing else to do, it stays on the ground with them until the medical helicopter has been, and the case stays open.
            if l.outcome != nil, awaitsMedevac { l.handed = l.handed ?? t; story.lift = l; return true }
            story.lift = nil
            a.phase = .leaving; a.route = [Tuning.heloHome]
            if let o = l.outcome { close(state.kind == .tug ? tugOutcome(t) : o); return true }
            if someoneMissing, state.handover == nil, f != .traverse, t < heloLeaves(a) { say("liftBack"); a.phase = .coming; story.brief = briefing(); a.plan = nil }
            else if f != .traverse { standBy(&a, down: true) }
            return true
        }
        // Searching on with them aboard, until that is over or the fuel is.
        if l.stays {
            if someoneMissing, t <= heloLeaves(a), state.handover == nil { return false }
            l.stays = false; l.asked = nil; story.lift = l; say(someoneMissing && state.handover == nil ? "liftBingo" : "liftWhere")
        }
        if !isAsked(liftCall) { putLift(a) }
        if l.asked == nil, state.prompt?.messageID == liftCall { l.asked = t; story.lift = l }
        if let asked = l.asked {
            if t >= asked + (l.worst > 0 ? 0.5 : 1) * Tuning.airfieldAnswer {
                takeBack(from: .helo); story.air?.chose = false
                let near: Airfield = state.kind == .tug ? isMasonShut ? .manistee : .mason : closest(a)[0]
                sayLift(l.worst > 0 ? "liftUrgent" : "liftGoes", near); go(&a, near); askAirMedic(); return true
            }
        }
        // While it waits for the answer it searches on if someone is missing, and otherwise holds where it is.
        a.speedKnots = 0; return !someoneMissing || state.handover != nil
    }
    /// The case is over once everyone is with the medics, on both sides.
    func finish(_ o: Outcome) {
        guard story.lift != nil else { close(o); return }
        story.lift!.outcome = o
        guard state.handover == nil else { return }
        if [.standingBy, .transit, .searching, .investigating].contains(state.boat.phase) { say("recall"); state.boat.sighted = nil; goHome() } else if state.boat.phase == .preparing { state.boat.phase = .moored }
        for o in [Patrol.Owner.sheriff, .city] {
            guard let p = state[keyPath: o.place], p.isOut || [.asked, .preparing].contains(p.phase) else { continue }
            state[keyPath: o.place]!.route = Router.route(from: p.position, to: o.dock) ?? [o.dock]
            state[keyPath: o.place]!.phase = p.isOut ? .returning : .home
        }
        state.plan = nil
    }

    /// The review's part about it, worth 8 points. Nil when the aircraft handed nobody over.
    func handing() -> Review.Item? {
        guard let a = state.flight?.air, a.handed > 0 else { return nil }
        let ready = (a.wait ?? 0) <= 120
        let place = a.chose ? (ready ? "You told it where to take them, and the ambulance was ready." : "You told it where to take them, but it had to wait for the ambulance.") : "You didn't say where to take them, so the pilot had to choose."
        return .init(title: "Once the aircraft had them", note: place + (a.cutShort ? " You had it hold for the boat, and the pilot had to stop waiting because the survivor was weakening." : ""), points: max(0, (a.chose ? 4 : 0) + (ready ? 4 : 1) - (a.cutShort ? 3 : 0)), outOf: 8)
    }

    // MARK: Closing out

    private var vesselName: String? { switch state.kind { case .disabled: "LAZY DAZE"; case .sinking: "SILVER LINING"; case .overdue: "WINDROSE"; case .pier: "EARLY RISER"; case .fire: "STARDUST"; default: bayVessel } }
    private var wentDown: Bool { state.kind == .fire && (wreck.map { $0.sunk != nil } ?? more.spreads) || state.kind?.hasTwoSearches == true && !story.isSecured && story.lostTouch != nil && state.clock > state.truth.separated }
    /// A boat left behind or gone down is passed to Sector, which warns other mariners.
    /// SOURCE for warning them of hazards by broadcast: 33 CFR 72.01-25, "Marine broadcast notice to mariners".
    func closeOut(_ o: Outcome) {
        guard state.story != nil else { return }
        // The boat that burned has been dealt with already.
        if wreck != nil { return }
        if wentDown, o != .relieved { say("closeSunk", place(state.truth.separation)); say("closeRoger") }
        else if o == .takenOff || state.kind == .fire { say("closeAdrift", place([.sinking, .fire].contains(state.kind) ? place(of: .powerboat) : state.truth.position)); say("closeRoger") }
    }
    /// What became of every boat, raft and aircraft in the case, for the end of the review.
    func accounts() -> [Review.Account] {
        guard isClosed, let o = state.outcome else { return [] }
        var all: [Review.Account] = []
        func add(_ who: String, _ what: String) { all.append(.init(who: Script.shown(who), what: Script.shown(what))) }
        if state.story == nil {
            add("THE KAYAK", "Found adrift by the Second Wind, which stayed with it.")
        }
        if let s = state.flight {
            if let v = vesselName {
                switch o {
                case _ where isBay: add(v, bayVesselFate(o))
                case _ where wreckFate != nil: add(v, wreckFate!)
                case .towedIn: add(v, "Towed in to \(s.choice?.landing.name ?? "Ludington").")
                case .takenOff: add(v, "Left adrift with nobody aboard. Sector is warning other boats.")
                case .aground: add(v, "Aground in the surf. Getting it off is up to the owner.")
                case .safeAshore: add(v, "Safe at \(s.harbor?.name ?? "its dock").")
                case .allFound where state.kind == .fire && !wentDown: add(v, "Burned out and adrift with nobody aboard. Sector is warning other boats.")
                default: add(v, wentDown ? "Went down. Sector has the position of the wreck." : "Not found. Boats in the area are asked to keep a lookout.")
                }
            }
            if state.kind == .tug { add("DOROTHY KANE", more.moored != nil ? "In at Ludington with her barge." : "Back on her course.") }
            if state.kind == .overboard { add("THOMAS HARLAN", "Released, and back on her way.") }
            if state.kind == .sinking, wentDown, o != .takenOff { add("THE LIFE RAFT", s.raftFound.map { "Found at \(Clock.text($0)). Everyone in it was taken off." } ?? "Not found.") }
            if s.airPump?.ordered != nil, s.pumpAt != nil { add("THE PUMP", s.pumped == true ? "Lowered by Rescue 6033. It kept the boat afloat." : "Lowered by Rescue 6033. It couldn't keep up.") }
            if let a = s.air, a.handed > 0, let f = a.field { add("RESCUE 6033", "Took \(a.handed) \(a.handed == 1 ? "person" : "people") to the medics at \(f.name)\(a.at.map { " at \(Clock.text($0))" } ?? "").") }
            else if s.assets.contains(where: { $0.kind == .helicopter && $0.phase != .getting }) { add("RESCUE 6033", "Released, and returning to Traverse City.") }
        }
        if let m = medevacFate { add("MEDICAL HELICOPTER", m) }
        for n in neighbors where n.wasSent {
            add(n.home.name, state.handover?.boat == n.home.carrier && state.handover?.moored != nil ? "Handed over at \((state.handover?.landing ?? .ludington).name)." : n.phase == .towing ? "Brought the Windrose in to Ludington." : n.phase == .home ? "Back at \(n.home.station)." : "Released, and returning to \(n.home.station).")
        }
        if state.log.launched != nil { add("29500", state.handover?.moored != nil && state.handover?.boat == 0 ? "Handed over at \((state.handover?.landing ?? .ludington).name)." : state.boat.isOut && state.boat.phase != .returning ? "Released, and returning to the station." : state.boat.isOut ? "On its way back to the station." : "At its dock.") }
        return all
    }
}
