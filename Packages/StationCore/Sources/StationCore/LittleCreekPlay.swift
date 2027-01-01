import Foundation

// How Little Creek's nine own cases run. The shared machinery (the boat, searches, tows, the aircraft, the ambulance) is the same as in every other case.

extension Game {
    var isBay: Bool { state.kind?.isBay == true }
    var bay: Bay { get { state.story?.bay ?? Bay() } set { state.story?.bay = newValue } }
    private var kind: CaseKind { state.kind ?? .kayak }

    // MARK: Questions

    /// What can be asked, best first in `bayBest`, and shown in this order so the first is not always the most pressing.
    var bayQuestions: [(String, String, String)] {
        switch kind {
        case .crossing: [("lcxSee", "Ask what they can see aboard", "askLcxSee"), ("lcxSlow", "Ask if the ship can hold back", "askLcxSlow"), ("lcxHorn", "Ask for the danger signal and a light", "askLcxHorn")]
        case .squall: [("lcqAnchor", "Ask if they can anchor", "askLcqAnchor"), ("lcqPeople", "Ask persons on board, advise life jackets", "askLcqPeople"), ("lcqLight", "Have them show a light", "askLcqLight")]
        case .rocks: [("lcrHurt", "Ask if anyone is hurt", "askLcrHurt"), ("lcrCount", "Ask how many were on the boat", "askLcrCount"), ("lcrStay", "Keep them on the rocks, together", "askLcrStay")]
        case .cruise: [("lccLee", "Ask for a lee and a ladder", "askLccLee"), ("lccPatient", "Ask about the patient", "askLccPatient"), ("lccTurn", "Ask them to turn back toward Cape Henry", "askLccTurn")]
        case .truck: [("lctWear", "Ask if anything is floating with him", "askLctWear"), ("lctSeen", "Ask who saw the driver, and which way", "askLctSeen"), ("lctWhere", "Ask exactly where and when", "askLctWhere")]
        case .lynnhaven: [("lcvWear", "Ask what they were wearing", "askLcvWear"), ("lcvPlan", "Ask where they were going", "askLcvPlan"), ("lcvHabit", "Ask if this is like them", "askLcvHabit")]
        case .offshore: [("lcfPeople", "Ask persons on board, advise life jackets", "askLcfPeople"), ("lcfBeacon", "Have them switch on the beacon", "askLcfBeacon"), ("lcfRaft", "Have them stay with the raft", "askLcfRaft")]
        case .swimmers: [("lcsCount", "Ask how many are still out there", "askLcsCount"), ("lcsFloat", "Have them throw something that floats", "askLcsFloat"), ("lcsPoint", "Have them keep pointing at the swimmer", "askLcsPoint")]
        case .collier: [("lcgBottom", "Ask about the bottom and their draft", "askLcgBottom"), ("lcgHurt", "Ask about the crew and any leak", "askLcgHurt"), ("lcgTanks", "Have them measure every tank", "askLcgTanks")]
        default: []
        }
    }
    /// The most pressing first.
    static let bayBest = ["lcxSlow", "lcxHorn", "lcxSee", "lcqPeople", "lcqAnchor", "lcqLight", "lcrCount", "lcrStay", "lcrHurt", "lccPatient", "lccTurn", "lccLee", "lctSeen", "lctWhere", "lctWear", "lcvPlan", "lcvWear", "lcvHabit",
                          "lcfBeacon", "lcfPeople", "lcfRaft", "lcsFloat", "lcsPoint", "lcsCount", "lcgHurt", "lcgTanks", "lcgBottom", "lcgWait", "lcgTry", "lcgAnchor", "lcfPass"]
    var bayStandBy: String { ["crossing": "lcxStandBy", "squall": "lcqStandBy", "rocks": "lcrStandBy", "cruise": "lccStandBy", "truck": "lctStandBy", "lynnhaven": "lcvStandBy", "offshore": "lcfStandBy", "swimmers": "lcsStandBy", "collier": "lcgStandBy"][kind.rawValue]! }
    /// Whether the ones who called can still be asked.
    var bayInTouch: Bool {
        switch kind {
        case .offshore: story.lostTouch == nil
        case .collier: bay.afloat == nil
        case .rocks: !story.used.contains("offRocks")
        default: story.found == nil
        }
    }

    // MARK: Requests and orders

    struct BayRequest { let title: String, note: String, line: String, tag: String, wait: ClosedRange<Double> }
    /// The orders that only one case has.
    func bayRequest(_ o: Order) -> BayRequest? {
        switch (kind, o) {
        case (.crossing, .request1): .init(title: "Ask Dispatch for medics at the dock", note: "Four people who may not have slept for days.", line: "askLcxMedic", tag: "lcxMedic", wait: 5...8)
        case (.squall, .request1): .init(title: "Ask for officers on the beach", note: "In case the boat gets there before yours.", line: "askLcqBeach", tag: "lcqBeach", wait: 5...8)
        case (.rocks, .request1): .init(title: "Ask bridge police to check the hull", note: "Someone could be under it, or holding on to it.", line: "askLcrHull", tag: "lcrHull", wait: 240...420)
        case (.cruise, .request1): .init(title: "Ask Sector for the flight surgeon", note: "A doctor on call who advises how to move a patient.", line: "askLccSurgeon", tag: "lccSurgeon", wait: 150...300)
        case (.truck, .request1): .init(title: "Have police look along the pilings", note: "He could be holding on under the bridge.", line: "askLctPiles", tag: "lctPiles", wait: 300...600)
        case (.truck, .request2): .init(title: "Ask for divers to check the truck", note: "The only way to know that the cab is empty. It takes a while.", line: "askLctDivers", tag: "lctDivers", wait: 2100...3000)
        case (.lynnhaven, .request1): .init(title: "Have officers check the ramp", note: "Is the car still there, and is the kayak gone?", line: "askLcvRamp", tag: "lcvRamp", wait: 420...780)
        case (.lynnhaven, .phoneCompany): .init(title: "Ask where the phone was last", note: "Dispatch can ask the phone company.", line: "askLcvPhone", tag: "lcvPhone", wait: 420...780)
        case (.offshore, .request1): .init(title: "Ask Sector about a beacon signal", note: "A satellite can hear an emergency beacon anywhere.", line: "askLcfSignal", tag: "lcfSignal", wait: 60...150)
        case (.offshore, .request2): .init(title: "Ask Sector for a cutter", note: "One may already be at sea out there.", line: "askLcfCutter", tag: "lcfCutter", wait: 20...40)
        case (.swimmers, .request1): .init(title: "Ask for beach rescue and a drone", note: "Rescue boards, and a camera that sees heat.", line: "askLcsBeach", tag: "lcsBeach", wait: 5...8)
        case (.collier, .request1): .init(title: "Ask for tugs", note: "They need more than an hour to get there.", line: "askLcgTugs", tag: "lcgTugs", wait: 60...150)
        case (.collier, .request2): .init(title: "Ask Sector when the tide is high", note: "The ship floats best at the top of the tide.", line: "askLcgTide", tag: "lcgTide", wait: 8...14)
        default: nil
        }
    }
    var bayOrders: [Order] {
        let medic: [Order] = story.aboard > 0 || story.lift != nil ? [.medic] : []
        switch kind {
        case .crossing: return [.callBack, .launch, .broadcast, .request1, .recall]
        case .squall: return [.callBack, .launch, .broadcast, .request1, .recall]
        case .rocks: return medic + [.callBack, .launch, .request1, .broadcast, .harborOne, .patrol, .helicopter, .updateHelo, .search, .recall, .suspend]
        case .cruise: return medic + [.callBack, .request1, .launch, .helicopter, .recall] + (canRelease ? [.updateHelo] : [])
        case .truck: return medic + [.callBack, .launch, .request1, .request2, .harborOne, .patrol, .broadcast, .helicopter, .updateHelo, .search, .recall, .suspend]
        case .lynnhaven: return medic + [.callBack, .request1, .phoneCompany, .broadcast, .launch, .helicopter, .updateHelo, .patrol, .harborOne, .search, .recall, .suspend]
        case .offshore: return medic + [.callBack, .request1, .launch, .helicopter, .request2, .broadcast, .updateHelo, .search, .recall, .suspend]
        case .swimmers: return medic + [.callBack, .request1, .launch, .harborOne, .patrol, .helicopter, .updateHelo, .broadcast, .search, .recall, .suspend]
        default: return [.callBack, .request1, .request2, .launch, .broadcast, .helicopter] + (canRelease ? [.updateHelo] : []) + [.recall]
        }
    }
    func bayTitle(_ o: Order) -> String? {
        switch (o, kind) {
        case (.callBack, .crossing), (.callBack, .cruise), (.callBack, .collier): "Call the ship back"
        case (.broadcast, .crossing), (.broadcast, .collier): "Warn other vessels"
        case (.broadcast, .offshore), (.broadcast, .swimmers), (.broadcast, .truck): "Broadcast to all vessels"
        default: bayRequest(o)?.title
        }
    }
    func bayAvailable(_ o: Order) -> (allowed: Bool, note: String)? {
        let t = state.clock, s = story, phase = state.boat.phase
        func once(_ tag: String, _ note: String) -> (Bool, String) {
            guard s.used.contains(tag) else { return (true, note) }
            guard let q = state.queue.first(where: { $0.tag == tag }) else { return (false, "Asked already.") }
            let m = Int(((q.time - t) / 300).rounded(.up)) * 5; return (false, m <= 5 ? "Asked. Waiting for an answer." : "Asked. They'll call back, in about \(m) minutes.")
        }
        if let q = bayRequest(o) {
            if kind == .collier, bay.afloat != nil { return (false, "The ship is afloat again.") }
            return once(q.tag, q.note)
        }
        switch o {
        case .launch where phase == .moored: return (true, "Crew of four, under way in about \(Int(Tuning.launchMinutes)) minutes.")
        case .broadcast: return once("broadcast", kind == .crossing || kind == .collier ? "Tells everyone near the channel what is in the way." : "Asks every boat nearby to help and keep watch.")
        case .search where [.assisting, .towing].contains(phase): return (false, "The boat is with them.")
        case .search where s.found != nil && !(kind == .rocks && isEveryoneOff && state.handover == nil && s.worst == nil): return (false, kind == .rocks ? "The others are still on the rocks." : "Nobody is left to look for.")
        case .search where s.isLocated && s.found == nil: return (false, kind == .rocks ? "Everyone you know of is on the rocks." : "You know where they are.")
        case .helicopter where state.handover != nil || story.found != nil: return (false, "It isn't needed any more.")
        case .helicopter where kind == .collier && s.assets.contains { $0.kind == .helicopter && $0.phase == .gone }: return (false, "It has already looked the ship over.")
        case .recall where [.assisting, .towing].contains(phase) && [.cruise, .collier].contains(kind): return (false, "They are needed there.")
        case .suspend where s.isLocated && s.found == nil: return (false, "You know where they are.")
        default: return nil
        }
    }
    /// True when the order was one of this case's own.
    func bayPerform(_ o: Order) -> Bool {
        guard let q = bayRequest(o) else { return false }
        let d = r(q.tag + "wait"); say(q.line); story.used.append(q.tag); later(q.tag, in: q.wait.lowerBound < 60 ? answerTime() + d.uniform(0, 4) : d.uniform(q.wait.lowerBound, q.wait.upperBound))
        if q.wait.lowerBound >= 60 { later(q.tag + "Wait", in: answerTime()) }
        return true
    }
    func bayBroadcast() {
        switch kind {
        case .offshore where bay.flag: later("lcfHeard", in: r("heard").uniform(7, 16) * 60)
        case .lynnhaven where !bay.flag: if r("kayak").chance(0.75) { later("lcvKayak", in: r("kayakAt").uniform(16, 40) * 60) }
        default: break
        }
    }

    // MARK: What people answer

    func openBay() {
        switch kind {
        case .truck, .lynnhaven: offerBay(say(["truck": "lctReport", "lynnhaven": "lcvReport"][kind.rawValue]!, kind == .lynnhaven ? ["time": Clock.text(story.known[0].time)] : [:]))
        case .rocks: offerBay(say("lcrReport"))
        case .swimmers: offerBay(say("lcsReport"))
        default: offerBay(say(["crossing": "lcxReport", "squall": "lcqReport", "cruise": "lccReport", "offshore": "lcfReport", "collier": "lcgReport"][kind.rawValue]!, place(story.known[0].position)))
        }
    }
    private func jacket(_ yes: Bool) { state.evidence.append(.wearsLifeJacket(yes)); rebuildBelief() }
    private func seen(_ p: Vec, _ radius: Double, at t: Double? = nil) { story.known.append(.init(position: p, radius: radius, time: t ?? state.clock)); rebuildBelief() }
    /// Which way a drifting person is going now, in the words of someone watching.
    private func setting(_ from: Vec, _ a: Double, _ b: Double) -> String {
        let d = state.truth.person.displacement(state.weather, a, b, from: from); return Script.list("direction")[Int((Vec.zero.bearing(to: d) / 45).rounded()) % 8]
    }
    /// True when the event was one of these.
    func bayEvent(_ tag: String) -> Bool {
        let t = state.clock, v = state.truth, w = state.weather
        let isQuestion = bayQuestions.contains { $0.0 == tag }
        if isQuestion, !bayInTouch { return true }
        switch tag {
        // Sailboat in front of a ship
        case "lcxSlow": bay.held = t; bay.end = max(bay.end, t + Tuning.shipHolds); offerBay(say(tag))
        case "lcxMedic": say("lcxMedic")
        case "lcxAgain":
            guard story.used.contains("letgo") else { return true }
            story.used.removeAll { $0 == "letgo" }
            guard state.boat.phase == .standingBy else { say("lcxBack"); return true }
            say("lcxAgain"); story.found = t; story.choice = .init(isTow: true, landing: .ludington, at: t); story.isSecured = true; state.boat.phase = .assisting; state.boat.until = t + Tuning.towRigMinutes * 60
        // Six adrift in a squall
        case "lcqPeople": jacket(true); offerBay(say(tag, ["count": String(story.people)]))
        case "lcqAnchor": if bay.flag { story.holds = true; state.truth.person.isStill = true }; seen(v.position, 60); offerBay(say(bay.flag ? "lcqHolds" : "lcqDrags"))
        case "lcqBeach": say(tag)
        // Capsized at Second Island
        case "lcrCount":
            if bay.flag { missing(jacket: v.lifeJacket) }
            offerBay(say(bay.flag ? v.lifeJacket ? "lcrFive" : "lcrFiveBare" : "lcrFour", bay.flag ? ["direction": setting(v.separation, v.separated, t)] : [:]))
        case "lcrHull": say(tag); offerRoger("lcRogerPolice", "Thank them")
        // Chest pains on a cruise ship
        case "lccPatient": offerBay(say(t > bay.end ? "lccWorse" : "lccPatient"))
        case "lccTurn": bay.held = t; offerBay(say(tag))
        case "lccLee": offerBay(say(tag))
        case "lccSurgeon": say(w.seasFeet(t) < Tuning.roughAlongside ? "lccByBoat" : "lccByAir"); offerRoger("lcRogerSector", "Thank them")
        case "lccWorse": if story.found == nil, state.handover == nil { say("lccWorse") }
        // Truck through the rail
        case "lctWhere": seen(v.separation, 150, at: v.separated); offerBay(say(tag, place(v.separation).merging(["time": Clock.text(v.separated)]) { a, _ in a }))
        case "lctSeen":
            if bay.flag { offerBay(say("lctSank")) } else {
                let q = v.separation + v.person.displacement(w, v.separated, v.separated + 180, from: v.separation); seen(q, 300, at: v.separated + 180)
                offerBay(say("lctSwam", ["direction": setting(v.separation, v.separated, t)]))
            }
        case "lctWear": jacket(v.lifeJacket); offerBay(say(v.lifeJacket ? "lctFloats" : "lctNothing"))
        case "lctPiles":
            if bay.flag, t < bay.end { story.isLocated = true; seen(v.position, 40); say("lctFound", place(v.position)); offerRoger("lctHold", "Tell him the boat is coming"); if state.boat.phase == .standingBy || state.boat.phase == .transit || state.boat.phase == .searching { state.plan = nil; state.boat.phase = .standingBy; headForKayak() } }
            else { say("lctNoPiles"); offerRoger("lcRogerPolice", "Thank them") }
        case "lctDivers": say(tag); offerRoger("lcRogerDispatch", "Thank them")
        // Kayaker overdue
        case "lcvPlan": bay.knowsWay = true; offerBay(say(["300": "lcvBridge", "330": "lcvBridge", "20": "lcvChannel", "50": "lcvCape"][String(Int(bay.course))]!)); rebuildBelief()
        case "lcvWear": jacket(v.lifeJacket); offerBay(say(v.lifeJacket ? "lcvWear" : "lcvBare"))
        case "lcvRamp":
            if bay.flag { say("lcvSafe"); close(.safeAshore) } else { say(tag); offerRoger("lcRogerDispatch", "Thank them") }
        case "lcvPhone":
            if bay.flag { say("lcvHome"); offerRoger("lcRogerDispatch", "Thank them"); return true }
            bay.heard = (max(v.separated - 900, v.launchTime + 600) / 300).rounded(.down) * 300; say(tag, ["time": Clock.text(bay.heard!)]); offerRoger("lcRogerDispatch", "Thank them"); rebuildBelief()
        case "lcvKayak":
            let p = v.separation + v.kayak.displacement(w, v.separated, t, from: v.separation); guard SeaChart.now.isWater(p), sailerIsThere(tag) else { return true }
            bay.kayak = .init(position: p, radius: 100, time: t); say(tag, place(p)); reported("empty kayak", at: p); offerRoger("rogerKestrel", "Thank them"); rebuildBelief()
        // Sport fisher sinks far offshore
        case "lcfPeople", "lcfRaft", "lcfBeacon":
            guard story.lostTouch == nil else { return true }
            story.turns -= 1; if tag == "lcfPeople" { jacket(true) }
            let id = say(tag, tag == "lcfPeople" ? ["count": String(story.people)] : [:])
            if story.turns > 0 { offerBay(id) } else { later("lcfLost", in: 10) }
        case "lcfLost": if story.lostTouch == nil { story.lostTouch = t; takeBack(from: .sportFisher); say(tag) }
        case "lcfSignal":
            // The beacon goes off by itself when it floats free, but later than when someone switches it on.
            if !story.used.contains("lcfBeacon"), t < state.opened + 25 * 60 { say("lcfNoSignal"); later("lcfSignal", in: 12 * 60); return true }
            let p = v.position + Vec(state.random.gaussian(0, 60), state.random.gaussian(0, 60)), first = !story.isLocated
            guard story.found == nil else { return true }
            story.isLocated = true; seen(p, 200); say(first ? "lcfSignal" : "lcfSignalNew", place(p)); if first { offerRoger("lcRogerSector", "Thank them") }
            later("lcfSignal", in: 20 * 60)
            if [.standingBy, .transit, .searching].contains(state.boat.phase) { state.plan = nil; state.boat.phase = .standingBy; headForKayak() }
        case "lcfCutter":
            let from = v.position + Vec.polar(r("cutter").uniform(20, 160), r("cutterFar").uniform(12, 20) * Unit.nm)
            story.assets.append(Asset(.cutter, at: from, until: t)); say(tag, ["eta": Self.longEta(from.distance(to: v.position) / (Tuning.cutterKnots * Unit.knot))])
        case "lcfHeard":
            guard story.found == nil, story.raftFound == nil, sailerIsThere(tag) else { return true }
            let p = v.position + Vec(state.random.gaussian(0, 150), state.random.gaussian(0, 150)); story.isLocated = true; seen(p, 350); say(tag, place(p)); offerRoger("rogerKestrel", "Thank them")
            if [.standingBy, .transit, .searching].contains(state.boat.phase) { state.plan = nil; state.boat.phase = .standingBy; headForKayak() }
        // Swimmers missing at night
        case "lcsPoint": seen(v.position + Vec(state.random.gaussian(0, 60), state.random.gaussian(0, 60)), 160); offerBay(say(tag, ["direction": setting(v.position, t, t + 600)]))
        case "lcsFloat":
            if v.onSurface(t), t < v.exhaustion, r("ring").chance(0.4) { state.truth.lifeJacket = true; state.truth.exhaustion = t + (v.exhaustion - t) * 3; state.truth.death = t + (v.death - t) * 3; jacket(true); offerBay(say("lcsFloatYes")) }
            else { offerBay(say("lcsFloatNo")) }
        case "lcsBeach": story.deputiesDue = t + r("beach").uniform(Tuning.beachCrewMinutes.lowerBound, Tuning.beachCrewMinutes.upperBound) * 60; say(tag)
        // Coal ship aground
        case "lcgTanks": offerBay(say(bay.flag ? "lcgTankWet" : "lcgTanks"))
        case "lcgTugs": bay.tugs = t + Tuning.tugMinutes * 60; say(tag)
        case "lcgTide": story.told = t; say(tag, ["time": Clock.text((bay.end / 600).rounded() * 600)])
        case "lcgImpatient":
            guard bay.afloat == nil else { return true }
            ask(say(tag), [Reply(label: "Yes, back off with your engine now", line: "lcgNow", effect: .story, tag: "lcgNow"), Reply(label: "No, wait for high water and the tugs", line: "lcgWait", effect: .story, tag: "lcgWait")])
        case "lcgStuck": say(tag)
        case "lcgOver": say("lcgOver")
        default:
            if isQuestion { offerBay(say(tag)); return true }
            if tag.hasPrefix("lc"), Script.byID[tag] != nil { say(tag); return true }
            return tag.hasPrefix("lc")
        }
        return true
    }
    /// Someone was aboard who is not on the rocks, and now there is a search.
    private func missing(jacket yes: Bool) { story.used.append("missing"); state.evidence.append(.wearsLifeJacket(yes)); story.known.append(.init(position: state.truth.separation, radius: 200, time: state.truth.separated)); rebuildBelief() }
    var bayMissing: Bool { kind != .rocks || bay.flag && story.used.contains("missing") }
    private var isEveryoneOff: Bool { story.used.contains("offRocks") }

    /// Answers that are choices, not questions. True when it was one.
    func bayReply(_ r: Reply) -> Bool {
        let t = state.clock
        switch r.tag ?? "" {
        case "letgo":
            say(r.line); story.used += ["letgo", "letgone"]; story.found = nil; story.isSecured = false; state.boat.phase = .standingBy; state.boat.until = 0; state.boat.route = []; if state.log.chose == nil { state.log.chose = t }; later("lcxAgain", in: 14 * 60)
        case "lcgNow": say(r.line); story.used.append("lcgNow"); later("lcgStuck", in: 9 * 60)
        case "lcgWait", "lcgTry", "lcgLater": say(r.line); story.used.append(r.tag!); if r.tag == "lcgTry" { bay.busy = t } else if r.tag == "lcgLater" { bay.busy = t + 40 * 60 }
        case "lcgAnchor", "lcgSail":
            say(r.line); story.used.append(r.tag!); state.log.chose = t; bay.busy = t + 14 * 60
        case "lcfPass":
            say(r.line); story.used += ["lcfPass", "lcfCutterDecided"]
            if [.standingBy, .transit, .searching].contains(state.boat.phase) { state.plan = nil; state.boat.phase = .standingBy; headForKayak() }
        case "lcfKeep": say(r.line); story.used += ["lcfKeep", "lcfCutterDecided"]; bay.busy = t + 60
        default: return false
        }
        return true
    }

    // MARK: Time

    func moveBay(_ dt: Double) {
        let t = state.clock, w = state.weather, everyMinute = t.truncatingRemainder(dividingBy: 60) == 0
        switch kind {
        case .crossing:
            guard story.found == nil else { return }
            // Back and forth across the channel, about once in twenty minutes, with nobody really steering.
            let v = state.truth, k = (t - state.opened) / 1200 * 2 * .pi, across = Vec.polar(Coast.now.floodToward + 90, 1), along = Vec.polar(Coast.now.floodToward, 1)
            state.truth.position = v.separation + across * (420 * sin(k + bay.course) - 420 * sin(bay.course)) + along * (160 * sin(k / 2.3))
            if everyMinute { story.known = [.init(position: state.truth.position, radius: 60, time: t)]; if state.boat.phase == .standingBy, !story.used.contains("letgo") { headForKayak() } }
            if t >= bay.end, !story.used.contains("close"), !story.used.contains("letgo") { story.used.append("close"); say(bay.held == nil ? "lcxClose" : "lcxComing") }
        case .squall:
            if story.holds, story.found == nil, t > state.opened + 55 * 60 { story.holds = false; state.truth.person.isStill = nil; seen(state.truth.position, 60); say("lcqSlips") }
            if everyMinute, story.found == nil, t.truncatingRemainder(dividingBy: 300) == 0 { story.known = [.init(position: state.truth.position, radius: 150, time: t)]; if state.boat.phase == .standingBy { headForKayak() } }
        case .cruise:
            if state.handover == nil, story.found == nil {
                // Outward bound at first. Once asked, she comes back toward the cape and slows down to meet the boat.
                let (way, knots) = cruiseCourse
                if let way { let n = state.truth.position + Vec.polar(way, knots * Unit.knot * dt); if SeaChart.now.depth(n) > 8, SeaChart.now.contains(n + Vec(3000, 0)) { state.truth.position = n } }
                if everyMinute { story.known = [.init(position: state.truth.position, radius: 60, time: t)]; if state.boat.phase == .standingBy { headForKayak() } }
                if t >= bay.end, !story.used.contains("worse") { story.used.append("worse"); say("lccWorse") }
            }
        case .truck:
            // Cold hands let go in the end. Then he goes with the tide.
            if bay.flag, story.found == nil, state.handover == nil, t >= bay.end, state.truth.person.isStill == true { state.truth.person.isStill = nil; if story.isLocated { story.isLocated = false; seen(state.truth.position, 60); say("lctLetGo", ["direction": setting(state.truth.position, t, t + 600)]) } }
        case .rocks:
            if story.used.contains("missing"), !story.isLocated || isEveryoneOff { story.isLocated = false }
        case .offshore: moveCutterCall()
        case .swimmers: moveBeachCrew()
        case .collier: moveCollier(w)
        default: break
        }
    }
    /// Which way the cruise ship is steaming, nil once it waits off the cape, and how fast.
    var cruiseCourse: (way: Double?, knots: Double) {
        let toBoat = state.boat.isOut && state.boat.position.distance(to: state.truth.position) < 3 * Unit.nm, back = bay.held.map { state.clock > $0 + 300 } ?? false
        let home = Vec(SeaChart.littlecreek.position(latitude: 36.93, longitude: -75.95).x, state.truth.separation.y)
        return (back ? state.truth.position.distance(to: home) > 900 ? state.truth.position.bearing(to: home) : nil : bay.course, toBoat || bay.busy != nil ? 4 : back ? 13 : 15)
    }
    private func moveBeachCrew() {
        guard let due = story.deputiesDue, state.clock >= due, story.found == nil, state.handover == nil, !state.isRescued, state.truth.ashoreAt == nil else { return }
        let t = state.clock, v = state.truth, far = SeaChart.now.toLand(v.position)
        story.deputiesDue = nil
        guard v.onSurface(t), far < Tuning.droneReach, r("drone\(story.known.count)").chance(0.8) else { story.used.append("droneNone"); say("lcsDroneNone"); if t < state.opened + 80 * 60 { story.deputiesDue = t + 12 * 60 }; return }
        seen(v.position, 60)
        if far < Tuning.beachCrewReach, state.weather.seasFeet(t) < 5 { say("lcsBoards"); story.found = t; finish(v.exhaustion > t ? .foundWell : .foundPoor); return }
        say("lcsDrone", place(v.position)); story.deputiesDue = t + 8 * 60
        if [.standingBy, .transit].contains(state.boat.phase) { state.plan = nil; state.boat.phase = .standingBy; story.brief = nil; headForKayak() }
    }
    private func moveCutterCall() {
        guard bay.onCutter, state.handover == nil else { return }
        let t = state.clock
        if let busy = bay.busy, t >= busy, story.used.contains("lcfKeep") { say("lcfCutterHome"); finishOut(); return }
        if story.used.contains("lcfPass"), let c = story.assets.first(where: { $0.kind == .cutter }), [.standingBy, .transit, .searching].contains(state.boat.phase), state.boat.position.distance(to: c.position) < 300 { state.boat.route = []; state.boat.speedKnots = 0; bayReached(.raft); return }
        if story.used.contains("lcfPass") || story.used.contains("lcfKeep") { return }
        if t > story.found! + 25 * 60 { takeBack(from: .cutter); story.used.append("lcfKeep"); say("lcfCutterGoes"); bay.busy = t + 60 }
    }
    private func finishOut() { if [.standingBy, .transit, .searching, .investigating].contains(state.boat.phase) { say("recall"); state.boat.sighted = nil; goHome() } else if state.boat.phase == .preparing { state.boat.phase = .moored }; finish(.allFound) }
    /// One tick for the cutter. It goes where the raft was last said to be, and looks as it comes.
    func moveCutter(_ a: inout Asset, _ dt: Double) {
        let t = state.clock
        switch a.phase {
        case .getting: a.phase = .coming
        case .coming:
            guard story.found == nil else { a.phase = .leaving; return }
            let goal = kayak.position; a.route = [goal]
            if Self.step(&a, Tuning.cutterKnots, dt), !story.isLocated { a.position = goal + Vec.polar(t / 6, 900); a.speedKnots = 10 }
            guard let hit = spot(from: a.position, run: Tuning.cutterKnots * Unit.knot * dt, factor: 0.9, air: false) else { return }
            a.position = hit.position; a.speedKnots = 0; a.phase = .working; a.until = t + 9 * 60; story.found = t; story.raftFound = t; state.truth.position = hit.position
            state.contacts = contacts + [Contact(boat: 8, time: t, position: hit.position, what: "the raft", isPaddler: true)]; say("lcfCutterSees")
        case .working:
            guard t >= a.until, !bay.onCutter else { return }
            bay.onCutter = true; seen(a.position, 40); story.isLocated = true
            var all = [Reply(label: "Bring them in on the cutter", line: "lcfKeep", effect: .story, tag: "lcfKeep")]
            if [.standingBy, .transit, .searching].contains(state.boat.phase) { all.insert(Reply(label: "Pass them to 29500, and stay out there", line: "lcfPass", effect: .story, tag: "lcfPass"), at: 0) }
            let id = say("lcfCutterHas", ["count": String(story.people)]); ask(id, all); holdOpen(id)
        default: a.speedKnots = 0
        }
    }
    private func moveCollier(_ w: Weather) {
        let t = state.clock
        if bay.afloat == nil, story.used.contains("lcgImpatient") == false, t > state.opened + 11 * 60 { story.used.append("lcgImpatient"); later("lcgImpatient", in: 1); return }
        if let at = bay.tugs, t >= at, !story.used.contains("tugsThere") { story.used.append("tugsThere"); say("lcgTugsThere") }
        if bay.afloat == nil {
            // Near the top of the tide the master asks once more, tugs or no tugs.
            let ready = story.used.contains("tugsThere")
            if t > bay.end - 25 * 60, !story.used.contains("lcgReady") {
                story.used.append("lcgReady")
                let id = say(ready ? "lcgReady" : "lcgReadyAlone"); ask(id, [Reply(label: "Go ahead, slowly", line: "lcgTry", effect: .story, tag: "lcgTry"), Reply(label: "Not yet", line: "lcgLater", effect: .story, tag: "lcgLater")]); holdOpen(id)
            }
            // GUESS: with tugs at high water the ship comes free. Alone it is an even chance, and after that it waits for tugs on the next tide.
            guard t > bay.end else { return }
            let free = ready ? true : r("alone").chance(0.5)
            if story.used.contains("lcgTry") || bay.busy.map({ t > $0 }) == true || t > bay.end + 20 * 60 {
                if free { bay.afloat = t; bay.busy = nil; takeBack(from: .coalShip); story.found = t; let id = say("lcgAfloat"); ask(id, [Reply(label: "Anchor and be inspected, under escort", line: "lcgAnchor", effect: .story, tag: "lcgAnchor"), Reply(label: "Carry on to sea", line: "lcgSail", effect: .story, tag: "lcgSail")]); holdOpen(id) }
                else { say("lcgStillStuck"); if bay.tugs == nil { bay.tugs = t + 90 * 60; say("lcgTugs") }; bay.busy = nil; story.used.removeAll { ["lcgReady", "lcgTry", "lcgLater"].contains($0) }; bay.end = Story.highWater(w, after: t + 3 * 3600) ?? t + 12 * 3600 }
            }
        } else if let done = bay.busy, t >= done { say(story.used.contains("lcgAnchor") ? state.boat.phase == .assisting ? "lcgEscorted" : "lcgAnchored" : "lcgTurnedBack"); if state.boat.isOut { state.boat.phase = .standingBy; say("recall"); goHome() }; close(.towedIn) }
        else if bay.busy == nil, t > bay.afloat! + 20 * 60 { takeBack(from: .coalShip); story.used.append("lcgDrift"); say("lcgSectorAnchor"); bay.busy = t + 14 * 60; story.used.append("lcgAnchor") }
    }

    // MARK: The boat gets there

    func bayReached(_ k: Target) {
        let t = state.clock, seas = ["seas": Self.feet(state.weather.seasFeet(t))]
        switch kind {
        case .crossing, .squall:
            checked(Self.word(k), isPaddler: true); story.found = t; story.isSecured = true; state.plan = nil; state.boat.phase = .assisting; state.boat.until = .greatestFiniteMagnitude; state.truth.position = state.boat.position
            if kind == .crossing, !story.used.contains("close") { say("lcxClear") }
            askBayTow(say(kind == .crossing ? "lcxAlongside" : "lcqAlongside", ["count": String(story.people)].merging(seas) { a, _ in a }))
        case .cruise, .collier:
            checked(Self.word(k), isPaddler: true); state.plan = nil; state.boat.phase = .assisting; state.boat.until = .greatestFiniteMagnitude; story.used.append("there")
            if kind == .collier { say("lcgAlongside", seas) } else { tryTransfer() }
        case .rocks where k == .rocks:
            checked(Self.word(k), isPaddler: false); state.plan = nil; state.boat.phase = .assisting; state.boat.until = t + 7 * 60; say("lcrAlongside")
        case .offshore:
            checked(Self.word(k), isPaddler: true); story.found = t; story.raftFound = t; state.boat.phase = .recovering; state.boat.until = t + 5 * 60
            begin(0, 0, call: say(bay.onCutter ? "lcfPassed" : "lcfRaftFound", ["count": String(story.people)]))
        default:
            let how = !state.truth.alive(t) ? 2 : state.truth.exhaustion > t ? 0 : 1
            if kind == .rocks, !isEveryoneOff {
                checked(Self.word(.person), isPaddler: true); story.found = t; story.worst = how; story.aboard = 1; story.isLocated = true; seen(state.truth.separation, 60)
                state.plan = nil; state.boat.phase = .standingBy; say(["foundWell", "foundPoor", "foundLost"][how]); headForKayak(); return
            }
            checked(Self.word(.person), isPaddler: true)
            story.found = t; story.worst = max(story.worst ?? 0, how); story.aboard = 0; state.boat.phase = .recovering; state.boat.until = t + 5 * 60; begin(0, how, call: say(["foundWell", "foundPoor", "foundLost"][how]))
        }
    }
    func askBayTow(_ id: Int) {
        askTow(id)
        if kind == .crossing, !story.used.contains("letgone"), let p = state.prompt, p.messageID == id { var all = p.replies; all.insert(Reply(label: "Give them a course and let them sail on", line: "lcxGo", effect: .story, tag: "letgo"), at: min(1, all.count)); state.prompt = Prompt(messageID: id, replies: all, expires: .greatestFiniteMagnitude) }
    }
    /// Alongside a big ship, which needs either a quiet sea or the shelter that the ship makes.
    private func tryTransfer() {
        let seas = state.weather.seasFeet(state.clock), sheltered = story.used.contains("lccLee")
        guard seas < (sheltered ? 6.5 : Tuning.roughAlongside) else {
            if !story.used.contains("rough") { story.used.append("rough"); say(sheltered ? "lccTooRough" : "lccNoLee", ["seas": Self.feet(seas)]) }; return
        }
        bay.busy = state.clock + (sheltered ? 1 : 1.8) * Tuning.transferMinutes * 60; say("lccAlongside")
    }
    /// One tick alongside a ship or the island. False when the ordinary tow rules apply.
    func moveBayAlongside(_ dt: Double) -> Bool {
        let t = state.clock
        switch kind {
        case .cruise:
            state.boat.position = state.truth.position + Vec(60, 60); state.boat.speedKnots = 4
            guard let done = bay.busy else { tryTransfer(); return true }
            guard t >= done else { return true }
            let how = t > bay.end ? 1 : 0; story.found = t; state.boat.phase = .recovering; state.boat.until = t; state.boat.route = []; begin(0, how, call: say("lccAboard")); return true
        case .collier: if bay.afloat == nil { state.boat.speedKnots = 0 }; return true
        case .rocks:
            guard t >= state.boat.until else { return true }
            story.used.append("offRocks"); story.isLocated = false
            let knew = story.used.contains("missing"), hurt = r("hurt").chance(0.5) ? 1 : 0
            if bay.flag, story.found == nil, state.flight?.found == nil {
                story.aboard = 4; story.worst = 0; state.boat.phase = .standingBy; state.boat.route = []
                if !knew { missing(jacket: state.truth.lifeJacket) }
                askEarly(say(knew ? "lcrOffFour" : "lcrOffMissing"))
            } else { story.found = story.found ?? t; state.boat.phase = .recovering; state.boat.until = t; begin(0, max(hurt - 1, story.worst ?? 0), call: say("lcrOffAll", ["count": "4"])) }
            return true
        default: return false
        }
    }
    /// What a lookout on a boat or in the aircraft could see.
    var bayLookedFor: [Target] {
        // The one in the water was picked up first, so the others are still on the rocks.
        if kind == .rocks, story.found != nil, state.handover == nil, !isEveryoneOff { return [.rocks] }
        guard story.found == nil, !state.isRescued, state.handover == nil else { return [] }
        switch kind {
        case .crossing: return story.used.contains("letgo") ? [] : [.sailboat]
        case .squall: return [.powerboat]
        case .cruise: return state.boat.phase == .assisting ? [] : [.ship]
        case .collier: return state.boat.phase == .assisting && story.used.contains("overflown") || story.used.contains("overflown") ? [] : [.ship]
        case .offshore: return [.raft]
        case .rocks: return (isEveryoneOff ? [] : [.rocks]) + (bay.flag && state.truth.onSurface(state.clock) ? [.person] : [])
        default: return bay.flag && kind == .lynnhaven ? [] : state.truth.onSurface(state.clock) ? [.person] : []
        }
    }
    /// The aircraft has finished with what it saw.
    func bayHoisted(_ k: Target) {
        let t = state.clock
        switch k {
        case .ship where kind == .collier: say("lcgOver"); story.used.append("overflown")
        case .ship:
            story.found = t; say("lccHoisted"); if state.boat.phase == .assisting { state.boat.phase = .standingBy; bay.busy = nil }
            takeUp(1, t > bay.end ? 1 : 0); finish(t > bay.end ? .foundPoor : .foundWell)
        case .raft: story.found = t; story.raftFound = t; say("heloRaftAll", ["count": String(story.people)]); takeUp(story.people, 0); finish(.allFound)
        case .person:
            let how = !state.truth.alive(t) ? 2 : state.truth.exhaustion > t ? 0 : 1
            story.found = t; story.worst = how; say(["heloPerson", "heloPersonPoor", "heloPersonLost"][how]); takeUp(1, how)
            if kind == .rocks, !isEveryoneOff { return }        // the others are still on the rocks
            finish(bayOutcome(how))
        default: break
        }
    }
    func bayOutcome(_ how: Int) -> Outcome { kind == .rocks ? how == 2 ? .someLost : .allFound : kind == .offshore ? .allFound : [.foundWell, .foundPoor, .foundDeceased][how] }
    func bayAshore() {
        let t = state.clock
        switch kind {
        case .squall: say(story.used.contains("lcqBeach") ? "lcqAground" : "lcqAgroundAlone"); close(.aground)
        case .rocks where !bay.flag, .cruise, .collier, .crossing: state.truth.ashoreAt = nil
        case .offshore: close(.allFound)
        default:
            story.found = t; let how = state.truth.alive(t) ? 0 : 2
            say(how == 0 ? "lcAshore" : "lcAshoreLost")
            if kind == .rocks, !isEveryoneOff { return }; finish(how == 0 ? kind == .rocks ? .allFound : .safeAshore : bayOutcome(2))
        }
    }
}
