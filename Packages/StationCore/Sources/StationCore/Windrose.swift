import Foundation

// The overdue sailboat once the aircraft has found it. In build 10 the aircraft lowered a radio and flew home, and nobody could use it.
// Now the player talks to the people aboard, decides whether the aircraft hoists them, waits overhead or is released, and sends 29500 or
// a tow. SOURCES: a unit on a case keeps in touch "until released from the case" (Boat Crew Seamanship Manual M16114.5C, on-scene
// organization); all units call the on-scene coordinator before leaving the scene (SAR Addendum M16130.2D, C.2.2); aircraft may be asked
// to deliver a radio (same, 5.6.4). No source found says that an aircraft always stays until a boat arrives: it depends on fuel, on how
// the people are and on the next call. That the station passes on Sector's release is a simplification.

extension Story {
    struct Sail: Codable, Equatable {
        /// When the radio reached them, when the pilot asked what to do, what was chosen and when, and when it was let go.
        var radio: Double?, asked: Double?, choice: String?, chosen: Double?, freed: Double?, told = false
        /// The station let it go once someone was alongside.
        var cleared: Bool?
    }
}

extension Game {
    /// Someone is still being looked for. Once everybody is in hand there is no likely area left to draw.
    public var isLooking: Bool {
        guard !isClosed else { return false }
        guard let s = state.story else { return state.handover == nil && !state.isRescued && state.wing?.found == nil }
        switch state.kind {
        case .sinking: return s.found == nil || s.raftFound == nil
        // A count that nobody has questioned looks complete.
        case .pier: return s.raftFound == nil || s.found == nil && s.more?.countKnown == true
        case .tug: return false
        default: return s.found == nil && state.handover == nil && !state.isRescued
        }
    }
    /// The sailboat has the aircraft's radio.
    var hasSailRadio: Bool { state.kind == .overdue && state.story?.sail?.radio != nil && state.story?.found == nil }
    /// One of them was hit when the mast came down. The player learns it only by asking.
    private var isHurt: Bool { r("mast").chance(0.4) }                                // GUESS
    /// A boat or a tow is on its way to them, or getting ready.
    private var boatIsComing: Bool { state.boat.phase == .preparing || state.boat.isOut && state.boat.phase != .returning || story.assets.contains { [.tug, .towboat].contains($0.kind) && [.getting, .coming, .working].contains($0.phase) } }

    var sailQuestions: [(String, String, String)] { [("wrPeople", "Ask how the people are", "askWrPeople"), ("wrBoat", "Ask about damage and water aboard", "askWrBoat"), ("wrPosition", "Ask for a fresh position", "askWrPosition")] }

    func sailEvent(_ tag: String) {
        guard !isClosed, story.found == nil else { return }
        let t = state.clock
        switch tag {
        case "wrHail": story.sail!.radio = t; offerSail(say("wrHail"))
        case "wrBack": offerSail(say("wrBack"))
        case "wrPeople": offerSail(say(isHurt ? "wrPeopleHurt" : "wrPeople"))
        case "wrBoat": offerSail(say("wrBoat"))
        case "wrPosition": relocate(); offerSail(say("wrPosition", place(state.truth.position)))
        case "wrCheck":
            // They call in while they wait, so the station keeps their place.
            relocate(); say(boatIsComing ? "wrCheck" : "wrAlone", place(state.truth.position)); later("wrCheck", in: 30 * 60)
        case "divert":
            guard state.boat.phase == .standingBy, !state.boat.route.isEmpty else { return }
            let eta = Router.time(from: state.boat.position, state.boat.route, speed: transitKnots(seasFeet: state.weather.seasFeet(t)) * Unit.knot)
            if eta < Tuning.nearlyThere { say("divertNear") } else { say("divert", ["time": Clock.text(t + eta)]) }
        case "wrHeloRoger": say(story.sail?.choice == "hoist" ? "heloHoistRoger" : "heloHoldRoger")
        case "wrFreed": say("heloFreed")
        default: break
        }
    }
    private func relocate() { story.known.append(.init(position: state.truth.position, radius: 60, time: state.clock)); rebuildBelief() }

    /// The aircraft over the sailboat.
    func moveOverSail(_ a: inout Asset) {
        let t = state.clock
        a.position = place(of: .sailboat); a.speedKnots = 0
        var s = story.sail ?? .init()
        defer { story.sail = s }
        // While it is overhead the place is known.
        if t - (story.known.last?.time ?? 0) >= 300, story.found == nil { relocate() }
        guard t >= a.until else { return }
        if s.radio == nil { s.radio = t; later("wrHail", in: 5); later("wrCheck", in: 30 * 60); a.until = t + 90; return }
        func go() { takeBack { $0.replies.contains { $0.tag?.hasPrefix("wrH") == true || $0.tag == "wrRelease" } }; a.phase = .leaving; a.sighted = nil }
        if s.choice == "hoist" {
            a.sighted = nil; story.found = t; let n = story.people
            say("heloHasAll", ["count": String(n)]); a.phase = .searching; takeUp(n, isHurt ? 1 : 0)
            for i in story.assets.indices where [.tug, .towboat].contains(story.assets[i].kind) && story.assets[i].phase == .getting { story.assets[i].phase = .gone }
            finish(.takenOff); return
        }
        if s.choice == "release" { s.freed = t; go(); return }
        if s.cleared != nil { if let f = story.release?.freed, t > f + 40 { released(); a = story.assets.last { $0.kind == .helicopter }! }; return }
        if t > heloLeaves(a) { s.freed = t; say(story.found == nil ? "heloSailFuel" : "heloBingo"); go(); return }
        if story.found != nil {
            // Someone is alongside. It asks, and stays until the station lets it go.
            if s.freed == nil { s.freed = t; s.asked = t; askSail(say("heloSailDone"), done: true) }
            else if !state.isAskedAnywhere("wrRelease"), let id = state.messages.last(where: { $0.speaker == .helo })?.id { askSail(id, done: true) }
            return
        }
        if s.asked == nil { s.asked = t; askSail(say("heloSailAsk", ["eta": Self.longEta(heloLeaves(a) - t)])) }
        else if s.choice == nil, t > s.asked! + 8 * 60 { s.choice = "hold"; s.chosen = t; say("heloStays") }
    }
    private func askSail(_ id: Int, done: Bool = false) {
        var r = [Reply(label: "Release them to Traverse City", line: "tellRelease", effect: .story, tag: "wrRelease")]
        if !done {
            let n = story.people
            r = [Reply(label: "Wait overhead until a boat is there", line: "tellHold", effect: .story, tag: "wrHold"), Reply(label: "Hoist them, about \(Int(Tuning.hoistMinutes * Double(n))) min", line: "tellHoist", effect: .story, tag: "wrHoist")] + r
        }
        ask(id, r); holdOpen(id)
    }
    func sailReply(_ tag: String) {
        guard let i = story.assets.lastIndex(where: { $0.kind == .helicopter && $0.phase == .working && $0.sighted == .sailboat }) else { return }
        let t = state.clock, word = tag.dropFirst(2).lowercased()
        story.sail?.choice = word; if story.sail?.chosen == nil { story.sail?.chosen = t }
        switch word {
        case "hoist": story.assets[i].until = t + Tuning.hoistMinutes * Double(story.people) * 60; later("wrHeloRoger", in: answerTime())
        case "release": story.assets[i].until = t + 30; later("wrFreed", in: answerTime())
        default: later("wrHeloRoger", in: answerTime())
        }
    }
    /// The player can change their mind while it is overhead.
    var sailHoldIsOpen: Bool { story.sail?.choice == "hold" && story.found == nil && story.assets.contains { $0.kind == .helicopter && $0.phase == .working && $0.sighted == .sailboat } }
    func reopenSail() { askSail(state.messages.last { $0.speaker == .helo }?.id ?? 0) }

    /// How they were brought home, for the review.
    var sailScore: (text: String, points: Int) {
        guard story.harbor == nil else { return ("They were tied up in another harbor, so nobody had to be brought in.", 12) }
        guard let since = story.sail?.radio else { return story.used.contains("planeFound") && story.found != nil ? ("Rescue 2017 found them and circled until help was there.", 12) : story.used.contains("neighborTow") ? ("The boat you asked Sector for found them and took them in tow.", 12) : story.found != nil ? ("29500 found them itself and was there to help at once.", 12) : ("They were never reached.", 0) }
        let l = state.log, sent = [l.launched.map { max($0, since) }, l.towDue.map { _ in story.sail?.chosen ?? since }, story.sail?.choice == "hoist" ? story.sail?.chosen : nil].compactMap { $0 }.min()
        let wait = sent.map { max(0, $0 - since) / 60 }, asked = story.used.contains("wrPeople")
        var p = wait.map { Int((6 * max(0, 1 - max(0, $0 - 10) / 40)).rounded()) } ?? 0, text = wait.map { $0 < 1 ? "Help was already on the way when they were found." : "Help was on the way \(Int($0.rounded())) minutes after they had a radio." } ?? "Nobody was sent to bring them in."
        if asked { p += 2 } else { text += " You didn't ask how they were." }
        if isHurt { if story.sail?.choice == "hoist" { p += 4; text += " One of them was hurt, and the hoist saved hours." } else { p += 1; text += " One of them was hurt. The aircraft was overhead and could have saved hours." } }
        else { p += story.sail?.choice == "hoist" ? 2 : 4; text += story.sail?.choice == "hoist" ? " Neither was hurt, so a tow would have saved the boat too." : "" }
        // SOURCE: SAR Unit Operations, COMDTINST 16101.13, 2.4.1 and 5.3.1: a unit in contact stays until relieved, and marks the spot.
        if story.sail?.choice == "release" { p -= 4; text += " You released the aircraft before anyone was alongside. It normally stays until it is relieved." }
        return (text, min(12, max(0, p)))
    }
}

extension Game {
    /// Whether anyone has confirmed that the overdue boat left.
    public var knowsTheySailed: Bool { state.story?.knowsDeparture == true }
}
