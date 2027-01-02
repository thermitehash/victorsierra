import Foundation

// How Little Creek's own nine cases are graded and put into words. As everywhere, it is decisions that count, never luck or how it ended.

extension Outcome {
    func bayEnding(_ k: CaseKind) -> String {
        switch (self, k) {
        case (.towedIn, .crossing): "The Wayward Tern was towed in, and the channel is clear. Everyone aboard is safe and asleep at last."
        case (.takenOff, .crossing): "Everyone was taken off the Wayward Tern and is safe. The sailboat was left adrift near the channel."
        case (.towedIn, .collier): "The Iron Harvest floated free and went to anchor to be inspected. Nobody was hurt, and no oil was spilled."
        case (.towedIn, _): "The boat was towed in. All six people are safe, and so is the boat."
        case (.takenOff, _): "Everyone was taken off and is safe. The boat was left behind and went ashore."
        case (.aground, _): "The boat went ashore in the surf before help reached it. Everyone got out, some of them hurt."
        case (.allFound, .offshore): "Everyone from the Blue Errand was found alive."
        case (.allFound, _): "Everyone from the capsized boat was found alive."
        case (.someLost, _): "The four people on the rocks are safe. The one who drifted away did not survive."
        case (.foundWell, .cruise): "The passenger reached the hospital in time. His doctors expect him to recover."
        case (.foundPoor, .cruise): "The passenger reached the hospital alive, in serious condition."
        case (.suspended, .rocks): "The search was suspended. The four people on the rocks are safe. The fifth was not found."
        case (.suspended, .offshore): "The search was suspended. The people in the raft were not found."
        case (.safeAshore, .lynnhaven): "The kayaker was safe ashore."
        case (.relieved, _): "Sector sent another station to finish the case."
        case (.foundWell, _): "The \(k.person) is with the medics, conscious and being treated."
        case (.foundPoor, _): "The \(k.person) is with the medics, alive and on the way to the hospital."
        case (.foundDeceased, _): "The \(k.person) was recovered and did not survive."
        case (.safeAshore, _): "The \(k.person) made it ashore and is safe."
        default: "The search was suspended. The \(k.person) was not found."
        }
    }
}
extension CaseKind {
    var bayPerson: String { switch self { case .cruise: "patient"; case .truck: "driver"; case .lynnhaven: "kayaker"; case .swimmers: "swimmer"; default: "person" } }
}

extension Game {
    /// What should come before what. SOURCE for the numbered order: Initial SAR Check Sheet, COMDTINST M16130.2F, appendix G: position, persons on board, nature
    /// of distress, then sending help and the broadcast. Where a case has its own reason, it is a GUESS.
    var baySequence: [Before] {
        let l = state.log, w = l.when ?? [:], launch = l.launched
        func at(_ tag: String) -> Double? { w[tag] }
        func order(_ o: Order) -> Double? { w["order " + o.rawValue] }
        func soonest(_ t: Double?...) -> Double? { t.compactMap { $0 }.min() }
        switch state.kind! {
        case .crossing: return [
            Before(first: at("lcxSlow"), then: at("lcxSee"), why: "Ask the ship to hold back before you ask what they can see. Holding back is what buys time."),
            Before(first: launch, then: order(.ambulances), why: "Send the boat before you call for medics. Nobody is known to be hurt yet.")]
        case .squall: return [
            Before(first: at("lcqPeople"), then: soonest(at("lcqAnchor"), at("lcqLight")), why: "Life jackets and a head count come first. The boat could swamp at any moment."),
            Before(first: launch, then: order(.deputies), why: "Send your own boat before you call the beach.")]
        case .rocks: return [
            Before(first: at("lcrCount"), then: soonest(at("lcrHurt"), at("lcrStay")), why: "Ask how many were on the boat before anything else. Someone missing changes the whole case."),
            Before(first: launch, then: order(.helicopter), why: "Send your own boat before you ask for an aircraft. It is the quickest help there is.")]
        case .cruise: return [
            Before(first: at("lccPatient"), then: at("lccLee"), why: "Ask about the patient before you arrange the transfer. The flight surgeon needs it."),
            Before(first: order(.surgeon), then: order(.helicopter), why: "Ask the flight surgeon before you ask for a helicopter. The doctor decides how he should be moved.")]
        case .truck: return [
            Before(first: launch, then: soonest(order(.divers), order(.deputies)), why: "Send the boat before the calls to other agencies. He may be in the water now."),
            Before(first: at("lctSeen"), then: at("lctWear"), why: "Ask what the witness saw before you ask what he wore. It tells you whether he got out, and which way he went.")]
        case .lynnhaven: return [
            Before(first: at("lcvPlan"), then: at("lcvHabit"), why: "Ask where he meant to go before you ask if this is like him. It decides where you look."),
            Before(first: order(.county), then: soonest(launch, order(.helicopter)), why: "Have the ramp checked before you send crews out. Most overdue kayakers are ashore.")]
        case .offshore: return [
            Before(first: at("lcfBeacon"), then: soonest(at("lcfPeople"), at("lcfRaft")), why: "The beacon comes first. Once the radio is gone, it is what leads everyone to them."),
            Before(first: soonest(launch, order(.helicopter)), then: order(.broadcast), why: "Get your own help moving before the relay.")]
        case .swimmers: return [
            // SOURCE: National Fire Chiefs Council, water survival guidance for callers: talk, reach, throw, and never go in.
            Before(first: at("lcsFloat"), then: soonest(at("lcsPoint"), at("lcsCount")), why: "Have them throw something that floats before you ask anything. It buys more time than any answer."),
            Before(first: soonest(order(.beachRescue), launch), then: soonest(order(.broadcast), order(.patrol)), why: "Send the help that is certain to come before you ask others. Beach rescue is minutes away.")]
        default: return [
            Before(first: at("lcgHurt"), then: soonest(at("lcgTanks"), at("lcgBottom")), why: "People first, then the ship. Ask about the crew and any leak before the tanks and the bottom."),
            Before(first: at("lcgTanks"), then: at("lcgTry"), why: "Know that the tanks are sound before you let the ship move. A hole that sand is plugging opens when it floats.")]
        }
    }

    func bayReview() -> Review? {
        guard isClosed, let end = state.closed, let kind = state.kind else { return nil }
        let l = state.log, open = state.opened, s = story, minutes = (end - open) / 60
        var g = Grading(self)
        func when(_ tag: String) -> Double? { g.after(tag, s.used.contains(tag)) }
        func ordered(_ o: Order) -> Double? { l.when?["order " + o.rawValue].map { ($0 - open) / 60 } }
        func said(_ m: Double?, _ what: String, _ never: String) -> String { m.map { $0 < 1 ? "You \(what) right away." : "You \(what) after \(Int($0.rounded())) minute\(Int($0.rounded()) == 1 ? "" : "s")." } ?? never }
        func add(_ title: String, _ note: String, _ points: Int, _ outOf: Int) { g.add(title, note, points, outOf) }
        /// One decision that is better sooner. Left out when the case was over before it could matter.
        func one(_ title: String, _ m: Double?, _ did: String, _ never: String, _ full: Double, _ none: Double, _ outOf: Int) { if m != nil || minutes > full + 2 { add(title, said(m, did, never), g.fade(m, full, none, outOf), outOf) } }
        func asked(_ tags: [(String, String)], _ good: String, _ outOf: Int, by full: Double, _ none: Double) {
            let fair = tags.filter { s.used.contains($0.0) || minutes > full + 6 }; guard !fair.isEmpty else { return }
            let missed = fair.filter { !s.used.contains($0.0) }, late = fair.compactMap { t in when(t.0).map { (t.1, $0) } }.filter { $0.1 > full + 2 }.max { $0.1 < $1.1 }
            let share = fair.reduce(0.0) { $0 + min(max(1 - ((when($1.0) ?? 1e9) - full) / (none - full), 0), 1) } / Double(fair.count)
            add("Asking the right questions", (missed.isEmpty ? good : "You didn't \(missed.map(\.1).joined(separator: " or ")).") + (late.map { " It took \(Int($0.1.rounded())) minutes to \($0.0)." } ?? ""), Int((Double(outOf) * share).rounded()), outOf)
        }
        let launch = l.launched.map { ($0 - open) / 60 }, helo = l.helo.map { ($0 - open) / 60 }, aloft = handing(), lift = aloft == nil ? 0 : 8, sent = "launched 29500", never = "You never launched 29500."
        func aircraft(_ full: Double, _ none: Double, _ outOf: Int, _ why: String) { one("Calling for a helicopter", helo, "asked for a helicopter", "You never asked for a helicopter. \(why)", full, none, outOf - lift); if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) } }
        func plans(_ outOf: Int) { if l.plans.isEmpty { if minutes > 60, launch != nil, s.found == nil { add("Search plans", "You never sent a search plan.", 0, outOf) } } else { g.plans(outOf) } }
        switch kind {
        case .crossing:
            asked([("lcxSlow", "ask the ship to hold back"), ("lcxHorn", "ask for the danger signal"), ("lcxSee", "ask what they could see")], "You had the ship hold back, sound its signal and tell you what it saw.", 28, by: 2, 12)
            one("Getting the boat out", launch, sent, never, 2, 14, 24); one("Warning other vessels", ordered(.broadcast), "warned other vessels", "You didn't warn other vessels. More than one ship uses that channel.", 5, 20, 12); one("Ready for them ashore", ordered(.ambulances), "asked for medics", "Nobody asked for medics. Two days without sleep is an injury too.", 12, 40, 8)
            let gone = s.used.contains("letgone"), off = s.choice?.isTow != true && s.choice != nil
            add("What to do with them", s.choice == nil ? "You never got a crew alongside to choose." : gone ? "You let a crew with nobody fit to steer sail on, and they turned back into the channel." : s.used.contains("crewChose") ? "You didn't answer, so the crew had to choose." : off ? "Taking them off left a boat adrift beside a ship channel. A tow would have cleared it." : "The tow cleared the channel and got them to rest.", s.choice == nil || gone ? 0 : s.used.contains("crewChose") ? 6 : off ? 8 : 18, 18)
        case .squall:
            asked([("lcqPeople", "check who was aboard and get life jackets on"), ("lcqAnchor", "have them anchor"), ("lcqLight", "have them show a light")], "You got life jackets on, an anchor down and a light showing.", 30, by: 2, 14)
            one("Getting the boat out", launch, sent, never, 1.5, 15, 28); one("Help on the beach", ordered(.deputies), "asked for officers on the beach", "Nobody was sent to the beach in case the boat got there first.", 6, 35, 12); one("Asking everyone nearby", ordered(.broadcast), "sent a pan-pan", "You didn't tell other boats.", 5, 25, 8)
            if let c = s.choice, let seas = l.choseSeas, let at = l.chose {
                let bad = seas > 2.5 || SeaChart.now.toLand(state.truth.position) < 900 && !c.isTow, tow = c.isTow || s.parted != nil
                add("Tow, or take them off", tow ? bad ? "Six people in a small open boat is too many to tow through seas that high." : "The sea was low enough for a tow, and the boat came home too." : bad ? "Taking all six off was right with those seas and the beach so near." : "The sea was low enough for a tow. You left a boat adrift.", tow != bad ? 14 : 7, 14)
                let slow = max(0, (at - (s.found ?? at)) / 60); add("Deciding alongside", slow < 2 ? "Your crew had your answer at once." : "Your crew waited alongside for \(Int(slow.rounded())) minutes.", g.fade(slow, 1, 10, 6), 6)
            } else if launch != nil, state.outcome != .aground { add("Tow, or take them off", "The crew had to choose without you.", 4, 14) }
        case .rocks:
            asked([("lcrCount", "ask how many were on the boat"), ("lcrStay", "keep them on the rocks"), ("lcrHurt", "ask who was hurt")], "You learned how many were aboard, kept them together and knew who was hurt.", 30, by: 1.5, 12)
            one("Getting the boat out", launch, sent, never, 1.5, 12, 24); one("Checking the hull", ordered(.deputies), "had the overturned boat checked", "Nobody looked at the overturned boat. Someone could have been holding on to it.", 5, 25, 10)
            if bay.flag { one("Asking everyone nearby", ordered(.broadcast), "asked every boat nearby", "You didn't ask other boats to look for the one who was missing.", 5, 25, 10); aircraft(6, 30, 12, "One person was missing in a strong tide."); plans(18) }
            else if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
        case .cruise:
            asked([("lccPatient", "ask about the patient"), ("lccTurn", "have the ship turn back"), ("lccLee", "ask for a lee and a ladder")], "You learned how he was, brought the ship closer and had it ready for your crew.", 30, by: 3, 18)
            one("Asking the flight surgeon", ordered(.surgeon), "asked for the flight surgeon", "You never asked the flight surgeon how he should be moved.", 4, 20, 18)
            // The right way off depends on the sea at the ship's side.
            let rough = state.weather.seasFeet(open) >= Tuning.roughAlongside, right = rough ? helo : launch, way = rough ? "asked for a helicopter" : sent
            add("The right way to move him", said(right, way, rough ? "The seas were high for a boat, and you never asked for a helicopter." : "Your boat could have taken him in that sea, and it never went."), g.fade(right, 6, 30, 26), 26)
            if !rough, helo != nil, launch != nil { add("Only what was needed", "The sea was low enough for your boat alone. The aircraft may be needed somewhere else.", 3, 8) }
            if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
        case .truck:
            one("Getting the boat out", launch, sent, never, 1.5, 12, 24)
            asked([("lctSeen", "ask what the witness saw"), ("lctWhere", "get the exact place and time"), ("lctWear", "ask what he wore")], "You had the place, the time, the way he went and what he wore.", 24, by: 2, 14)
            one("Looking under the bridge", ordered(.deputies), "had the pilings checked", "Nobody looked along the pilings. A person in a strong tide grabs the first thing he meets.", 5, 25, 14)
            one("Checking the truck", ordered(.divers), "asked for divers", "You never asked for divers, so nobody could be sure that he got out.", 20, 80, 6); aircraft(5, 30, 14, "A person in the water is reason enough."); plans(14)
        case .lynnhaven:
            asked([("lcvPlan", "ask where he was going"), ("lcvWear", "ask what he wore"), ("lcvHabit", "ask if this was like him")], "You learned where he meant to go, what he wore and how unlike him this was.", 20, by: 3, 20)
            let calls = [(Order.county, "check the ramp"), (.phoneCompany, "trace the phone"), (.broadcast, "ask other vessels")].filter { !isOff($0.0) }.map { (ordered($0.0), $0.1) }, missed = calls.filter { $0.0 == nil }, fair = missed.isEmpty || minutes > 20 ? calls : calls.filter { $0.0 != nil }
            if !fair.isEmpty { add("Finding out more", missed.isEmpty ? "You checked the ramp, traced the phone and asked other vessels." : "You didn't \(missed.map(\.1).joined(separator: " or ")).", fair.reduce(0) { $0 + g.fade($1.0, 8, 50, 24) } / fair.count, 24) }
            if state.outcome == .safeAshore, bay.flag { add("Sending help", helo == nil ? "The ramp check settled it before an aircraft was needed." : "He was ashore all along. The ramp check would have shown it.", helo == nil ? 16 : 10, 16) }
            else { one("Getting the boat out", launch, sent, never, 25, 100, 14); aircraft(25, 100, 14, "Nine hours of drift is too much water for one boat."); plans(16) }
        case .offshore:
            asked([("lcfBeacon", "have them switch on the beacon"), ("lcfPeople", "ask how many were aboard"), ("lcfRaft", "tell them to stay with the raft")], "You used the last of the radio well: the beacon, the head count and the raft.", 24, by: 1.5, 8)
            one("Asking about the beacon", ordered(.beacon), "asked Sector for the beacon", "You never asked Sector for the beacon's position.", 4, 30, 14)
            one("Getting the boat out", launch, sent, never, 3, 20, 14); one("Asking for a cutter", ordered(.cutter), "asked for a cutter", "You never asked whether a cutter was at sea. One was closer than your boat.", 6, 40, 14); aircraft(4, 30, 14, "Twenty miles out, it is the fastest help.")
            one("Asking everyone nearby", ordered(.broadcast), "sent a mayday relay", "You didn't send a mayday relay.", 6, 30, 6); plans(8)
            if bay.onCutter, s.used.contains("lcfCutterDecided") { add("Passing them on", s.used.contains("lcfPass") ? "Your boat brought them in, and the cutter went back on patrol." : "The cutter had to leave its patrol to bring them in.", s.used.contains("lcfPass") ? 6 : 4, 6) }
        case .swimmers:
            asked([("lcsFloat", "have them throw something that floats"), ("lcsPoint", "keep someone pointing"), ("lcsCount", "ask how many were out there")], "You had a float thrown, someone pointing and a sure count.", 28, by: 1.5, 8)
            one("Help from the beach", ordered(.beachRescue), "asked for beach rescue", "You never asked for beach rescue. They were minutes away, and your boat was not.", 1.5, 12, 22)
            one("Getting the boat out", launch, sent, never, 2, 12, 18); aircraft(3, 20, 18, "At night, its heat camera finds people that a boat can't."); one("Asking everyone nearby", ordered(.broadcast) ?? ordered(.patrol), "asked other boats", "You didn't ask other boats.", 6, 25, 6); plans(10)
        default:
            asked([("lcgHurt", "ask about the crew and any leak"), ("lcgTanks", "have every tank measured"), ("lcgBottom", "ask about the bottom and their draft")], "You knew the crew was safe, the tanks were sound and what the ship was sitting on.", 26, by: 4, 25)
            one("Asking for tugs", ordered(.tugs), "asked for tugs", "You never asked for tugs.", 8, 60, 16)
            add("Waiting for the tide", s.used.contains("lcgNow") ? "You let the ship try too early. It only dug itself in and heated its engine." : s.used.contains("lcgWait") ? "You held the ship until high water, when it floats best." : "You didn't tell the ship to wait.", s.used.contains("lcgNow") ? 0 : s.used.contains("lcgWait") ? 14 : 5, 10 + 4)
            one("Knowing the tide", ordered(.tide), "asked when the tide would be high", "You never asked when the tide would be high.", 12, 90, 8); one("Your boat beside them", launch, sent, "You never sent 29500 to keep other boats clear.", 12, 80, 10)
            one("Looking for oil", helo, "asked for a helicopter to look for oil", "Nobody looked for oil from the air. A sheen is hard to see from the deck.", 25, 150, 8); one("Warning other vessels", ordered(.broadcast), "warned other vessels", "You didn't warn other vessels.", 8, 45, 8)
            if bay.afloat != nil { add("Once it was afloat", s.used.contains("lcgDrift") ? "You didn't answer, so Sector sent the ship to anchor." : s.used.contains("lcgSail") ? "A ship that has been aground must be inspected first. Sector had to turn it back." : "You sent it to anchor to be inspected.", s.used.contains("lcgDrift") || s.used.contains("lcgSail") ? 0 : 10, 10) }
        }
        if let x = l.suspended {
            let late = x.hoursInWater > x.windowHours, done = x.unseen < 0.25
            add("Knowing when to stop", "You stopped with \(Int(((1 - x.unseen) * 100).rounded()))% of the likely water searched." + (late && done ? "" : " There was still reason to keep looking."), late && done ? 10 : late || done ? 5 : 0, 10)
        } else if state.outcome == .relieved { add("Seeing it through", "Sector had to take the case over.", 0, 10) }
        g.idle(self, 10); g.sequence(self); if kind != .cruise, kind != .collier { g.informed(8) }; g.watch(12)
        return g.review()
    }

    // MARK: Words for the screens

    var bayLabel: (title: String, second: String) {
        let at = Clock.text(kayak.time)
        return switch state.kind! {
        case .crossing: ("WAYWARD TERN \(at)", story.found != nil ? "Boat alongside" : story.used.contains("letgo") ? "Sailing on" : "Last seen by the ship")
        case .squall: ("SMALL BOAT \(at)", story.found != nil ? "Boat alongside" : story.holds ? "At anchor" : "Six aboard, drifting")
        case .rocks: story.used.contains("offRocks") || story.known.count > 1 ? ("CAPSIZED \(at)", story.used.contains("offRocks") ? "Four people picked up" : "Four on the rocks, one missing") : ("SECOND ISLAND \(at)", "Four people on the rocks")
        case .cruise: ("OCEAN LARK \(at)", "Position from the ship")
        case .truck: story.isLocated ? ("DRIVER \(at)", "Holding on to a piling") : story.used.contains("lctWhere") ? ("TRUCK \(at)", "Went through the rail here") : ("TRUCK \(at)", "Rough position")
        case .lynnhaven: ("LYNNHAVEN INLET", "Left at \(at)")
        case .offshore: ("BLUE ERRAND \(at)", story.isLocated ? "Raft reported here" : "Last position given")
        case .swimmers: ("SWIMMER \(at)", story.known.count > 1 ? "Seen here" : "Rough position")
        default: ("IRON HARVEST \(at)", bay.afloat == nil ? "Aground" : "Afloat")
        }
    }
    /// The boat in trouble already has its name and place on the chart, so finding it adds no second label.
    public var isNamed: Bool { [.crossing, .squall, .cruise, .collier].contains(state.kind) }
    /// A ship sends out AIS, so the chart follows it while the case is open.
    /// SOURCE: 33 CFR 164.46, self-propelled commercial vessels of 65 feet or more.
    public var shipOnChart: Passing? {
        guard !isClosed else { return nil }
        let v = state.truth.position
        switch state.kind {
        case .cruise:
            let (way, knots) = cruiseCourse
            return Passing(id: -4, kind: .freighter, name: "OCEAN LARK", position: v, heading: way ?? 270, speedKnots: story.found == nil && state.handover == nil ? knots : 4, note: "")
        // GUESS: outward bound when it ran aground, bow to the southeast.
        case .collier: return Passing(id: -5, kind: .freighter, name: "IRON HARVEST", position: v, heading: 140, speedKnots: 0, note: "")
        default: return nil
        }
    }
    var baySceneName: String { switch state.kind! { case .crossing: "sailboat"; case .squall: "boat"; case .rocks: "island"; case .cruise, .collier: "ship"; case .truck: "bridge"; case .lynnhaven: "inlet"; case .offshore: "raft"; default: "swimmer" } }
    var bayCardWords: String {
        switch state.kind! {
        case .crossing: "48-foot sailboat, 4 aboard"
        case .squall: "18-foot open boat, 6 aboard"
        case .rocks: "17-foot boat, capsized"
        case .cruise: "Cruise ship, 965 feet"
        case .truck: "Delivery truck, through the rail"
        case .lynnhaven: "Red fishing kayak, overdue"
        case .offshore: "57-foot sport fisher, sinking"
        case .swimmers: "Swimmer carried out to sea"
        default: "Coal ship, 950 feet, 26 crew"
        }
    }
    var bayWhy: String {
        switch state.kind! {
        case .rocks: "The current runs hard beside the island. He has been drifting since the boat went over."
        case .truck: story.used.contains("lctWhere") ? "The tide carries him along or under the bridge, so the area moves with it." : "The place is only a guess until the police find the broken rail."
        case .lynnhaven: bay.kayak == nil ? "He has been drifting for hours, and the tide has turned at least once. Every answer you get shrinks this area." : "The empty kayak went farther with the wind than he did. This area works back from where it was found."
        case .offshore: "The raft rides high, so the wind moves it. The beacon's position is the best guide."
        default: "Keep it tight and quick. He has only been drifting for minutes."
        }
    }
    var bayEnds: (start: String, startNote: String, end: String) {
        let at = Clock.text(state.truth.separated)
        return switch state.kind! {
        case .crossing: ("FIRST SEEN", "Reported by the ship", "WAYWARD TERN")
        case .squall: ("ENGINE QUIT", "Began drifting here", "SMALL BOAT")
        case .rocks: ("CAPSIZED \(at)", "Beside Second Island", bay.flag ? "THE FIFTH PERSON" : "SECOND ISLAND")
        case .cruise: ("FIRST CALL", "The ship was here", "OCEAN LARK")
        case .truck: ("OFF THE BRIDGE \(at)", "Went in here", "DRIVER")
        case .lynnhaven: ("IN THE WATER \(at)", "Lost the kayak here", "KAYAKER")
        case .offshore: ("SANK \(at)", "Took to the raft here", "RAFT")
        case .swimmers: ("CARRIED OUT \(at)", "A rip current began here", "SWIMMER")
        default: ("AGROUND", "Here", "IRON HARVEST")
        }
    }
    var bayStory: String {
        let at = Clock.text(state.truth.separated)
        return switch state.kind! {
        case .crossing: "What happened: their self-steering failed, and after two days without sleep nobody could hold a course."
        case .squall: "The red line is how the boat drifted."
        case .rocks: bay.flag ? "What happened: five people were on the boat. The tide took one of them. The red line is his drift." : "What happened: four people were on the boat, and all four reached the rocks."
        case .cruise: "What happened: a passenger had a heart attack a few miles out."
        case .truck: bay.flag ? "What happened: the driver got out and held on to a piling under the bridge." : "What happened: the driver got out of the cab at \(at). The red line is his drift."
        case .lynnhaven: bay.flag ? "He was up the creek with a flat phone the whole time." : "What happened: he went into the water at \(at). The red line is his drift."
        case .offshore: "The red line is how the raft drifted."
        case .swimmers: "What happened: a rip current carried them out at \(at). The red line is the swimmer's drift."
        default: "What happened: the ship touched a sandbank at low water, and floated free near the top of the tide."
        }
    }
    var bayVessel: String? { switch state.kind { case .crossing: "WAYWARD TERN"; case .squall: "THE SMALL BOAT"; case .cruise: "OCEAN LARK"; case .offshore: "BLUE ERRAND"; case .collier: "IRON HARVEST"; case .rocks: "THE CAPSIZED BOAT"; default: nil } }
    func bayVesselFate(_ o: Outcome) -> String {
        switch state.kind! {
        case .cruise: "Carried on with its voyage."
        case .offshore: "Went down. Sector has the position of the wreck."
        case .collier: o == .towedIn ? "At anchor, waiting for its inspection." : "Still aground when another station took over."
        case .rocks: "Left on the rocks. Getting it off is up to the owner."
        default: o == .towedIn ? "Towed in to \(story.choice?.landing.name ?? "the station")." : o == .takenOff ? "Left adrift with nobody aboard. Sector is warning other boats." : o == .aground ? "Aground in the surf. Getting it off is up to the owner." : "Passed to another station."
        }
    }

    /// What a sound watchstander orders first, for the computer player.
    var bayFirst: [Order] {
        let t = state.clock - state.opened
        switch state.kind! {
        case .crossing: return [.launch, .broadcast, .ambulances]
        case .squall: return [.launch, .deputies, .broadcast]
        case .rocks: return [.launch, .deputies] + (story.used.contains("missing") ? [.broadcast, .helicopter, .harborOne, .patrol] : [])
        case .cruise: return state.weather.seasFeet(state.clock) < Tuning.roughAlongside ? [.surgeon, .launch] : [.surgeon] + (t > 60 ? [.helicopter] : [])
        case .truck: return [.launch, .deputies, .broadcast, .helicopter, .harborOne, .patrol, .divers]
        case .lynnhaven: return [.county, .phoneCompany, .broadcast] + (t > 20 * 60 ? [.launch, .helicopter] : [])
        case .offshore: return [.beacon, .launch, .helicopter, .cutter, .broadcast]
        case .swimmers: return [.beachRescue, .launch, .helicopter, .harborOne, .patrol, .broadcast]
        default: return [.tugs, .tide, .launch, .broadcast, .helicopter]
        }
    }
}
