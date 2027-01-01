import Foundation

// Who the station is talking to. In build 10 any new call replaced the question on the screen, so a passing ship could end a talk with
// the kayaker. Now a new call waits its turn, and the talk goes on.

/// Someone the station has asked something, who is about to answer.
struct Talk: Codable, Equatable { var with: String, until: Double }

extension Game {
    /// The people in trouble and the ones who called for them are one conversation. County putting a caller through belongs to it too.
    func party(_ s: Speaker) -> String {
        switch s {
        case .caller, .witness0, .witness1, .family, .iceCaller, .skipper, .sinking, .tugMaster, .passenger, .parent, .burning, .unknown, .mate, .pilot, .boater, .bridgePolice, .cruiseShip, .sportFisher, .coalShip: "caller"
        case .county: state.phone?.mode == .offered || state.phone?.mode == .relayed ? "caller" : "county"
        default: s.rawValue
        }
    }
    private func party(_ p: Prompt) -> String { party(state.messages[p.messageID].speaker) }
    /// Who has the station's ear when no question is showing.
    private var engaged: String? { phoneInUse ? "caller" : state.talk.flatMap { $0.until > state.clock ? $0.with : nil } }
    /// Only a pilot over someone in the water may break in. The talk it interrupts comes back by itself.
    private func isUrgent(_ r: [Reply]) -> Bool { r.contains { $0.tag == "swimIn" } }

    func ask(_ message: Int, _ replies: [Reply]) {
        var r = replies
        if state.clean[message] != nil { r.append(Reply(label: "Say again", line: state.messages[message].speaker == .caller ? "phAgain" : "sayAgain", effect: .sayAgain)) }
        let p = Prompt(messageID: message, replies: r, expires: state.clock + 6 * 60), mine = party(p)
        if let now = state.prompt.map(party) ?? engaged, now != mine {
            guard isUrgent(replies) else { state.waiting = (state.waiting ?? []).filter { $0.messageID != message && party($0) != mine } + [p]; return }
            if let old = state.prompt { state.waiting = [old] + (state.waiting ?? []) }
        }
        state.waiting = state.waiting?.filter { party($0) != mine }
        state.prompt = p
    }
    /// Never lets this question time out.
    func holdOpen(_ message: Int) {
        if state.prompt?.messageID == message { state.prompt!.expires = .greatestFiniteMagnitude }
        if let i = state.waiting?.firstIndex(where: { $0.messageID == message }) { state.waiting![i].expires = .greatestFiniteMagnitude }
    }
    /// Whether a question is on the screen or waiting to be.
    func isAsked(_ message: Int) -> Bool { state.prompt?.messageID == message || state.waiting?.contains { $0.messageID == message } == true }
    /// Takes back questions that events have settled.
    func takeBack(from who: Speaker...) {
        let all = Set(who.map(party)); takeBack { all.contains(self.party($0)) }
    }
    func takeBack(where done: (Prompt) -> Bool) {
        if let p = state.prompt, done(p) { state.prompt = nil }
        state.waiting = state.waiting?.filter { !done($0) }
    }
    /// The station has asked this side something, and stays with them until they answer.
    func stayWith(_ p: Prompt) { state.talk = Talk(with: party(p), until: state.clock + 25) }
    /// Brings up the next question once the one before it is over.
    func nextCall() {
        if let p = state.prompt, state.clock >= p.expires { if isDecision(p) { noteWait(p) }; let phone = party(p) == "caller"; state.prompt = nil; if phone, phoneInUse { dropCall() } }
        signOff()
        guard state.prompt == nil, let w = state.waiting, !w.isEmpty else { return }
        // A plain "roger" isn't worth coming back to after a few minutes.
        let live = w.filter { $0.expires > state.clock + 3 * 60 || !$0.replies.allSatisfy { [.none, .sayAgain].contains($0.effect) } }
        let who = engaged; state.waiting = live
        guard let i = live.firstIndex(where: { who == nil || party($0) == who }) else { return }
        var p = state.waiting!.remove(at: i); p.expires = max(p.expires, state.clock + 6 * 60); state.prompt = p
        signOff()
    }

    // MARK: Signing off

    /// With only a thank you, a roger or a goodbye left to say, there is nothing to choose, so the station says it by itself (Heather:
    /// "Calls that just have a thank you option left should auto select that and end game wide"). A call that came through broken can
    /// still be asked for again, so that one is left to the player.
    func isClosing(_ p: Prompt) -> Bool { p.replies.count == 1 && [.none, .hangUp].contains(p.replies[0].effect) }
    /// The question on the screen, when there is something to choose.
    public var question: Prompt? { state.prompt.flatMap { isClosing($0) ? nil : $0 } }
    /// When the other side has finished speaking, and a breath. Calls are heard one after another, so each waits for the one before it.
    var closingAt: Double? {
        guard let p = state.prompt, isClosing(p) else { return nil }
        return heard(through: state.messages.count - 1) + 1.5
    }
    /// When this call has been said to the end, after the ones before it.
    public func heard(through id: Int) -> Double { state.messages.prefix(id + 1).suffix(6).reduce(0) { max($0, $1.time) + ($1.speaker.isSilent ? 0 : Double($1.silentLength) / RadioSound.sampleRate) } }
    private func signOff() { while let at = closingAt, state.clock >= at { let was = state.prompt; reply(0); if state.prompt == was { return } } }
    /// Who else is calling, for the screen.
    public var waitingCalls: [String] { (state.waiting ?? []).filter { !isClosing($0) }.map { state.messages[$0.messageID].speaker.name } }

    /// Who has said they will call back, and about when, so a long wait never looks like a lost answer (Heather: "Overdue sailboat has a
    /// few delayed responses").
    public var callingBack: [String] {
        guard !isClosed else { return [] }
        let who = ["odOffice": "The harbor office", "odHarbors": "County, about the harbors", "odPhone": "County, about the phone", "tug": "Any boat that can tow", "panTug": "Any boat that can help",
                   "surgeon": "Sector, with the flight surgeon", "prManifest": "The charter's owner", "lookout": "County, from the rangers", "hxCounty": "County, about the boat ramps", "hxLight": "The deputies, from the lighthouse", "hxReplay": "Sector, about the recording",
                   "lcrHull": "Bridge police, about the boat", "lctPiles": "Bridge police, about the pilings", "lctDivers": "Dispatch, about the truck", "lcvRamp": "Dispatch, about the ramp", "lcvPhone": "Dispatch, about the phone", "lcfSignal": "Sector, about the beacon", "lccSurgeon": "The flight surgeon", "lcgTugs": "Sector, about the tugs"]
        return state.queue.sorted { $0.time < $1.time }.compactMap { q in q.tag.flatMap { who[$0] }.map { let m = Int(((q.time - state.clock) / 60).rounded(.up)); return "\($0): \(m <= 1 ? "within a minute" : "in about \(m <= 5 ? m : (m + 4) / 5 * 5) minutes")" } }
    }

    // MARK: The pace of talk

    /// The call that can't wait: someone in danger on the line, or a crew that needs a decision before it can go on. The case stays in
    /// real time until it is answered. A plain "roger" or "thank you" never holds it (Heather: "Exception if immediate action needed").
    public var pressing: Int? { state.prompt.flatMap { p in p.replies.allSatisfy { [.none, .sayAgain].contains($0.effect) } ? nil : p.messageID } }
    /// The station has asked someone something and the answer is a breath away.
    public var isAnswerComing: Bool { state.talk.map { $0.until > state.clock } ?? false }

    /// Seconds until an answer to what the station has just said: the time it takes to say, and then a breath. Build 10 waited a fixed
    /// nine seconds, and then until the next ten second step, so an answer on the phone could take nineteen.
    func answerTime(slowly: Bool = false) -> Double {
        guard let m = state.messages.last(where: { $0.speaker == .station }) else { return 3 }
        let said = Double(m.silentLength) / RadioSound.sampleRate
        // On the radio the other side has to pick up the microphone. The cold and frightened take longer to begin. GUESSES.
        let phone = state.messages.last { $0.speaker != .station && !$0.speaker.isSilent }?.speaker.isPhone == true
        return said + (phone ? (slowly ? 1.6 : 0.3) : 2)
    }
}
