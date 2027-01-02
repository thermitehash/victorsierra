import Foundation

extension Outcome {
    /// How a case ended, in a sentence, for the log and the record.
    public func ending(_ kind: CaseKind?) -> String {
        if let k = kind, k.isBay { return bayEnding(k) }
        switch (self, kind ?? .kayak) {
        case (.foundWell, .tug): return "The sick crewman is at the hospital, and the doctors expect him to recover."
        case (.foundPoor, .tug): return "The sick crewman reached the hospital alive, in serious condition."
        case (.foundDeceased, .tug): return "The sick crewman did not survive."
        case (.allFound, .pier): return "Everyone from the charter boat was found alive."
        case (.someLost, .pier): return "Most of the people from the charter boat are safe. The deckhand did not survive."
        case (.suspended, .pier): return "The search was suspended. Not everyone from the charter boat was found."
        case (.foundWell, .floatie): return "Both children are with the medics, cold and scared, and will be fine."
        case (.foundPoor, .floatie): return "Both children are with the medics, alive and on the way to the hospital."
        case (.foundDeceased, .floatie): return "Both children were recovered and did not survive."
        case (.safeAshore, .floatie): return "Both children made it ashore and are safe."
        case (.suspended, .floatie): return "The search was suspended. The children were not found."
        case (.allFound, .fire): return "Everyone got off the burning boat alive."
        case (.someLost, .fire): return "Everyone was picked up, but not all of them survived."
        case (.neverLaunched, .hoax): return "Nobody was ever in trouble. The call came from a radio inside the lighthouse."
        case (.takenOff, .hoax), (.allFound, .hoax): return "The call was real. Both people were found alive, holding on to a swamped boat."
        case (.someLost, .hoax): return "The call was real. Both people were found, and they did not survive."
        case (.aground, .hoax): return "The call was real. The swamped boat drifted ashore with both people alive."
        case (.suspended, .hoax): return "The search was suspended. No boat was found."
        case (.towedIn, .overdue): return "The Windrose was towed in. Both people are safe and very tired."
        case (.towedIn, _): return "The boat was towed in. Everyone aboard is safe, and so is the boat."
        case (.takenOff, _): return "Everyone was taken off and is safe. The boat was left behind."
        case (.aground, .overdue): return "The sailboat drifted onto the beach before anyone reached it. Both people got ashore."
        case (.aground, _): return "The boat went aground in the surf before help reached it. Everyone got ashore, some of them hurt."
        case (.allFound, .ice): return "Everyone is off the ice and being checked by the medics."
        case (.allFound, _): return "Everyone from the boat was found alive."
        case (.someLost, .ice): return "The ice broke up before everyone could be brought off. Not all of them survived."
        case (.someLost, _): return "The people in the raft are safe. The person who missed it did not survive."
        case (.relieved, _): return "Sector sent another station to finish the case."
        case (.foundWell, let k): return "The \(k.person) is with the medics, conscious and being treated for hypothermia."
        case (.foundPoor, let k): return "The \(k.person) is with the medics, alive and on the way to the hospital."
        case (.foundDeceased, let k): return "The \(k.person) was recovered and did not survive."
        case (.safeAshore, .overdue): return "The sailboat was safe in another harbor all along."
        case (.safeAshore, let k): return "The \(k.person) made it ashore and is safe."
        case (.neverLaunched, _): return "Nobody was ever in the water. The kayak blew off a beach."
        case (.suspended, .sinking): return "The search was suspended. Not everyone from the boat was found."
        case (.suspended, .overdue): return "The search was suspended. The sailboat was not found."
        case (.suspended, let k): return "The search was suspended. The \(k.person) was not found."
        }
    }
    /// The same in a few words, for the list of past cases.
    public func short(_ kind: CaseKind?) -> String {
        switch self {
        case .foundWell: "Found, conscious"
        case .foundPoor: "Found, in serious condition"
        case .foundDeceased: "Did not survive"
        case .safeAshore: kind == .overdue ? "Safe in harbor" : "Safe ashore"
        case .neverLaunched: "Nobody in the water"
        case .suspended: "Search suspended"
        case .towedIn: "Towed in, all safe"
        case .takenOff: "Taken off, all safe"
        case .aground: "Went aground"
        case .allFound: "All found alive"
        case .someLost: "Not everyone survived"
        case .relieved: "Passed to another station"
        }
    }
}
extension CaseKind { var person: String { isBay ? bayPerson : self == .kayak ? "paddler" : self == .breakwater ? "swimmer" : self == .floatie ? "children" : self == .overboard ? "crewman" : "person" } }

extension Game {
    /// The grade for the newer kinds of case. Like the kayak's, it looks only at what was decided and when, never at who lived.
    func storyReview() -> Review? {
        if isBay { return bayReview() }
        guard isClosed, let end = state.closed, let kind = state.kind else { return nil }
        let l = state.log, open = state.opened, s = story, minutes = (end - open) / 60
        var g = Grading(self)
        func fade(_ m: Double?, _ full: Double, _ none: Double, _ out: Int) -> Int { g.fade(m, full, none, out) }
        func after(_ t: Double?) -> Double? { t.map { ($0 - open) / 60 } }
        func when(_ tag: String) -> Double? { g.after(tag, s.used.contains(tag)) }
        func said(_ m: Double?, _ what: String, _ never: String) -> String { m.map { $0 < 1 ? "You \(what) right away." : "You \(what) after \(Int($0.rounded())) minute\(Int($0.rounded()) == 1 ? "" : "s")." } ?? never }
        func add(_ title: String, _ note: String, _ points: Int, _ outOf: Int) { g.add(title, note, points, outOf) }
        /// Each question counts, and sooner is better. One there was no time for is left out.
        func asked(_ tags: [(String, String)], _ title: String, _ good: String, _ outOf: Int, by full: Double, _ none: Double) {
            let fair = tags.filter { (s.used.contains($0.0) || minutes > full + 6) && !sheet.isOff(tag: $0.0) }; guard !fair.isEmpty else { return }
            let missed = fair.filter { !s.used.contains($0.0) }, late = fair.compactMap { t in when(t.0).map { (t.1, $0) } }.filter { $0.1 > full + 2 }.max { $0.1 < $1.1 }
            let share = fair.reduce(0.0) { $0 + min(max(1 - ((when($1.0) ?? 1e9) - full) / (none - full), 0), 1) } / Double(fair.count)
            add(title, (missed.isEmpty ? good : "You didn't \(missed.map(\.1).joined(separator: " or ")).") + (late.map { " It took \(Int($0.1.rounded())) minutes to \($0.0)." } ?? ""), Int((Double(outOf) * share).rounded()), outOf)
        }
        let launch = after(l.launched), helo = after(l.helo)
        // What was decided once the aircraft had someone. It takes its points from another part.
        let aloft = handing(), lift = aloft == nil ? 0 : 8
        func plans(_ outOf: Int, needed: Bool) { if l.plans.isEmpty { if needed { add("Search plans", "You never sent a search plan.", 0, outOf) } } else { g.plans(outOf) } }
        func ending(_ outOf: Int) {
            if let x = l.suspended, kind == .hoax {
                // SOURCE: check sheet K-5, D2: ask to stop only once what you know points to a false call. A quarter of these are real. GUESS.
                let checked = ["hxReplay", "hxCounty", "hxLight", "broadcast"].filter { s.used.contains($0) }.count, looked = x.unseen < 0.35
                add("Knowing when to stop", "You stopped with \(Int(((1 - x.unseen) * 100).rounded()))% of the likely water searched and \(checked) of 4 checks made." + (looked && checked == 4 ? "" : " You couldn't yet know that nobody was there."), looked && checked == 4 ? outOf : looked || checked == 4 ? outOf / 2 : 0, outOf)
            } else if let x = l.suspended {
                // An overdue or sinking case has more than the water temperature to go by, so what counts most is how much was searched.
                // Whoever has drifted ashore can't be found by searching the water, so in the newer cases only what is left afloat counts.
                // From a ship, the water searched is far too wide to clear: half a day, four searches and a third of it is thorough. GUESS.
                let left = kind.isNewer ? x.unseen * (1 - (x.ashore ?? 0)) : x.unseen, far = kind == .overboard
                let late = kind == .overdue || (far ? x.time - state.opened > 11 * 3600 && l.plans.count >= 4 : x.hoursInWater > x.windowHours), done = left < (far ? 0.65 : 0.25)
                add("Knowing when to stop", "You stopped with \(Int(((1 - x.unseen) * 100).rounded()))% of the likely water searched\(kind.isNewer && (x.ashore ?? 0) > 0.3 ? ", and most likely they had drifted ashore by then" : "")." + (late && done ? "" : " There was still reason to keep looking."), late && done ? outOf : late || done ? outOf / 2 : 0, outOf)
            } else if state.outcome == .relieved { add("Seeing it through", "Sector had to take the case over.", 0, outOf) }
            g.idle(self, 10); g.sequence(self); g.informed(8); g.watch(12)
        }
        let two = [s.used.contains("airboat"), s.used.contains("iceTeam")]
        switch kind {
        case .kayak: return nil
        case .tug:
            let m = more, flew = s.assets.contains { $0.kind == .helicopter }, called = flew ? g.after("order helicopter", true) : nil
            asked([("tgPatient", "ask how the patient was"), ("tgAid", "ask who could look after him")] + (m.grave ? [("tgDeck", "have the deck cleared")] : []), "Finding out more", m.grave ? "You learned how he was and had the deck cleared." : "You learned how he was and who was looking after him.", 18, by: 9, 40)
            add("Knowing before going", s.used.contains("surgeon") ? "You had the flight surgeon decide whether a hoist was worth the risk." : "You never asked for the flight surgeon. A hoist can hurt a sick person, so a doctor decides.", fade(when("surgeon"), 4, 30, 16), 16)
            if m.grave { add("Calling for a helicopter", flew ? said(called, "asked for the aircraft", "") : "It was his heart, and no aircraft was ever sent.", flew ? fade(called, 14, 60, 18 - lift) : 0, 18 - lift) }
            let turned = when("tgWind"), home = when("tgIn")
            if m.grave { add("Sending the right help", m.wasTurned ? "The aircraft had to wait while the tug turned into the wind. Tell the tug before it arrives." : flew ? "The tug was steady, with the wind on her port bow, when the aircraft came." : home != nil ? "You brought the tug in. For his heart, that took too long." : "You never told the tug what to do.", m.wasTurned ? 5 : flew ? 14 : home != nil ? 6 : 0, 14) }
            else { add("Sending the right help", home != nil ? said(home, "sent the tug to Ludington", "") : turned != nil ? "You had the tug slow down for a hoist that was never needed." : "You never told the tug where to go.", home == nil ? 0 : fade(home, 14, 50, 20), 20)
                add("Ready for them ashore", s.staged != nil ? "An ambulance was waiting when the tug came in." : "Nobody had asked for an ambulance to meet the tug.", s.staged == nil ? 0 : 12, 12) }
            if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }; ending(8)
        case .pier:
            asked([("prCount", "ask how many were aboard"), ("prHold", "tell them to stay together"), ("prSee", "ask what they could see or hear")], "Finding out more", "You got what you needed before the phone died.", 14, by: 2, 9)
            add("Getting the boat out", said(launch, "launched 29500", "You never launched 29500."), fade(launch, 1, 10, 20), 20)
            let foot = g.after("order deputies", s.deputiesAt != nil), relay = [when("broadcast"), g.after("order patrol", state.patrol != nil), g.after("order harborOne", state.harborOne != nil)].compactMap { $0 }.min()
            add("Help close by", (foot != nil && relay != nil ? "You sent deputies along the breakwater and called the boats nearby." : foot != nil ? "You sent deputies, but never called the boats nearby." : relay != nil ? "You called the boats nearby, but sent nobody out along the breakwater to listen." : "You didn't ask for the help nearby."), fade(foot, 4, 25, 8) + fade(relay, 4, 25, 8), 16)
            let m = more, checked = s.used.contains("prCount") || s.used.contains("prNames") || state.messages.contains { $0.line == "prManifest" }
            if s.raftFound != nil, m.trap || checked || s.used.contains("crewCounted") {
                add("Deciding alongside", m.trap ? "You took a number that nobody had checked, and brought them in with one person still in the water. Count by name, crew included." : s.used.contains("crewCounted") ? "You didn't answer, so the crew counted again on its own and found one missing." : "You made sure of the count before anyone went home.", m.trap ? 0 : s.used.contains("crewCounted") ? 5 : 18, 18)
            }
            plans(14, needed: minutes > 40 && launch != nil); ending(10)
        case .floatie:
            asked([("flPoint", "have someone keep pointing"), ("flLast", "ask where they were"), ("flLook", "ask what they were wearing")], "Finding out more", "You had someone keep them in sight, and learned where they were and what they had on.", 16, by: 2, 12)
            add("Getting the boat out", said(launch, "launched 29500", "You never launched 29500."), fade(launch, 1, 12, 20), 20)
            add("Calling for a helicopter", said(helo, "asked for a helicopter", "You never asked for a helicopter. A raft moves fast in the wind, and an aircraft sees much farther."), fade(helo, 4, 30, 16 - lift), 16 - lift); if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
            let high = when("lookout"), boats = [Order.patrol, .harborOne].compactMap { g.after("order " + $0.rawValue, ($0 == .patrol ? state.patrol : state.harborOne) != nil) }.min() ?? when("broadcast")
            add("Help close by", high != nil && boats != nil ? "You had rangers watch from high ground and asked other boats." : high != nil ? "You had rangers watch from high ground, but asked no other boats." : boats != nil ? "You asked other boats, but nobody watched from high ground. From up there a raft shows for miles." : "You didn't ask for the help nearby.", fade(high, 4, 25, 8) + fade(boats, 4, 25, 8), 16)
            plans(18, needed: minutes > 40 && launch != nil); ending(10)
        case .fire:
            let m = more
            asked([("frVests", "get life jackets on"), ("frWhere", "ask where the fire was")], "Finding out more", "You had life jackets on them, and knew whether the fire was spreading.", 18, by: 1.5, 8)
            let off = s.used.contains("frOff") && !m.wasForced, stay = s.used.contains("frStay")
            add("Keeping them together", m.spreads ? (off ? "You had them leave together, upwind, before the fire reached them." : stay ? "The fire was spreading, and you had them stay. They had to jump." : "Nobody told them what to do, and the fire drove them off the boat.") : stay ? "The fire was held below, so staying at the bow was the safest place." : off ? "They went into cold water, though the fire was held below. Ask where it is first." : "Nobody told them where on the boat was safest.", m.spreads ? (off ? 16 : stay ? 5 : 0) : stay ? 16 : off ? 8 : 5, 16)
            add("Asking everyone nearby", s.used.contains("broadcast") ? said(when("broadcast"), "sent a mayday relay", "") + " Another boat is often the closest help." : "You didn't send a mayday relay. Another boat is often the closest help.", fade(when("broadcast"), 2, 12, 16), 16)
            add("Getting the boat out", said(launch, "launched 29500", "You never launched 29500."), fade(launch, 2, 14, 16), 16)
            add("Help close by", s.used.contains("fireBoat") ? "You asked Harbor One to bring its pump." : "You didn't ask Harbor One, which carries a pump.", fade(when("fireBoat"), 4, 20, 6), 6)
            add("Ready for them ashore", (s.staged != nil ? "Ambulances were called for everyone." : "Nobody had asked for ambulances.") + (s.found == nil ? "" : m.knowsSmoke ? " You asked who had breathed smoke." : " You didn't ask who had breathed smoke. It can hurt people hours later."), (s.staged != nil ? 6 : 0) + (m.knowsSmoke ? 8 : 0), 14)
            // Only once there was a boat left to think about, and time to do it. Which job 29500 was given isn't graded: each of them helps.
            if let w = m.wreck, w.ending != nil {
                let asked = s.used.contains("towboat") || s.used.contains("sheriffTow") || w.sunk != nil && w.taken == nil
                add("The boat they left", (w.sunk != nil && w.taken == nil ? "It burned down and sank." : asked ? "You asked for a tow." : "Nobody was asked to tow it.") + (w.warned != nil ? " You had other boats warned about it." : " You didn't have other boats warned about it. A wreck or a drifting hull is hard to see at night."), (asked ? 4 : 0) + (w.warned != nil ? 4 : 0), 8)
            }
            ending(6)
        case .hoax:
            asked([("hxReplay", "have the call played back"), ("hxCounty", "ask about overdue boats"), ("broadcast", "ask other vessels"), ("hxLight", "have the lighthouse checked")], "Finding out more", "You had the call played back, checked the ramps and the lighthouse, and asked other vessels.", 28, by: 6, 50)
            add("Getting the boat out", launch == nil ? "You never sent a boat. A strange mayday can still be real." : said(launch, "launched 29500", "") + " A strange mayday can still be real, so going was right.", fade(launch, 5, 40, 20), 20)
            add("Using the last of the radio", s.used.contains("hxAsk") || s.used.contains("hxCount") ? "You called back, in case they could still hear you." : "You never called them back.", (s.used.contains("hxAsk") ? 4 : 0) + (s.used.contains("hxCount") ? 4 : 0), 8)
            if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
            if state.outcome == .neverLaunched { add("Knowing when to stop", "You closed it only when you knew where the call had come from.", 16, 16) }
            plans(12, needed: launch != nil && minutes > 60); ending(16)
        case .overboard:
            asked([("obLast", "ask when they were last seen"), ("obTrack", "ask for the ship's track"), ("obWear", "ask what they were wearing")], "Finding out more", "You learned when they were last seen, where the ship had been, and what they had on.", 20, by: 4, 25)
            let back = s.used.contains("shipChose") ? nil : when("retrace")
            add("Help close by", back != nil ? said(back, "turned the ship back along its track", "") : s.used.contains("shipChose") ? "The ship turned back on its own, after waiting for word from you." : "You never sent the ship back along its track.", fade(back, 4, 24, 14), 14)
            add("Getting the boat out", said(launch, "launched 29500", "You never launched 29500."), fade(launch, 3, 25, 14), 14)
            add("Calling for a helicopter", said(helo, "asked for a helicopter", "You never asked for a helicopter. Nothing else can cover a line that long."), fade(helo, 5, 40, 18 - lift), 18 - lift); if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
            add("Asking everyone nearby", s.used.contains("broadcast") ? said(when("broadcast"), "asked every vessel nearby to look", "") : "You didn't ask other vessels to look.", fade(when("broadcast"), 6, 40, 6), 6)
            plans(18, needed: launch != nil && s.found == nil); ending(10)
        case .disabled:
            asked([("dzPeople", "check who was aboard and get life jackets on"), ("dzAnchor", "ask about an anchor"), ("dzCalls", "set up regular calls")], "Finding out more", "You learned who was aboard, held them in place if you could, and kept in touch.", 28, by: 6, 30)
            // SOURCE: SAR Addendum 4.1.5.3: with nobody in distress, ask for commercial or other help first, wait about ten minutes, and send
            // the station's own boat when nobody can come within about an hour, or sooner if it may get worse.
            let wanted = ["tug", "towboat", "sheriffTow"].filter { s.used.contains($0) }.count
            add("Asking for a tow", wanted == 0 ? "Nobody was hurt, so another boat could have been asked first." : "You asked \(wanted == 1 ? "for a tow" : "\(wanted) different ways for a tow") before relying only on your own crew.", wanted == 0 ? 0 : wanted == 1 ? 9 : 14, 14)
            let room = (s.stormAt - open) / 60, helped = s.used.contains("commercial"), dueInTime = l.towDue.map { $0 < s.stormAt - 40 * 60 } ?? false
            if helped && launch == nil { add("Sending the right help", dueInTime ? "The tow was due well before the storm, so your crew could stay ready for something worse." : "The tow was due close to the storm. It worked, but your own boat should have been on the way too.", dueInTime ? 30 : 14, 30) }
            else { add("Sending the right help", said(launch, "launched 29500", "You never sent 29500.") + " The storm came \(Int(room)) minutes after the first call.", dueInTime ? max(24, fade(launch, 20, room, 30)) : fade(launch, 12, max(room - 45, 35), 30), 30) }
            if let c = l.chose, let wind = l.choseWind, let seas = l.choseSeas {
                // An hour ahead is about how long the tow takes.
                let bad = wind > Tuning.stormKnots || seas > 5, tow = s.choice?.isTow == true || s.parted != nil
                add("Tow, or take them off", tow ? (bad ? "The storm was too close for a slow tow." : "There was time for a tow, and the boat came home too.") : (bad ? "With the storm that close, taking them off was right." : "There was still time to tow them. A boat left adrift is a danger to others."), tow != bad ? 14 : tow ? 3 : 8, 14)
                let slow = max(0, (c - (s.found ?? c)) / 60)
                add("Deciding alongside", slow < 2 ? "Your crew had your answer at once." : "Your crew stood alongside \(Int(slow.rounded())) minutes before you chose. The weather was closing in the whole time.", fade(slow, 1, 12, 6), 6)
            } else if !helped { add("Tow, or take them off", s.used.contains("crewChose") ? "You didn't answer, so the crew had to choose." : "You never got a crew alongside to choose.", 0, 20) }
            ending(8)
        case .breakwater:
            asked([("bwCaller0", "question the caller at the light"), ("bwCaller1", "question the caller on the beach")], "Sorting out the callers", "You asked both callers what they could see now, not what they thought they saw.", 18, by: 1.5, 8)
            add("Something that floats", s.used.contains("bwRing") ? "You had them throw something that floats and stay out of the water." + ((when("bwRing") ?? 0) > 2.5 ? " It took \(Int(when("bwRing")!.rounded())) minutes. Make it the first thing you say." : "") : "Nobody was told to throw something that floats. It buys more time than anything else.", fade(when("bwRing"), 1.5, 8, 16), 16)
            add("Getting the boat out", said(launch, "launched 29500", "You never launched 29500."), fade(launch, 0.7, 8, 24 - lift), 24 - lift)
            let foot = s.deputiesAt == nil ? nil : g.after("order deputies", true), afloat = [Order.patrol, .harborOne].compactMap { g.after("order " + $0.rawValue, ($0 == .patrol ? state.patrol : state.harborOne) != nil) }.min()
            add("Help close by", (foot != nil && afloat != nil ? "You sent deputies on foot and asked another boat." : foot ?? afloat != nil ? "You asked for some of the help nearby. Deputies on foot and the other boats can be there as soon as your own." : "You didn't ask for the help nearby.") + (max(foot ?? 0, afloat ?? 0) > 5 ? " It took \(Int(max(foot ?? 0, afloat ?? 0).rounded())) minutes to ask." : ""), fade(foot, 2.5, 14, 10) + fade(afloat, 2.5, 14, 10), 20)
            if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }; plans(18, needed: minutes > 40 && launch != nil); ending(10)
        case .sinking:
            // The radio only lasts for a few answers. Which came first is judged with the order of the rest.
            let got = ["skPosition", "skPeople", "skRaft"].filter { s.used.contains($0) }.count
            add("Using the last of the radio", got == 0 ? "You didn't ask anything while the radio still worked." : (s.used.contains("skPosition") ? "You got their position while the radio still worked." : "You never got their position. It matters most.") + " You got \(got) answer\(got == 1 ? "" : "s").", (s.used.contains("skPosition") ? 14 : 0) + min(got, 3) * 4, 26)
            add("Getting the boat out", said(launch, "launched 29500", "You never launched 29500."), fade(launch, 1.5, 12, 20), 20)
            add("Calling for a helicopter", said(helo, "asked for a helicopter", "You never asked for a helicopter. People in the water is reason enough."), fade(helo, 2.5, 25, 16 - lift), 16 - lift); if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
            add("Asking everyone nearby", s.used.contains("broadcast") ? "You sent a mayday relay to every boat in the area\((when("broadcast") ?? 0) > 5 ? " after \(Int(when("broadcast")!.rounded())) minutes" : "")." : "You didn't send a mayday relay.", fade(when("broadcast"), 4, 25, 8), 8)
            plans(22, needed: s.raftFound == nil || s.found == nil); ending(8)
        case .overdue:
            asked([("odOffice", "confirm when they left"), ("odHarbors", "have the harbors checked"), ("odPhone", "ask about the phone"), ("broadcast", "ask other vessels")], "Finding out more", "You confirmed when they left, checked the harbors, traced the phone and asked other vessels.", 30, by: 12, 70)
            let early = s.used.contains("blind"), sure = s.knowsDeparture
            add("Knowing before going", early ? "29500 left before anyone had confirmed the Windrose ever sailed." : sure ? "You confirmed they had left before sending anyone." : "Nobody confirmed that they had left.", early ? 4 : sure ? 12 : 0, 12)
            if s.harbor == nil { add("Bringing them home", sailScore.text, sailScore.points, 12) }
            if s.harbor != nil { add("Sending help", launch == nil && helo == nil ? "You found them with telephone calls alone." : "They were safe in harbor. The calls would have shown it.", launch == nil ? 18 : 12, 18) }
            else { let m = [helo, launch].compactMap { $0 }.min(); add("Sending help", said(m, "sent help", "You never sent anyone to look."), fade(m, 18, 90, 18), 18) }
            plans(18, needed: l.launched != nil && s.found == nil && !s.isLocated); ending(10)
        case .ice:
            // SOURCE: SAR Addendum 4.9: a helicopter is the primary resource for people on drifting ice. Ask when in doubt.
            add("Calling for a helicopter", said(helo, "asked for a helicopter", "You never asked for a helicopter. For people on drifting ice, it comes first."), fade(helo, 2, 25, 34 - lift), 34 - lift); if let aloft { add(aloft.title, aloft.note, aloft.points, aloft.outOf) }
            add("Keeping them together", s.used.contains("iceAdvice") ? (s.used.contains("swam") ? "Your advice came after one of them had already tried to jump." : "You told them to stay together and away from the edge.") : "Nobody told them to stay together and out of the water.", min(fade(when("iceAdvice"), 3, 20, 18), s.used.contains("swam") ? 8 : 18), 18)
            let other = two.filter { $0 }.count
            add("Help from the shore", other == 2 ? "You sent your ice team and asked for the airboat while they were still close." : other == 1 ? "You used one of the two crews that can work from the beach." : "You didn't use the crews that can work from the beach.", fade(when("airboat"), 5, 30, 10) + fade(when("iceTeam"), 5, 30, 10), 20)
            asked([("icePeople", "ask how they were"), ("icePhone", "get a fresh position")], "Finding out more", "You kept track of how they were and where the ice had gone.", 14, by: 8, 35)
            add("Ready for them ashore", s.staged != nil ? "Ambulances were waiting at the beach." + ((g.after("order ambulances", true) ?? 0) > 15 ? " Ask as soon as the aircraft is on its way." : "") : "Nobody asked for ambulances to be waiting.", s.staged == nil ? 0 : fade(g.after("order ambulances", true), 12, 60, 14), 14)
        default: return nil
        }
        if kind == .ice { g.idle(self, 10); g.sequence(self); g.informed(8); g.watch(12) }
        return g.review()
    }
}
