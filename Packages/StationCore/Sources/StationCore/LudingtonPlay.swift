import Foundation

// How the six newest Ludington cases run. The shared engine is in StoryPlay.swift, which asks here first for these kinds.
// What each real event was, and where every rule comes from, is in docs/SOURCES.md.

extension Game {
    var isNewer: Bool { state.kind?.isNewer == true }
    var more: Story.More { get { state.story?.more ?? .init() } set { state.story?.more = newValue } }
    func shuffled(_ range: ClosedRange<Double>, _ name: String) -> Double { r(name).uniform(range.lowerBound, range.upperBound) * 60 }
    private func active(_ k: Asset.Kind) -> Bool { story.assets.contains { $0.kind == k && $0.phase != .gone } }

    // MARK: Opening calls and questions

    func openNewer() {
        let t = state.truth
        switch state.kind! {
        case .tug: offer(say("tgReport", place(t.position)))
        case .pier: offer(say("prReport"))
        case .floatie: offer(say("flReport"))
        case .fire: offer(say("frMayday", place(t.position)))
        case .hoax:
            let id = say("hxMayday"); hoaxBearing()
            if !more.isReal { later("hxAgain", in: shuffled(40...70, "again")) }
            offer(id)
        default:
            var a = Asset(.searchShip, at: Story.along(more.track, more.along), until: 0); a.phase = .waiting
            a.heading = Story.along(more.track, more.along - 400).bearing(to: a.position); story.assets.append(a)
            offer(say("obReport", place(a.position)))
        }
    }
    static let newerStandBy = ["tug": "tgStandBy", "pier": "prStandBy", "floatie": "flStandBy", "fire": "frStandBy", "hoax": "hxStandBy", "overboard": "obStandBy"]

    var newerQuestions: [(String, String, String)] {
        switch state.kind {
        case .tug: [("tgAid", "Ask who aboard has first aid training", "askTgAid"), ("tgPatient", "Ask how the patient is", "askTgPatient"), ("tgDeck", "Have them clear the deck for a hoist", "askTgDeck")]
        case .pier: [("prSee", "Ask what they can see or hear", "askPrSee"), ("prHold", "Tell them to stay together", "askPrHold"), ("prCount", "Ask how many were aboard", "askPrCount")]
        case .floatie: [("flLook", "Ask what they're wearing", "askFlLook"), ("flPoint", "Keep pointing, stay out of the water", "askFlPoint"), ("flLast", "Ask where they are now", "askFlLast")]
        case .fire: [("frWhere", "Ask where the fire is, and how many aboard", "askFrWhere"), ("frVests", "Life jackets on now", "askFrVests")]
            + (story.used.contains("frOff") || story.used.contains("frStay") ? [] : [("frStay", "Stay at the bow, clear of the smoke", "askFrStay"), ("frOff", "Leave the boat together, upwind", "askFrOff")])
        case .hoax: [("hxAsk", "Ask for their position", "askHxAsk"), ("hxCount", "Ask for a count to ten", "askHxCount")]
        case .overboard: [("obWear", "Ask what they're wearing", "askObWear"), ("obLast", "Ask when they were last seen", "askObLast"), ("obTrack", "Ask for the ship's track", "askObTrack")]
        default: []
        }
    }
    var newerInTouch: Bool {
        switch state.kind {
        case .tug: story.found == nil && !tugIsIn
        case .pier: state.clock < more.phoneGone
        case .fire: more.inWater == nil && story.found == nil
        default: story.found == nil && state.handover == nil
        }
    }

    // MARK: Replies

    /// True when the reply belongs to one of these cases and has been dealt with.
    func newerReply(_ r: Reply) -> Bool {
        let t = state.clock
        if wreckReply(r) { return true }
        switch r.tag ?? "" {
        case "tgWind", "tgIn", "tgKeep":
            let tag = r.tag!
            say(r.line); story.used.append(tag); if more.steady == nil { steer(tag == "tgWind" ? "wind" : tag == "tgIn" ? "in" : "keep") }; later(tag + "Roger", in: answerTime())
        case "prNames": say(r.line); story.used.append("prNames"); later("prNamesDone", in: answerTime() + 4)
        case "prBringIn":
            say(r.line); more.trap = true
            if [.standingBy, .transit, .searching].contains(state.boat.phase) { goHome() }
            later("prMissing", in: 6 * 60)
        case "frAskSmoke": say(r.line); story.used.append("frAskSmoke"); later("frBreathed", in: answerTime(slowly: true))
        case "frBringIn": say(r.line); bringIn()
        case "hxClose": say(r.line); say("hxCloseRoger"); close(.neverLaunched)
        default: return false
        }
        _ = t; return true
    }

    // MARK: What happens

    /// True when the event belongs to one of these cases.
    func newerEvent(_ tag: String) -> Bool {
        let t = state.clock, w = state.weather, v = state.truth
        switch tag {
        case "helo", "heloUpdated", "medicRogerStory", "earlyYes", "docked", "dockCalled": return false
        case "callHere": if newerInTouch { offer(say("callHere")) }
        // Sick sailor on a tug
        case "tgPatient": if newerInTouch { offer(say(more.grave ? "tgPatientBad" : "tgPatientMild")) }
        case "tgDeck": more.deck = true; if newerInTouch { offer(say("tgDeck")) }
        case "tgAid": if newerInTouch { offer(say("tgAid")) }
        case "tgHere":
            guard newerInTouch else { return true }
            ask(say("tgHere"), [Reply(label: "Head for Ludington", line: "tgInTell", effect: .story, tag: "tgIn"), Reply(label: "Slow down, wind on the port bow", line: "tgWindTell", effect: .story, tag: "tgWind"), Reply(label: "Hold your course and speed", line: "tgKeepTell", effect: .story, tag: "tgKeep")])
        case "tgHail": if more.course == "in", story.found == nil { say("tgHail"); later("tgShift", in: 7) }
        case "tgShift": say("tgShift"); later("tgShiftRoger", in: 5)
        case "tgShiftRoger": say("tgShiftRoger"); later("tgBerth", in: 100)
        case "tgBerth": if more.course == "in", story.found == nil { if newerInTouch { offer(say("tgBerth")) } else { say("tgBerth") } }
        case "surgeon":
            more.advice = more.grave; say(more.grave ? "surgeonYes" : "surgeonNo"); offerRoger("rogerSurgeon", "Acknowledge")
            if more.grave, story.used.contains("heloAfterSurgeon") { later("helo", in: afterLast() + 6) }
        case "forecast" where state.kind == .tug:
            let c = more.closes ?? t; story.told = t; story.used.append("closes")
            if t < c { say("tgForecast", ["time": Clock.text((c / 900).rounded() * 900)]) } else { say("tgForecastNow") }
        // Boat hits the pier in fog
        case "prCount": if newerInTouch { offer(say("prCount", ["count": String(more.said)])) }
        case "prHold": if newerInTouch { offer(say("prHold")) }
        case "prSee":
            guard newerInTouch else { return true }
            narrow(.raft, 90, 230); offer(say("prSee"))
        case "prNamesDone", "prSelf":
            guard story.raftFound != nil, story.found == nil, !more.countKnown, tag == "prNamesDone" || state.isAskedAnywhere("prNames") else { return true }
            if tag == "prSelf" { story.used.append("crewCounted") }
            missing(say(more.byBoat ? "pr" + (more.picker ?? "Boat") + "Names" : "prNamesDone"))
        case "prMissing": if story.found == nil, !more.countKnown { missing(say(more.byBoat ? "pr" + (more.picker ?? "Boat") + "Missing" : "prMissing")) }
        case "prManifest":
            say("prManifest", ["count": String(story.people)]); offerRoger("rogerOwner", "Thank them")
            if story.raftFound != nil, story.found == nil, !more.countKnown { missing(state.messages.last!.id) } else { more.countKnown = true }
        case "prPasser": if story.raftFound == nil, state.boat.phase != .investigating { groupFound(byBoat: true) }
        // Children blown out on a raft
        case "flLook": learnJacket(v.lifeJacket); if newerInTouch { offer(say(v.lifeJacket ? "flLookVests" : "flLookNone")) }
        case "flLast": narrow(.toy, 200, 420); if newerInTouch { offer(say("flLast")) }
        case "flPoint": later("flStill", in: 5 * 60); if newerInTouch { offer(say("flPoint")) }
        case "flStill":
            guard story.found == nil, !more.isOff else { return true }
            if Story.toShore(place(of: .toy)) < 2700 { narrow(.toy, 180, 380); say("flStill") } else { say("flLostSight") }
        case "lookout":
            let q = place(of: .toy)
            if Story.toShore(q) < Tuning.rangerReach * Unit.nm { narrow(.toy, 160, 330); say("rgSees", place(story.known.last!.position)) } else { say("rgNothing") }
            offerRoger("rogerCounty", "Thank County"); if state.boat.phase == .standingBy { headForKayak() }
        // Boat on fire
        case "frVests": guard newerInTouch else { return true }; state.truth.lifeJacket = true; learnJacket(true); offer(say("frVests"))
        case "frWhere": if newerInTouch { offer(say(more.spreads ? "frWhereBad" : "frWhereOk", ["count": String(story.people)])) }
        case "frOff": if newerInTouch { say("frOff"); later("frJump", in: 45) }
        case "frStay": if newerInTouch { offer(say("frStay")) }
        case "frJump": if newerInTouch { intoTheWater(forced: false) }
        case "frGood":
            guard story.found == nil else { return true }
            var a = Asset(.goodBoat, at: goodBoatStart, until: t); a.phase = .coming; story.assets.append(a)
            say("frGood", ["eta": Self.longEta(a.position.distance(to: v.position) / (Self.helperKnots * Unit.knot))])
        case "fireBoat":
            guard story.found == nil || wreckIsOpen else { return true }
            guard r("fireBoat").chance(Tuning.fireBoatOdds), v.position.distance(to: Place.harborEntrance) < Tuning.fireBoatReach * Unit.nm else { say("frHarborNo"); return true }
            story.assets.append(Asset(.fireBoat, at: Harbor.marina, until: t + 9 * 60)); say("frHarborYes")
        case "closeRoger": say(tag)
        case "frFree": askTask()
        case "frRelieveRoger", "frGuardRoger": if state.boat.isOut { say(tag) }
        case "frBreathed": more.knowsSmoke = true; say((more.smoky ? "frSmokeYes" : "frSmokeNo") + holderKey); bringIn()
        // A mayday with nobody there
        case "hxAsk", "hxCount": offer(say("hxNothing"))
        case "hxReplay":
            let clear = r("replayClear").chance(0.75); say(!clear ? "hxReplayUnsure" : more.isReal ? "hxReplayWater" : "hxReplayDry"); offerRoger("rogerSurgeon", "Acknowledge")
        case "hxCounty": say(r("ramp").chance(more.isReal ? 0.6 : 0.25) ? "hxCountyTrailer" : "hxCountyNone"); offerRoger("rogerCounty", "Thank County")
        case "hxLight":
            if more.isReal { say("hxLightLocked"); offerRoger("rogerCounty", "Thank County") } else {
                more.radioFound = true; state.queue.removeAll { $0.tag == "hxAgain" }
                ask(say("hxRadio"), [Reply(label: "Recommend closing the case", line: "hxCloseTell", effect: .story, tag: "hxClose"), Reply(label: "Keep looking for now", line: "rogerCounty", effect: .none)]); holdOpen(state.messages.last!.id)
            }
        case "hxAgain": say("hxAgain"); hoaxBearing()
        case "hxGlint":
            guard story.found == nil, sailerIsThere(tag) else { return true }
            narrow(.powerboat, 500, 1100); say("hxGlint", place(story.known.last!.position)); offerRoger("rogerKestrel", "Thank them")
        // Overboard at night
        case "obLast": offer(say("obLast", ["time": Clock.text((more.lastSeen / 300).rounded() * 300)])); rebuildBelief()
        case "obTrack": offer(say("obTrack", ["heading": three(Story.along(more.track, more.along - 3000).bearing(to: Story.along(more.track, more.along)))])); rebuildBelief()
        case "obWear": learnJacket(v.lifeJacket); offer(say(v.lifeJacket ? "obWearYes" : "obWearNo"))
        case "tgWindRoger", "tgInRoger", "tgKeepRoger", "surgeonWait", "prOwnerWait", "prDeputiesRoger", "rgRoger", "hxReplayWait", "hxCountyWait", "hxDeputiesRoger", "obRetraceRoger", "staged": say(tag)
        case "hxNoSee": say(tag)
        default: return false
        }
        _ = w; return true
    }
    /// A better place for something, from someone who can see or hear it.
    private func narrow(_ k: Target, _ sd: Double, _ radius: Double) {
        let q = place(of: k), n = Double(story.known.count)
        story.known.append(.init(position: q + Vec.polar(r("way\(n)").uniform(0, 360), r("off\(n)").uniform(0, 1.6) * sd), radius: radius, time: state.clock)); rebuildBelief()
    }

    // MARK: Orders

    var newerOrders: [Order] {
        switch state.kind! {
        case .tug: [.callBack, .surgeon, .meet, .helicopter, .ambulances] + (canRelease ? [.updateHelo] : []) + [.launch]
        case .pier: (story.aboard > 0 ? [.medic] : []) + [.callBack, .launch, .manifest, .deputies, .patrol, .harborOne, .broadcast, .search, .helicopter, .updateHelo, .recall, .suspend]
        case .floatie: [.callBack, .launch, .helicopter, .updateHelo, .lookout, .patrol, .harborOne, .broadcast, .search, .recall, .suspend]
        case .fire: [.callBack] + (wreck == nil ? [.broadcast] : []) + [.launch, .fireBoat] + (wreck == nil ? [] : [.relieve, .standBy]) + [.ambulances, .helicopter] + (wreck == nil ? [] : [.towboat, .sheriffTow, .warn]) + [.recall]
        case .hoax: [.replay, .broadcast, .launch, .county, .deputies, .helicopter, .updateHelo, .search, .recall, .suspend]
        default: [.callBack, .retrace, .launch, .helicopter, .updateHelo, .broadcast, .search, .recall, .suspend]
        }
    }
    func newerTitle(_ o: Order) -> String? {
        switch (o, state.kind) {
        case (.callBack, .tug?): "Call the Dorothy Kane"
        case (.callBack, .fire?): "Call the Stardust"
        case (.callBack, .overboard?): "Call the Thomas Harlan"
        case (.callBack, _): "Back to the caller"
        case (.forecast, .tug?): "Ask for the airport weather"
        case (.ambulances, _): "Send an ambulance to the dock"
        case (.broadcast, .fire?), (.broadcast, .pier?): "Send a mayday relay"
        case (.county, .hoax?): "Ask County about overdue boats"
        case (.deputies, .hoax?): "Have deputies check the lighthouse"
        case (.launch, .hoax?): "Launch 29500 to look"
        case (.launch, .tug?): "Launch 29500 to stay with the tug"
        case (.warn, _): "Ask for a broadcast notice about the boat"
        case (.standBy, _): "Have 29500 stand by the burned boat"
        case (.relieve, _): "Have 29500 take them off \(more.holder == "fireBoat" ? "Harbor One" : "the Blue Heron")"
        default: nil
        }
    }
    /// Nil leaves it to what the other cases do.
    func newerAvailable(_ o: Order) -> (allowed: Bool, note: String)? {
        let s = story, t = state.clock
        func once(_ tag: String, _ note: String) -> (Bool, String) {
            guard s.used.contains(tag) else { return (true, note) }
            guard let q = state.queue.first(where: { $0.tag == tag }) else { return (false, "Asked already.") }
            let m = Int(((q.time - t) / 300).rounded(.up)) * 5; return (false, m <= 5 ? "Asked. Waiting for an answer." : "Asked. They'll call back, in about \(m) minutes.")
        }
        if let a = wreckAvailable(o) { return a }
        if o == .helicopter, let no = aircraftAway { return (false, no) }
        switch o {
        case .helicopter where state.kind == .tug && more.advice == nil && s.used.contains("surgeon"): return (false, "Sector is asking the flight surgeon first.")
        case .surgeon:
            if !patientIsKnown { return (false, "Ask how the patient is first. The surgeon will want to know.") }
            return once("surgeon", "A doctor on call decides if a hoist is worth the risk.")
        case .meet:
            if s.found != nil || tugIsIn { return (false, "They don't need it any more.") }
            if more.steady != nil { return (false, "The aircraft is talking to them.") }
            if state.queue.contains(where: { $0.tag == "tgHere" }) { return (false, "Calling them now.") }
            return (true, ["wind": "They're holding the wind on the port bow.", "in": "They're heading for Ludington.", "keep": "They're holding their course."][more.course ?? ""] ?? "Where the tug goes decides where the aircraft meets it.")
        case .forecast where state.kind == .tug: return state.queue.contains { $0.tag == "forecast" } ? (false, "Asked. Waiting for an answer.") : (true, "Low cloud can close an airport.")
        case .launch where state.kind == .tug && state.boat.phase == .moored: return s.found != nil || tugIsIn ? (false, "They don't need it any more.") : (true, "Too rough to lift him across, but they can stay close.")
        case .helicopter where state.kind == .tug && (s.found != nil || tugIsIn): return (false, "They don't need it any more.")
        case .ambulances: return s.staged == nil ? (true, state.kind == .fire ? "Smoke can hurt people hours later. Everyone gets checked." : "For when the tug comes in.") : (false, "On the way since \(Clock.text(s.staged!)).")
        case .manifest: return once("prManifest", "They know who went out this morning.")
        case .deputies where state.kind == .hoax: return once("hxLight", "The bearing runs right through it. It's a long walk out.")
        case .lookout: return once("lookout", "Rangers with binoculars, on high ground.")
        case .fireBoat: return s.found != nil ? (false, "Everyone is off.") : once("fireBoat", "The city's boat carries a pump.")
        case .broadcast where s.found != nil && state.kind == .fire: return (false, "Everyone is off.")
        case .replay: return once("hxReplay", "What is behind the voice can say as much as the words.")
        case .county: return once("hxCounty", "Is anyone overdue? Is there a trailer at a ramp?")
        case .retrace: return s.used.contains("retrace") ? (false, "They're going back along their track.") : (true, "The ship is already there, with lights and lookouts.")
        case .launch where state.boat.phase == .moored && state.kind == .fire && s.found != nil: return (false, "Everyone is off.")
        case .callBack where newerInTouch == false: return (false, state.kind == .fire ? "No answer on channel 16." : "They're not on the line.")
        case .suspend where state.kind == .hoax && more.radioFound: return (true, "Sector will close the case.")
        default: return nil
        }
    }
    func newerPerform(_ o: Order) -> Bool {
        let t = state.clock
        if wreckPerform(o) { return true }
        func request(_ line: String, _ tag: String, _ wait: ClosedRange<Double>, roger: String? = nil) { say(line); story.used.append(tag); later(tag, in: shuffled(wait, tag + "wait")); if let roger { later(roger, in: answerTime()) } }
        switch o {
        case .surgeon: request("askSurgeon", "surgeon", Tuning.surgeonMinutes, roger: "surgeonWait")
        case .meet: say("tgCall"); later("tgHere", in: answerTime())
        case .ambulances:
            say("askStage"); story.staged = t; story.early = t + (Landing.ludington.ambulanceMinutes + 0.5) * 60; later("staged", in: answerTime() + 3)
        case .manifest: request("askOwner", "prManifest", Tuning.manifestMinutes, roger: "prOwnerWait")
        case .deputies where state.kind == .pier:
            say("askDeputies"); story.deputiesAt = "pier"; story.deputiesDue = t + shuffled(Tuning.deputyMinutes, "deputies"); later("prDeputiesRoger", in: answerTime())
        case .deputies: request("askDeputies", "hxLight", Tuning.lightMinutes, roger: "hxDeputiesRoger")
        case .lookout: request("askRangers", "lookout", Tuning.rangerMinutes, roger: "rgRoger")
        case .fireBoat: say("askFireBoat"); story.used.append("fireBoat"); later("fireBoat", in: answerTime() + 3)
        case .replay: request("askReplay", "hxReplay", Tuning.replaySeconds.lowerBound / 60...Tuning.replaySeconds.upperBound / 60, roger: "hxReplayWait")
        case .county: state.log.county = t; request("askRamps", "hxCounty", Tuning.rampMinutes, roger: "hxCountyWait")
        case .retrace: say("askRetrace"); turnBack(); later("obRetraceRoger", in: answerTime())
        case .suspend where state.kind == .hoax && more.radioFound: say("hxCloseTell"); say("hxCloseRoger"); close(.neverLaunched)
        default: return false
        }
        return true
    }
    func newerBroadcast() {
        switch state.kind {
        case .pier: if r("passer").chance(Tuning.passerOdds) { later("prPasser", in: shuffled(Tuning.passerMinutes, "passerWait")) }
        case .fire: if r("good").chance(Tuning.helpfulOdds) { later("frGood", in: shuffled(0.6...1.6, "goodWait")) }
        case .hoax: later(more.isReal && r("glint").chance(0.45) ? "hxGlint" : "hxNoSee", in: shuffled(10...18, "glintWait"))
        default: break
        }
    }
    /// The tug has said how the sick man is.
    var patientIsKnown: Bool { story.used.contains("tgPatient") && !state.queue.contains { $0.tag == "tgPatient" } }
    /// What Sector says when it won't send an aircraft yet.
    var newerHeloNo: String? {
        switch state.kind {
        case .tug: more.advice == nil ? "heloConfirm" : more.advice == false ? "heloWait" : nil
        default: nil
        }
    }

    // MARK: Time

    func moveNewer(_ dt: Double) {
        let t = state.clock
        switch state.kind {
        case .tug: moveTug(dt)
        case .pier: movePier()
        case .floatie: if let off = more.offAt, t >= off, !more.isOff, story.found == nil, state.handover == nil, !state.isRescued { fallOff() }
        case .fire: moveFire()
        default: break
        }
        if isClosed { return }
        if t.truncatingRemainder(dividingBy: 60) == 0, story.found == nil, state.handover == nil, !state.isRescued, state.truth.ashoreAt == nil, more.trail.last != state.truth.position { more.trail.append(state.truth.position) }
    }
    /// After this long another station takes the case.
    var newerLimit: Double { switch state.kind { case .tug: 7; case .fire: 6; case .pier, .floatie, .hoax: 15; default: 30 } }

    // MARK: Sick sailor on a tug

    /// SOURCE for steering: "change course so the ship rides as easily as possible with the wind on the bow, preferably on the port bow"
    /// (helicopter evacuation checklist, nasdonline.org/1048). With the wind 30 degrees to port the heading is 30 degrees right of it.
    private func steer(_ how: String) {
        more.course = how
        // She keeps the way she was going until she has come round. Through build 19 she slid sideways to Ludington, still pointing up the coast.
        if how == "wind" { more.turnTo = normalizedDegrees(state.weather.windFrom(state.clock) + 30) } else { more.turnTo = nil }
        if how == "in" {
            more.route = Router.route(from: state.truth.position, to: Place.harborEntrance) ?? [Place.harborEntrance]; more.route += Harbor.wharfWay.dropFirst()
            if !story.used.contains("tgHail") { story.used.append("tgHail"); later("tgHail", in: 150) }
        }
    }
    /// 29500 stays near her. In seas like these nobody can be passed from one boat to the other.
    private func withTheTug() {
        guard state.boat.position.distance(to: state.truth.position) < 900 else { headForKayak(); return }
        if !story.used.contains("tgBoat") { story.used.append("tgBoat"); say("tgBoat") }
    }
    private func patient(_ t: Double) -> Int { !more.grave || t < state.truth.exhaustion ? 0 : t < state.truth.death ? 1 : 2 }
    func tugOutcome(_ t: Double) -> Outcome { [.foundWell, .foundPoor, .foundDeceased][patient(t)] }
    /// Inside the breakwaters there is no room to turn into the wind for a hoist, and the ambulance is minutes away.
    var tugIsIn: Bool { more.moored != nil || Harbor.contains(state.truth.position) }
    /// Her speed on the way in: slower inside the breakwaters, and slower still beside the wharf. The limit is sourced in `Harbor`.
    var tugKnotsNow: Double {
        let p = state.truth.position
        return more.course != "in" ? Tuning.tugKnots : p.distance(to: Harbor.wharf) < 350 ? Tuning.tugBerthKnots : Harbor.speed(Tuning.tugKnots * Unit.knot, at: p, goingIn: true) / Unit.knot
    }
    private func moveTug(_ dt: Double) {
        let t = state.clock
        guard story.found == nil else { return }
        let helo = story.assets.last { $0.kind == .helicopter }
        if patient(t) == 2, helo?.phase != .working { story.found = t; takeBack(from: .tugMaster); say("tgLost"); close(.foundDeceased); return }
        if patient(t) == 1, more.saidWorse == 0 { more.saidWorse = 1; say("tgWorse") }
        if let m = more.moored {
            guard t >= m else { return }
            if !story.used.contains("moored") {
                story.used.append("moored"); say("tgMoored")
                if story.early == nil { story.used.append("noAmbulance"); story.early = t + (2 + Landing.ludington.ambulanceMinutes) * 60; later("staged", in: 20) }
            }
            if t >= max(m, story.early!) + 180 { story.found = t; say("tgDone"); if let h = helo, [.coming, .searching].contains(h.phase) { state.boat.sighted = nil }; close(tugOutcome(t)) }
            return
        }
        if more.course == nil, t > state.opened + Tuning.tugOwnMind, helo == nil || helo!.phase == .gone { story.used.append("tgOwn"); say("tgOwn"); steer("in") }
        var left = (more.course == "wind" ? Tuning.tugSlowKnots : tugKnotsNow) * Unit.knot * dt, p = state.truth.position
        func turn(to way: Double) {
            let off = angleDifference(way, more.heading), most = Tuning.tugTurn * dt
            more.heading = normalizedDegrees(more.heading + min(max(off, -most), most))
        }
        func ahead() -> Bool { let q = p + Vec.polar(more.heading, left); guard SeaChart.now.contains(q), SeaChart.now.depth(q) > 12 else { return false }; p = q; return true }
        if more.course == "in", let next = more.route.first {
            // With sea room she turns in a curve, bow first. Close in she follows the way through the channel.
            let way = p.bearing(to: next), isWide = p.distance(to: next) > 1500 && abs(angleDifference(way, more.heading)) > 8
            turn(to: way); if isWide, ahead() { left = 0 }
            while left > 0, let next = more.route.first {
                let d = p.distance(to: next); if d > left { p += (next - p) * (left / d); break }
                p = next; left -= d; more.route.removeFirst()
            }
            if more.route.isEmpty { more.moored = t + Tuning.tugMoorMinutes * 60 }
        } else { if let w = more.turnTo { turn(to: w) }; _ = ahead() }
        state.truth.position = p; story.known = [.init(position: p, radius: 60, time: t)]
        if t.truncatingRemainder(dividingBy: 60) == 0 { rebuildBelief(); if state.boat.phase == .standingBy { headForKayak() } }
    }
    /// One tick of the aircraft over the tug.
    func overTug(_ a: inout Asset) {
        let t = state.clock
        a.position = state.truth.position; a.speedKnots = 0
        if story.found != nil || tugIsIn { standBy(&a); return }
        if more.steady == nil {
            takeBack { $0.replies.contains { $0.tag == "tgWind" } }
            if more.course == "wind" { more.steady = t + 60 } else { more.wasTurned = true; steer("wind"); more.steady = t + Tuning.turnMinutes * 60; say("tgTurn") }
            if !more.deck { more.steady! += 4 * 60; say("tgClear") }
        }
        guard t >= more.steady! else { return }
        a.phase = .working; a.sighted = .ship; a.until = t + 11 * 60; say("heloSeesBoat")
    }
    func tugHoisted(_ a: inout Asset) {
        let t = state.clock, how = patient(t)
        story.found = t; say(["heloPerson", "heloPersonPoor", "heloPersonLost"][how])
        // Someone with a bad heart is never well enough to be kept waiting.
        a.phase = .searching; takeUp(1, max(how, 1)); finish(tugOutcome(t))
    }
    /// The first airport is under low cloud, as far as the crew of the aircraft can tell.
    var isMasonShut: Bool { state.kind == .tug && (more.diverted || state.clock >= (more.closes ?? .infinity)) }

    // MARK: Boat hits the pier in fog

    /// The people who stayed together have been picked up. Whether anyone is missing depends on a number nobody has checked.
    func groupFound(byBoat: Bool, _ picker: String? = nil) {
        let n = ["count": String(story.people - 1)]
        rescuedRaft(at: place(of: .raft)); more.byBoat = byBoat; more.picker = picker; let who = "pr" + (picker ?? "Boat"); if byBoat, picker == nil { more.pickedUp = place(of: .raft) }
        if !byBoat { story.aboard += story.people - 1 }
        // When someone else has them, the boat is still on its search, and carries on unless nobody is missing.
        if !byBoat { state.plan = nil }; if state.boat.isOut, state.boat.phase != .returning, !byBoat { state.boat.phase = .standingBy; state.boat.route = [] }
        if story.found != nil { more.countKnown = true; say(byBoat ? who + "Rest" : "prRest", n); passedOver(story.worst ?? 0); return }
        if more.countKnown || story.used.contains("prCount") && more.said == story.people { missing(say(byBoat ? who + "Short" : "prShort", n)); return }
        let id = say(byBoat ? who + "All" : "prAll", n)
        ask(id, [Reply(label: "That's everyone. Bring them in", line: byBoat ? "prBring" + (picker ?? "Boat") : "prBringIn", effect: .story, tag: "prBringIn"), Reply(label: "Have them check again, by name", line: byBoat ? "prNames" + (picker ?? "Boat") : "prNames", effect: .story, tag: "prNames")])
        holdOpen(id); later("prSelf", in: 4 * 60)
    }
    /// The motorboat that picked the group up: beside them for ten minutes, then in to the harbor at a speed for fog. GUESSES.
    var heronPassing: Passing? {
        guard state.kind == .pier, !isClosed, let p = more.pickedUp, let t = story.raftFound else { return nil }
        func at(_ p: Vec, _ h: Double, _ v: Double, _ note: String) -> Passing { Passing(id: Traffic.heron, kind: .charter, name: "BLUE HERON", position: p, heading: h, speedKnots: v, note: note) }
        let way = [p] + (Router.route(from: p, to: Place.dock) ?? [Place.harborEntrance]); var left = (state.clock - t - 600) * 7 * Unit.knot
        if left <= 0 { return at(p, p.bearing(to: way[1]), 0, "Taking them aboard") }
        for (a, b) in zip(way, way.dropFirst()) { let l = a.distance(to: b); if left < l { return at(a + (b - a) * (left / l), a.bearing(to: b), 7, "Heading in with them") }; left -= l }
        return nil
    }
    /// Now the station knows that somebody is still out there.
    func missing(_ call: Int) {
        more.countKnown = true; takeBack { $0.replies.contains { $0.tag == "prNames" } }
        if state.boat.phase == .returning { state.boat.phase = .standingBy; state.boat.route = [] }
        passedOver(0); if state.boat.phase == .standingBy { headForKayak() }
        askEarly(more.byBoat ? nil : call)
    }
    private func movePier() {
        let t = state.clock
        if t >= more.phoneGone, !story.used.contains("prGone") { story.used.append("prGone"); takeBack(from: .passenger); takeBack { $0.replies.contains { ["prSee", "prHold", "prCount"].contains($0.tag ?? "") } }; say("prGone") }
        guard let due = story.deputiesDue, t >= due, state.handover == nil else { return }
        story.deputiesDue = t < state.opened + 50 * 60 ? t + 9 * 60 : nil
        let who: Target = story.raftFound == nil ? .raft : .person
        guard who == .raft || story.found == nil else { story.deputiesDue = nil; return }
        let q = place(of: who), n = "heard\(Int(t))", hears = q.distance(to: Place.breakwaterLight) < 750 && (who == .raft || state.truth.onSurface(t) && t < state.truth.exhaustion) && r(n).chance(0.75)
        guard hears else { if !story.used.contains("prNone") { story.used.append("prNone"); say("prHeardNone") }; return }
        let spot = Story.Known(position: q + Vec.polar(r(n + "way").uniform(0, 360), r(n + "off").uniform(0, 110)), radius: 170, time: t)
        if who == .raft { story.known.append(spot); say("prHeardMany"); rebuildBelief(); if state.boat.phase == .standingBy { headForKayak() } }
        else { more.heard = spot; let id = say("prHeardOne"); missing(id) }
    }

    // MARK: Children blown out on a raft

    private func fallOff() {
        let t = state.clock
        more.isOff = true; more.toyAt = state.truth.position; state.truth.kayak = state.truth.person; state.truth.person = more.swimmer!
        var v = state.truth; Story.wearOut(&v, state.weather, from: t, u: r("last").uniform(0.25, 0.9), jacket: v.lifeJacket); state.truth = v
    }
    /// Someone has reached the raft, and nobody is on it.
    func emptyToy(at p: Vec, byAir: Bool, line: String? = nil) {
        more.toyFound = .init(position: p, radius: 60, time: state.clock); story.seeking = .person
        if !byAir { checked("the empty raft"); state.boat.phase = .standingBy; state.boat.route = []; state.boat.spot = nil }
        // The boat keeps its own search when it was the aircraft that looked.
        if !byAir { state.plan = nil }; cachedSuggestionReset(); let id = say(line ?? (byAir ? "heloToyEmpty" : "flEmpty"), place(p)); rebuildBelief()
        if !byAir { askResume(id) }
    }

    // MARK: Boat on fire

    static let helperKnots = 22.0
    private var goodBoatStart: Vec {
        let v = state.truth.position
        for i in 0..<12 { let p = v + Vec.polar(r("goodWay\(i)").uniform(0, 360), r("goodFar").uniform(2.4, 6.2) * Unit.nm); if SeaChart.now.isWater(p), SeaChart.now.isClear(from: p, to: v) { return p } }
        return Place.harborEntrance
    }
    private var holderKey: String { ["goodBoat": "Boat", "fireBoat": "Harbor"][more.holder ?? ""] ?? "" }
    private func intoTheWater(forced: Bool) {
        let t = state.clock
        more.inWater = t; more.wasForced = forced; takeBack(from: .burning); state.talk = nil
        var v = state.truth
        v.separation = v.position; v.separated = t; v.kayak = v.person; v.person = more.swimmer!
        Story.wearOut(&v, state.weather, from: t, u: r("last").uniform(0.4, 0.95), jacket: v.lifeJacket)
        // With nothing to hold them up they tire fast. GUESS.
        if !v.lifeJacket { v.exhaustion = min(v.exhaustion, t + r("tired").uniform(18, 40) * 60); v.death = min(v.death, v.exhaustion + 25 * 60) }
        state.truth = v; story.known.append(.init(position: v.position, radius: 150, time: t))
        say(forced ? "frGone" : "frJump"); rebuildBelief()
    }
    private func moveFire() {
        let t = state.clock
        if newerInTouch, more.spreads, t >= more.jumpAt, !state.queue.contains(where: { $0.tag == "frJump" }) { intoTheWater(forced: true) }
        moveWreck(Tuning.tick)
        // The rescuers don't wait for ever to be asked.
        if let a = more.asked, t > a + 4 * 60, state.isAskedAnywhere("frBringIn") { takeBack { $0.replies.contains { $0.tag == "frBringIn" } }; story.used.append("crewChose"); bringIn() }
    }
    /// All five are out of danger, aboard whoever got there first.
    func everyoneOff(_ holder: String) {
        let t = state.clock, how = more.inWater == nil || t < state.truth.exhaustion ? 0 : t < state.truth.death ? 1 : 2
        story.found = t; story.worst = how; more.holder = holder; more.asked = t; takeBack(from: .burning)
        let k = holderKey, id = say((how == 0 ? "frHave" : how == 1 ? "frHavePoor" : "frHaveLost") + k, ["count": String(story.people)])
        if holder == "boat" { state.plan = nil; state.boat.phase = .standingBy; state.boat.route = []; checked("the people from the Stardust", isPaddler: true) }
        startWreck()
        ask(id, [Reply(label: "Bring them in", line: "frBringIn" + k, effect: .story, tag: "frBringIn"), Reply(label: "Ask if anyone breathed smoke", line: "askFrSmoke" + k, effect: .story, tag: "frAskSmoke")]); holdOpen(id)
    }
    private func bringIn() {
        guard story.found != nil, state.handover == nil else { return }
        if more.holder == "boat" { begin(0, story.worst ?? 0, call: state.messages.last { $0.speaker == .rescue29 }?.id ?? 0); state.boat.phase = .recovering; state.boat.until = state.clock; return }
        for i in story.assets.indices where story.assets[i].phase == .working { story.assets[i].phase = .leaving; story.assets[i].route = Router.route(from: story.assets[i].position, to: Place.dock) ?? [Place.dock] }
    }
    /// A helper that isn't steered: the boat nearby, the city's boat, and the ship itself.
    func moveNewerAsset(_ a: inout Asset, _ dt: Double) {
        let t = state.clock
        if a.kind == .searchShip { moveShip(&a, dt); return }
        let mine = a.kind == .goodBoat ? "goodBoat" : "fireBoat"
        switch a.phase {
        case .getting: if t >= a.until { a.phase = .coming }
        case .coming:
            let burning = a.kind == .fireBoat && wreckIsOpen, goal = burning ? wreckPlace : state.truth.position
            if story.found != nil, !burning { a.phase = .leaving; a.route = Router.route(from: a.position, to: Place.dock) ?? [Place.dock]; return }
            a.route = Router.route(from: a.position, to: goal) ?? [goal]
            guard Self.step(&a, Self.helperKnots, dt) else { return }
            a.phase = .working; a.speedKnots = 0
            if story.found == nil { everyoneOff(mine) } else if wreck?.sunk == nil { say(wreck?.out == nil ? "frPump" : "frStays") }
        case .working:
            a.speedKnots = 0
            // With the people off its hands it stays with the boat until somebody takes it, or it is gone.
            if story.found != nil, a.kind == .fireBoat, more.holder != mine || wreck?.ending != nil {
                if wreckIsOpen { if a.position.distance(to: wreckPlace) > 40 { a.position = wreckPlace } }
                else { a.phase = .leaving; a.route = Router.route(from: a.position, to: Place.dock) ?? [Place.dock] }
            }
        case .leaving:
            // It waits for 29500 to come alongside.
            if more.holder == mine, wreck?.task == "relieve" { a.speedKnots = 0; return }
            guard Self.step(&a, Self.helperKnots, dt) else { return }
            guard more.holder == mine, wreck?.ending == nil else { a.phase = .gone; return }
            a.phase = .waiting; a.speedKnots = 0
            if story.early == nil { story.used.append("noAmbulance"); story.early = t + (2 + Landing.ludington.ambulanceMinutes) * 60; say(mine == "goodBoat" ? "frDockBoat" : "frDockHarbor") }
            a.until = max(t, story.early!) + 180
        case .waiting:
            guard more.holder == mine, t >= a.until, wreck?.ending == nil else { return }
            let back = a.kind == .fireBoat && wreckIsOpen && wreck?.isBurning == true
            say(mine == "goodBoat" ? "frDoneBoat" : back ? "frDoneBack" : "frDoneHarbor"); if back { a.phase = .coming }; close(story.worst == 2 ? .someLost : .allFound)
        default: break
        }
    }

    // MARK: A mayday with nobody there

    /// The bearing to a transmission. The mast at Ludington hears a radio at the light, or one far out behind it, from the same direction.
    private func hoaxBearing() {
        let tower = Place.southTower, from = more.isReal ? state.truth.position : Place.farLight, e = Tuning.bearingErrorShortCall
        let b = normalizedDegrees(tower.bearing(to: from) + (state.evidence.isEmpty ? r("bearing").uniform(-0.7, 0.7) : 0.3) * e).rounded()
        say("bearing", ["tower": Script.list("tower")[0], "bearing": three(b)]); state.evidence.append(.bearing(from: tower, degrees: b, time: state.clock, error: e)); rebuildBelief()
    }

    // MARK: Overboard from a ship at night

    private func turnBack() {
        if !story.used.contains("retrace") { story.used.append("retrace") }
        guard let i = story.assets.firstIndex(where: { $0.kind == .searchShip }), story.assets[i].phase == .waiting else { return }
        story.assets[i].phase = .searching; story.assets[i].until = more.along; story.assets[i].leg = -1
    }
    private func moveShip(_ a: inout Asset, _ dt: Double) {
        let t = state.clock, over = story.found != nil || state.handover != nil || state.isRescued
        switch a.phase {
        case .waiting: a.speedKnots = 0
            // A master turns back without being told, but it takes them time to be sure.
            if !over, t > state.opened + 25 * 60, !story.used.contains("retrace") { story.used += ["retrace", "shipChose"]; a.phase = .searching; a.until = more.along; a.leg = -1; say("obOwn") }
        case .searching:
            if over { a.phase = .waiting; story.used.append("shipDone"); return }
            let first = max(more.along - (state.opened - more.lastSeen) * more.knots * Unit.knot - Unit.nm, 0), step = Tuning.retraceKnots * Unit.knot * dt
            a.until += Double(a.leg) * step; if a.until <= first { a.leg = 1 } else if a.until >= more.along { a.leg = -1 }
            let p = Story.along(more.track, a.until); if p.distance(to: a.position) > 1 { a.heading = a.position.bearing(to: p) }; a.position = p; a.speedKnots = Tuning.retraceKnots
            let width = Spotting.sweepWidth(state.weather, t, lifeJacket: 0.5)
            state.sweeps.append(Sweep(time: t, position: p, run: step, width: width, target: .person))
            guard let hit = spot(from: p, run: step, factor: 1, air: false) else { return }
            // They hold a light on them. Nobody can be lifted from the water over a side that high in this sea.
            a.phase = .working; a.speedKnots = 0; story.known.append(.init(position: hit.position, radius: 90, time: t))
            state.contacts = contacts + [Contact(boat: 7, time: t, position: hit.position, what: "a person in the water")]
            say("obSees", place(hit.position)); rebuildBelief()
            if [.standingBy, .transit, .searching].contains(state.boat.phase) { state.plan = nil; state.boat.phase = .standingBy; headForKayak() }
        case .working:
            if over { a.phase = .waiting; return }
            guard state.truth.onSurface(t) else { a.phase = .searching; say("obLostSight"); return }
            a.position = state.truth.position + Vec(180, 0)
            if t.truncatingRemainder(dividingBy: 60) == 0 { story.known[story.known.count - 1] = .init(position: state.truth.position, radius: 90, time: t); rebuildBelief(); if state.boat.phase == .standingBy, state.boat.route.isEmpty == false { headForKayak() } }
        default: break
        }
    }
    /// The ship has a light on them, so 29500 goes straight there.
    private var isLit: Bool { story.assets.contains { $0.kind == .searchShip && $0.phase == .working } }

    // MARK: Shared places

    /// Where something really is, for the kinds where it isn't simply `truth.position`.
    func newerPlace(_ k: Target) -> Vec? {
        let v = state.truth
        if k == .toy, more.isOff, let a = more.toyAt, let off = more.offAt { return a + v.kayak.displacement(state.weather, off, state.clock, from: a) }
        if state.kind == .fire, k == .powerboat, wreck != nil { return wreckPlace }
        if state.kind == .fire, k == .powerboat, let at = more.inWater { return v.separation + v.kayak.displacement(state.weather, at, state.clock, from: v.separation) }
        return nil
    }
    var newerLookedFor: [Target] {
        let t = state.clock, s = story, open = s.found == nil && state.handover == nil
        switch state.kind {
        case .pier: return (s.raftFound == nil ? [.raft] : []) + (s.found == nil && state.truth.onSurface(t) ? [.person] : [])
        case .floatie: guard open else { return [] }; return !more.isOff ? [.toy] : (more.toyFound == nil ? [.toy] : []) + (state.truth.onSurface(t) ? [.person] : [])
        case .fire: return open ? [more.inWater == nil ? .powerboat : .person] : []
        case .hoax: return open && more.isReal ? [.powerboat] : []
        case .overboard: return open && !state.isRescued && state.truth.onSurface(t) ? [.person] : []
        default: return []
        }
    }
    /// 29500 has got to the place it was sent. True when there was something for it to do there.
    func newerArrived() -> Bool {
        let there: Target? = state.kind == .fire && story.found == nil ? (more.inWater == nil ? .powerboat : .person) : state.kind == .overboard && isLit ? .person : nil
        if state.kind == .fire, atWreck() { return true }
        if state.kind == .tug { withTheTug(); return true }
        guard let there else { return false }
        state.boat.sighted = there; state.falseSighting = false; startSighting(place(of: there)); return true
    }
    /// True when what the crew has reached belongs to these cases and is dealt with.
    func newerReached(_ k: Target) -> Bool {
        let t = state.clock
        switch (state.kind, k) {
        case (.pier?, .raft): checked(called(.raft), isPaddler: true); groupFound(byBoat: false)
        case (.pier?, .person): more.countKnown = true; return false
        case (.floatie?, .toy): emptyToy(at: state.boat.position, byAir: false)
        case (.fire?, _): everyoneOff("boat")
        case (.hoax?, _):
            checked("the boat", isPaddler: true); story.found = t; story.worst = !state.truth.alive(t) ? 2 : state.truth.exhaustion > t ? 0 : 1
            let id = say(["foundWell", "foundPoor", "foundLost"][story.worst!]); state.boat.phase = .recovering; state.boat.until = t; state.boat.route = []; begin(0, story.worst!, call: id)
        default: return false
        }
        return true
    }
    /// What crews call it.
    func called(_ k: Target) -> String {
        switch (state.kind, k) {
        case (.pier?, .raft): "the group in the water"
        case (.floatie?, .person), (.floatie?, .toy): "the children"
        case (.fire?, .person): "the people in the water"
        default: Self.word(k)
        }
    }

    // MARK: Words for the screens

    var newerWhy: String {
        switch state.kind {
        case .pier: "Keep it tight. In this fog the crew has to stop and listen, and nobody has drifted far."
        case .floatie: state.sought == .toy ? "A light raft goes with the wind, faster than you'd think and straight off the beach." : "Off the raft they hardly drift at all, so they lie back along the way it came."
        case .hoax: "One bearing gives a direction and no distance, so the area is long and thin."
        case .overboard: story.known.isEmpty ? "They could have gone over anywhere between the last time they were seen and now. That makes it a line, not a circle." : "The ship has seen them, so start there."
        default: ""
        }
    }
    var newerLabel: (title: String, second: String) {
        let at = Clock.text(kayak.time)
        return switch state.kind {
        case .tug: ("DOROTHY KANE \(at)", more.course == "wind" ? "Into the wind, slow" : more.moored != nil ? "Tied up at the wharf" : more.course == "in" ? "Bound for Ludington" : "Under way")
        case .pier: story.known.count > 1 ? ("HEARD \(at)", "Voices near here") : ("EARLY RISER \(at)", "Hit the breakwater here")
        case .floatie: ("RAFT \(at)", "Last seen near here")
        case .fire: more.inWater == nil ? ("STARDUST \(at)", "On fire") : ("IN THE WATER \(at)", "Left the boat here")
        case .hoax: story.known.isEmpty ? ("BIG SABLE LIGHT", "The bearing runs through here") : ("SOMETHING LOW \(at)", "Reported near here")
        default: story.known.isEmpty ? ("MISSED \(at)", "Where the ship was") : ("SEEN \(at)", "By the Thomas Harlan")
        }
    }
    var newerScene: String { switch state.kind { case .tug: "tug"; case .pier: "breakwater"; case .floatie: "raft"; case .fire: "fire"; case .hoax: "bearing"; default: "ship's track" } }
    var newerEnd: (start: String, startNote: String, end: String) {
        let at = Clock.text(state.truth.separated)
        return switch state.kind {
        case .tug: ("CALLED HERE", "Bound along the coast", "DOROTHY KANE")
        case .pier: ("SANK \(at)", "Everyone went in here", "THE DECKHAND")
        case .floatie: ("BLEW OUT \(at)", "Left the beach here", "THE CHILDREN")
        case .fire: ("FIRE", "Called for help here", "THE PEOPLE")
        case .hoax: ("SWAMPED", "Called for help here", "THE BOAT")
        default: ("WENT OVER \(at)", "Fell from the ship here", "THE CREWMAN")
        }
    }
    var newerStory: String {
        let at = Clock.text(state.truth.separated)
        return switch state.kind {
        case .tug: "The red line is the way the tug went."
        case .pier: "What happened: \(story.people) people were aboard when it sank at \(at). The red line is how the deckhand drifted. The gold line is the group's."
        case .floatie: more.isOff ? "What happened: the raft tipped at \(Clock.text(more.offAt ?? 0)) and they came off it. The red line is their drift." : "The red line is how the raft drifted. They stayed on it the whole time."
        case .fire: more.inWater == nil ? "They stayed aboard until someone took them off. The red line is the boat's drift." : "The red line is how they drifted, first on the boat and then in the water from \(Clock.text(more.inWater!))."
        case .hoax: more.isReal ? "It was real. A wave filled the boat, and that one call was all the radio had in it. The red line is their drift." : "Nobody was ever in trouble. The call came from a radio inside the lighthouse. You couldn't have known that from the call alone."
        default: "What happened: they fell from the ship at \(at), and were missed at \(Clock.text(state.opened)). The red line is their drift."
        }
    }
}

extension Game {
    /// The tug sends out AIS like any ship over 65 feet, so the chart follows her while the case is open.
    /// SOURCE: 33 CFR 164.46, commercial towing vessels of 26 feet or more.
    public var tugOnChart: Passing? {
        guard state.kind == .tug, !isClosed else { return nil }
        let still = more.moored != nil
        return Passing(id: -1, kind: .barge, name: "DOROTHY KANE", position: state.truth.position, heading: more.heading, speedKnots: still ? 0 : more.course == "wind" ? Tuning.tugSlowKnots : tugKnotsNow, note: "")
    }
    /// Which way the smoke blows, until everyone from the burning boat is aboard another one.
    public var smoke: Double? {
        guard state.kind == .fire, !isClosed, story.found == nil || burnedBoat?.isBurning == true else { return nil }
        return normalizedDegrees(state.weather.windFrom(state.clock) + 180)
    }
}
