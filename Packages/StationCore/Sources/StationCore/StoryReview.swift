import Foundation

extension Outcome {
    /// How a case ended, in a sentence, for the log and the record.
    public func ending(_ kind: CaseKind?) -> String {
        if let k = kind, k.isBay { return bayEnding(k) }
        switch (self, kind ?? .kayak) {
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
extension CaseKind { var person: String { isBay ? bayPerson : self == .kayak ? "paddler" : self == .breakwater ? "swimmer" : "person" } }

extension Game {
    /// The grade for the newer kinds of case. Like the kayak's, it looks only at what was decided and when, never at who lived.
    func storyReview() -> Review? {
        if isBay { return bayReview() }
        guard isClosed, let end = state.closed, let kind = state.kind else { return nil }
        let l = state.log, open = state.opened, s = story, minutes = (end - open) / 60
        var g = Grading(state)
        func fade(_ m: Double?, _ full: Double, _ none: Double, _ out: Int) -> Int { g.fade(m, full, none, out) }
        func after(_ t: Double?) -> Double? { t.map { ($0 - open) / 60 } }
        func when(_ tag: String) -> Double? { g.after(tag, s.used.contains(tag)) }
        func said(_ m: Double?, _ what: String, _ never: String) -> String { m.map { $0 < 1 ? "You \(what) right away." : "You \(what) after \(Int($0.rounded())) minute\(Int($0.rounded()) == 1 ? "" : "s")." } ?? never }
        func add(_ title: String, _ note: String, _ points: Int, _ outOf: Int) { g.add(title, note, points, outOf) }
        /// Each question counts, and sooner is better. One there was no time for is left out.
        func asked(_ tags: [(String, String)], _ title: String, _ good: String, _ outOf: Int, by full: Double, _ none: Double) {
            let fair = tags.filter { s.used.contains($0.0) || minutes > full + 6 }; guard !fair.isEmpty else { return }
            let missed = fair.filter { !s.used.contains($0.0) }, late = fair.compactMap { t in when(t.0).map { (t.1, $0) } }.filter { $0.1 > full + 2 }.max { $0.1 < $1.1 }
            let share = fair.reduce(0.0) { $0 + min(max(1 - ((when($1.0) ?? 1e9) - full) / (none - full), 0), 1) } / Double(fair.count)
            add(title, (missed.isEmpty ? good : "You didn't \(missed.map(\.1).joined(separator: " or ")).") + (late.map { " It took \(Int($0.1.rounded())) minutes to \($0.0)." } ?? ""), Int((Double(outOf) * share).rounded()), outOf)
        }
        let launch = after(l.launched), helo = after(l.helo)
        // What was decided once the aircraft had someone. It takes its points from another part.
        let aloft = handing(), lift = aloft == nil ? 0 : 8
        func plans(_ outOf: Int, needed: Bool) { if l.plans.isEmpty { if needed { add("Search plans", "You never sent a search plan.", 0, outOf) } } else { g.plans(outOf) } }
        func ending(_ outOf: Int) {
            if let x = l.suspended {
                // An overdue or sinking case has more than the water temperature to go by, so what counts most is how much was searched.
                let late = kind == .overdue || x.hoursInWater > x.windowHours, done = x.unseen < 0.25
                add("Knowing when to stop", "You stopped with \(Int(((1 - x.unseen) * 100).rounded()))% of the likely water searched." + (late && done ? "" : " There was still reason to keep looking."), late && done ? outOf : late || done ? outOf / 2 : 0, outOf)
            } else if state.outcome == .relieved { add("Seeing it through", "Sector had to take the case over.", 0, outOf) }
            g.idle(self, 10); g.sequence(self); g.informed(8); g.watch(12)
        }
        let two = [s.used.contains("airboat"), s.used.contains("iceTeam")]
        switch kind {
        case .kayak: return nil
        case .disabled:
            asked([("dzPeople", "check who was aboard and get life jackets on"), ("dzAnchor", "ask about an anchor"), ("dzCalls", "set up regular calls"), ("forecast", "ask for the forecast")], "Finding out more", "You learned who was aboard, held them in place if you could, and knew when the weather would turn.", 28, by: 6, 30)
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
