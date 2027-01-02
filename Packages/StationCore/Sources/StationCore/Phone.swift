import Foundation

/// A kayaker calling 911 on a cell phone. The county answers, and either passes on what it hears or puts the caller through.
struct PhoneCall: Codable, Equatable {
    enum Mode: String, Codable { case idle, offered, direct, relayed, over }
    var mode = Mode.idle, calls = 0
    /// What has been answered. Where they are can be asked again on a later call.
    var asked: [String] = []
    var greeted: Bool?
    var linkSent: Double?, linkBack: Double?, linkTries = 0
}

/// A place given by a phone: a circle, or only the side of a tower. Never a point.
public struct PhoneArea: Equatable, Sendable {
    public let center: Vec, radius: Double, time: Double
    /// Set when only the tower is known: the way that side faces.
    public let toward: Double?
}

extension Game {
    private static let radii = [46.0, 274, 805, 3219], spans = [15.0, 30, 45, 60, 90, 120, 180, 240, 330]
    private static var masts: [Vec] { Coast.now.towers }
    private static let westFaces = [315.0, 225]
    /// The sides of a tower that look out over the lake.
    private static var faces: [Double] { Coast.now.id == .ludington ? westFaces : Coast.now.id == .littlecreek ? [315, 45] : [45, 135] }

    /// Where the phone has been placed, for the chart.
    public var phoneAreas: [PhoneArea] {
        state.evidence.compactMap {
            switch $0 {
            case .fix(let p, let r, let t): PhoneArea(center: p, radius: r, time: t, toward: nil)
            case .cell(let p, let d, let t): PhoneArea(center: p, radius: Tuning.cellReach, time: t, toward: d)
            default: nil
            }
        }
    }
    /// Orders this case can use. Older saved cases have no phones.
    public var orders: [Order] {
        var all = caseOrders
        if canResume { all.insert(.resume, at: all.firstIndex(of: .search) ?? 0) }
        all.insert(contentsOf: nearbyOrders(), at: (all.firstIndex(of: .updateHelo) ?? all.firstIndex(of: .helicopter)).map { $0 + 1 } ?? all.count)
        all.insert(contentsOf: patternOrders(), at: all.firstIndex(of: .search).map { $0 + 1 } ?? all.count)
        return all
    }
    private var caseOrders: [Order] {
        if let h = state.handover { return (h.boat == 0 ? [.medic, .recall] : [.medic]) + (canRelease ? [.updateHelo] : []) }
        return state.story != nil ? storyOrders : (state.wing?.lift != nil ? [.medic] : []) + [.launch, .search, .broadcast, .helicopter, .updateHelo, .county, .patrol, .harborOne, .locate, .recall, .suspend].filter {
            ($0 != .locate || state.edition == .phone) && (state.edition != .kayak || ![.helicopter, .updateHelo].contains($0)) && (Coast.now.id == .ludington || !Self.onlyLudington.contains($0))
        }
    }
    var phoneInUse: Bool { [.offered, .direct].contains(state.phone?.mode) }
    /// Sector needs the caller's number, which comes with the first call.
    func linkAvailable() -> (allowed: Bool, note: String) {
        guard let p = state.phone, p.calls > 0 else { return (false, "Needs a caller's cell number first.") }
        if let sent = p.linkSent, p.linkBack == nil { return (false, "Sent at \(Clock.text(sent)). Waiting.") }
        if let back = p.linkBack, state.clock < back + 600 { return (false, "Answered at \(Clock.text(back)).") }
        return p.linkTries >= 4 ? (false, "Sent \(p.linkTries) times.") : (true, "If they can open it, the phone sends its position.")
    }
    func askForLink() {
        let now = state.clock
        state.phone?.linkSent = now; state.phone?.linkBack = nil; state.phone?.linkTries += 1
        say("askLink"); schedule(.linkRoger, in: 5); schedule(.linkResult, in: state.random.uniform(100, 260))
    }

    private var talking: Bool {
        let t = state.truth, now = state.clock
        return t.ashoreAt == nil && now < t.exhaustion && now < (t.phoneUntil ?? 0) && state.outcome == nil && !state.isRescued && state.phone?.mode != .over
    }
    private var signal: Double { RadioPath.cell(from: state.truth.position, seed: state.seed) }
    /// Cold and tired, they say less.
    private var isLate: Bool { let t = state.truth; return state.clock - t.separated > 0.6 * (t.exhaustion - t.separated) }

    func handlePhone(_ s: Scheduled) {
        guard state.phone != nil else { return }
        switch s.event {
        case .linkRoger: say("linkRoger")
        case .linkResult: linkResult()
        case .phoneCall: phoneRings()
        case .connect, .callerSee, .callerWear, .callerTime:
            guard state.phone!.mode == .direct else { return }
            if !talking || state.random.chance((s.event == .connect ? 0.08 : 0.03) + 0.25 * (1 - signal)) { dropCall(); return }
            answer(s.event, relayed: false)
        case .relayWear, .relaySee, .relayTime:
            guard state.phone!.mode == .relayed else { return }
            if !talking || state.random.chance(0.02 + 0.15 * (1 - signal)) { dropCall(); return }
            answer(s.event, relayed: true)
        default: break
        }
    }

    private func phoneRings() {
        guard state.phone!.mode == .idle else { return }
        guard talking, state.phone!.calls < Tuning.phoneCalls else {
            if state.phone!.calls > 0, state.outcome == nil, !state.isRescued { state.phone!.mode = .over; say("noAnswer") }
            return
        }
        let q = signal
        guard q > 0.12 else { schedule(.phoneCall, in: state.random.uniform(8, 15) * 60); return }
        state.phone!.calls += 1; state.phone!.mode = .offered; state.phone!.asked.removeAll { $0 == "see" }
        let first = state.phone!.calls == 1, u = state.random.unit() / min(1, 0.3 + q)
        let id: Int
        if let i = Tuning.phoneFixOdds.firstIndex(where: { u < $0 }) {
            let (v, e) = fix(Self.radii[i], i, age: state.random.uniform(2, 9) * 60)
            id = say(first ? "phoneFix" : "backFix", v); learn(e)
        } else if first, u < Tuning.phoneTowerOdds {
            let p = state.truth.position, m = Self.masts.indices.min { Self.masts[$0].distance(to: p) < Self.masts[$1].distance(to: p) }!
            let b = Self.masts[m].bearing(to: p), f = abs(angleDifference(b, Self.faces[0])) < abs(angleDifference(b, Self.faces[1])) ? 0 : 1
            id = say("phoneTower", ["cell": Script.list("cell")[m * 2 + f]]); learn(.cell(from: Self.masts[m], toward: Self.faces[f], time: state.clock))
        } else { id = say(first ? "phoneNone" : "backNone"); learn(.calledAt(state.clock)) }
        ask(id, [Reply(label: "Put the caller through", line: "takeCall", effect: .takeCall), Reply(label: "Have County ask and relay", line: "askRelay", effect: .relayCall)])
    }
    /// A position with its circle. Nine times in ten the phone really was inside it.
    private func fix(_ radius: Double, _ word: Int, age: Double) -> ([String: String], Evidence) {
        let t = state.truth, at = (max(state.clock - age, t.separated + 30) / 60).rounded(.up) * 60, sd = radius / Tuning.ninetyPercent
        let p = t.separation + t.person.displacement(state.weather, t.separated, at, from: t.separation) + Vec(state.random.gaussian(0, sd), state.random.gaussian(0, sd))
        let (a, b) = Clock.coordinate(p, places: 2)
        return (["time": Clock.text(at), "lat": a, "lon": b, "radius": Script.list("radius")[word]], .fix(at: p, radius: radius, time: min(at, state.clock)))
    }
    private func linkResult() {
        let now = state.clock; state.phone!.linkBack = now
        guard talking, signal > 0.15, state.random.chance(isLate ? 0.3 : 0.55) else { say("linkNone"); return }
        let word = state.random.chance(0.75) ? 0 : 1
        let (v, e) = fix(Self.radii[word], word, age: 60)
        let id = say("linkFix", v); learn(e)
        ask(id, [Reply(label: "Thank Sector", line: "thankSector", effect: .none)])
    }

    /// The player picked a reply on the phone.
    func phoneReply(_ e: Reply.Effect) {
        switch e {
        case .takeCall: state.phone!.mode = .direct; schedule(.connect, in: answerTime() + 2)
        case .relayCall: state.phone!.mode = .relayed; schedule(.relayRoger, in: 4); schedule(.relayWear, in: 75); schedule(.relaySee, in: 160); schedule(.relayTime, in: 240)
        case .phoneSee: schedule(.callerSee, in: answerTime(slowly: isLate))
        case .phoneWear: schedule(.callerWear, in: answerTime(slowly: isLate))
        case .phoneTime: schedule(.callerTime, in: answerTime(slowly: isLate))
        case .hangUp: if talking { say(isLate ? "lateBye" : "callBye") }; restCall()
        default: break
        }
    }
    /// The line is free, and they may call again later.
    private func restCall() { state.phone!.mode = .idle; schedule(.phoneCall, in: state.random.uniform(18, 32) * 60) }
    func dropCall() {
        takeBack(from: .caller); state.phone!.mode = .idle; state.talk = nil
        say("lostCall"); schedule(.phoneCall, in: state.random.uniform(5, 14) * 60)
    }

    private func answer(_ e: Scheduled.Event, relayed: Bool) {
        let t = state.truth, now = state.clock, late = isLate
        let clothes = ["clothes": Script.list("clothes")[t.clothing == .wetsuit ? 0 : 1]]
        let id: Int
        switch e {
        case .callerSee, .relaySee:
            let s = Landmarks.describe(t.position, state.weather, now, &state.random)
            id = relayed ? say("relaySee", ["sees": Script.list("seesRelay")[s.rawValue]]) : say(late ? "lateSee" : "callSee", ["sees": Script.list(late ? "seesLate" : "sees")[s.rawValue]])
            state.phone!.asked.append("see"); learn(.sees(s, time: now))
        case .callerWear, .relayWear:
            id = relayed ? say("relayWear", clothes.merging(["vest": Script.list("vest")[t.lifeJacket ? 0 : 1]]) { a, _ in a })
                : say((late ? "lateWear" : "callWear") + (t.lifeJacket ? "Yes" : "No"), clothes)
            state.phone!.asked.append("wear"); learn(.wearsLifeJacket(t.lifeJacket))
        case .callerTime, .relayTime:
            // People misjudge time, more so when they are cold.
            let felt = (now - t.separated) / 60 * exp(min(max(state.random.gaussian(0, 0.15), -0.2), 0.2))
            let i = Self.spans.indices.min { abs(log(Self.spans[$0] / felt)) < abs(log(Self.spans[$1] / felt)) }!, m = Self.spans[i] * 60
            id = say(relayed ? "relayTime" : late ? "lateTime" : "callTime", ["span": Script.list("span")[i]])
            state.phone!.asked.append("time")
            learn(.inWaterSince((now - (i == Self.spans.count - 1 ? 14 * 3600 : m * 1.75))...(i == 0 ? now : now - m * 0.55)))
        default: id = say(state.phone!.greeted == true ? (late ? "lateAgain" : "callAgain") : late ? "lateHello" : "callHello"); state.phone!.greeted = true; learn(.calledAt(now))
        }
        if relayed { if e == .relayTime { restCall(); ask(id, [Reply(label: "Thank County", line: "rogerCounty", effect: .none)]) }; return }
        let all: [(String, Reply)] = [("see", Reply(label: "Ask what they can see", line: "phSee", effect: .phoneSee)),
                                      ("wear", Reply(label: "Ask what they're wearing", line: "phWear", effect: .phoneWear)),
                                      ("time", Reply(label: "Ask how long they've been in", line: "phTime", effect: .phoneTime))]
        ask(id, all.filter { !state.phone!.asked.contains($0.0) }.map(\.1) + [Reply(label: "Save their battery", line: "phStay", effect: .hangUp)])
    }
}
