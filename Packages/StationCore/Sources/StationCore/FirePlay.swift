import Foundation

/// What is left of the burning boat once everyone is off it. Heather: "When blue heron gets on scene why is our boat auto disregarded. They could
/// go pickup crew or help with fire." and "Same with harbor one it should continue to go fight fire. Also need to arrange tow for boat."
/// SOURCES: SAR Addendum M16130.2F, 4.4 (Atlantic Area extract): people come first; putting fires out is the job of the local fire service, and a
/// station's crew only helps it, or acts alone to save a life or on a fire just starting. In the news: a 29-foot boat took five off a cabin
/// cruiser near Pictured Rocks that burned to the waterline, and a salvage company fetched what was left (cbsnews.com/detroit). At Sault Ste. Marie
/// the fire boat put the fire out while the station's boats kept others clear, and the owner arranged the salvage (marinelink.com, 358141).
/// A boat off Seattle sank under tow after the fire boat had put it out (news.uscg.mil, 3990458).
struct Wreck: Codable, Equatable {
    /// Where the boat was when it was left, and when. It drifts on from there.
    var from: Vec, since: Double
    /// When it burns to the waterline and goes down if nobody puts the fire out. GUESS.
    var sinks: Double
    /// Seconds of water on the fire that it takes, and that it has had. GUESS.
    var needs: Double, had = 0.0
    var out: Double?, sunk: Double?
    /// A tow boat has it.
    var taken: Double?, tower: String?
    /// The broadcast notice to mariners has been asked for.
    var warned: Double?
    /// What 29500 was told to do: "relieve", "guard" or "home".
    var task: String?, isThere = false, alongside: Double?
    /// The people are ashore. The case waits for the boat.
    var ending: Outcome?, ended: Double?, asked: Double?, isSectors = false
    var isBurning: Bool { out == nil && sunk == nil }
    var isSettled: Bool { taken != nil || isSectors || sunk != nil && warned != nil }
}

extension Tuning {
    // All GUESSES: how long a 30-foot motorboat burns before it goes down, and how long one pump takes.
    static let burnsFast = 75.0...150.0, burnsSlowly = 200.0...380.0, pumpFast = 25.0...45.0, pumpSlowly = 9.0...18.0
    /// With 29500 keeping the smoke and other boats clear, the pump does more.
    static let pumpHelped = 1.25, takeAcrossMinutes = 6.0
    /// After the people are ashore Sector asks what becomes of the boat, and in the end takes it over.
    static let wreckAsk = 15.0 * 60, wreckTaken = 45.0 * 60
}

extension Game {
    var wreck: Wreck? { get { state.story?.more?.wreck } set { state.story?.more?.wreck = newValue } }
    /// The burning boat is still there, for the chart.
    public var burnedBoat: (position: Vec, isBurning: Bool)? {
        guard !isClosed, let w = wreck, w.sunk == nil, w.taken == nil else { return nil }
        return (wreckPlace, w.isBurning)
    }
    /// True while there is something left to do about the boat.
    var wreckIsOpen: Bool { wreck.map { $0.sunk == nil && $0.taken == nil && !$0.isSectors } ?? false }
    var wreckPlace: Vec {
        guard let w = wreck else { return state.truth.position }
        let t = min(state.clock, w.sunk ?? .infinity, w.taken ?? .infinity)
        return w.from + state.truth.kayak.displacement(state.weather, w.since, t, from: w.from)
    }
    private var helper: (index: Int, name: String)? {
        guard let h = more.holder, h != "boat", let i = story.assets.firstIndex(where: { $0.kind.rawValue == h }) else { return nil }
        return (i, h == "goodBoat" ? "the Blue Heron" : "Harbor One")
    }
    /// Another boat has the people and hasn't put them ashore.
    private var canRelieve: Bool { state.handover == nil && helper.map { [.working, .leaving].contains(story.assets[$0.index].phase) } ?? false }

    func startWreck() {
        let t = state.clock, d = r("wreck"), fast = more.spreads
        func pick(_ r: ClosedRange<Double>) -> Double { d.uniform(r.lowerBound, r.upperBound) * 60 }
        let place = place(of: .powerboat), burns = pick(fast ? Tuning.burnsFast : Tuning.burnsSlowly), needs = pick(fast ? Tuning.pumpFast : Tuning.pumpSlowly)
        wreck = Wreck(from: place, since: t, sinks: max(state.opened + burns, t + 20 * 60), needs: needs)
        if more.holder == "boat" { return }
        // 29500 keeps coming. What it does there is the player's to say.
        state.plan = nil; state.boat.sighted = nil
        if [.standingBy, .transit, .investigating, .searching].contains(state.boat.phase) { state.boat.phase = .standingBy; goToWreck(); later("frFree", in: 20) }
    }
    private func goToWreck() { state.boat.route = Router.route(from: state.boat.position, to: wreckPlace) ?? [] }

    // MARK: 29500

    /// 29500 asks what it is wanted for.
    func askTask() {
        guard let w = wreck, w.task == nil, canRelieve, state.boat.isOut, state.boat.phase == .standingBy else { return }
        let who = more.holder == "goodBoat" ? "Boat" : "Harbor"
        ask(say("frFree" + who), [Reply(label: who == "Boat" ? "Take the people from the Blue Heron" : "Take the people from Harbor One", line: "frRelieve" + who, effect: .story, tag: "frRelieve"),
                                 Reply(label: "Stand by the burning boat", line: "frGuardTell", effect: .story, tag: "frGuard"), Reply(label: "Return to station", line: "recall", effect: .story, tag: "frHome")])
    }
    func wreckReply(_ r: Reply) -> Bool {
        switch r.tag {
        case "frRelieve": say(r.line); relieve()
        case "frGuard": say(r.line); guardWreck()
        case "frHome": say(r.line); wreck?.task = "home"; schedule(.returning, in: 5); goHome()
        case "frTow": say(r.line); story.used.append("towboat"); later("towboat", in: answerTime() + 3)
        case "frWarn": say(r.line, place(wreckPlace)); warned()
        case "frLeave": say(r.line); wreck?.isSectors = true; story.used.append("frLeft")
        default: return false
        }
        return true
    }
    private func relieve() {
        story.used.append("frRelieve"); wreck?.task = "relieve"; wreck?.isThere = false; takeBack { $0.replies.contains { $0.tag == "frRelieve" } }; later("frRelieveRoger", in: answerTime())
    }
    private func guardWreck() {
        story.used.append("frGuard"); wreck?.task = "guard"; wreck?.isThere = false; takeBack { $0.replies.contains { $0.tag == "frRelieve" } }; goToWreck(); later("frGuardRoger", in: answerTime())
    }
    private func warned() { wreck?.warned = state.clock; story.used.append("frWarn"); later("closeRoger", in: answerTime()) }

    // MARK: Orders

    func wreckAvailable(_ o: Order) -> (allowed: Bool, note: String)? {
        guard state.kind == .fire, let w = wreck else { return nil }
        let b = state.boat, free = b.isOut && b.phase == .standingBy, t = state.clock
        func asked(_ tag: String, _ note: String) -> (Bool, String) { !story.used.contains(tag) ? (true, note) : (false, state.queue.contains { $0.tag == tag } ? "Asked. Waiting for an answer." : "Asked already.") }
        func tow(_ k: Asset.Kind, _ tag: String, _ note: String) -> (Bool, String) {
            if w.sunk != nil, knowsSunk { return (false, "There's nothing left to tow.") }
            if let a = story.assets.last(where: { $0.kind == k }) { return (false, [.gone, .leaving].contains(a.phase) ? "They have gone in." : "They're on it.") }
            return story.assets.contains { [.towboat, .sheriff].contains($0.kind) && ![.gone, .leaving].contains($0.phase) } ? (false, "A tow is on the way.") : asked(tag, note)
        }
        switch o {
        case .relieve: return !canRelieve ? (false, state.handover != nil || more.holder == "boat" ? "29500 has them." : "They're ashore.") : w.task == "relieve" ? (false, "On its way to them.") : free ? (true, "Faster, with oxygen and a trained crew. It frees \(helper!.name).") : (false, b.isOut ? "29500 is busy." : "29500 isn't out.")
        case .standBy: return !wreckIsOpen || w.sunk != nil && knowsSunk ? (false, "There's nothing left to guard.") : w.task == "guard" ? (false, w.isThere ? "29500 is there." : "On its way there.") : free ? (true, "They keep other boats out of the smoke, and help Harbor One. Fighting a fire isn't their job.") : (false, b.isOut ? "29500 is busy." : "29500 isn't out.")
        case .warn: return w.warned == nil ? (true, "Sector broadcasts where it is, so nobody runs into it.") : (false, "Asked at \(Clock.text(w.warned!)).")
        case .towboat: return tow(.towboat, "towboat", w.isBurning ? "They have a long way to come, and can hook up once the fire is out." : "They have a long way to come.")
        case .sheriffTow: return tow(.sheriff, "sheriffTow", "They tow small boats near shore.")
        case .fireBoat where !story.used.contains("fireBoat"): return w.isBurning || !knowsSunk ? (true, "The boat is still burning, and they carry a pump.") : (false, "The fire is out.")
        case .launch where b.phase == .moored: return wreckIsOpen ? (true, "To stand by the boat they left.") : (false, "Everyone is off.")
        case .broadcast: return (false, "Everyone is off.")
        case .recall where w.task == nil && state.queue.contains { $0.tag == "frFree" }: return (true, "They come home and refuel.")
        default: _ = t; return nil
        }
    }
    func wreckPerform(_ o: Order) -> Bool {
        guard state.kind == .fire, wreck != nil else { return false }
        switch o {
        case .relieve: say("frRelieve" + (more.holder == "goodBoat" ? "Boat" : "Harbor")); relieve()
        case .standBy: say("frGuardTell"); guardWreck()
        case .warn: say(wreck!.sunk != nil && knowsSunk ? "closeSunk" : "closeAdrift", place(wreckPlace)); warned()
        default: return false
        }
        return true
    }
    /// Somebody has seen it go and said so.
    private var knowsSunk: Bool { story.used.contains("frSank") }

    // MARK: Time

    func moveWreck(_ dt: Double) {
        guard var w = wreck else { return }
        let t = state.clock, spot = wreckPlace, pump = story.assets.first { $0.kind == .fireBoat && $0.phase == .working && !(more.holder == "fireBoat" && w.ending == nil && state.handover == nil) }
        let near = state.boat.isOut && state.boat.position.distance(to: spot) < 700
        if w.isBurning {
            if pump != nil {
                w.had += dt * (near ? Tuning.pumpHelped : 1)
                if w.had >= w.needs { w.out = t; wreck = w; say("frOut") }
            }
            if w.out == nil, t >= w.sinks { w.sunk = t; wreck = w; sank(pump != nil ? "Harbor" : near ? "" : nil) }
        }
        wreck = w
        story.known = story.known.dropLast() + [.init(position: spot, radius: 60, time: t)]
        moveTask()
        // Burning out of sight of everyone, its end is only seen when a boat gets there.
        if w.sunk != nil, !knowsSunk, near || pump != nil { sank(pump != nil ? "Harbor" : "") }
        settle()
    }
    private func sank(_ who: String?) { guard let who else { return }; story.used.append("frSank"); say("frSank" + who) }
    private func moveTask() {
        guard var w = wreck, state.boat.isOut, state.boat.phase == .standingBy, state.handover == nil || state.handover!.given != nil else { return }
        let t = state.clock
        if w.task == nil, !canRelieve, more.holder != "boat" || w.ending != nil, !state.queue.contains(where: { $0.tag == "frFree" }) { w.task = "guard"; w.isThere = false; wreck = w; goToWreck() }
        if w.task == "relieve" {
            guard let h = helper, canRelieve else { w.task = nil; wreck = w; return }
            let a = story.assets[h.index].position, d = state.boat.position.distance(to: a)
            if d > 60 { w.alongside = nil; if state.boat.route.isEmpty || t.truncatingRemainder(dividingBy: 20) == 0 { state.boat.route = Router.route(from: state.boat.position, to: a) ?? [a] }; wreck = w; return }
            state.boat.route = []; state.boat.speedKnots = 0
            guard let since = w.alongside else { w.alongside = t; wreck = w; return }
            wreck = w
            if t >= since + Tuning.takeAcrossMinutes * 60 { takeAcross(h.index) }
        } else if w.task == "guard", wreckIsOpen {
            if state.boat.position.distance(to: wreckPlace) > 500, state.boat.route.isEmpty { goToWreck() }
        }
    }
    /// 29500 takes the people over, and brings them in.
    private func takeAcross(_ i: Int) {
        takeBack { $0.replies.contains { ["frBringIn", "frAskSmoke"].contains($0.tag ?? "") } }
        let how = story.worst ?? 0, wasHarbor = story.assets[i].kind == .fireBoat
        story.used.append("frTaken"); wreck?.task = nil; wreck?.alongside = nil; more.holder = "boat"
        let id = say(["frHave", "frHavePoor", "frHaveLost"][how], ["count": String(story.people)])
        // The boat that is free again goes its way, or back to the fire.
        if wasHarbor, wreckIsOpen { story.assets[i].phase = .coming; say("frHarborBack") } else { story.assets[i].phase = .leaving; story.assets[i].route = Router.route(from: story.assets[i].position, to: Place.dock) ?? [Place.dock] }
        begin(0, how, call: id); state.boat.phase = .recovering; state.boat.until = state.clock
    }
    /// 29500 has got to where it was sent, with everyone already off.
    func atWreck() -> Bool {
        guard let w = wreck else { return false }
        if w.task == "relieve" { return true }
        if state.boat.position.distance(to: wreckPlace) > 500 { goToWreck(); return true }
        if !w.isThere { wreck?.isThere = true; if w.sunk == nil { say(w.isBurning ? "frGuard" : "frGuardOut") } }
        return true
    }
    /// The case is over once the people are ashore and somebody has the boat, or has been warned of it.
    func holdsForWreck(_ o: Outcome) -> Bool {
        guard state.kind == .fire, let w = wreck, [.allFound, .someLost].contains(o) else { return false }
        if w.ending == nil { wreck?.ending = o; wreck?.ended = state.clock; if more.holder == "boat" { state.boat.phase = .refueling; state.boat.route = []; state.boat.speedKnots = 0; state.boat.until = state.clock + Tuning.turnaroundMinutes * 60 } }
        return !w.isSettled
    }
    private func settle() {
        guard let w = wreck, let o = w.ending, let since = w.ended, !state.queue.contains(where: { $0.tag == "closeRoger" }) else { return }
        let t = state.clock, coming = story.assets.contains { [.towboat, .sheriff].contains($0.kind) && ![.gone, .leaving].contains($0.phase) }
        if w.isSettled { close(o); return }
        if coming { return }
        if w.asked == nil, t >= since + Tuning.wreckAsk {
            wreck?.asked = t
            var all = [Reply(label: "Ask for a broadcast notice", line: knowsSunk ? "closeSunk" : "closeAdrift", effect: .story, tag: "frWarn"), Reply(label: "Leave it to the owner", line: "frLeaveTell", effect: .story, tag: "frLeave")]
            if w.warned != nil { all.removeFirst() }
            if !story.used.contains("towboat"), !knowsSunk { all.insert(Reply(label: "Call the Muskegon tow boat", line: "askTowboat", effect: .story, tag: "frTow"), at: 0) }
            ask(say("frSectorAsk"), all)
        } else if let a = w.asked, t >= a + Tuning.wreckTaken - Tuning.wreckAsk { wreck?.isSectors = true; story.used.append("frSectorTook"); takeBack { $0.replies.contains { $0.tag == "frLeave" } }; say("frSectorTook"); close(o) }
    }
    /// A tow boat that has come for what is left.
    func moveWreckTow(_ a: inout Asset, _ dt: Double) {
        let h = Tuning.towHelp(a.kind), t = state.clock
        func home() { a.phase = .leaving; let slip = a.kind == .towboat ? Tuning.muskegon : Harbor.patrolDock; a.route = Router.route(from: a.position, to: slip) ?? [slip] }
        switch a.phase {
        case .getting: if t >= a.until { a.phase = .coming }
        case .coming:
            guard wreck?.isSectors != true else { home(); return }
            if knowsSunk { home(); return }
            if !a.route.isEmpty { a.route[a.route.count - 1] = wreckPlace }
            if a.position.distance(to: wreckPlace) < 500, wreck?.isBurning == true { a.speedKnots = 0; return }       // waits upwind until the fire is out
            if Self.step(&a, h.knots, dt) {
                if wreck?.sunk != nil { story.used.append("frSank"); say(a.kind.rawValue + "Gone"); home(); return }
                a.phase = .working; a.speedKnots = 0; wreck?.taken = t; wreck?.tower = a.kind.rawValue; say(a.kind.rawValue + "There")
            }
        case .leaving: if Self.step(&a, h.knots, dt) { a.phase = .gone }
        default: a.speedKnots = 0
        }
    }

    // MARK: Words for the end

    /// What became of the boat.
    var wreckFate: String? {
        guard let w = wreck else { return nil }
        if w.taken != nil { return "Burned out. \(w.tower == "sheriff" ? "Marine Patrol" : "The Muskegon tow boat") has it in tow." }
        if w.sunk != nil { return "Burned to the waterline and went down." + (w.warned != nil || w.isSectors ? " Sector has the position of the wreck." : "") }
        return (w.isBurning ? "Left burning" : "Burned out and adrift") + " with nobody aboard. The owner has to have it fetched, and Sector is warning other boats."
    }
    /// The aircraft is always on the list. When it can't come, this is why. The reason belongs to the case and can change while it runs.
    /// GUESS for how often each happens. Nobody is graded on an aircraft that couldn't come.
    var aircraftAway: String? {
        guard state.kind == .fire else { return nil }
        let d = r("aircraft"), u = d.uniform(0, 1), back = state.opened + d.uniform(70, 150) * 60
        if u < 0.5 { return state.clock < back ? "On another mission until about \(Clock.text((back / 900).rounded() * 900))." : "Back from a mission. Refueling and changing crews." }
        return u < 0.75 ? "Down for maintenance." : "The crew is at its flight-hour limit, and resting."
    }
}
