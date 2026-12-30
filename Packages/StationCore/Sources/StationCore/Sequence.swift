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
        let best = ["bwRing", "dzPeople", "dzAnchor", "dzCalls", "skPosition", "skPeople", "skRaft", "iceAdvice"] + Self.bayBest
        guard let r = state.prompt?.replies else { return 0 }
        return best.lazy.compactMap { t in r.firstIndex { $0.tag == t } }.first ?? 0
    }
}
