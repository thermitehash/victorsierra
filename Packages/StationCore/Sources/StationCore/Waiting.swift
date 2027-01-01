import Foundation

// Crews that stand idle, and who lets the aircraft go. Heather, December 30, on the overdue sailboat: "helicopter clears itself once boat
// found. Should be cleared by station. Time left idle should count against player score."

extension Story {
    /// The aircraft has nothing left to do and has asked to be let go.
    struct Release: Codable, Equatable {
        var asked: Double?, freed: Double?
        /// It waits on the ground at the airport, where its fuel is no hurry.
        var isDown: Bool?
    }
}

extension Game {
    private var helo: Int? { story.assets.lastIndex { $0.kind == .helicopter } }

    // MARK: Letting the aircraft go

    /// SOURCES: a unit on a case keeps in touch "until released from the case" (Boat Crew Seamanship Manual M16114.5C, on-scene
    /// organization); all units call the on-scene coordinator before they leave (SAR Addendum M16130.2D, C.2.2). Sector is the one that
    /// releases it. The station passing that on is a simplification.
    func standBy(_ a: inout Asset, down: Bool = false) {
        a.phase = .waiting; a.speedKnots = 0; a.plan = nil; a.sighted = nil
        story.release = .init(asked: state.clock, isDown: down ? true : nil)
        askRelease(say("heloClear"))
    }
    private func askRelease(_ id: Int) { ask(id, [Reply(label: "Release them to Traverse City", line: "tellRelease", effect: .story, tag: "airRelease")]); holdOpen(id) }
    /// One tick of waiting for the word. It leaves by itself only when it is out of fuel, and says so.
    func moveWaiting(_ a: inout Asset) {
        guard var r = story.release else { return }
        let t = state.clock
        a.speedKnots = 0
        if let f = r.freed { if t > f + 40 { leave(&a) }; return }
        func done() { takeBack { $0.replies.contains { $0.tag == "airRelease" } } }
        if r.isDown == nil, t > heloLeaves(a) { done(); r.freed = t; story.release = r; say("heloBingo"); a.phase = .leaving; return }
        // Something new to look for keeps it on the case.
        if r.isDown == nil, isLooking, !lookedFor.isEmpty, heloCanSearch { done(); story.release = nil; a.phase = .searching; return }
        // A handover wipes the screen clean, so the question comes back.
        if let id = state.messages.last(where: { $0.speaker == .helo })?.id, !state.isAskedAnywhere("airRelease") { askRelease(id) }
    }
    private func leave(_ a: inout Asset) { say("heloFreed"); a.phase = .leaving; a.sighted = nil; a.plan = nil }
    /// Nothing on the case needs it any more, wherever it is.
    var canRelease: Bool {
        guard !isClosed, let s = state.flight, s.lift == nil, s.release?.freed == nil, let a = s.assets.last(where: { $0.kind == .helicopter }) else { return false }
        return a.phase == .waiting || !isLooking && ([.coming, .searching].contains(a.phase) || sailIsDone)
    }
    /// Overhead the sailboat with someone alongside it.
    var sailIsDone: Bool { state.flight?.sail?.freed != nil && state.flight?.sail?.cleared == nil && state.flight?.assets.contains { $0.kind == .helicopter && $0.phase == .working && $0.sighted == .sailboat } == true }
    func release() {
        guard canRelease else { return }
        takeBack { $0.replies.contains { ["airRelease", "wrRelease"].contains($0.tag) } }
        say("tellRelease")
        if sailIsDone { story.sail!.cleared = true }
        story.release = .init(asked: story.release?.asked ?? story.sail?.freed, freed: state.clock, isDown: story.release?.isDown); later("airFreed", in: answerTime())
    }
    func released() { if let i = helo, story.release?.freed != nil, story.assets[i].phase != .leaving { var a = story.assets[i]; leave(&a); story.assets[i] = a } }
    /// The case is over, so the station lets it go with its last calls.
    func releaseAtTheEnd() {
        guard let a = state.flight?.assets.last(where: { $0.kind == .helicopter }), [.coming, .searching, .working, .waiting].contains(a.phase) else { return }
        if story.release?.freed == nil { say("tellRelease") }; say("heloFreed")
    }

    // MARK: Time left idle

    /// GUESS. Two minutes to think is never held against anyone.
    static let thinking = 120.0
    /// Who is waiting for the player at this moment, and could be given something to do. Waiting that the game forces, such as fuel or the
    /// first launch (which has its own part), never counts.
    private var leftWaiting: [String] {
        var all: [String] = []
        let b = state.boat
        // Standing by a burned boat or a tug is an order, and so is one that waits for the radio.
        let isAtWork = wreck != nil || state.kind == .tug || airHasThem || heldOrders.contains { $0.to == .rescue29 }
        if b.phase == .standingBy && b.route.isEmpty && state.handover == nil && !isAtWork && (isLooking || state.story == nil) && (available(.search).allowed || available(.recall).allowed)
            || b.phase == .moored && state.log.launched != nil && isLooking && available(.launch).allowed && !(story.used.contains("relieved") && neighbors.contains(where: \.isFree)) { all.append("boat") }
        if story.release.map({ $0.asked != nil && $0.freed == nil }) ?? sailIsDone { all.append("aircraft") }
        // Questions with a choice are judged by "On the radio". This is for an order that somebody is standing there waiting for.
        if let p = state.prompt, pressing != nil, !isDecision(p), !p.replies.contains(where: { ["airRelease", "wrRelease"].contains($0.tag) }) { all.append("answer") }
        return all
    }
    func noteIdle(_ dt: Double) {
        let now = leftWaiting, t = state.clock
        var since = state.log.idleSince ?? [:], sum = state.log.idleBy ?? [:]
        since = since.filter { now.contains($0.key) }
        for k in now { if let s = since[k] { if t - s > Self.thinking { sum[k, default: 0] += dt } } else { since[k] = t } }
        state.log.idleSince = since; state.log.idleBy = sum
    }
}

extension GameState {
    func isAskedAnywhere(_ tag: String) -> Bool { (([prompt].compactMap { $0 }) + (waiting ?? [])).contains { $0.replies.contains { $0.tag == tag } } }
}

extension Grading {
    /// Nobody should stand by without orders. The times are GUESSES, on top of the two minutes for thinking.
    mutating func idle(_ g: Game, _ outOf: Int) {
        // A case begun in an older build counted only the boat.
        guard let by = log.idleBy else {
            if log.launched != nil { add("Keeping the search moving", log.idle < 300 ? "The boat was rarely left waiting." : "The boat waited \(Int(log.idle / 60)) minutes for orders. Have the next plan ready before it finishes.", fade(log.idle / 60, 3, 35, outOf), outOf) }
            return
        }
        guard log.launched != nil || g.state.flight?.assets.contains(where: { $0.kind == .helicopter }) == true || by.values.reduce(0, +) > 0 else { return }
        let all = by.values.reduce(0, +) / 60
        func m(_ k: String) -> String? { by[k].flatMap { $0 >= 60 ? "\(Int(($0 / 60).rounded())) minute\(Int(($0 / 60).rounded()) == 1 ? "" : "s")" : nil } }
        var note: [String] = []
        if let x = m("boat") { note.append("29500 waited \(x) for orders. Have the next plan ready before it finishes.") }
        if let x = m("aircraft") { note.append("Rescue 6033 waited \(x) to be released. Someone else may need it.") }
        if let x = m("answer") { note.append("A call waited \(x) for you.") }
        add("Nobody left waiting", note.isEmpty ? "No crew was left without orders." : note.joined(separator: " "), fade(all, 0.5, 25, outOf), outOf)
    }
}
