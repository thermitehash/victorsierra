import Foundation

// A pump from Rescue 6033 for the boat that is taking on water.
//
// SOURCES. A dewatering pump is part of this aircraft's rescue gear, so nobody has to ask for one before it launches: Air Operations Manual
// M3710.1F (2008), table 7-2 and B.C.4.f. The smaller Dolphin only brings one when told to. A newer article says that it stays off routine
// flights because of its weight (fishermensnews.com, "Coast Guard Dewatering Pump Operations"), but a boat taking on water isn't routine. The
// same article: it is lowered by hoist, with a flashlight and short instructions, and moves up to 120 gallons a minute. If the crew judges
// the risk low, the swimmer goes down to run it. If not, the people aboard have to. Each of its two tanks lasts about two and a half hours.
// Traverse City did this on Lake Huron on August 26, 2015, in 6 to 7 foot waves: swimmer and pump first, then a boat to tow
// (marinelink.com, "Collaboration Helps Save 2 from Sinking Yacht"). So seas that stop 29500 passing its own pump don't stop this one.

extension Story {
    struct AirPump: Codable, Equatable {
        /// When the crew asked whether to lower it, and when it was told to.
        var asked: Double?, ordered: Double?
        /// 29500 is alongside and waits for it.
        var isAwaited = false
        /// The swimmer went down with it. Without one the people aboard start it themselves.
        var hasSwimmer = false
        /// They are being hoisted off after all.
        var isHoisting = false
        /// When the crew last asked for an order.
        var lastAsked: Double?
    }
}

extension Tuning {
    /// Minutes until an aircraft's pump is running, with its swimmer aboard and without. GUESSES: 29500 passes its own in six.
    static let airPumpMinutes = 10.0, airPumpAloneMinutes = 14.0
    /// With less than this many minutes left afloat the crew asks only to hoist them off, and the swimmer isn't put aboard. SOURCE for the idea: people come
    /// first, and nobody boards a boat that could roll or sink (Boat Crew Seamanship Manual M16114.5C, 18.H.1). The numbers are GUESSES.
    static let pumpIsTooLate = 8 * 60.0, swimmerStaysOut = 15 * 60.0
    /// People with no training, a flashlight and a sheet of instructions. GUESS.
    static let withoutSwimmer = 0.75
    /// SOURCE: two tanks of about two and a half hours (fishermensnews.com).
    static let pumpFuel = 5 * 3600.0
    /// How long before its own fuel runs out the aircraft asks to hoist them instead of waiting for a boat. GUESS.
    static let hoistReserve = 45 * 60.0
    /// How often the crew asks again while it has no order, and when it is urgent. GUESSES.
    static let asksAgain = 180.0, asksAgainSoon = 60.0
}

extension Game {
    private var pumper: Int? { story.assets.lastIndex { $0.kind == .helicopter } }
    /// The aircraft is hoisting people off the flooding boat, so 29500 stays clear and nobody searches for them.
    var airHasThem: Bool {
        state.kind == .sinking && !story.isSecured && story.assets.contains { $0.kind == .helicopter && $0.phase == .working && $0.sighted == .powerboat } && story.airPump?.isHoisting != false
    }
    /// How likely a pump is to get ahead of the water. The sooner it starts, the less there is.
    func pumpKeepsUp(_ left: Double) -> Double { left > 25 * 60 ? 0.85 : left > 10 * 60 ? 0.6 : 0.3 }
    /// A pump is keeping the boat up for as long as its gasoline lasts.
    func pumpRuns() {
        let t = state.clock, here = place(of: .powerboat), until = t + Tuning.pumpFuel + max(story.sinks - t, 0), more = until - state.truth.separated
        story.pumped = true; story.sinks = story.isSecured ? .greatestFiniteMagnitude : until
        state.truth.separation = here; state.truth.position = here; state.truth.separated = until
        if story.lostTouch != nil { state.truth.exhaustion += more; state.truth.death += more }
    }
    /// It drifts on with the pump running, until it touches the shore or the bridge.
    func driftPumped(_ dt: Double) {
        let t = state.clock
        guard state.kind == .sinking, story.pumped == true, !story.isSecured, t <= state.truth.separated, story.pinned.map({ t < $0 }) ?? true else { return }
        let p = state.truth.separation, q = p + Drifter.expectedDrift(.powerboat, state.weather, t - dt, t, from: p, extra: state.truth.person.current)
        if SeaChart.now.isWater(q), !SeaChart.now.crossesBreakwater(p, q) { state.truth.separation = q; state.truth.position = q }
    }

    // MARK: Over the boat, before 29500 is there

    /// Heather, January 1, 2027: "Should require an order and not be automatic. Aircraft crew can ask." So the crew asks, and asks again, and
    /// neither the pump nor a hoist from the boat starts without the station's word.
    func askAirPump(_ k: Target) -> Bool {
        guard k == .powerboat, state.kind == .sinking, story.airPump == nil else { return false }
        story.airPump = .init(asked: state.clock); askForOrder(); return true
    }
    private var isTooLateToPump: Bool { story.pumpAt != nil || story.sinks - state.clock <= Tuning.pumpIsTooLate }
    /// Lower the pump or hoist, or only the hoist when there is no time for a pump or it has been tried. `line` is what has just been said instead.
    private func askForOrder(_ line: String? = nil) {
        takeBackPump(); plotBoat(); story.airPump!.lastAsked = state.clock
        let id = say(line ?? (isTooLateToPump ? "heloAskHoist" : "heloAskPump"))
        ask(id, (isTooLateToPump ? [] : [Reply(label: "Lower the pump", line: "askAirPump", effect: .story, tag: "airpumpDown")]) + [hoistReply]); holdOpen(id)
    }
    /// Asks again after a while, and at once when it has become too late for the pump.
    private func askAgain() {
        let t = state.clock, late = isTooLateToPump, offered = state.isAskedAnywhere("airpumpDown")
        guard late && offered || t >= (story.airPump!.lastAsked ?? 0) + (late ? Tuning.asksAgainSoon : Tuning.asksAgain) else { return }
        askForOrder()
    }
    private var hoistReply: Reply { Reply(label: "Hoist everyone off, about \(Int(hoistTime / 60)) min", line: "hoistAll", effect: .story, tag: "airpumpOff") }
    private var hoistTime: Double { (3 + Tuning.hoistMinutes * Double(story.people)) * 60 }
    /// The aircraft is right above it, so the station knows where it is.
    private func plotBoat() {
        let now = Story.Known(position: place(of: .powerboat), radius: 60, time: state.clock)
        if story.isLocated, !story.known.isEmpty { story.known[story.known.count - 1] = now } else { story.isLocated = true; story.known.append(now) }
        rebuildBelief()
    }
    private func takeBackPump() { takeBack { $0.replies.contains { $0.tag?.hasPrefix("airpump") == true && $0.tag != "airpumpWait" } } }
    private func hoistAll(_ a: inout Asset) { takeBackPump(); story.airPump!.isHoisting = true; a.until = state.clock + hoistTime }
    /// The pump goes down.
    private func lower() {
        let t = state.clock, swimmer = story.sinks - t > Tuning.swimmerStaysOut
        story.airPump!.hasSwimmer = swimmer
        story.pumpAt = t + (swimmer ? Tuning.airPumpMinutes : Tuning.airPumpAloneMinutes) * 60
    }

    func airPumpReply(_ tag: String) {
        if tag == "airpumpWait" { awaitAirPump(); return }
        guard let i = pumper, story.assets[i].phase == .working, story.assets[i].sighted == .powerboat, story.airPump != nil, !story.isSecured else { return }
        var a = story.assets[i]
        switch tag {
        case "airpumpDown":
            say("askAirPump"); story.used.append("airPump"); story.airPump!.ordered = state.clock
            lower(); later(story.airPump!.hasSwimmer ? "airPumpSwimmer" : "airPumpAlone", in: answerTime())
        case "airpumpHold": say("heloHold"); later("holdRoger", in: answerTime()); if state.boat.phase == .moored { perform(.launch) }
        default: say("hoistAll"); later("airPumpHoist", in: answerTime()); hoistAll(&a); story.assets[i] = a
        }
    }
    /// One tick over the boat. False once it is hoisting, which every case does in the same way.
    func moveAirPump(_ a: inout Asset) -> Bool {
        guard state.kind == .sinking, let p = story.airPump, !p.isHoisting else { return false }
        let t = state.clock
        a.position = place(of: .powerboat); a.speedKnots = 0
        if story.isSecured {
            // 29500 has them. From here the pump is its crew's to watch, and the aircraft is free once it runs.
            takeBackPump()
            if story.pumpAt == nil, state.isAskedAnywhere("airpumpWait") { return true }
            if story.pumpAt == nil || story.pumped != nil { standBy(&a) }
            return true
        }
        if t.truncatingRemainder(dividingBy: 60) == 0 { plotBoat() }
        // It went down before anyone gave the word. The crew sees them leave it, and turns to the people in the water.
        if t > state.truth.separated, story.pumped != true || story.lostTouch != nil {
            takeBackPump(); a.sighted = nil; a.phase = .searching; a.plan = nil
            // 29500 was closing on a boat that is gone, so it isn't alongside it in a minute.
            if state.boat.phase == .investigating, state.boat.sighted == .powerboat { state.boat.sighted = nil; state.boat.phase = .standingBy; headForKayak() }
            if let k = lookedFor.first { overhead(&a, k, at: place(of: k)) }
            return true
        }
        if story.pumpAt == nil, t > (a.since ?? t) + Tuning.heloHours * 3600 { takeBackPump(); say("heloBingo"); a.phase = .leaving; a.sighted = nil; return true }
        guard let at = story.pumpAt else { askAgain(); return true }
        if story.pumped == nil {
            guard t >= at || t > story.sinks - 120 else { return true }
            if airPumpWorks() {
                pumpRuns(); let id = say("heloPumpWorks"), m = boatMinutes(to: a.position)
                ask(id, (m.map { [Reply(label: "\(state.boat.isOut ? "Hold over them" : "Launch and hold") for 29500, \(Int(max(1, $0).rounded())) min", line: "heloHold", effect: .story, tag: "airpumpHold")] } ?? []) + [hoistReply]); holdOpen(id)
            } else { story.pumped = false; askForOrder("heloPumpFails") }
            return true
        }
        // The pump failed, or there is too little fuel left to wait for a boat. It leaves by itself only when it is out of fuel.
        let out = (a.since ?? t) + Tuning.heloHours * 3600
        if t > out { takeBackPump(); say("heloBingo"); a.phase = .leaving; a.sighted = nil; return true }
        if story.pumped == false { askAgain(); return true }
        if t > out - Tuning.hoistReserve { if story.airPump!.lastAsked.map({ t >= $0 + Tuning.asksAgain }) ?? true { askForOrder() } }
        guideBoat(to: .powerboat, at: a.position)
        return true
    }
    private func airPumpWorks() -> Bool {
        let left = story.sinks - state.clock
        return left > 120 && r("airpump").chance(pumpKeepsUp(left) * (story.airPump?.hasSwimmer == true ? 1 : Tuning.withoutSwimmer))
    }

    /// What the aircraft is doing over the boat, for the chart. Nil while it is hoisting.
    var pumpNote: String? {
        guard state.kind == .sinking, let p = state.flight?.airPump, !p.isHoisting else { return nil }
        return state.flight?.pumpAt == nil || state.flight?.pumped == true ? "Holding overhead" : "Lowering a pump"
    }

    // MARK: 29500 alongside, and the aircraft brings the pump

    /// What 29500's crew is told when it asks: their own pump, the aircraft's, or nobody's. Nil when the aircraft can't help.
    var airPumpOffer: Reply? {
        guard story.airPump?.isAwaited != true, story.pumpAt == nil, let i = pumper, story.release?.freed == nil, story.lift == nil else { return nil }
        let a = story.assets[i]
        guard [.coming, .searching, .waiting].contains(a.phase) || a.phase == .working && a.sighted == .powerboat, story.release?.isDown != true else { return nil }
        let m = Int((a.position.distance(to: state.truth.position) / (Tuning.heloKnots * Unit.knot) / 60).rounded())
        return Reply(label: m < 2 ? "Have Rescue 6033 lower its pump" : "Wait for Rescue 6033's pump, \(m) min away", line: "waitAirPump", effect: .story, tag: "airpumpWait")
    }
    private func awaitAirPump() {
        guard airPumpOffer != nil, let i = pumper else { return }
        say("waitAirPump"); say("askAirPump"); story.used.append("airPump")
        story.airPump = .init(asked: story.airPump?.asked, ordered: state.clock, isAwaited: true)
        story.release = nil; takeBack { $0.replies.contains { $0.tag == "airRelease" } }
        story.assets[i].phase = .coming; story.assets[i].plan = nil; story.assets[i].sighted = nil; story.assets[i].route = [state.truth.position]
        later("airPumpComing", in: answerTime())
    }
    /// The aircraft has come to the boat that 29500 lies beside.
    func arriveWithPump(_ a: inout Asset) -> Bool {
        guard story.airPump?.isAwaited == true, story.choice == nil, story.isSecured else { return false }
        a.phase = .working; a.sighted = .powerboat; a.since = a.since ?? state.clock; a.speedKnots = 0
        lower(); say(story.airPump!.hasSwimmer ? "airPumpSwimmer" : "airPumpAlone"); return true
    }
    /// 29500 waits alongside while the aircraft is on its way. If it was let go or had to leave, the crew asks again.
    var waitsForAirPump: Bool {
        guard story.airPump?.isAwaited == true, story.pumpAt == nil, story.choice == nil else { return false }
        if let i = pumper, story.assets[i].phase == .coming, story.release?.freed == nil { return true }
        story.airPump!.isAwaited = false; return false
    }
    /// An aircraft's pump beside 29500: whether it is time to see how it does, and how it does. Nil when the pump is 29500's own.
    func airPumpBeside(_ at: Double) -> (isDue: Bool, works: Bool)? {
        guard story.airPump?.ordered != nil else { return nil }
        return (state.clock >= at || state.clock > story.sinks - 120, airPumpWorks())
    }
    /// 29500 comes alongside a boat that already has the aircraft's pump. True when there is nothing to ask about a pump.
    func metAirPump() -> Bool {
        guard story.airPump?.ordered != nil, story.pumpAt != nil else { return false }
        if story.pumped == true { story.sinks = .greatestFiniteMagnitude; askTow(say("pumpWorks")) }
        // The pump has already lost to the water, so 29500 takes everyone off.
        if story.pumped == false { say("pumpFails"); story.choice = .init(isTow: false, landing: .ludington, at: state.clock); state.boat.until = state.clock + Tuning.takeOffMinutes * 60 }
        return true
    }
}
