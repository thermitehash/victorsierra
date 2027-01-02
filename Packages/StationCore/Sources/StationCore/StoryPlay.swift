import Foundation

// How the five newer kinds of case run. Each step is an answer to a question, an order, or a helper arriving, and everything the
// player learns comes in on the radio or the telephone. The rules behind the choices are in docs/SOURCES.md.

extension Game {
    /// The kayak case has none, only the aircraft's part of one, made when it is first needed.
    var story: Story {
        get { state.story ?? state.wing ?? Story(target: .person, people: 1) }
        set { if state.story != nil { state.story = newValue } else { state.wing = newValue } }
    }
    private static let airOrders: Set<Order> = [.helicopter, .updateHelo]

    // MARK: Opening calls and questions

    func openStory() {
        if isBay { openBay(); return }
        switch state.kind! {
        case .disabled: offer(say("dzReport", place(state.truth.kayakPosition).merging([:]) { a, _ in a }))
        case .breakwater: offer(say("bwReport"))
        case .sinking:
            let k = story.known[0], marks = Story.marks
            // The report was made as miles and a direction from one of the two marks.
            let i = marks.indices.min { off(k.position, marks[$0]) < off(k.position, marks[$1]) }!, d = marks[i].distance(to: k.position) / Unit.nm
            offer(say("skMayday", ["miles": String(Int(d.rounded())), "direction": Script.list("direction")[Int((marks[i].bearing(to: k.position) / 45).rounded()) % 8], "mark": Script.list("mark")[i == 1 && Coast.now.id != .ludington ? 2 : i]]))
        case .overdue: offer(say("odReport"))
        case .ice: offer(say("iceReport", ["count": String(story.people)]))
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: openNewer()
        case .kayak: break
        default: break
        }
        #if DEBUG
        assert(state.prompt != nil)
        #endif
    }
    private func off(_ p: Vec, _ mark: Vec) -> Double {
        let d = mark.distance(to: p) / Unit.nm, b = mark.bearing(to: p) / 45; return abs(d - d.rounded()) + abs(b - b.rounded())
    }

    /// The questions each case allows, listed so that the first one isn't always the one to ask first: tag, words on the key, the line spoken.
    private var questions: [(String, String, String)] {
        if hasSailRadio { return sailQuestions }
        if isBay { return bayQuestions }
        return switch state.kind {
        case .disabled: [("dzCalls", "Set a call every 20 minutes", "askDzCalls"), ("dzPeople", "Ask persons on board, advise life jackets", "askDzPeople"), ("dzAnchor", "Ask if they can anchor", "askDzAnchor")]
        case .breakwater: [("bwCaller0", "Question the caller at the light", "askBwCaller0"), ("bwCaller1", "Question the caller on the beach", "askBwCaller1"), ("bwRing", "Have them throw something that floats", "askBwRing")]
        case .sinking: [("skRaft", "Have them ready the raft and a light", "askSkRaft"), ("skPeople", "Ask persons on board, advise life jackets", "askSkPeople"), ("skPosition", "Ask for their GPS position", "askSkPosition")]
        case .overdue: [("odHabit", "Ask if this is like them", "askOdHabit"), ("odBoat", "Ask what the boat looks like", "askOdBoat"), ("odSpeed", "Ask how fast they usually sail", "askOdSpeed")]
        case .ice: [("icePeople", "Ask how everyone is", "askIcePeople"), ("iceAdvice", "Stay together, away from the edge", "askIceAdvice"), ("icePhone", "Get a new phone position", "askIcePhone")]
        default: newerQuestions
        }
    }
    private var open: [(String, String, String)] { questions.filter { !story.used.contains($0.0) || $0.0 == "wrPosition" && story.known.last!.time < state.clock - 600 || $0.0 == "icePhone" && story.known.last!.time < state.clock - 600 } }
    /// Whether the people in the case can still be spoken to.
    private var inTouch: Bool {
        if isBay { return bayInTouch }
        if isNewer { return newerInTouch }
        return switch state.kind {
        case .sinking: story.lostTouch == nil
        case .ice: story.inWater == nil && story.remaining > 0 && !assets.contains { $0.phase == .working && $0.kind == .helicopter }
        case .breakwater: story.found == nil && state.handover == nil
        default: story.found == nil
        }
    }
    /// Puts the questions still open in front of the player, with a way to leave it.
    func offerSail(_ id: Int) { offer(id) }
    func offerBay(_ id: Int) { offer(id) }
    func offer(_ id: Int) {
        let end = hasSailRadio ? "wrStandBy" : isBay ? bayStandBy : isNewer ? Self.newerStandBy[state.kind!.rawValue]! : ["disabled": "dzStandBy", "breakwater": "bwStandBy", "sinking": "skStandBy", "overdue": "odStandBy", "ice": "iceStandBy"][state.kind!.rawValue]!
        ask(id, open.map { Reply(label: $0.1, line: $0.2, effect: .story, tag: $0.0) } + [Reply(label: open.isEmpty ? "Thank them" : "That's all for now", line: end, effect: .none)])
    }
    func later(_ tag: String, in seconds: Double) { state.queue.append(Scheduled(time: state.clock + seconds, event: .story, tag: tag)) }

    func storyReply(_ r: Reply) {
        let tag = r.tag ?? ""
        if tag.hasPrefix("tow") || tag == "off" { choose(tag); return }
        if tag == "pump" { pump(); return }
        if tag.hasPrefix("airpump") { airPumpReply(tag); return }
        if tag.hasPrefix("early") { early(tag); return }
        if tag.hasPrefix("swim") { swimmerReply(tag); return }
        if tag.hasPrefix("lift") { liftReply(tag); return }
        if tag.hasPrefix("fuel") { fuelReply(tag); return }
        if tag == "airRelease" || tag == "wrRelease" && sailIsDone { release(); return }
        if isBay, bayReply(r) { return }
        if isNewer, newerReply(r) { return }
        say(r.line)
        if ["wrHoist", "wrHold", "wrRelease"].contains(tag) { sailReply(tag); return }
        if tag.hasPrefix("deputies") { story.deputiesAt = tag == "deputiesPier" ? "pier" : "beach"; story.deputiesDue = state.clock + state.random.uniform(Tuning.deputyMinutes.lowerBound, Tuning.deputyMinutes.upperBound) * 60; later("bwDeputiesRoger", in: answerTime()); return }
        story.used.append(tag)
        later(tag, in: ["skPosition", "icePhone"].contains(tag) ? answerTime() + 3 : answerTime(slowly: state.kind == .ice && story.inWater == nil && state.clock > story.breaks - 3600))
    }

    func storyEvent(_ tag: String) {
        if !isClosed, tag == "boatToRoger", let l = state.handover?.course { say("medicRoger", ["landing": l.spoken]); return }
        if !isClosed, tag == "earlyStayRoger" || tag == "resumeRoger" && state.handover == nil || tag == "patrolRoger" && state.handover == nil { say(tag); return }
        if !isClosed, tag.hasPrefix("pattern.") { patternEvent(tag); return }
        if !isClosed, tag == "harborRoger" { if state.handover == nil { say(tag) }; return }
        if ["splitTell", "splitRoger", "nearRoger"].contains(tag) { if !isClosed { teamEvent(tag) }; return }
        if !isClosed, tag.hasPrefix("lift") || tag == "swimRoger" || tag == "holdRoger" { liftEvent(tag); return }
        if !isClosed, tag.hasPrefix("fuel") { fuelEvent(tag); return }
        if !isClosed, tag.hasPrefix("fly") { medevacEvent(tag); return }
        if !isClosed, tag == "airFreed" { released(); return }
        guard !isClosed, state.handover == nil else { return }
        if isBay, bayEvent(tag) { return }
        if tag.hasPrefix("wr") || tag == "divert" { sailEvent(tag); return }
        if isNewer, newerEvent(tag) { return }
        let t = state.clock, w = state.weather, v = state.truth
        switch tag {
        // Engine dead
        case "dzPeople": guard inTouch else { return }; offer(say("dzPeople", ["count": String(story.people)])); learnJacket(true)
        case "dzAnchor":
            guard inTouch else { return }
            let deep = SeaChart.now.depth(v.position) > 28
            if !deep { story.holds = true; state.truth.person.isStill = true; located(60) }
            offer(say(deep ? "dzTooDeep" : "dzAnchored", place(v.position)))
        case "dzCalls": guard inTouch else { return }; offer(say("dzCallsRoger")); later("dzCall", in: 20 * 60)
        case "dzCall":
            guard inTouch, !story.isSecured else { return }
            located(60)
            say(w.seasFeet(t) > 4 || w.windKnots(t) > 22 ? "dzRough" : story.holds ? "dzHolding" : "dzDrifting", place(v.position)); later("dzCall", in: 20 * 60)
        // The other side always answers before the player is asked for anything.
        case "callHere": if inTouch { offer(say("callHere")) }
        case "deputiesWhere": if story.deputiesAt == nil, story.found == nil { ask(say("deputiesWhere"), [Reply(label: "To the end of the breakwater", line: "deputiesPier", effect: .story, tag: "deputiesPier"), Reply(label: "To the beach beside it", line: "deputiesBeach", effect: .story, tag: "deputiesBeach")]) }
        case "forecast":
            let s = (story.stormAt / 900).rounded() * 900
            say(t < story.stormAt ? "forecastStorm" : "forecastNow", t < story.stormAt ? ["time": Clock.text(s)] : [:]); story.told = t
        case "tug":
            guard story.found == nil, state.kind == .overdue ? r("tug").chance(Tuning.tugInPort) : story.tugAnswers else { say("noAnswerAssist"); return }
            sendTow(.tug)
        case "panTug":
            // GUESS. Someone who would not come out for a tow may come for people in danger.
            guard story.found == nil, !story.assets.contains(where: { $0.kind == .tug }) else { return }
            if r("pan").chance(0.4) { sendTow(.tug) } else { say("noAnswerAssist") }
        case "towboat":
            guard r("tow").chance(Tuning.towboatFree) else { say("towboatNo"); return }
            sendTow(.towboat)
        case "sheriffTow":
            let dice = r("sheriff"); let far = (wreck == nil ? v.position : wreckPlace).distance(to: Place.harborEntrance) / Unit.nm > Tuning.sheriffReachNM + 2
            if far { say("sheriffFar") } else if w.seasFeet(t) > 4 || w.windKnots(t) > 22 { say("patrolRough") }
            else if !dice.chance(Tuning.patrolFree(month: w.month, dark: w.isDark(t))) { say("patrolNo") } else { sendTow(.sheriff) }
        // Breakwater
        case "bwCaller0", "bwCaller1":
            let i = tag == "bwCaller0" ? 0 : 1, sees = story.watcher == i && v.onSurface(t), lake = i == story.watcher ? story.isLakeSide : !story.isLakeSide
            offer(say("bw\(i)\(sees ? "Sees" : "Saw")\(lake ? "Lake" : "Harbor")")); rebuildBelief()
        case "bwRing":
            // It only helps if the swimmer is near enough to be thrown to, and still awake.
            if v.onSurface(t), t < v.exhaustion, r("ring").chance(story.isLakeSide ? 0.55 : 0.85) {
                story.hasRing = true; state.truth.lifeJacket = true
                state.truth.exhaustion = t + (v.exhaustion - t) * Tuning.ringFactor; state.truth.death = t + (v.death - t) * Tuning.ringFactor
                offer(say("bwRingYes")); learnJacket(true)
            } else { offer(say("bwRingNo")) }
        case "bwDeputiesRoger": say("bwDeputiesRoger")
        case "earlyYes": say("medicYes", ["landing": Landing.ludington.spoken])
        case "docked": say("skThen")
        case "dockCalled": say("medicYes", ["landing": Landing.ludington.spoken])
        case "pumpRoger": if story.pumped == nil { say("pumpRoger") }
        case "airPumpSwimmer", "airPumpAlone": say(tag)
        case "airPumpHoist": say("heloSeesBoat")
        case "airPumpComing": if story.airPump?.isAwaited == true { say("heloRoger") }
        case "heloUpdated":
            guard let i = story.assets.lastIndex(where: { $0.kind == .helicopter }), [.coming, .searching].contains(story.assets[i].phase) else { return }
            story.brief = briefing(); story.assets[i].plan = nil; say("heloRoger")
            // Somebody has eyes on them, so there is nothing left to search for.
            if state.kind == .ice, isInSight { story.guided = t; story.assets[i].phase = .coming; story.assets[i].route = [heloGoal] }
        // Taking on water
        case "skPosition", "skPeople", "skRaft":
            guard story.lostTouch == nil else { return }
            story.turns -= 1
            let id: Int
            switch tag {
            case "skPosition":
                let p = vessel(t), (a, b) = Clock.coordinate(p); story.known.append(.init(position: p, radius: 120, time: t)); id = say("skPosition", ["lat": a, "lon": b]); rebuildBelief()
            case "skPeople": state.truth.lifeJacket = true; id = say("skPeople", ["count": String(story.people)]); learnJacket(true)
            default: id = say("skRaft")
            }
            if story.turns > 0 { offer(id) } else { later("skLost", in: 12) }
        case "skLost": loseTouch()
        case "skDebris":
            guard story.lostTouch != nil, sailerIsThere(tag) else { return }
            // What floats off goes with the water. Working that drift backward gives the place the boat went down.
            let p = v.separation + Drifter.waterDrift(w, v.separated, t, from: v.separation, extra: v.person.current)
            let back = Coast.now.tide == nil ? p - Drifter.windCurrent(w.run(story.lostTouch!, t).wind) : p + Drifter.waterDrift(w, t, story.lostTouch!, from: p)
            story.debris = .init(position: back, radius: 900, time: story.lostTouch!)
            say("skDebris", place(p)); reported("cushions and oil", at: p); offerRoger("rogerKestrel", "Thank them"); rebuildBelief()
        // Overdue
        case "odHabit", "odBoat": if !hasSailRadio { offer(say(tag)) }
        case "odSpeed": if !hasSailRadio { offer(say("odSpeed")) }
        // The other side says it has heard before it goes away to find out. Build 10 left these three in silence for up to half an hour.
        case "odOfficeWait", "odPhoneRoger", "odHarborsRoger": say(tag)
        case "odOffice":
            story.knowsDeparture = true
            say("odOffice", ["time": Clock.text(story.departed)]); offerRoger("rogerOffice", "Thank them"); rebuildBelief()
        case "odHarbors":
            if let h = story.harbor { say("odHarborFound", ["landing": h.spoken]); close(.safeAshore) } else { say("odHarborNone"); offerRoger("rogerCounty", "Thank County") }
        case "odPhone":
            // The last tower that heard the phone before the boat went quiet or out of range.
            let a = Story.manitowoc, b = Place.harborEntrance, whole = a.distance(to: b), end = (quiet - story.departed) * story.speed
            // Safe in another harbor means their phone died on the way over.
            let east = story.harbor == nil && whole - end < Tuning.cellReach
            story.isMichiganSide = east
            story.phoneAt = east ? quiet - 300 : story.departed + min(end, Tuning.cellReach) / story.speed
            let at = (story.phoneAt! / 300).rounded() * 300
            say(east ? "odPhoneEast" : "odPhoneWest", ["time": Clock.text(at)]); offerRoger("rogerCounty", "Thank County"); rebuildBelief()
        case "odSeen":
            let a = Story.manitowoc, b = Place.harborEntrance, course = a.bearing(to: b)
            let at = story.departed + (quiet - story.departed) * r("seen").uniform(0.45, 0.92)
            let line = a + Vec.polar(course, (at - story.departed) * story.speed)
            let p = story.harbor != nil ? line : line + (v.separation - (a + Vec.polar(course, (quiet - story.departed) * story.speed))) * 0.7
            story.seen = .init(position: p, radius: 1400, time: at)
            state.evidence.append(.seen(at: p, time: at, error: 1400))
            say("odSeen", place(p).merging(["time": Clock.text(at)]) { a, _ in a }); offerRoger("rogerShip", "Thank them"); rebuildBelief()
        // Ice
        case "iceAdvice": story.isTogether = true; story.breaks += 35 * 60; offer(say("iceAdvice"))
        case "icePeople": offer(say(t > story.breaks - 3600 ? "icePeopleCold" : "icePeople", ["count": String(story.remaining)]))
        case "icePhone":
            // County has the phone's place even while the aircraft is over them. Build 18 dropped the answer then.
            guard story.inWater == nil, story.remaining > 0 else { return }
            if !isInSight { story.known.append(.init(position: v.position + Vec(state.random.gaussian(0, 45), state.random.gaussian(0, 45)), radius: 150, time: t)) }
            let id = say("icePhone", place(v.position).merging(["yards": Self.offshore(ashoreGap)]) { a, _ in a }); if inTouch { offer(id) }; rebuildBelief()
        case "airboat":
            guard r("airboat").chance(Tuning.airboatFree) else { say("airboatNo"); return }
            guard w.windKnots(t) < Tuning.airboatWindKnots else { say("airboatWind"); return }
            story.assets.append(Asset(.airboat, at: beach, until: t + Tuning.airboatMinutes * 60)); say("airboatYes")
        case "iceTeamRoger": say("iceTeamRoger")
        case "staged": say("staged")
        case "guideRoger": say(tag); later("iceTeamGuides", in: afterLast())
        case "iceTeamGuides": guideHelo()
        case "heloGuided":
            guard let i = guidable else { return }
            say(tag); story.guided = t; story.brief = briefing(); story.assets[i].plan = nil; story.assets[i].phase = .coming; story.assets[i].route = [heloGoal]
        // Shared
        case "helo": heloAnswer()
        case "medicRogerStory": break
        default: break
        }
    }
    /// When an overdue boat stopped sailing: broken down, or tied up somewhere.
    private var quiet: Double { story.harbor == nil ? state.truth.separated : story.departed + Story.manitowoc.distance(to: Place.harborEntrance) / story.speed }
    /// Dice of their own for each question, so asking never changes what else happens.
    func r(_ name: String) -> Dice { Dice(state.seed, name) }
    func learnJacket(_ yes: Bool) { state.evidence.append(.wearsLifeJacket(yes)); rebuildBelief() }
    func located(_ radius: Double) { story.known.append(.init(position: state.truth.position, radius: radius, time: state.clock)); rebuildBelief() }
    private static func offshore(_ m: Double) -> String { let i = m < 500 ? 0 : m < 900 ? 1 : m < 1500 ? 2 : m < 2800 ? 3 : 4; return Script.list("offshore")[i] }

    // MARK: Orders

    /// The orders for each kind of case, in the order they are listed.
    var storyOrders: [Order] { Coast.now.id == .ludington ? everyOrder : everyOrder.filter { !Self.onlyLudington.contains($0) } }
    private var everyOrder: [Order] {
        switch state.kind! {
        case _ where isBay: bayOrders
        case .disabled: [.callBack, .assist, .towboat, .sheriffTow, .broadcast, .launch, .helicopter, .updateHelo, .recall]
        case .breakwater: [.callBack, .deputies, .launch, .harborOne, .patrol, .search, .broadcast, .helicopter, .updateHelo, .recall, .suspend]
        case .sinking: (story.aboard > 0 || story.lift != nil ? [.medic] : []) + [.callBack, .launch, .helicopter, .updateHelo, .broadcast, .search, .seek, .recall, .suspend]
        case .overdue where story.isLocated: [.callBack, .launch, .towboat, .assist, .helicopter] + (sailHoldIsOpen || canRelease ? [.updateHelo] : []) + [.recall]
        case .overdue: [.callBack, .harborOffice, .county, .phoneCompany, .broadcast, .helicopter, .updateHelo, .launch, .search, .recall, .suspend]
        case .ice: [.callBack, .helicopter, .updateHelo, .airboat, .iceTeam, .ambulances, .launch]
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: newerOrders
        case .kayak: []
        default: []
        }
    }
    /// What an order is called in this kind of case.
    public func title(of o: Order) -> String { Script.shown(orderTitle(o)) }
    private func orderTitle(_ o: Order) -> String {
        if o == .nearby, neighbors.contains(where: \.wasSent) { return "Ask Sector for a second boat" }
        if o == .nearbyJob { return jobTitle() }
        if o == .pattern { return patternTitle() }
        if isBay, let t = bayTitle(o) { return t }
        if isNewer, let n = newerTitle(o) { return n }
        return switch (o, state.kind) {
        case (.county, .overdue?): "Ask County to check the harbors"
        case (.broadcast, .disabled?): "Broadcast a pan-pan"
        case (.callBack, .overdue?): hasSailRadio ? "Call the Windrose" : "Call the family back"
        case (.updateHelo, _) where canRelease: "Release Rescue 6033"
        case (.updateHelo, .overdue?) where sailHoldIsOpen: "New orders for Rescue 6033"
        case (.updateHelo, .ice?) where iceTeamSees && guidable != nil: "Have the ice team guide Rescue 6033"
        case (.callBack, .breakwater?), (.callBack, .ice?): "Back to the callers"
        case (.seek, _): state.story?.seeking == .raft ? "Plan for people in the water" : "Plan for a life raft"
        case (.suspend, _): o.title
        default: o.title
        }
    }
    /// Nil leaves the answer to the rules every case shares.
    func storyAvailable(_ o: Order) -> (allowed: Bool, note: String)? {
        if o == .medic, state.handover == nil || state.handover?.ambulance != nil, needsAirMedic { return (true, "For the people aboard Rescue 6033, at \(state.flight!.lift!.goal!.name).") }
        if o == .medic, state.handover == nil, state.flight?.lift != nil, story.aboard == 0 { return (false, state.flight!.lift!.goal == nil ? "Tell Rescue 6033 where to take them first." : "On its way to \(state.flight!.lift!.goal!.name).") }
        guard state.story != nil || Self.airOrders.contains(o) else { return nil }
        if o != .medic, o != .resume, state.story != nil, !storyOrders.contains(o) { return (false, "Not for this case.") }
        if isNewer, let a = newerAvailable(o) { return a }
        let t = state.clock, s = story, b = state.boat
        func once(_ tag: String, _ note: String) -> (Bool, String) { s.used.contains(tag) ? (false, state.queue.first { $0.tag == tag }.map { let m = Int((($0.time - t) / 300).rounded(.up)) * 5; return m <= 5 ? "Asked. Waiting for an answer." : "Asked. They'll call back, in about \(m) minutes." } ?? "Asked already.") : (true, note) }
        func towing(_ k: Asset.Kind, _ tag: String, _ note: String) -> (Bool, String) {
            if let a = s.assets.last(where: { $0.kind == k }) { return (false, a.phase == .gone || a.phase == .leaving ? "They have gone in." : "They're on it.") }
            return s.found != nil ? (false, "29500 is with them.") : once(tag, note)
        }
        if isBay, let a = bayAvailable(o) { return a }
        switch o {
        case .medic where state.handover == nil && s.aboard > 0:
            if s.early != nil { return (false, "An ambulance is meeting the boat at the station.") }
            return (true, "For the \(s.aboard) aboard 29500. It meets them at the station.")
        case .callBack:
            if !inTouch { return (false, state.kind == .sinking ? "No answer on channel 16." : "They're not on the line.") }
            if state.queue.contains(where: { $0.tag == "callHere" }) { return (false, "Calling them now.") }
            if state.prompt != nil || state.waiting?.isEmpty == false { return (false, "Someone is waiting for your answer.") }
            return open.isEmpty ? (false, "You've asked everything you can.") : (true, "\(open.count) more thing\(open.count == 1 ? "" : "s") to ask.")
        case .forecast: return state.queue.contains { $0.tag == "forecast" } ? (false, "Asked. Waiting for an answer.") : (true, "Its radar shows when a storm will arrive.")
        case .assist: return towing(.tug, "tug", "A tug or another boat may be close by.")
        case .towboat: return towing(.towboat, "towboat", "Nearest one there is. It has a long way to come.")
        case .sheriffTow: return towing(.sheriff, "sheriffTow", "They tow small boats near shore.")
        case .launch:
            if state.kind == .ice { return (false, "The harbor is iced in. 29500 is out of the water for the winter.") }
            if b.phase == .moored { return (true, launchNote) }
            return nil
        case .search: return state.kind == .overdue && b.isOut && b.phase == .standingBy && state.plan == nil ? (true, "29500 needs a plan.") : [.assisting, .towing].contains(b.phase) ? (false, "The boat is with them.") : nil
        case .helicopter where state.kind == .pier && s.found != nil && s.raftFound != nil: return (false, "Everyone is accounted for.")
        case .helicopter:
            if let a = s.assets.last(where: { $0.kind == .helicopter }), a.phase != .gone { return (false, a.phase == .getting ? "Getting ready." : isAwayForFuel ? "Gone for fuel, and coming back." : a.phase == .leaving ? "On its way back." : "It's on the case.") }
            return state.queue.contains { $0.tag == "helo" } ? (false, "Asked. Waiting for an answer.") : (true, "From Traverse City. Sector decides.")
        case .updateHelo where canRelease: return (true, "Nothing on this case needs it any more.")
        case .updateHelo:
            guard let a = s.assets.last(where: { $0.kind == .helicopter }), [.coming, .searching].contains(a.phase) else { return (false, isAwayForFuel ? "Gone for fuel. It gets the newest when it comes back." : "No aircraft on the case.") }
            if state.queue.contains(where: { ["heloUpdated", "guideRoger", "iceTeamGuides", "heloGuided"].contains($0.tag) }) { return (false, "Passing it on now.") }
            if s.guided != nil { return (false, "They're being guided straight to them.") }
            if state.kind == .ice, iceTeamSees { return (true, "The ice team can see the people. The aircraft can't yet.") }
            return s.brief?.news == newsKey ? (false, "They have everything you know.") : s.brief?.plan != nil ? (true, "Takes them off the pattern you gave them, and over the whole area.") : (true, "They're still working from what you told them at \(Clock.text(s.brief?.time ?? t)).")
        case .deputies:
            if state.queue.contains(where: { $0.tag == "deputiesWhere" }) { return (false, "Asked. Waiting for an answer.") }
            return s.deputiesAt == nil ? (true, "On foot, with a rope to throw.") : (false, "Asked. They're at the \(s.deputiesAt == "pier" ? "breakwater" : "beach").")
        case .seek:
            if s.lostTouch == nil { return (false, "They're still aboard.") }
            if s.found != nil || s.raftFound != nil { return (false, "You know what is still missing.") }
            return (true, "They could be in a raft, in the water, or both. The wind moves each differently.")
        case .harborOffice: return once("odOffice", "Did they leave, and when?")
        case .phoneCompany: return once("odPhone", "County can ask the phone company.")
        case .county where state.kind == .overdue: return once("odHarbors", "They may be tied up somewhere, safe.")
        case .broadcast where state.kind == .disabled:
            if s.found != nil { return (false, "Someone is with them.") }
            return s.used.contains("broadcast") || isUrgentNow ? once("broadcast", "If they're in danger, every boat nearby should hear it.") : (false, "Nobody is in danger yet. Ask for a tow first.")
        case .broadcast: return once("broadcast", state.kind == .overdue ? "Someone may have seen them today." : "Asks every boat nearby to help and keep watch.")
        case .airboat: return s.assets.contains { $0.kind == .airboat } ? (false, "They're on it.") : once("airboat", "Runs on ice and water. Not in strong wind.")
        case .iceTeam: return s.assets.contains { $0.kind == .iceTeam } ? (false, "They're on it.") : (true, "Your crew, on foot with a skiff. Close to shore only.")
        case .ambulances: return s.staged == nil ? (true, "Everyone who comes off gets checked.") : (false, "On the way since \(Clock.text(s.staged!)).")
        case .recall: return b.phase == .standingBy || b.phase == .transit || b.phase == .searching ? (true, s.aboard > 0 ? "They bring in the people they have." : "They come home and refuel.") : (false, "The boat isn't out searching.")
        case .suspend:
            if b.phase == .investigating || b.phase == .recovering || [.assisting, .towing].contains(b.phase) { return (false, "The boat is busy with a sighting.") }
            _ = t; return nil
        default: return nil
        }
    }
    /// True when the order belongs to the newer cases and has been carried out here.
    func storyPerform(_ o: Order) -> Bool {
        if o == .medic, state.handover == nil || state.handover?.ambulance != nil { if needsAirMedic { liftReply("liftMedic") } else { early("earlyMedic") }; return true }
        guard state.story != nil || Self.airOrders.contains(o) else { return false }
        if isNewer, newerPerform(o) { return true }
        let t = state.clock
        if isBay, bayPerform(o) { return true }
        // One person on the other end of the line, who can say yes or no at once.
        func call(_ line: String, _ tag: String) { say(line); story.used.append(tag); later(tag, in: answerTime() + 3) }
        func request(_ line: String, _ tag: String, _ wait: ClosedRange<Double>) { let d = r(tag + "wait"); say(line); story.used.append(tag); later(tag, in: d.uniform(wait.lowerBound, wait.upperBound)) }
        switch o {
        case .callBack where hasSailRadio: say("callWr"); later("wrBack", in: answerTime())
        case .updateHelo where canRelease: release()
        case .updateHelo where sailHoldIsOpen: reopenSail()
        case .callBack: say("callBack"); later("callHere", in: answerTime())
        case .forecast: say("askForecast"); if !story.used.contains("forecast") { story.used.append("forecast") }; later("forecast", in: answerTime() + 4)
        case .assist: request("assist", "tug", 180...540)
        case .towboat: call("askTowboat", "towboat")
        case .sheriffTow: call("askSheriffTow", "sheriffTow")
        case .helicopter: say("askHelo"); if !story.used.contains("askHelo") { story.used.append("askHelo"); state.log.helo = t }; later("helo", in: answerTime() + 3)
        case .updateHelo where state.kind == .ice && iceTeamSees && guidable != nil: say("askGuide"); later("guideRoger", in: answerTime())
        case .updateHelo:
            let c = datum ?? kayak.position
            say("tellHelo", place(c).merging(["news": news]) { a, _ in a }); later("heloUpdated", in: answerTime())
        case .deputies:
            say("askDeputies"); later("deputiesWhere", in: answerTime())
        case .seek: story.seeking = story.seeking == .raft ? .person : .raft; cachedSuggestionReset(); rebuildBelief()
        case .harborOffice: request("askOffice", "odOffice", 40...90); later("odOfficeWait", in: answerTime())
        case .phoneCompany: request("askPhoneCompany", "odPhone", 300...600); later("odPhoneRoger", in: answerTime())
        case .county where state.kind == .overdue: state.log.county = t; request("askHarbors", "odHarbors", 480...780); later("odHarborsRoger", in: answerTime())
        case .airboat: call("askAirboat", "airboat")
        case .iceTeam: say("askIceTeam"); story.used.append("iceTeam"); story.assets.append(Asset(.iceTeam, at: beach, until: t + Tuning.iceTeamMinutes * 60)); later("iceTeamRoger", in: answerTime())
        case .ambulances: say("askStage"); story.staged = t; later("staged", in: answerTime() + 3)
        case .launch:
            if state.kind == .overdue, state.log.launched == nil, !story.knowsDeparture { story.used.append("blind") }
            return false
        default: return false
        }
        return true
    }
    /// Whether the boat with the dead engine is in danger yet, by what the station has been told and what the radar on its chart shows. SOURCE: an urgency broadcast is for "a
    /// distress or potential distress situation" (SAR Addendum M16130.2D, 2.6.1), and a tow for people who are safe is not one (4.1.8).
    /// GUESS: a storm less than an hour away counts.
    var isUrgentNow: Bool {
        let w = state.weather, t = state.clock
        return state.messages.contains { ["dzDragging", "dzRough"].contains($0.line) } || w.seasFeet(t) > 4 || w.windKnots(t) > 22 || story.stormAt - t < 3600
    }
    /// What follows a broadcast. True when the kayak's own answer should not come.
    func storyBroadcast() -> Bool {
        guard state.story != nil else { return false }
        story.used.append("broadcast")
        if isBay { bayBroadcast(); return true }
        if isNewer { newerBroadcast(); return true }
        if state.kind == .disabled { later("panTug", in: state.random.uniform(2, 5) * 60) }
        if state.kind == .overdue, r("ship").chance(0.75) { later("odSeen", in: state.random.uniform(3, 8) * 60) }
        if state.kind == .sinking, r("debris").chance(0.65) { later("skDebris", in: state.random.uniform(18, 34) * 60) }
        return true
    }

    // MARK: Where things are

    /// The place 29500 heads for with no plan: the best estimate of where the trouble is. None for an overdue boat nobody has placed.
    var scene: Vec? {
        guard state.story != nil else { return kayak.position }
        if state.kind == .overdue, !story.isLocated || state.kind == .lynnhaven && bay.kayak == nil && story.known.count == 1 && state.boat.phase == .moored { return nil }
        // Whoever says where they are is there. Everyone else has to be worked out.
        let p = isBay && story.isLocated && state.kind != .offshore ? kayak.position : datum ?? kayak.position
        // Keep to water the boat can float in.
        for back in stride(from: 0.0, through: 1600, by: 100) { let q = p + Vec(Coast.now.seaward * back, 0); if SeaChart.now.depth(q) >= 1.5, Router.route(from: state.boat.position, to: q) != nil { return q } }
        return nil
    }
    /// Where something really is. Only the rules use it, never the chart.
    func place(of t: Target) -> Vec {
        if isBay { return t == .rocks ? state.truth.separation : state.truth.position }
        if isNewer, let p = newerPlace(t) { return p }
        return t == .raft ? state.truth.separation + state.truth.kayak.displacement(state.weather, state.truth.separated, state.clock, from: state.truth.separation) : state.kind == .sinking && state.clock < state.truth.separated ? vessel(state.clock) : state.truth.position
    }
    /// The sinking boat before it goes down.
    private func vessel(_ t: Double) -> Vec {
        if story.pumped == true { return story.isSecured ? state.truth.position : state.truth.separation }
        let v = state.truth, end = story.pinned ?? v.separated       // held against the bridge, it goes no farther
        return Drifter.expectedOrigin(.powerboat, state.weather, t, max(end, t), of: v.separation, extra: v.person.current)
    }
    private var beach: Vec { let y = kayak.position.y; return Vec(SeaChart.now.shoreX(y) - 60, y) }
    /// Water between the floe and the shore.
    private var ashoreGap: Double { let p = state.truth.position; return SeaChart.now.shoreX(p.y) - p.x }

    /// Everything still out there that a lookout could see.
    var lookedFor: [Target] {
        let s = story, t = state.clock
        var all: [Target] = []
        switch state.kind {
        case .sinking:
            if airHasThem { return [] }
            guard t > state.truth.separated else { return story.isSecured ? [] : [.powerboat] }
            if s.raftFound == nil { all.append(.raft) }
            if s.found == nil, state.truth.onSurface(t) { all.append(.person) }
        case .breakwater, .kayak, nil: if s.found == nil, !state.isRescued, state.truth.onSurface(t) { all.append(.person) }
        case .overdue: if s.found == nil, s.harbor == nil { all.append(.sailboat) }
        case _ where isBay: all = bayLookedFor
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: all = newerLookedFor
        default: if s.found == nil { all.append(s.target) }
        }
        return all
    }
    /// The same spotting curve as in every case, for whatever this lookout passes.
    func spot(from p: Vec, run: Double, factor: Double, air: Bool) -> (target: Target, position: Vec)? {
        let t = state.clock
        for k in lookedFor {
            if state.isRescued, k == .person || air && k == .rocks { continue }
            if air, k == .rocks { continue }
            let q = place(of: k), d = q - p
            if !air, SeaChart.now.crossesBreakwater(p, q) { continue }
            var width = Spotting.sweepWidth(state.weather, t, k, lifeJacket: state.truth.lifeJacket ? 1 : 0, air: air) * factor
            if k == .raft, story.used.contains("skRaft") { width *= 1.4 }          // a light and a radio in the raft. GUESS
            if k == .raft, story.used.contains("prHold") { width *= 1.4 }          // five voices shouting together. GUESS
            if state.kind == .hoax { width *= 0.5 }                                // swamped, so little of it shows. GUESS
            let h = Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: run, sweep: width)
            if h > 0, state.random.chance(1 - exp(-h)) { return (k, q) }
        }
        return nil
    }
    /// The strip one pass of 29500 covers, for what is being sought.
    func sweepWidth(at t: Double) -> Double {
        let known = state.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j ? 1.0 : 0.0 } else { nil } }.last ?? 0.5
        return Spotting.sweepWidth(state.weather, t, state.sought, lifeJacket: known)
    }
    /// What every boat and aircraft has searched, with widths for what is being sought now.
    func logs(last: Int? = nil) -> [[Sweep]] {
        let all = [state.sweeps, state.patrol?.sweeps ?? [], state.harborOne?.sweeps ?? []] + (state.flight.map { [$0.heloSweeps] } ?? (state.neighbors == nil ? [] : [[]])) + neighbors.map(\.sweeps)       // the aircraft's stay in fourth place
        let cut = last.map { n in all.map { Array($0.suffix(n)) } } ?? all
        guard state.kind?.hasTwoSearches == true || state.kind == .floatie else { return cut }
        let want = state.sought
        return cut.enumerated().map { i, log in log.map { s in
            guard let was = s.target, was != want else { return s }
            var s = s; s.width *= Spotting.sweepWidth(state.weather, s.time, want, lifeJacket: 0.5, air: i == 3) / Spotting.sweepWidth(state.weather, s.time, was, lifeJacket: 0.5, air: i == 3); s.target = want; return s
        } }
    }

    // MARK: Time

    func moveStory(_ dt: Double) {
        guard state.story != nil else {
            for i in assets.indices { move(i, dt); if isClosed { return } }
            moveMedevac()
            leaveAirTrail(); return
        }
        if isBay { moveBay(dt) }
        if isClosed { return }
        driftPumped(dt)
        let t = state.clock, w = state.weather
        switch state.kind {
        case .sinking where story.lostTouch == nil && !story.isSecured && t >= story.sinks && !airHasThem:
            // With everyone off it goes down unheard.
            if story.found != nil { story.lostTouch = t } else { loseTouch() }
        case .sinking where story.pinned.map { t >= $0 } == true && story.toldPinned == nil && !story.isSecured && t < story.sinks: meetBridge()
        case .breakwater: moveDeputies()
        case .ice: moveIce()
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: moveNewer(dt)
        case .disabled:
            if story.holds, w.seasFeet(t) > 5, story.found == nil { story.holds = false; state.truth.person.isStill = nil; located(60); say("dzDragging", place(state.truth.position)) }
        default: break
        }
        if isClosed { return }
        for i in story.assets.indices { move(i, dt); if isClosed { return } }
        moveMedevac()
        if state.kind == .ice { watchFloe() }
        leaveAirTrail()
        // A boat still afloat shows from a long way off by day, so 29500 goes alongside without a search.
        if state.kind == .sinking, story.lostTouch == nil, !story.isSecured, !airHasThem, [.standingBy, .transit, .searching].contains(state.boat.phase), state.boat.position.distance(to: vessel(t)) < (w.isDark(t) ? 1.0 : 1.7) * Unit.nm {
            state.boat.sighted = .powerboat; state.falseSighting = false; startSighting(vessel(t))
        }
        // Nobody is left waiting for ever.
        if t > state.opened + (isNewer ? newerLimit : [.disabled, .ice].contains(state.kind) ? 11 : 30) * 3600, state.handover == nil, story.lift == nil, !state.boat.isOut { say("sectorTakes"); close(.relieved) }
    }
    private func leaveAirTrail() {
        if state.clock.truncatingRemainder(dividingBy: 20) == 0, let a = assets.last(where: { $0.kind == .helicopter }), a.isOut, story.heloTrail?.last != a.position { story.heloTrail = (story.heloTrail ?? []) + [a.position] }
    }
    /// The tide has set the boat against the bridge. Whoever can still speak says where, which is better than any position before it.
    private func meetBridge() {
        let t = state.clock, late = story.lostTouch != nil
        // With the radio gone, somebody on the bridge has to notice. GUESS: eight minutes by day and never in the dark.
        if late, state.weather.isDark(t) || t < story.pinned! + 8 * 60 { return }
        let p = vessel(t); story.toldPinned = true; story.known.append(.init(position: p, radius: 60, time: t)); story.brief = nil
        if late { say("skBridgeSeen", place(p)); offerRoger("rogerCounty", "Thank Dispatch") } else { takeBack(from: .sinking); say("skBridge", place(p)); offerRoger("rogerBridge", "Tell them to keep clear of the pilings") }
        rebuildBelief()
    }
    private func loseTouch() {
        guard story.lostTouch == nil else { return }
        // The radio goes first. The boat is still afloat until its own time.
        let t = state.clock
        story.lostTouch = t; takeBack(from: .sinking); state.talk = nil
        if state.truth.separated < t { state.truth.separated = t }
        // How long the person lasts, from the published range for this water.
        let h = Survival.hours(waterC: state.weather.waterC, .street), u = r("last").uniform(0.25, 0.95), jacket = state.truth.lifeJacket
        state.truth.exhaustion = state.truth.separated + Survival.sample(h.exhaustion, u) * 3600
        state.truth.death = jacket ? state.truth.separated + Survival.sample(h.survival, u) * 3600 : state.truth.exhaustion
        say("skLost"); rebuildBelief()
    }
    func storyAshore() {
        if isBay { bayAshore(); return }
        let t = state.clock
        switch state.kind {
        case .breakwater where story.found != nil, .overboard where story.found != nil, .floatie where story.found != nil: break
        case .breakwater, .overboard, .floatie:
            // On the beach, where people are waiting.
            if state.truth.alive(t) { schedule(.safe, in: story.deputiesAt == "beach" ? 45 : 180) } else { say("bwAshoreLost"); close(.foundDeceased) }
        case .disabled: say("dzAground"); close(.aground)
        case .overdue: say("odAshore"); close(.aground)
        case .ice, .tug, .fire: state.truth.ashoreAt = nil
        case .hoax: say("odAshore"); close(.aground)
        default:
            // The person who missed the raft has washed in.
            if state.truth.alive(t) { story.found = t; say("skAshore"); switchSearch(); settle(0) }
        }
    }

    // MARK: The breakwater

    private func moveDeputies() {
        guard let due = story.deputiesDue, state.clock >= due, story.found == nil, !state.isRescued, state.truth.ashoreAt == nil else { return }
        let t = state.clock, v = state.truth
        story.deputiesDue = nil
        guard v.onSurface(t) else { say("bwDeputiesNothing"); return }
        if story.deputiesAt == "pier", !story.isLakeSide {
            // Close under the rocks, a rope reaches.
            say("bwRope"); story.found = t; close(v.exhaustion > t ? .foundWell : .foundPoor); return
        }
        story.known.append(.init(position: v.position, radius: 120, time: t))
        say(story.isLakeSide ? "bwDeputiesLake" : "bwDeputiesHarbor"); rebuildBelief()
        if state.boat.phase == .standingBy { headForKayak() }
    }

    // MARK: The ice

    private func moveIce() {
        let t = state.clock
        // Left without advice, somebody tries for shore while the gap still looks small.
        if !story.isTogether, !story.used.contains("swam"), t > state.opened + 25 * 60, story.remaining > 1 { story.used.append("swam"); say("iceSwam") }
        if story.inWater == nil, t >= story.breaks - 30 * 60, !story.used.contains("cracks") { story.used.append("cracks"); say("iceCracks") }
        if story.inWater == nil, t >= story.breaks, story.remaining > 0 { story.inWater = t; takeBack(from: .iceCaller); state.talk = nil; say("iceBroke") }
        if let since = story.inWater, t >= since + 35 * 60, story.remaining > 0 { story.lost = story.remaining; say("iceLost"); close(.someLost) }
    }
    /// How far off a floe with people on it can be made out from the beach by day. GUESS.
    private static let beachSight = 2 * Unit.nm
    /// The crew on the ice, or on the beach with a clear view of it.
    private func sees(_ k: Asset.Kind) -> Bool {
        guard state.kind == .ice, story.inWater == nil, story.remaining > 0 else { return false }
        return assets.contains { $0.kind == k && ($0.phase == .working || $0.phase == .waiting && !state.weather.isDark(state.clock) && ashoreGap < Self.beachSight) }
    }
    private var iceTeamSees: Bool { sees(.iceTeam) }
    /// Someone on the station's side is looking at the people being sought, so nobody has to estimate where they are.
    public var isInSight: Bool {
        guard !isClosed else { return false }
        if let a = assets.last(where: { $0.kind == .helicopter }), a.phase == .working, let s = a.sighted, s != .toy, s == (state.kind == .kayak || state.kind == nil ? .person : state.sought) { return true }
        return iceTeamSees || sees(.airboat)
    }
    /// While someone watches the floe its place on the chart is kept up to date, and the crew on the beach talks the aircraft in.
    private func watchFloe() {
        let t = state.clock, now = Story.Known(position: state.truth.position, radius: 60, time: t)
        guard isInSight else { story.inSight = nil; return }
        if story.inSight != true { story.inSight = true; story.known.append(now); rebuildBelief() }
        else if t.truncatingRemainder(dividingBy: 60) == 0 { story.known[story.known.count - 1] = now; rebuildBelief() }
        // Overhead and still looking, with a crew on the beach that can see them: they call it themselves.
        if iceTeamSees, let i = guidable, story.assets[i].phase == .searching, !state.queue.contains(where: { ["guideRoger", "iceTeamGuides", "heloGuided", "heloUpdated"].contains($0.tag) }) { later("iceTeamGuides", in: afterLast()) }
    }
    /// The aircraft, while it still needs telling where they are.
    private var guidable: Int? { story.guided != nil ? nil : story.assets.lastIndex { $0.kind == .helicopter && [.coming, .searching].contains($0.phase) } }
    /// Seconds until the last call has been heard, and a breath.
    func afterLast() -> Double { state.messages.last.map { max(0, $0.time + Double($0.silentLength) / RadioSound.sampleRate - state.clock) + 1.5 } ?? 1.5 }
    /// The crew on the beach gives the aircraft the place itself. SOURCE for the form of the call: Radiotelephone Handbook, CGTTP 6-01.1B.
    /// No published example of a crew on the ice guiding an aircraft was found, so "in sight" and "proceeding to that position" are not confirmed.
    private func guideHelo() {
        guard iceTeamSees, guidable != nil else { return }
        say("iceTeamGuides", place(state.truth.position).merging(["yards": Self.offshore(ashoreGap)]) { a, _ in a }); later("heloGuided", in: afterLast())
    }
    /// So many people are off the ice.
    private func bringOff(_ n: Int, _ line: String) {
        story.off += n
        say(story.remaining == 0 ? line + "All" : line + "Some", story.remaining == 0 ? ["count": String(story.off)] : ["count": String(n), "left": String(story.remaining)])
        if story.remaining == 0 { story.found = state.clock; close(.allFound) }
    }

    // MARK: Helpers

    var assets: [Asset] { state.flight?.assets ?? [] }
    /// Helpers that show on the chart, and when the ones still getting ready should leave. A boat coming to tow lies at its dock first.
    /// The tow boat from Muskegon starts south of the rules' chart, but the printed one goes that far.
    public var shownAssets: [Asset] { isClosed ? [] : assets.filter { $0.isOut || $0.phase == .getting && [.towboat, .tug].contains($0.kind) } + neighborAssets }
    /// The way a boat that comes to tow means to go: out to them, then in with the tow. It is on the AIS plot, like its position.
    /// On the way out the line ends where the station last heard the drifting boat was, not where it really is.
    public func courseAhead(_ a: Asset) -> [Vec] {
        if let n = neighbor(a.kind) { return isClosed ? [] : course(n) }
        guard [.towboat, .tug, .sheriff, .lifeboat47, .response45].contains(a.kind), !isClosed, !a.route.isEmpty else { return [] }
        let heard = [.getting, .coming].contains(a.phase) ? story.known.last?.position : nil
        return [a.position] + a.route.dropLast() + [heard ?? a.route.last!]
    }
    public var assetCountdowns: [(kind: Asset.Kind, name: String, seconds: Double, position: Vec)] { 
        isClosed ? [] : (assets + neighborAssets).filter { $0.phase == .getting || $0.kind == .helicopter && isRefueling }.map { ($0.kind, $0.name, max(0, ($0.phase == .getting ? $0.until : state.flight?.fuel?.until ?? 0) - state.clock), $0.position) }
    }
    /// A line under the name on the chart.
    public func note(_ a: Asset) -> String {
        if let n = neighbor(a.kind) { return note(n) }
        if a.kind == .helicopter, isAwayForFuel { return isRefueling ? "Refueling" : "Going for fuel" }
        return switch a.phase { case .getting: "Getting ready"; case .coming: "On the way"; case .searching: state.kind == .tug ? "Over the tug" : "Searching"; case .working: a.kind == .searchShip ? "Holding a light on them" : a.kind == .fireBoat && wreckIsOpen && (more.holder != "fireBoat" || wreck?.ending != nil) ? (wreck?.isBurning == true ? "Fighting the fire" : "Standing by the boat") : [.goodBoat, .fireBoat].contains(a.kind) ? "Taking them aboard" : a.kind == .helicopter ? (state.flight?.hold != nil ? "Holding overhead" : pumpNote ?? "Hoisting") : [.towboat, .tug, .sheriff].contains(a.kind) ? "Alongside" : a.sighted == nil ? "Going out to them" : "Bringing people in"; case .leaving: a.kind != .helicopter ? "Heading in" : state.flight?.lift?.goal.map { "To \($0.name)" } ?? "Returning to base"; case .waiting: a.kind == .searchShip ? "Standing by" : a.kind == .helicopter ? state.flight?.release != nil ? "Waiting to be released" : "At \(state.flight?.lift?.goal?.name ?? "the airport")" : "Waiting on the shore"; default: "" }
    }

    /// Somebody else has them. What 29500 does next is the player's to say: it holds where it is, and a launch goes on.
    func boatIsFree() {
        guard [.standingBy, .transit, .searching, .investigating].contains(state.boat.phase) else { return }
        state.plan = nil; state.boat.sighted = nil; state.boat.route = []; state.boat.phase = .standingBy
    }
    private func sendTow(_ k: Asset.Kind) {
        let t = state.clock, h = Tuning.towHelp(k), from = home(k)
        var a = Asset(k, at: from, until: t + h.ready * 60)
        let way = towWay(from, wreck == nil ? state.truth.position : wreckPlace), eta = h.ready * 60 + Router.time(from: from, way, speed: h.knots * Unit.knot)
        a.route = way; story.assets.append(a)
        say(k == .tug ? "tugYes" : k == .towboat ? "towboatYes" : "sheriffYes", ["eta": Self.longEta(eta)])
        if state.log.towDue == nil { state.log.towDue = t + eta }
        let id = state.messages.last!.id
        if state.boat.phase == .moored { ask(id, [Reply(label: "Thank them, we'll keep watch", line: "towThanks", effect: .none)]) }
    }
    /// Where they come from. The tug is taken to lie at the municipal marina's wall. GUESS.
    private func home(_ k: Asset.Kind) -> Vec { Coast.now.id != .ludington ? Place.dock : k == .towboat ? Tuning.muskegon : k == .sheriff ? Harbor.patrolDock : Harbor.marina }
    static var littleSable: Vec { Place.c.position(latitude: 43.655, longitude: -86.600) }
    func towWay(_ a: Vec, _ b: Vec) -> [Vec] {
        let around = Self.littleSable
        return Router.route(from: a, to: b) ?? [around] + (Router.route(from: around, to: b) ?? [b])
    }
    static func longEta(_ s: Double) -> String {
        let m = [10.0, 20, 30, 45, 60, 90, 120, 150, 180], i = m.indices.min { abs(m[$0] - s / 60) < abs(m[$1] - s / 60) }!; return Script.list("longEta")[i]
    }

    private func heloAnswer() {
        let t = state.clock, w = state.weather
        // Once somebody has said how the patient is, Sector gets the flight surgeon itself, and sends the aircraft if the doctor recommends it.
        // Build 18 only said no. SOURCE: the watch at Sector consults the duty flight surgeon and then sends help (news.uscg.mil, articles
        // 3427378). The surgeon only recommends, and answers within five minutes (Aviation Medicine Manual, 5.D.2.h).
        if state.kind == .tug, more.advice == nil, patientIsKnown { say("surgeonWait"); story.used += ["surgeon", "heloAfterSurgeon"]; later("surgeon", in: shuffled(Tuning.surgeonMinutes, "surgeonwait")); return }
        if let no = newerHeloNo { say(no); return }
        if state.kind == .disabled, w.windKnots(t) < 19, state.boat.phase != .returning { say("heloWait"); return }
        if state.kind == .overdue, !story.knowsDeparture { say("heloConfirm"); return }
        let d = r("helo"), ready = d.uniform(Tuning.heloReady.lowerBound, Tuning.heloReady.upperBound) * 60
        let goal = datum ?? kayak.position, eta = ready + Tuning.heloHome.distance(to: goal) / (Tuning.heloKnots * Unit.knot)
        story.assets.removeAll { $0.kind == .helicopter }
        story.guided = nil; story.brief = briefing(); story.heloTrail = []; story.release = nil; story.fuel = nil
        story.assets.append(Asset(.helicopter, at: Tuning.heloHome, until: t + ready)); say("heloYes", ["eta": Self.longEta(eta)])
    }

    /// One step along the route. True on arrival.
    static func step(_ a: inout Asset, _ knots: Double, _ dt: Double) -> Bool {
        let knots = Harbor.speed(knots * Unit.knot, at: a.position, goingIn: a.route.last.map(Harbor.contains) ?? false) / Unit.knot
        var left = knots * Unit.knot * dt; a.speedKnots = knots
        while let next = a.route.first {
            let d = a.position.distance(to: next); if d > 1 { a.heading = a.position.bearing(to: next) }
            if d > left { a.position += (next - a.position) * (left / d); return false }
            a.position = next; left -= d; a.route.removeFirst()
        }
        return true
    }
    private func move(_ i: Int, _ dt: Double) {
        var a = story.assets[i]
        guard a.phase != .gone else { return }
        let t = state.clock, w = state.weather
        defer { if !isClosed, story.assets.indices.contains(i), story.assets[i].kind == a.kind { story.assets[i] = a } }
        switch a.kind {
        case .helicopter: moveHelo(&a, dt)
        case .cutter: moveCutter(&a, dt)
        case .towboat, .tug, .sheriff, .lifeboat47, .response45:
            let h = Tuning.towHelp(a.kind), rough = w.windKnots(t) > h.windLimit || w.seasFeet(t) > h.seaLimit
            switch a.phase {
            case .getting: if t >= a.until { a.phase = .coming }
            case _ where state.kind == .fire && wreck != nil: moveWreckTow(&a, dt)
            case .coming:
                if story.found != nil { a.phase = .leaving; a.route = towWay(a.position, home(a.kind)); return }
                if rough { say(a.kind.rawValue + "Rough"); a.phase = .leaving; a.route = towWay(a.position, home(a.kind)); return }
                // They talk to the boat on the way, so they go straight to it.
                if !a.route.isEmpty { a.route[a.route.count - 1] = state.truth.position }
                if Self.step(&a, h.knots, dt) {
                    a.phase = .working; a.until = t + Tuning.towRigMinutes * 60; a.speedKnots = 0; story.found = t; story.isSecured = true; story.used.append("commercial")
                    say(a.kind.rawValue + "There"); boatIsFree()
                }
            case .working: if t >= a.until { a.phase = .leaving; let slip = Coast.now.id == .ludington ? Harbor.marina : Place.dock; a.route = Router.rounded(from: a.position, Router.route(from: a.position, to: slip) ?? [slip]); a.since = t }
            case .leaving:
                let towing = a.since != nil
                if ferryStops(a.position, goingIn: true) { a.speedKnots = 0; if towing { state.truth.position = a.position }; return }
                if towing { state.truth.position = a.position }
                if Self.step(&a, towing ? Tuning.towKnots(seasFeet: w.seasFeet(t)) : h.knots, dt) { a.phase = .gone; if towing { state.truth.position = a.position; say(a.kind.rawValue + "Home"); close(.towedIn) } }
            default: break
            }
        case .airboat, .iceTeam:
            let isAir = a.kind == .airboat, reach = isAir ? Tuning.airboatReach : Tuning.iceTeamReach, name = isAir ? "airboat" : "iceTeam"
            let trip = (isAir ? Tuning.airboatTrip : Tuning.iceTeamTrip) * 60, seats = isAir ? Tuning.airboatSeats : Tuning.iceTeamSeats
            switch a.phase {
            case .getting:
                guard t >= a.until else { return }
                a.position = beach
                // Neither goes out to search, only to a place that is known and near enough.
                if ashoreGap > reach || w.seasFeet(t) > (isAir ? 3 : 2) || isAir && w.windKnots(t) >= Tuning.airboatWindKnots { say(name + "Far", ["yards": Self.offshore(ashoreGap)]); a.phase = .waiting; story.assets[i] = a; return }
                say(name + "Going"); a.phase = .working; a.until = t + trip / 2; a.sighted = nil
            case .working:
                // Half a trip out, half a trip back.
                let out = a.sighted == nil, goal = out ? place(of: .floe) : beach, left = max(a.until - t + dt, dt), d = a.position.distance(to: goal)
                a.heading = a.position.bearing(to: goal); a.speedKnots = d / left / Unit.knot; a.position += (goal - a.position) * min(dt / left, 1)
                guard t >= a.until else { return }
                if out { a.sighted = .floe; a.until = t + trip / 2; return }
                a.sighted = nil; a.position = beach
                if story.remaining == 0 { a.phase = .waiting; return }
                let n = min(seats, story.remaining); story.assets[i] = a
                bringOff(n, name); if isClosed { return }
                if ashoreGap > reach { say(name + "Far", ["yards": Self.offshore(ashoreGap)]); a.phase = .waiting } else { a.until = t + trip / 2 }
            default: a.speedKnots = 0
            }
        case .goodBoat, .fireBoat, .searchShip: moveNewerAsset(&a, dt)
        }
    }

    private func moveHelo(_ a: inout Asset, _ dt: Double) {
        let t = state.clock
        if moveFuel(&a, dt) || moveLift(&a, dt) { return }
        if story.release?.freed != nil, [.coming, .searching].contains(a.phase) { moveWaiting(&a); return }
        if [.coming, .searching].contains(a.phase) { noteNews(dt) }
        switch a.phase {
        case .getting:
            if t >= a.until { a.phase = .coming; a.route = [heloGoal]; say("heloAirborne"); splitSoon(12) }
        case .coming:
            a.route = [heloGoal]
            // It keeps a lookout over the last few miles.
            let d = a.position.distance(to: a.route[0]), step = Tuning.heloKnots * Unit.knot * dt
            a.heading = a.position.bearing(to: a.route[0]); a.speedKnots = Tuning.heloKnots
            a.position = d <= step ? a.route[0] : a.position + (a.route[0] - a.position) * (step / d)
            guard d <= step else { return }
            if arriveWithPump(&a) { return }
            a.phase = .searching; a.since = a.since ?? t; a.plan = nil
            if story.guided != nil, story.found == nil, let k = lookedFor.first { overhead(&a, k, at: place(of: k)) } else { say("heloThere") }
        case .searching:
            if state.kind == .tug { overTug(&a); return }
            guard !lookedFor.isEmpty || Lesson.searches.contains(state.kind ?? .kayak) else { standBy(&a); return }
            if story.found != nil && (state.kind?.hasTwoSearches != true || story.raftFound != nil) || state.handover != nil && state.kind?.hasTwoSearches != true { standBy(&a); return }
            noteFuel(a)
            if t > heloLeaves(a) { fuelIsOut(&a); return }
            if a.plan == nil {
                guard let s = heloArea() else { standBy(&a); return }
                a.plan = s; a.leg = 0     // it flies to where the pattern starts, with a lookout on the way
            }
            let p = a.plan!, path = p.path, f0 = frame(p, t - dt), f1 = frame(p, t)
            let knots = a.leg == 0 ? Tuning.heloKnots : Tuning.heloSearchKnots
            var rel = a.position - f0, left = knots * Unit.knot * dt; let run = left
            a.speedKnots = knots
            while a.leg < path.count {
                let d = rel.distance(to: path[a.leg]); if d > 1 { a.heading = rel.bearing(to: path[a.leg]) }
                if d > left { rel += (path[a.leg] - rel) * (left / d); break }
                rel = path[a.leg]; left -= d; a.leg += 1
            }
            a.position = f1 + rel; if a.leg >= path.count { a.plan = nil; if p.hole != nil { wentAround() } else { finishedPattern() } }
            let seeks = story.brief?.sought ?? state.sought, width = Spotting.sweepWidth(state.weather, t, seeks, lifeJacket: 0.5, air: true)
            story.heloSweeps.append(Sweep(time: t, position: a.position, run: run, width: width, target: seeks))
            guard let hit = spot(from: a.position, run: run, factor: 1, air: true) else { return }
            if hit.target == .toy, more.isOff { emptyToy(at: hit.position, byAir: true); story.brief = briefing(); a.plan = nil; return }
            overhead(&a, hit.target, at: hit.position)
        case .working:
            if a.sighted == .powerboat, moveAirPump(&a) { return }
            if let k = a.sighted, story.hold != nil { moveHold(&a, k); return }
            if a.sighted == .sailboat { moveOverSail(&a); return }
            if a.sighted == .floe || a.sighted == .powerboat || a.sighted == .ship { a.position = place(of: a.sighted!) }
            guard t >= a.until else { return }
            guard let k = a.sighted else { let n = max(story.aboard, 1); say("heloTakes", ["count": String(n)]); story.aboard = 0; a.phase = .searching; takeUp(n, story.worst ?? 0); return }
            a.sighted = nil
            if isBay { a.phase = .searching; bayHoisted(k); return }
            switch k {
            case .rocks: break
            case .sailboat: break
            case .ship: tugHoisted(&a)
            case .powerboat where state.kind == .hoax && !state.truth.alive(t): story.found = t; say("heloPersonLost"); a.phase = .searching; takeUp(story.people, 2); finish(.someLost)
            case .floe: let n = story.remaining; story.off += n; story.found = t; say("heloAll", ["count": String(n)]); a.phase = .searching; takeUp(n, 0); finish(.allFound)
            case .powerboat: story.found = t; if state.kind == .sinking { story.raftFound = t }; say("heloHasAll", ["count": String(story.people)]); a.phase = .searching; takeUp(story.people, 0); finish(.takenOff)
            case .raft: story.raftFound = t; mark(raftAt: place(of: .raft)); say(story.found == nil ? "heloRaft" : "heloRaftAll", ["count": String(story.people - 1)]); a.phase = .searching; takeUp(story.people - 1, 0); switchSearch(); settle(0)
            case .person, .toy:
                story.found = t; let alive = state.truth.alive(t); say(!alive ? "heloPersonLost" : state.truth.exhaustion > t ? "heloPerson" : "heloPersonPoor")
                a.phase = .searching; takeUp(state.kind == .floatie ? story.people : 1, !alive ? 2 : state.truth.exhaustion > t ? 0 : 1)
                if (state.kind ?? .kayak).isOneSearch { finish(!alive ? .foundDeceased : state.truth.exhaustion > t ? .foundWell : .foundPoor) } else { switchSearch(); settle(alive ? 0 : 2) }
            }
        case .waiting: moveWaiting(&a)
        case .leaving:
            a.route = [Tuning.heloHome]; if Self.step(&a, Tuning.heloKnots, dt) { a.phase = .gone }
        default: break
        }
    }
    /// It has them in sight and goes to work.
    func overhead(_ a: inout Asset, _ k: Target, at p: Vec) {
        let t = state.clock
        a.sighted = k; a.position = p; a.phase = .working; a.speedKnots = 0; a.plan = nil
        let n = k == .raft ? raftCount : k == .person && state.kind != .floatie || isBay ? 1 : story.remaining
        a.until = t + (3 + Tuning.hoistMinutes * Double(k == .sailboat ? 1 : n)) * 60
        state.contacts = contacts + [Contact(boat: 3, time: t, position: p, what: called(k), isPaddler: true)]
        if k == .sailboat {
            story.isLocated = true; state.truth.position = p; located(60)
            say("heloSail", place(p)); story.sail = .init(); a.until = t + 180; if state.boat.phase == .standingBy || state.boat.phase == .searching || state.boat.phase == .transit { state.plan = nil; state.boat.phase = .standingBy; headForKayak(); later("divert", in: 25) }
        } else if askSwimmer(k, at: p) || askAirPump(k) { a.until = .greatestFiniteMagnitude } else { say("heloSees" + Self.key(k)) }
    }
    static func word(_ t: Target) -> String { switch t { case .person: "the person in the water"; case .raft: "the raft"; case .sailboat: "the sailboat"; case .powerboat: "the boat"; case .floe: "the ice floe"; case .ship: Coast.now.id == .littlecreek ? "the ship" : "the tug"; case .toy: "the raft"; case .rocks: "the people on the rocks" } }
    private static func key(_ t: Target) -> String { switch t { case .person, .toy: "Person"; case .raft: "Raft"; case .floe: "Floe"; case .ship where Coast.now.id == .littlecreek: "Ship"; default: "Boat" } }
    /// The case as the station knows it now, for the aircraft to work from.
    func briefing() -> Story.Brief? { briefing(state.plan) }
    /// With 29500 on this plan. If the two share the water, the aircraft leaves that part out.
    func briefing(_ plan: SearchPlan?) -> Story.Brief? {
        guard let c = datum, let s = likelySize, let d = likelyAxis else { return nil }
        return .init(center: c + (plan?.around ?? .zero), time: state.clock, long: s.long, wide: s.wide, axis: d, sought: state.sought, news: newsKey, clear: clearance(plan, axis: d))
    }
    /// Changes whenever the station learns something the aircraft would want to know.
    private var newsKey: String { "\(story.known.count + state.evidence.count) \(story.debris != nil) \(story.found != nil) \(story.raftFound != nil) \(story.used.filter { $0.hasPrefix("od") || $0.hasPrefix("bwCaller") }.count) \(state.sought.rawValue) \(tellable)" }
    /// What was seen in the water, as far as the aircraft would want it. A log or a raft of gulls that 29500 has checked is nobody's news, and
    /// neither is something it is still on its way to look at.
    private var tellable: Int { let junk = Script.list("junk"); return contacts.filter { c in c.isHearsay || c.what.map { !junk.contains($0) } ?? false }.count }
    /// How long the aircraft has gone without news, for the review.
    func noteNews(_ dt: Double) {
        guard let b = story.brief, !isClosed else { return }
        // Time only counts while the player has the order to do something about it. Heather, January 1: "Points off for not updating aircraft but no option."
        if b.news == newsKey { state.log.untold = nil } else if orders.contains(.updateHelo), available(.updateHelo).allowed { state.log.untold = (state.log.untold ?? 0) + dt; state.log.stale = max(state.log.stale ?? 0, state.log.untold!) }
    }
    /// The same in words, the most telling first.
    private var news: String {
        let all = Script.list("news")
        if story.raftFound != nil, story.found == nil { return all[0] }
        if story.found != nil, story.raftFound == nil, state.kind?.hasTwoSearches == true { return all[1] }
        if story.debris != nil, story.brief?.news.split(separator: " ").dropFirst().first == "false" { return all[2] }
        return story.known.count + state.evidence.count > (story.brief.flatMap { Int($0.news.split(separator: " ")[0]) } ?? 0) ? all[3] : all[4]
    }
    /// The middle of the area it was given, moved on by the drift it would expect.
    private var heloGoal: Vec { story.guided != nil || story.airPump?.isAwaited == true || state.kind == .tug ? state.truth.position : isBay && story.target == .ship ? kayak.position : story.brief.map { $0.center + Drifter.expectedDrift($0.sought, state.weather, $0.time, state.clock, from: $0.center) } ?? datum ?? kayak.position }
    /// For the chart: where the aircraft is going, what it has left to search, where it has been and the water it has looked over.
    public var aircraftChart: (course: [Vec], plan: [Vec], trail: [Vec], searched: [Vec])? {
        guard let s = state.flight, let a = s.assets.last(where: { $0.kind == .helicopter }), a.phase != .getting else { return nil }
        let trail = (s.heloTrail ?? []) + (a.isOut && !isClosed ? [a.position] : []), looked = s.heloSweeps.map(\.position)
        if isClosed || !a.isOut { return ([], [], trail, looked) }
        let plan = a.phase == .searching ? a.plan.map { p in [a.position] + p.path.dropFirst(a.leg).map { frame(p, state.clock) + $0 } } ?? [] : []
        return ([.coming, .leaving].contains(a.phase) ? [a.position] + a.route : [], plan, trail, looked)
    }
    /// Where a helicopter looks: lanes over the likely area, as wide apart as it can see.
    var heloCanSearch: Bool { heloArea() != nil }
    func heloArea() -> SearchPlan? { state.flight?.brief?.plan ?? (story.brief ?? briefing()).map { heloArea($0, at: heloGoal, sharing: state.plan?.around != nil) } }
    /// `sharing` is false once 29500 has left its part, and then the aircraft's next pass takes that in too.
    func heloArea(_ b: Story.Brief, at c: Vec, sharing: Bool = true) -> SearchPlan {
        let s = (long: b.long, wide: b.wide), d = b.axis
        let lane = max(Spotting.sweepWidth(state.weather, state.clock, b.sought, lifeJacket: 0.5, air: true), 150)
        let long = max(s.long, 2 * lane), wide = max(s.wide, 2 * lane)
        var p = SearchPlan(kind: .parallelTrack, center: c, reference: state.clock, heading: d, spacing: lane, length: min(long, 60 * Unit.nm), width: min(wide, 14 * lane))
        if sharing { p.hole = hole(b, from: c) }
        return p
    }

    // MARK: 29500 with them

    /// 29500 has reached the place it was sent. True when there is someone there to talk to.
    func storyArrived() -> Bool {
        if isNewer { return newerArrived() }
        if state.kind == .rocks, bayLookedFor.first == .rocks, story.isLocated { state.boat.sighted = .rocks; state.falseSighting = false; startSighting(place(of: .rocks)); return true }
        if isBay ? story.isLocated : state.kind == .disabled || state.kind == .overdue && story.isLocated {
            guard story.found == nil else { return true }
            // A raft is where the wind has taken it since, so from there the crew has to see it.
            if state.kind == .offshore, state.boat.position.distance(to: state.truth.position) > 1.5 * Unit.nm { return false }
            if state.kind == .crossing, story.used.contains("letgo") { return true }
            state.boat.sighted = state.kind == .rocks ? .rocks : story.target; state.falseSighting = false; startSighting(place(of: state.boat.sighted!)); return true
        }
        return false
    }
    /// The crew has got to what it saw.
    func reached(_ k: Target) {
        let t = state.clock
        state.boat.position = place(of: k); state.boat.speedKnots = 0; state.boat.route = []
        if isBay { bayReached(k); return }
        if isNewer, newerReached(k) { return }
        switch k {
        case .powerboat, .sailboat:
            checked(Self.word(k), isPaddler: true)
            story.found = t; story.isSecured = true; story.isLocated = true; state.truth.position = state.boat.position
            state.plan = nil; state.boat.phase = .assisting; state.boat.until = .greatestFiniteMagnitude; state.track.append([])
            state.track.removeAll { $0.isEmpty }
            if state.kind == .sinking {
                story.raftFound = t; state.boat.position = vessel(t)
                if metAirPump() { return }
                askPump(say("skAlongside", ["count": String(story.people), "seas": Self.feet(state.weather.seasFeet(t))])); return
            }
            askTow(say(k == .powerboat ? "dzAlongside" : "odAlongside", ["count": String(story.people), "seas": Self.feet(state.weather.seasFeet(t))]))
        case .raft:
            checked(Self.word(k), isPaddler: true); mark(raftAt: state.boat.position)
            story.raftFound = t; story.aboard += story.people - 1
            let id = say(story.found == nil ? "raftFound" : "raftFoundAll", ["count": String(story.people - 1), "vest": Script.list("one")[state.truth.lifeJacket ? 0 : 1]])
            if story.found == nil { learnJacket(state.truth.lifeJacket) }
            carryOn(id, 0)
        case .person, .floe, .ship, .toy, .rocks:
            checked(Self.word(.person), isPaddler: true)
            story.found = t; story.aboard += 1
            let how = !state.truth.alive(t) ? 2 : state.truth.exhaustion > t ? 0 : 1
            carryOn(say(["skFoundWell", "skFoundPoor", "skFoundLost"][how]), how)
        }
    }
    private func mark(raftAt p: Vec) { story.raftSpot = .init(position: p, radius: 60, time: state.clock) }
    /// Someone is aboard and someone may still be out there.
    private func carryOn(_ call: Int, _ how: Int) {
        state.plan = nil; state.boat.phase = .standingBy; state.boat.route = []
        story.worst = max(story.worst ?? 0, how)
        switchSearch(); settle(how, call: call)
        if state.handover == nil, !isClosed { askEarly(call) }
    }
    /// The first ones found need an ambulance while the others are still missing. Calling one, bringing the boat in, and passing them up
    /// to the aircraft are separate orders (Heather). SOURCE: hoisting survivors from a boat is ordinary practice (Boat Crew Seamanship
    /// Manual M16114.5C, chapter 19). That the station's dock is always the place is a simplification.
    func askEarly(_ call: Int? = nil) {
        guard state.story != nil, story.aboard > 0 else { return }
        var r: [Reply] = []
        if story.early == nil { r.append(Reply(label: "Ambulance to the station", line: "medicEarly", effect: .story, tag: "earlyMedic")) }
        if [.standingBy, .transit, .searching].contains(state.boat.phase) {
            r.append(Reply(label: "Bring them in now", line: "earlyTell", effect: .story, tag: "earlyIn"))
            if story.assets.contains(where: { $0.kind == .helicopter && $0.phase == .searching }) { r.append(Reply(label: "Pass them to Rescue 6033 by hoist", line: "hoistTell", effect: .story, tag: "earlyHoist")) }
            let on = resumeReplies("Keep them aboard. ")
            r += on.isEmpty ? [Reply(label: "Keep them aboard and search on", line: "earlyStay", effect: .story, tag: "earlyStay")] : on
        }
        if !r.isEmpty { ask(call ?? state.messages.last { $0.speaker == .rescue29 }?.id ?? state.messages.last!.id, r) }
    }
    private func early(_ tag: String) {
        let t = state.clock, call = state.messages.last { $0.speaker == .rescue29 }?.id
        switch tag {
        case "earlyHoist":
            guard let i = story.assets.lastIndex(where: { $0.kind == .helicopter && $0.phase == .searching }) else { return }
            say("hoistTell"); story.assets[i].phase = .working; story.assets[i].plan = nil; story.assets[i].speedKnots = 0; story.assets[i].position = state.boat.position
            story.assets[i].sighted = nil; story.assets[i].until = t + (3 + Tuning.hoistMinutes * Double(story.aboard)) * 60; story.early = nil
        case "earlyMedic":
            guard story.early == nil else { return }
            say("medicEarly", ["count": String(max(story.aboard, 1))]); story.early = t + (Landing.ludington.ambulanceMinutes + 0.5) * 60; later("earlyYes", in: answerTime()); askEarly(call)
        case "earlyIn":
            guard [.standingBy, .transit, .searching].contains(state.boat.phase) else { return }
            say("earlyTell"); schedule(.returning, in: answerTime()); goHome(); askEarly(call)
        default: say("earlyStay"); later("earlyStayRoger", in: answerTime())
        }
    }
    /// With one of the two found, the search is for the other.
    private func switchSearch() {
        guard state.kind?.hasTwoSearches == true else { return }
        if story.raftFound != nil, story.found == nil { story.seeking = .person } else if story.found != nil, story.raftFound == nil { story.seeking = .raft }
        cachedSuggestionReset(); rebuildBelief()
    }
    /// Closes the case, or starts the run in, once nobody is missing.
    private func settle(_ how: Int, call: Int? = nil) {
        guard state.kind?.hasTwoSearches == true, story.found != nil, story.raftFound != nil else { return }
        story.worst = max(story.worst ?? 0, how)
        if story.aboard > 0 { begin(0, story.worst!, call: call ?? state.messages.last!.id); state.boat.phase = .recovering; state.boat.until = state.clock }
        else { if story.lift == nil, state.boat.isOut { goHome() }; finish(story.worst == 2 ? .someLost : .allFound) }
    }

    /// The boat is back at its dock with whoever it picked up, while the search goes on. With no ambulance there, it says so and waits.
    /// After two minutes the crew calls one itself. GUESS.
    func storyDocked() {
        guard state.story != nil, story.aboard > 0 else { return }
        let t = state.clock, called = story.early != nil, due = story.early ?? t + (2 + Landing.ludington.ambulanceMinutes) * 60
        story.aboard = 0; story.early = nil; takeBack { $0.replies.contains { $0.tag?.hasPrefix("early") == true } }
        if due <= t { say("skDocked") } else {
            say(called ? "dockWaits" : "dockNone", ["landing": Landing.ludington.spoken]); if !called { later("dockCalled", in: 120) }; story.dockWait = (story.dockWait ?? 0) + due - t; later("docked", in: due + 120 - t) }
    }

    // The pump. SOURCE: Boat Crew Seamanship Manual M16114.5C, 18.H.3: most rescue boats carry a gasoline drop pump that moves 100 to 150
    // gallons a minute. It is passed over in its watertight can from alongside. 18.H.1: people come first, and nobody boards a boat that
    // could roll or sink. GUESSES: six minutes to get it running, the seas it can't be passed in, and how often it keeps up.
    private func askPump(_ id: Int) {
        ask(id, [Reply(label: "Pass the pump over", line: "askPump", effect: .story, tag: "pump")] + (airPumpOffer.map { [$0] } ?? []) + [Reply(label: "Leave the boat, take everyone off", line: "takeOff", effect: .story, tag: "off")]); state.prompt?.expires = .greatestFiniteMagnitude
    }
    private func pump() {
        let t = state.clock
        say("askPump"); story.used.append("pump")
        if state.weather.seasFeet(t) > 4 || t > story.sinks - 5 * 60 { say("pumpNo"); story.choice = .init(isTow: false, landing: .ludington, at: t); state.boat.until = t + Tuning.takeOffMinutes * 60; story.used.append("crewChose"); return }
        story.pumpAt = t + 6 * 60; later("pumpRoger", in: 6)
    }
    private func movePump() {
        let t = state.clock
        guard let at = story.pumpAt, story.pumped == nil else { return }
        let air = airPumpBeside(at)
        guard air?.isDue ?? (t >= at) else { return }
        // The sooner it starts, the less water there is to get ahead of.
        let left = story.sinks - t, works = air?.works ?? r("pump").chance(pumpKeepsUp(left))
        story.pumped = works
        if works { pumpRuns(); askTow(say("pumpWorks")) }
        else { say("pumpFails"); story.choice = .init(isTow: false, landing: .ludington, at: t); state.boat.until = t + Tuning.takeOffMinutes * 60 }
    }
    /// Brought aboard by another vessel.
    func rescuedRaft(at p: Vec) { mark(raftAt: p); story.raftFound = state.clock }
    func passedOver(_ how: Int) { switchSearch(); settle(how) }

    var raftCount: Int { isBay ? story.people : story.people - 1 }
    func askTow(_ id: Int) {
        let here = state.boat.position, seas = state.weather.seasFeet(state.clock), slow = Tuning.towKnots(seasFeet: seas) * Unit.knot, fast = transitKnots(seasFeet: seas) * Unit.knot
        let all = Landing.allCases.compactMap { l in Router.route(from: here, to: l.position).map { (l, $0) } }.sorted { Router.length(from: here, $0.1) < Router.length(from: here, $1.1) }
        func min_(_ r: [Vec], _ v: Double, _ more: Double) -> Int { max(1, Int((Router.time(from: here, r, speed: v) / 60 + more).rounded())) }
        var r = all.prefix(2).map { l, d in Reply(label: "Tow them to \(l.name), about \(min_(d, slow, Tuning.towRigMinutes)) min", line: "towTo", effect: .story, tag: "tow\(l.rawValue)") }
        if let home = all.first(where: { $0.0 == .ludington }) ?? all.first { r.append(Reply(label: "Take them off and run in, about \(min_(home.1, fast, Tuning.takeOffMinutes)) min", line: "takeOff", effect: .story, tag: "off")) }
        ask(id, r); state.prompt?.expires = .greatestFiniteMagnitude
    }
    private func choose(_ tag: String) {
        let t = state.clock, isTow = tag != "off", l = isTow ? Landing(rawValue: Int(String(tag.last!)) ?? 0) ?? .ludington : .ludington
        say(isTow ? "towTo" : "takeOff", isTow ? ["landing": l.spoken] : [:])
        story.choice = .init(isTow: isTow, landing: l, at: t); if state.log.chose == nil { state.log.chose = t; state.log.choseSeas = state.weather.seasFeet(t + 1800); state.log.choseWind = state.weather.windKnots(t + 3600) }
        state.boat.until = t + (isTow ? Tuning.towRigMinutes : Tuning.takeOffMinutes) * 60
        schedule(.story, in: 5); state.queue[state.queue.count - 1].tag = isTow ? "towRoger" : "offRoger"
    }
    func moveTow(_ dt: Double) {
        let t = state.clock, w = state.weather, seas = w.seasFeet(t)
        if isBay, state.boat.phase == .assisting, moveBayAlongside(dt) { return }
        if state.boat.phase == .assisting {
            if state.kind == .sinking {
                movePump()
                if story.choice == nil, story.pumpAt == nil || story.pumped != nil, t > story.sinks - 4 * 60 { takeBack(from: .rescue29); say("offNow"); story.choice = .init(isTow: false, landing: .ludington, at: t); state.boat.until = t + Tuning.takeOffMinutes * 60; story.used.append("crewChose") }
                if story.pumpAt != nil, story.pumped == nil { return }
            }
            // The aircraft is bringing its pump.
            let waits = waitsForAirPump
            // The crew won't sit there while it gets worse.
            if story.choice == nil, w.windKnots(t) > Tuning.stormKnots || seas > 5 { takeBack(from: .rescue29); say("offNow"); story.choice = .init(isTow: false, landing: .ludington, at: t); state.boat.until = t + Tuning.takeOffMinutes * 60; story.used.append("crewChose") }
            if story.choice == nil, !waits, let found = story.found {
                // Another call can push the question off the screen. It comes back, and after three quarters of an hour the crew settles it.
                if t > found + 45 * 60 { takeBack(from: .rescue29); say("towNow"); story.choice = .init(isTow: true, landing: .ludington, at: t); state.boat.until = t + Tuning.towRigMinutes * 60; story.used.append("crewChose") }
                else if let m = state.messages.last(where: { ["dzAlongside", "odAlongside", "skAlongside", "pumpWorks", "lcxAlongside", "lcqAlongside"].contains($0.line) }), !isAsked(m.id) { if m.line == "skAlongside" { askPump(m.id) } else if isBay { askBayTow(m.id) } else { askTow(m.id) } }
            }
            guard t >= state.boat.until, let c = story.choice else { return }
            let way = Router.route(from: state.boat.position, to: c.landing.position) ?? [c.landing.position]
            state.boat.phase = .towing; state.boat.route = c.isTow ? Router.rounded(from: state.boat.position, way) : way
            say(c.isTow ? "towStarted" : "offDone", c.isTow ? [:] : ["count": String(story.people)]); return
        }
        guard let c = story.choice else { return }
        let knots = c.isTow ? Tuning.towKnots(seasFeet: seas) : transitKnots(seasFeet: seas)
        // A heavy sea snatches at the line until it parts. Then there is no second try: the people come off.
        if c.isTow, seas > 5 || w.windKnots(t) > Tuning.stormKnots, state.random.chance(Tuning.partedPerHour * dt / 3600) {
            story.parted = t; story.choice!.isTow = false; state.boat.phase = .assisting; state.boat.speedKnots = 0; state.boat.until = t + 1.5 * Tuning.takeOffMinutes * 60; say("towParted"); return
        }
        let there = follow(knots * Unit.knot * dt, speed: knots * Unit.knot)
        if c.isTow { state.truth.position = state.boat.position }
        if there { state.boat.speedKnots = 0; say(c.isTow ? "towMoored" : "offMoored", ["landing": c.landing.spoken]); close(c.isTow ? .towedIn : .takenOff) }
    }

    // MARK: Words for the screens

    func storyWhy(_ p: SearchPlan) -> String {
        let size = likelySize.map { String(format: "%.1f by %.1f miles", $0.long / Unit.nm, $0.wide / Unit.nm) } ?? "wide"
        let what: String
        switch state.kind! {
        case .breakwater: what = "Keep it tight. The waves have only had minutes to move them."
        case .sinking: what = state.sought == .raft ? "The raft rides high, so the wind takes it farther than a person." : "Someone in the water drifts slower than the raft, so this area lies behind it, upwind."
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: what = newerWhy
        case .overdue: what = "They could have stopped anywhere along the route, and have drifted since. Every call you make shrinks this area."
        default: what = isBay ? bayWhy : ""
        }
        return "The likely area is about \(size). \(what)" + (searched > 0.03 ? " Water you've already searched counts for less." : "") + teamWhy(p)
    }
    /// The boat in trouble has been reached, or keeps giving its position, so nobody needs an estimate of where it is.
    public var isReached: Bool { isNamed || state.story?.isSecured == true || !isLooking || state.kind == .fire && more.inWater == nil || isInSight }
    /// What the red circle on the chart is.
    public var sceneLabel: (title: String, second: String) { let l = plainSceneLabel; return (Script.shown(l.title), Script.shown(l.second)) }
    private var plainSceneLabel: (title: String, second: String) {
        if isBay { return bayLabel }
        let at = Clock.text(kayak.time)
        switch state.kind ?? .kayak {
        case .kayak: return ("KAYAK \(at)", "Found here, empty")
        case .disabled: return ("LAZY DAZE \(at)", story.holds ? "At anchor" : "Last position")
        case .breakwater: return story.known.isEmpty ? ("BREAKWATER \(at)", "Swept off near here") : ("SEEN \(at)", state.ferry?.saw == kayak.time ? "By the Wolverine" : "By the deputies")
        case .sinking: return ("SILVER LINING \(at)", story.isLocated && story.airPump?.asked != nil ? "Seen from the air" : story.known.count > 1 ? "Position from their GPS" : "Rough position")
        case .overdue: return story.isLocated ? ("WINDROSE \(at)", "Seen from the air") : ("LEFT MANITOWOC", story.knowsDeparture ? "At \(Clock.text(story.departed)), for Ludington" : "Time not confirmed")
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: return newerLabel
        case .ice: return ("ICE FLOE \(at)", story.remaining == 0 ? "Everyone is off" : (story.remaining == 1 ? "1 person" : "\(story.remaining) people") + (isInSight ? ", in sight" : ""))
        default: return ("", "")
        }
    }
    /// Short name for the red circle, as in "On kayak".
    public var sceneName: String { switch state.kind ?? .kayak { case .kayak: "kayak"; case .breakwater: "breakwater"; case .overdue: "Manitowoc"; case .ice: "floe"; case .tug, .pier, .floatie, .fire, .hoax, .overboard: newerScene; default: isBay ? baySceneName : "position" } }
    /// The planned route of an overdue boat, for the chart.
    public var expectedRoute: [Vec] { state.kind == .overdue && !isClosed && !story.isLocated ? [Story.manitowoc, Place.harborEntrance] : [] }
    /// Labels for the true story, once it is shown.
    public var endLabels: (start: String, startNote: String, end: String) {
        if isBay { return bayEnds }
        let at = Clock.text(state.kind == .overdue ? story.broke : state.truth.separated)
        switch state.kind ?? .kayak {
        case .kayak: return ("IN THE WATER \(at)", "Lost the kayak here", "PADDLER")
        case .disabled: return ("ENGINE QUIT", "Began drifting here", Script.shown("LAZY DAZE"))
        case .breakwater: return ("IN THE WATER \(at)", "Swept off here", "SWIMMER")
        // Reached in time, or pumped out. Through build 19 this gave the time it would have gone down, after the case had closed.
        case .sinking where (state.handover?.found ?? state.closed ?? .infinity) < state.truth.separated: return ("STILL AFLOAT", "Reached before it went down", "THE BOAT")
        case .sinking where state.outcome == .takenOff: return ("SANK \(at)", "Everyone was off it", "THE BOAT")
        case .sinking: return ("SANK \(at)", "Raft and swimmer parted here", "IN THE WATER")
        case .overdue: return ("DISMASTED \(at)", "Began drifting here", "WINDROSE")
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: return newerEnd
        case .ice: return ("BROKE LOOSE", "Ice left the shore here", "ICE FLOE")
        default: return ("", "", "")
        }
    }
    /// What the two colored lines on the final chart are.
    public var endStory: String {
        if isBay { return bayStory }
        let at = Clock.text(state.truth.separated)
        switch state.kind ?? .kayak {
        case .kayak: return "What happened: they went into the water at \(at). The red line is their drift. The gold line is the kayak's."
        case .disabled: return "The red line is how the boat drifted."
        case .breakwater: return "What happened: a wave took them off the \(story.isLakeSide ? "lake" : "harbor") side at \(at). The red line is their drift."
        case .sinking where (state.handover?.found ?? state.closed ?? .infinity) < state.truth.separated: return "What happened: the boat was still afloat when everyone was safe."
        case .sinking where state.outcome == .takenOff: return "What happened: the boat went down at \(at), with nobody on it."
        case .sinking: return "What happened: the boat went down at \(at). The red line is the person's drift. The gold line is the raft's."
        case .overdue: return story.harbor != nil ? "They were tied up in another harbor the whole time." : "What happened: the mast came down at \(at). The red line is their drift."
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: return newerStory
        case .ice: return "The red line is how the ice drifted."
        default: return ""
        }
    }
    /// One line for the menu while a case is open.
    public var headline: String { (state.kind ?? .kayak).title }
}

/// Dice for one question in one case. The same question always rolls the same number.
struct Dice {
    private let u: Double
    init(_ seed: UInt64, _ name: String) {
        var h = seed ^ 0xcbf2_9ce4_8422_2325; for b in name.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        var r = SeededRandom(seed: h); u = r.unit()
    }
    func chance(_ p: Double) -> Bool { u < p }
    func uniform(_ a: Double, _ b: Double) -> Double { a + (b - a) * u }
}
