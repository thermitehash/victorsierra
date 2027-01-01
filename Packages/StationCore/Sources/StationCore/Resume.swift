import Foundation

/// A search the crew broke off before it was done. Heather: "When boat finds something it cancels current search plan. If ordered to resume search
/// should pickup where it left off or option for new plan."
/// SOURCE: the Auxiliary's SAR guide 070-11, page 15: before leaving the pattern to look at something, mark the position and the progress in the
/// pattern, and afterwards go back to that position and carry on. IAMSAR Manual volume II, 5.9.1 and 5.9.2: a pattern can be left with a part to be
/// done later, and the longer that takes, the less its datum still holds.
struct Halted: Codable, Equatable {
    /// `offset` is where the boat left the pattern, in the water, which drifts along with it.
    let plan: SearchPlan, leg: Int, offset: Vec, time: Double
}

extension Game {
    /// Keeps the place in the pattern while the boat runs it, as a crew does on its plotter.
    func markProgress() {
        guard let p = state.plan, state.boat.resuming != true, state.boat.leg > 0, state.boat.leg < p.path.count else { return }
        switch state.boat.phase {
        case .searching: state.boat.halted = Halted(plan: p, leg: state.boat.leg, offset: state.boat.position - frame(p, state.clock), time: state.clock)
        case .investigating: if let o = state.boat.leftOff, let h = state.boat.halted, h.plan == p { state.boat.halted = Halted(plan: p, leg: state.boat.leg, offset: o, time: h.time) }
        default: break
        }
    }
    /// True when the crew can go back to a search it left.
    public var canResume: Bool { isBoatFree && state.plan == nil && state.boat.halted != nil && state.handover == nil && isLooking && available(.search).allowed }
    private var isBoatFree: Bool { [.standingBy, .preparing].contains(state.boat.phase) }
    /// "leg 3 of 9", when they left it, and how far the best estimate has moved from the middle of that search since.
    public var leftSearch: (leg: Int, legs: Int, time: Double, moved: Double?)? {
        state.boat.halted.map { h in (h.leg, h.plan.path.count - 1, h.time, datum.map { $0.distance(to: frame(h.plan, state.clock)) }) }
    }
    /// The rest of that search over the ground, from the place where they left it, if the boat set off now.
    private func rest(_ h: Halted) -> (points: [Vec], start: Double, end: Double) {
        let seas = state.weather.seasFeet(state.clock), from = state.boat.isOut ? state.boat.position : Place.dock, back = frame(h.plan, state.clock) + h.offset
        let wait = state.boat.phase == .preparing ? max(0, state.boat.until - state.clock) : 0
        let start = state.clock + wait + Router.time(from: from, Router.route(from: from, to: back) ?? [back], speed: transitKnots(seasFeet: seas) * Unit.knot)
        let r = run(h.plan, from: h.offset, leg: h.leg, at: start).points, first = frame(h.plan, start) + h.offset
        return ([first] + r, start, start + Router.time(from: first, r, speed: searchKnots(seasFeet: seas) * Unit.knot))
    }
    /// Why the crew would rather not go back to it. The same limits as for a new plan.
    private func resumeObjection(_ h: Halted) -> String? {
        let r = rest(h), c = SeaChart.now
        for (a, b) in zip(r.points, r.points.dropFirst()) where !c.isClear(from: a, to: b) { return "That search has drifted into shallow water. Send a new plan." }
        if r.end - state.clock + timeHome(from: r.points.last!) + 20 * 60 > crewHoursLeft * 3600 { return "Too long for this crew. Send a shorter plan." }
        let seas = state.weather.seasFeet(state.clock), search = r.end - r.start
        let need = ((r.start - state.clock + timeHome(from: r.points.last!)) * Tuning.gallonsPerHour(transitKnots(seasFeet: seas)) + search * Tuning.gallonsPerHour(searchKnots(seasFeet: seas))) / 3600
        return need > Tuning.fuelGallons * (1 - Tuning.fuelReserve) - burned ? "Not enough fuel for the rest of it. Send a shorter plan." : nil
    }
    func resumeAvailable() -> (allowed: Bool, note: String) {
        guard canResume, let h = state.boat.halted else { return (false, "There is no search to go back to.") }
        if let no = resumeObjection(h) { return (false, no) }
        return (true, "Back to leg \(h.leg) of \(h.plan.path.count - 1), where they left it at \(Clock.text(h.time)).")
    }
    /// Back to the place where they left the pattern, and on from there.
    func resumeSearch(tell: Bool = true) {
        guard resumeAvailable().allowed, let h = state.boat.halted else { return }
        if tell { say("resumeTell") }
        takeBack { $0.replies.contains { ["resume", "resumeNew"].contains($0.tag) } }
        state.plan = h.plan; state.boat.resuming = true; later("resumeRoger", in: answerTime())
        if state.boat.phase != .preparing { headForSearch() }
    }
    /// The boat is back on its pattern.
    func backOnPattern() {
        guard let h = state.boat.halted else { return }
        state.boat.resuming = nil; state.boat.phase = .searching; state.boat.leg = h.leg; state.track.append([state.boat.position])
        state.nextFalseSighting = state.clock - log(max(state.random.unit(), 1e-9)) / Tuning.falseSightingsPerHour * 3600
        say("resumed")
    }
    /// The two ways on after a find, when there is a search to go back to. `with` is said of the people aboard.
    func resumeReplies(_ with: String = "") -> [Reply] {
        guard resumeAvailable().allowed else { return [] }
        return [Reply(label: with + "Resume the search where they left it", line: "resumeTell", effect: .story, tag: "resume"), Reply(label: with + "New search plan to follow", line: "standBy", effect: .story, tag: "resumeNew")]
    }
    /// Asks which of the two it is, unless something else is being asked about the same call.
    func askResume(_ call: Int) {
        let r = resumeReplies(); guard !r.isEmpty, state.prompt?.messageID != call else { return }
        ask(call, r)
    }
}
