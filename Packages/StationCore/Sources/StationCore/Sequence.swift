import Foundation

/// What should come before what. Heather, December 30: "Order of decisions should also play into score."
///
/// Only orders that matter are judged, and only between two things the player did both of: a thing never done already costs its own part.
/// Two decisions within a few seconds count as together, so a call that came in between is never held against anyone.
/// SOURCE for each is beside it. "Check sheet" is the Initial SAR Check Sheet, COMDTINST M16130.2F appendix G, whose numbered order is
/// position, persons on board, nature of distress, description, life jackets, then sending help and the broadcast. "K-" sheets are the
/// First District's check sheets for each kind of case, whose steps are numbered too.
struct Before { let first: Double?, then: Double?, why: String }

extension Game {
    /// GUESS. Long enough to finish one tap and make the next.
    static let together = 20.0

    var sequence: [Before] {
        let l = state.log, w = l.when ?? [:]
        func at(_ tag: String) -> Double? { w[tag] }
        func order(_ o: Order) -> Double? { w["order " + o.rawValue] }
        func soonest(_ t: Double?...) -> Double? { t.compactMap { $0 }.min() }
        let launch = l.launched, plan = l.plans.first?.time
        if isBay { return baySequence }
        switch state.kind ?? .kayak {
        case .kayak: return [
            // K-11, person in the water: B3 "Dispatch quickest" comes before B5 "Alert local authorities".
            Before(first: launch, then: order(.county), why: "Send the boat before you call County. An empty kayak may mean someone in the water, and the crew needs time to get under way."),
            Before(first: launch, then: l.helo, why: "Send your own boat before you ask for an aircraft. It is the quickest help there is."),
            // K-11 C1: the plan comes after the questions on the sheet are answered.
            Before(first: l.kayakChecked, then: plan, why: "Ask the finders to look the kayak over before you plan the search. What they see can change where to look.")]
        case .disabled: return [
            // Check sheet 2 and 5, and K-6: B1 life jackets, B4 other help, B6 the station's own boat, B7 the anchor, B9 the schedule of calls.
            Before(first: at("dzPeople"), then: soonest(at("dzAnchor"), at("dzCalls")), why: "Find out who is aboard and get life jackets on before anything else. If it gets worse, you may not get another chance."),
            Before(first: at("dzAnchor"), then: at("dzCalls"), why: "Ask about the anchor before you set a schedule of calls. It stops the drift."),
            // SAR Addendum M16130.2D, 4.1.5.3. With the storm less than two hours off, sending the boat first is just as right. GUESS for the two hours.
            Before(first: soonest(at("tug"), at("towboat"), at("sheriffTow")), then: story.stormAt - state.opened < 7200 ? nil : launch, why: "Ask for a tow before you send your own crew. Nobody was in danger yet, and that keeps your boat ready for something worse.")]
        case .breakwater: return [
            // SOURCE: National Fire Chiefs Council, water survival guidance for callers: talk, reach, throw, and never go in. That it comes before the questions is a GUESS.
            Before(first: at("bwRing"), then: at("bwCaller0").flatMap { a in at("bwCaller1").map { max(a, $0) } }, why: "Have someone throw a float before you go on to question the second caller. It buys more time than any answer."),
            // K-11 B3 before B5 and C3.
            Before(first: launch, then: soonest(order(.deputies), l.helo), why: "Send your own boat before you call for deputies or an aircraft. It is the quickest help there is.")]
        case .sinking: return [
            // Check sheet 1, 2 and 5.
            Before(first: at("skPosition"), then: soonest(at("skPeople"), at("skRaft")), why: "Get the position first. The radio could go at any moment, and without a position nobody can find them."),
            Before(first: at("skPeople"), then: at("skRaft"), why: "Ask how many are aboard and get life jackets on before you ask about the raft."),
            // Check sheet 1 before 6.
            Before(first: at("skPosition"), then: at("broadcast"), why: "Get their position before you send the mayday relay, so other boats know where to go.")]
        case .overdue: return [
            // K-9 question 1, "confirm departure and non-arrival", and B4 before C1.
            Before(first: at("odOffice"), then: soonest(at("odPhone"), order(.launch), order(.helicopter)), why: "Confirm that they left, and when, before anything else. Every other answer depends on it."),
            Before(first: at("odHarbors"), then: soonest(order(.launch), order(.helicopter)), why: "Have the harbors checked before you send anyone out. Most overdue boats are tied up somewhere safe.")]
        case .tug: return [
            // K-7, medical evacuation: the patient's condition is the first thing on the sheet.
            Before(first: at("tgPatient"), then: soonest(at("tgDeck"), at("tgAid")), why: "Ask how the patient is before anything else. Every other choice depends on it."),
            // K-7 B4 "Brief flight surgeon" before C5 "Direct vessel toward rendezvous point".
            Before(first: at("surgeon"), then: at("tgWind"), why: "Ask for the flight surgeon before you stop the tug for a hoist. The doctor may not want one.")]
        case .pier: return [
            // K-14, collision: who is missing is asked first, and B4 "Dispatch" comes before B5 "local authorities".
            Before(first: at("prCount"), then: at("prSee"), why: "Ask how many were aboard first. The phone could go at any moment, and that number tells you when you are done."),
            Before(first: launch, then: soonest(order(.deputies), at("prManifest")), why: "Send your own boat before you call anyone else. It is minutes away.")]
        case .floatie: return [
            // GUESS for the order of the questions. Keeping a pointer on the person is step one of every man overboard drill (Boat Crew Seamanship Manual M16114.5C).
            Before(first: at("flPoint"), then: at("flLook"), why: "Have someone keep pointing at them before you ask what they look like. Once they are out of sight, nobody can point."),
            Before(first: launch, then: soonest(at("lookout"), l.helo), why: "Send your own boat before you call for a lookout or an aircraft. It is the quickest help there is.")]
        case .fire: return [
            // K-8, fire: B1 "Have persons don PFDs" comes before everything else done, B3 the broadcast included.
            Before(first: at("frVests"), then: soonest(at("frWhere"), at("frOff"), at("frStay"), at("broadcast")), why: "Get life jackets on first. They may have to jump at any moment."),
            Before(first: at("broadcast"), then: at("fireBoat"), why: "Send the mayday relay before you call one boat by name. Someone you don't know about may be much closer.")]
        case .hoax: return [
            // K-5, uncorrelated mayday: B2 "Immediately review recordings", B7 the broadcast, B9 "Alert local authorities".
            Before(first: at("hxReplay"), then: soonest(at("hxCounty"), at("hxLight")), why: "Have the call played back before you send County anywhere. It takes a minute, and it may hold a name or a sound you missed.")]
        case .overboard: return [
            // K-11: "Require reporting source to remain on scene", and the questions before the plan.
            Before(first: at("retrace"), then: at("broadcast"), why: "Turn the ship back before you call other vessels. It is already there, and it knows its own track."),
            Before(first: at("obLast"), then: plan, why: "Ask when they were last seen before you plan a search. Without it, the line to search is far too long.")]
        case .ice: return [
            // SAR Addendum M16130.2D, 4.9: the aircraft is the primary resource for people on drifting ice.
            Before(first: l.helo, then: soonest(at("airboat"), at("iceTeam"), order(.ambulances)), why: "Ask for the helicopter before the crews on the beach. It is the only one that can reach them wherever the ice goes."),
            // GUESS, after check sheet 5: what keeps them alive comes before questions.
            Before(first: at("iceAdvice"), then: soonest(at("icePeople"), at("icePhone")), why: "Tell them to stay together and away from the edge before you ask them anything.")]
        default: return []
        }
    }
    /// The part of the grade for it, or nil when the case never put two of them side by side, or was saved before times were kept.
    func inOrder(_ outOf: Int = 12) -> (note: String, points: Int, outOf: Int)? {
        guard state.log.when != nil else { return nil }
        let judged = sequence.filter { $0.first != nil && $0.then != nil }; guard !judged.isEmpty else { return nil }
        let wrong = judged.filter { $0.first! > $0.then! + Self.together }
        return (wrong.isEmpty ? "You did the most important things first." : wrong.map(\.why).joined(separator: " "), Int((Double(outOf) * Double(judged.count - wrong.count) / Double(judged.count)).rounded()), outOf)
    }
    /// What a sound watchstander would answer: the most pressing question that is still open, or the first reply.
    public var soundReply: Int {
        let best = ["bwRing", "dzPeople", "dzAnchor", "dzCalls", "skPosition", "skPeople", "skRaft", "iceAdvice", "tgPatient", "prCount", "prHold", "flPoint", "frVests", "frWhere", isNewer && state.messages.contains { $0.line == "frWhereOk" } ? "frStay" : "frOff", "obLast", "obTrack", "prNames", "frAskSmoke", isNewer && more.advice == false ? "tgIn" : "tgWind"] + Self.bayBest
        guard let r = state.prompt?.replies else { return 0 }
        return best.lazy.compactMap { t in r.firstIndex { $0.tag == t } }.first ?? 0
    }
}
