import Foundation

/// The boat as the station sees it.
public struct Boat: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case moored, preparing, standingBy, transit, searching, investigating, recovering, returning, refueling, assisting, towing
    }
    public internal(set) var phase: Phase = .moored
    public internal(set) var position = Place.dock
    public internal(set) var heading = 270.0
    public internal(set) var speedKnots = 0.0
    var until = 0.0, route: [Vec] = []
    /// Seconds under way since the crew went out.
    var fuelUsed = 0.0
    /// Gallons burned since the last fill, the fuel last reported, and whether the crew has said it is nearly time to go. Optional so older saves still open.
    var gallons: Double?, toldFuel: Int?, saidLow: Bool?, saidRough: Bool?
    /// Next corner in the search path.
    public internal(set) var leg = 0
    var saidHalfway = false, saidWeather = false
    /// What to run after the Victor Sierra, and whether the crew has asked. Optional so older saves still open.
    var next: PatternKind?, asked: Bool?
    /// Where the thing in the water is that the crew is going to look at, and the place on the pattern they left to do it.
    var spot: Vec?, leftOff: Vec?
    /// What it really is, in the newer kinds of case. The crew doesn't know until they get there.
    var sighted: Target?
    /// The search they were running, kept when something made them leave it, and whether they are on the way back to it. Added in build 22.
    var halted: Halted?, resuming: Bool?
    /// Waiting near the aircraft because the station said so. Added after build 22.
    var isStanding: Bool?
    /// When the crew last called itself ready to go again, and whether it still has to say it is clear of the harbor. Added in build 23.
    var readyAt: Double?, owesClear: Bool?
    var saidNext: Bool { asked == true }
    public var isOut: Bool { ![.moored, .preparing, .refueling].contains(phase) }
}

public enum Outcome: String, Codable, Sendable {
    case foundWell, foundPoor, foundDeceased, safeAshore, neverLaunched, suspended
    // The newer kinds of case
    case towedIn, takenOff, aground, allFound, someLost, relieved
}

/// A reply the player can tap.
public struct Reply: Codable, Equatable, Sendable {
    public let label: String
    enum Effect: String, Codable { case story, none, checkKayak, countToTen, askView, sayAgain, takeCall, relayCall, phoneSee, phoneWear, phoneTime, hangUp, square, tracks, beach, kayakArea, ludington, pentwater, manistee }
    let line: String, effect: Effect
    /// Which question or choice this is, in the newer kinds of case.
    var tag: String?
    init(label: String, line: String, effect: Effect, tag: String? = nil) { self.label = Script.shown(label); self.line = line; self.effect = effect; self.tag = tag }
}
/// A call waiting for an answer.
public struct Prompt: Codable, Equatable, Sendable { public let messageID: Int, replies: [Reply]; var expires: Double }

public enum Order: String, CaseIterable, Sendable {
    case medic, launch, search, broadcast, county, patrol, harborOne, locate, recall, suspend
    // The newer kinds of case
    case callBack, forecast, assist, towboat, sheriffTow, helicopter, deputies, seek, harborOffice, phoneCompany, airboat, iceTeam, ambulances, updateHelo
    /// Requests that only one case has. Little Creek's cases name them.
    case request1, request2
    // Added in build 14
    case surgeon, meet, manifest, lookout, fireBoat, replay, retrace
    // Added in build 22
    case resume, relieve, standBy, warn
    /// Boats from nearby stations. Added in build 23.
    case nearby, nearbyJob
    /// A search pattern for somebody other than 29500. Added after build 23.
    case pattern
    /// Orders about the rescue aircraft, which are shown in its own color.
    public var isForAircraft: Bool { self == .helicopter || self == .updateHelo }
    public var title: String {
        switch self {
        case .medic: "Call County for an ambulance"
        case .launch: "Launch 29500"
        case .search: "Plan a search"
        case .resume: "Resume the search they left"
        case .relieve: "Have 29500 take the people aboard"
        case .standBy: "Have 29500 stand by the boat"
        case .warn: "Ask for a broadcast notice"
        case .broadcast: "Broadcast to all vessels"
        case .county: "Ask County to check the beaches"
        case .patrol: "Call Marine Patrol"
        case .harborOne: "Call Harbor One"
        case .locate: "Text a location link"
        case .recall: "Bring 29500 home"
        case .suspend: "Suspend the search"
        case .callBack: "Call them back"
        case .forecast: "Ask Sector for the forecast"
        case .assist: "Ask nearby vessels for a tow"
        case .towboat: "Call the Muskegon tow boat"
        case .sheriffTow: "Ask Marine Patrol for a tow"
        case .helicopter: "Ask Sector for a helicopter"
        case .updateHelo: "Update Rescue 6033"
        case .deputies: "Send deputies to the breakwater"
        case .seek: "Change what you search for"
        case .harborOffice: "Call the Manitowoc harbor office"
        case .phoneCompany: "Ask where the phone was last"
        case .airboat: "Ask County for the airboat"
        case .iceTeam: "Send the ice team"
        case .ambulances: "Stage ambulances at the beach"
        case .request1, .request2: "Ask for more help"
        case .surgeon: "Ask for the flight surgeon"
        case .meet: "Tell the tug how to steer"
        case .manifest: "Call the charter's owner"
        case .lookout: "Ask the park rangers to look"
        case .fireBoat: "Send Harbor One to the fire"
        case .replay: "Have the call played back"
        case .retrace: "Send the ship back along its track"
        case .nearby: "Ask Sector for another boat"
        case .nearbyJob: "Give the other boat new orders"
        case .pattern: "Plan a search for another crew"
        }
    }
}

/// Something a crew has called in from the water, where they said it was. Nothing here comes from the truth: the bearing and
/// the distance are the crew's own, and until they have looked, it says only that there is something there.
public struct Contact: Codable, Equatable, Sendable {
    /// 0 is 29500, 1 the Marine Patrol, 2 Harbor One, 3 the aircraft, 4 the Wolverine, 5 the Lake Voyager, 6 the Lucky Coho, 7 the Thomas Harlan,
    /// 8 the Petrel, 9 the sailing vessel, 10 the Third Coast Lady, 11 the boat from Manistee, 12 the one from Muskegon.
    public let boat: Int
    public internal(set) var time: Double, position: Vec
    /// What it turned out to be, in the crew's words. Nil until they have looked.
    public internal(set) var what: String?
    public internal(set) var isPaddler = false
    /// "a drifting log" is DRIFTING LOG on the chart.
    public var name: String { (what ?? "something").split(separator: " ").drop { ["a", "the", "an"].contains($0) }.joined(separator: " ").uppercased() }
    /// Whether another vessel only reported it, and none of the crews has looked.
    public var isHearsay: Bool { boat == 9 }
    public var by: String { Script.shown(["29500", "Marine Patrol", "Harbor One", "Rescue 6033", "the Wolverine", "Lake Voyager", "Lucky Coho", "the Thomas Harlan", "the Petrel", "Kestrel", "Third Coast Lady", "47284", "the Muskegon boat"][min(boat, 12)]) }
}

/// Everything about a case in progress. This is the save file.
public struct GameState: Codable, Equatable {
    /// Raised when a save changes shape. Anything added since version 1 must be optional, so older saves still open.
    /// 4 is build 19.
    var version: Int? = 4
    public let seed: UInt64, edition: Edition, isFirst: Bool
    public let weather: Weather
    public internal(set) var clock: Double
    public let opened: Double
    var truth: Truth
    var random: SeededRandom
    public internal(set) var boat = Boat()
    public internal(set) var messages: [Message] = []
    public internal(set) var prompt: Prompt?
    public internal(set) var plan: SearchPlan?
    public internal(set) var evidence: [Evidence] = []
    var sweeps: [Sweep] = []
    /// Where the boat has searched, for the chart.
    public internal(set) var track: [[Vec]] = []
    var queue: [Scheduled] = []
    var log = DecisionLog()
    public internal(set) var outcome: Outcome?
    public internal(set) var closed: Double?
    var nextFalseSighting = 0.0, falseSighting = false, saidWindow = false
    var clean: [Int: Message] = [:]      // unfaded copies, for "say again"
    var calls = 0
    var phone: PhoneCall?
    /// The sheriff's boat and the city's, once asked.
    public internal(set) var patrol: Patrol?, harborOne: Patrol?
    /// Where 29500, the Marine Patrol and Harbor One have been since each left the dock, in that order. Optional so older saves still open.
    var trails: [[Vec]]?
    /// Everything crews have sighted, oldest first. Optional so older saves still open.
    public internal(set) var contacts: [Contact]?
    /// Which kind of case this is. None means the empty kayak, the only kind before build 10.
    public internal(set) var kind: CaseKind?
    var story: Story?
    /// Rescue 6033 in the kayak case, which has no story of its own. Added in build 11, so optional.
    var wing: Story?
    /// Wherever the aircraft is kept.
    var flight: Story? { story ?? wing }
    /// Calls that came in during another, and who the station is talking to. Added in build 11, so optional.
    var waiting: [Prompt]?, talk: Talk?
    /// Orders that wait for the radio, and who owes an answer to one. Added in build 22, so optional.
    var held: [HeldOrder]?, called: Called?
    /// Search patterns on their way to other crews. Added after build 23.
    var assigned: [Assignment]?
    /// The car ferry's calls. Optional so older saves still open.
    var ferry: FerryLog?
    /// Missing means Ludington.
    public internal(set) var coast: Coast.ID?
    /// What passing vessels are doing about a broadcast. Optional so older saves still open.
    var traffic: TrafficLog?
    /// The sailing vessel that may report something. Added in build 20, so optional.
    var sailer: Sailer?
    /// Someone is aboard and on the way to an ambulance. Optional so older saves still open.
    public internal(set) var handover: Handover?
    /// Boats that Sector sent from nearby stations. Added in build 23, so optional.
    public internal(set) var neighbors: [Neighbor]?
    /// One of the boats has the paddler.
    var isRescued: Bool { boat.phase == .recovering || patrol?.phase == .recovering || harborOne?.phase == .recovering || neighbors?.contains { $0.phase == .recovering } == true || flight?.found != nil }
    /// What is being searched for. In older cases, always a person.
    var sought: Target { story.map { $0.seeking ?? $0.target } ?? .person }
}

struct Scheduled: Codable, Equatable {
    enum Event: String, Codable { case kayak, kayakRoger, relayRoger, countyRoger, car, noCar, family, safe, wasHome, sighted, mustering, searchRoger, returning, suspendRoger, mayday, counting, see, repeatCall
        case phoneCall, connect, callerSee, callerWear, callerTime, relayWear, relaySee, relayTime, linkRoger, linkResult
        case patrolAnswer, patrolStatus, medicYes, medicTell, medicRoger, story }
    var time: Double, event: Event, value = 0
    var tag: String?
}

/// What the player decided and when, kept for the review.
struct DecisionLog: Codable, Equatable {
    var kayakChecked: Double?, launched: Double?, broadcast: Double?, county: Double?
    struct Planned: Codable, Equatable { var time: Double, chance: Double, best: Double, kind: PatternKind; var isOwn: Bool? }
    var plans: [Planned] = []
    /// The same for the aircraft and for other stations' boats. Added after build 23.
    var given: [Planned]?
    var idle = 0.0, refusals = 0
    /// Seconds the boat, the aircraft and callers were left without orders, and since when they wait now. Added in build 13, in place of `idle`.
    var idleBy: [String: Double]?, idleSince: [String: Double]?
    /// Each of those waits: whose, when the time began to count and when it ended, and where the crew was. Added in build 23.
    struct Wait: Codable, Equatable { var who: String, from: Double, to: Double, at: Vec?, place: String? }
    var left: [Wait]?
    /// For the newer kinds of case: the helicopter asked for, when a tow was due, and the choice made alongside with the weather that was coming.
    var helo: Double?, towDue: Double?, chose: Double?, choseSeas: Double?, choseWind: Double?
    var suspended: Suspension?
    /// When each thing was first asked or ordered, and how long each question waited for an answer. Added in build 11.
    var when: [String: Double]?, waits: [Double]?
    /// The longest the aircraft went without being told something new, in seconds. Nil when there was never anything to tell.
    var stale: Double?, untold: Double?
    struct Suspension: Codable, Equatable { var time: Double, unseen: Double, hoursInWater: Double, windowHours: Double, ashore: Double? }
}

/// Runs a case. The screen reads its public properties and sends orders; it cannot see the truth.
public final class Game {
    public internal(set) var state: GameState
    private var belief: Belief
    private var cachedMap: (time: Double, map: ProbabilityMap?)?
    /// Every step and corner of the last few seconds for 29500, the Marine Patrol and Harbor One, so the chart can draw between them. Never saved.
    private var steps: [[Step]] = [[], [], []]
    /// Everything passing by while the case lasts. Worked out from the seed, so it isn't saved.
    private(set) lazy var traffic = Traffic(seed: state.seed, weather: state.weather, opened: state.opened, kind: state.kind)
    struct Step { let time: Double, position: Vec, heading: Double }

    // MARK: Starting and loading

    public init(seed: UInt64, edition: Edition, isFirst: Bool = false, kind: CaseKind = .kayak, weather given: Weather? = nil, coast: Coast.ID = .ludington) {
        Coast.now = .byID(coast)
        var r = SeededRandom(seed: seed)
        if kind != .kayak {
            let s = Story.generate(kind, &r, weather: given)
            state = GameState(seed: seed, edition: edition == .kayak ? .kayak : .radio, isFirst: false, weather: s.weather, clock: s.opened, opened: s.opened, truth: s.truth, random: r)
            state.kind = kind; state.story = s.story; state.coast = coast == .ludington ? nil : coast; belief = Belief()
            rebuildBelief(); openStory(); putOutSailer(); return
        }
        var weather = given ?? Weather.generate(&r, calm: isFirst), truth = Truth.generate(&r, weather: weather, edition: edition, first: isFirst)
        while truth == nil { weather = given ?? Weather.generate(&r, calm: isFirst); truth = Truth.generate(&r, weather: weather, edition: edition, first: isFirst) }
        let t = (truth!.kayakFound / 60).rounded() * 60
        state = GameState(seed: seed, edition: edition, isFirst: isFirst, weather: weather, clock: t, opened: t, truth: truth!, random: r)
        state.coast = coast == .ludington ? nil : coast
        belief = Belief.build(kayak: truth!.kayakPosition, found: truth!.kayakFound, now: t, weather: weather, evidence: [], sweeps: [], seed: seed)
        state.boat.position = Place.dock
        let id = say("report", place(truth!.kayakPosition))
        ask(id, [Reply(label: "Ask them to check the kayak", line: "askKayak", effect: .checkKayak),
                 Reply(label: "Thank them and sign off", line: "thanks", effect: .none)])
        if edition != .kayak { scheduleRadioEvents() }
        putOutSailer()
    }
    /// The same case from its first call, if a fault in builds 10 to 18 spoiled it. Nil for any other case, which plays on where it was left.
    /// Heather, December 31, on the ice rescue and the sick crewman: "Ok reset case with correction". Only a case still open starts again; a
    /// finished one keeps its result.
    public static func startedAgain(_ s: GameState) -> GameState? {
        guard (s.version ?? 1) < 4, let k = s.kind, [.ice, .tug].contains(k), s.coast ?? .ludington == .ludington, s.outcome == nil else { return nil }
        return Game(seed: s.seed, edition: s.edition, kind: k).state
    }
    public init(state: GameState) {
        Coast.now = .byID(state.coast ?? .ludington)
        self.state = state
        self.state.messages = state.messages.map { $0.refreshed() }
        self.state.clean = state.clean.mapValues { $0.refreshed() }
        belief = Belief()
        rebuildBelief()
    }
    func rebuildBelief() {
        if state.story != nil { belief = Belief.build(state, logs: logs(), seed: state.seed ^ 0x5354_4f52); cachedMap = nil; return }
        belief = Belief.build(kayak: state.truth.kayakPosition, found: state.truth.kayakFound, now: state.clock, weather: state.weather,
                              evidence: state.evidence, sweeps: state.sweeps, others: Array(logs().dropFirst()), seed: state.seed ^ UInt64(state.evidence.count &* 7919))
        cachedMap = nil
    }
    func learn(_ e: Evidence...) { state.evidence += e; rebuildBelief() }

    // MARK: What the player can see

    public var clock: Double { state.clock }
    public var isClosed: Bool { state.outcome != nil }
    /// Seconds until the crew has the boat away from the dock, while they are getting ready.
    public var launchCountdown: Double? { state.boat.phase == .preparing ? max(0, state.boat.until - state.clock) : nil }
    /// Where the kayak was reported. That report is known to the player's side.
    /// In the newer cases it is the latest place reported for whatever is in trouble.
    public var kayak: (position: Vec, time: Double) { state.story?.known.last.map { ($0.position, $0.time) } ?? (state.truth.kayakPosition, state.truth.kayakFound) }
    /// The boat that found the kayak. It stays beside it until it has signed off. After that the station only knows where it last
    /// was, so that mark fades. `heard` is its last call, and `strength` runs from 1 to 0.
    public var finder: (isHere: Bool, heard: Double, strength: Double)? {
        guard state.story == nil, let last = state.messages.last(where: { $0.speaker == .fishingBoat || ["thanks", "rogerKayak"].contains($0.line) }) else { return nil }
        let asked = state.prompt.flatMap { p in state.messages.first { $0.id == p.messageID } }?.speaker == .fishingBoat
        if asked || state.queue.contains(where: { $0.event == .kayakRoger || $0.event == .kayak }) { return (true, last.time, 1) }
        let gone = state.clock - last.time, left = 1 - (gone - 15 * 60) / (15 * 60)
        return left > 0 ? (false, last.time, min(left, 1)) : nil
    }
    /// The best estimate, or nil if every guess is ashore.
    public var datum: Vec? { belief.summary()?.center }
    /// Length and width of the likely area.
    public var likelySize: (long: Double, wide: Double)? { belief.summary().map { ($0.along * 4, $0.across * 4) } }
    public var probabilityMap: ProbabilityMap? {
        guard isLooking, !isNamed, !isInSight else { return nil }
        if let c = cachedMap, abs(c.time - state.clock) < 60 { return c.map }
        let m = ProbabilityMap(belief); cachedMap = (state.clock, m); return m
    }
    /// Chance that searching so far would already have found someone in the water.
    public var searched: Double { 1 - belief.unseen }
    public var shareAshore: Double { belief.shareAshore }
    /// The current search path on the chart right now, moved along with the drift.
    /// The rest of the ordered search, over the ground, and the number of its first leg.
    public var planAhead: (points: [Vec], firstLeg: Int) {
        guard let p = state.plan else { return ([], 1) }
        let b = state.boat
        if b.resuming == true, let h = b.halted {
            let start = frame(p, state.clock) + h.offset, way = b.route.isEmpty ? [start] : b.route
            let at = state.clock + Router.time(from: b.position, way, speed: transitKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot)
            return ([frame(p, at) + h.offset] + run(p, from: h.offset, leg: h.leg, at: at).points, h.leg)
        }
        guard [.searching, .investigating].contains(b.phase), b.leg > 0, b.leg < p.path.count else { return (groundTrack(p).points, 1) }
        let at = b.phase == .searching ? b.position : clampToPath(p)
        let rest = run(p, from: at - frame(p, state.clock), leg: b.leg, at: state.clock).points
        return ([b.phase == .searching ? shownBoat.position : at] + rest, b.leg)
    }
    public var planPath: [Vec] { planAhead.points }
    /// The way 29500 means to go before and after its search: to the kayak, to the start of the plan, or home. Empty while it searches or waits.
    public var courseAhead: [Vec] {
        guard !isClosed, state.boat.isOut, !state.boat.route.isEmpty else { return [] }
        // The plan is drawn where its water will be when the boat arrives, so the way there ends at that point.
        let end = state.boat.phase == .transit ? planPath.first : nil
        return [shownBoat.position] + (end.map { state.boat.route.dropLast() + [$0] } ?? state.boat.route)
    }
    /// Where a plan will really take the boat. The pattern is even on the water, but the water moves while the boat runs it,
    /// so over the ground it stretches. Uses only the drift the station expects. `centers` is where the middle is at each point.
    public func groundTrack(_ p: SearchPlan) -> (points: [Vec], centers: [Vec]) {
        let start = state.clock + timing(p).transit, c = frame(p, start), rest = run(p, from: p.path[0], leg: 1, at: start)
        return ([c + p.path[0]] + rest.points, [c] + rest.centers)
    }
    func run(_ p: SearchPlan, from: Vec, leg: Int, at start: Double, speed: Double? = nil) -> (points: [Vec], centers: [Vec]) {
        let speed = speed ?? searchKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot
        var t = start, last = from, points: [Vec] = [], centers: [Vec] = []
        for q in p.path.dropFirst(leg) {
            t += last.distance(to: q) / speed; last = q
            let c = frame(p, t); centers.append(c); points.append(c + q)
        }
        return (points, centers)
    }
    /// The plan as the crew will run it. A Victor Sierra gets a second pass if the drift leaves it deep water and there is fuel.
    public func flown(_ p: SearchPlan) -> SearchPlan {
        guard p.kind == .victorSierra else { return p }
        var twice = p; twice.passes = 2
        return objectionLine(twice) == nil ? twice : p
    }
    /// Water the boat has looked at, moved to where that water is now, with the width it could see.
    public var searchedWater: [(line: [Vec], width: Double)] { logs().flatMap(searched) }
    private func searched(_ sweeps: [Sweep]) -> [(line: [Vec], width: Double)] {
        var out: [(line: [Vec], width: Double)] = [], last = -1e9, width = 0.0
        for (i, s) in sweeps.enumerated() {
            let gap = s.time - last > 3 * Tuning.tick || abs(s.width - width) > 0.25 * max(width, 1)
            last = s.time
            if !gap, i % 3 != 0, i != sweeps.count - 1 { continue }
            let q = s.position + expectedDrift(s.time, state.clock, from: s.position)
            if gap { out.append(([q], s.width)); width = s.width } else { out[out.count - 1].line.append(q) }
        }
        return out
    }
    func frame(_ p: SearchPlan, _ t: Double) -> Vec { p.center + expectedDrift(p.reference, t, from: p.center) }
    /// How far whatever is being searched for should drift.
    func expectedDrift(_ a: Double, _ b: Double, from p: Vec) -> Vec { Drifter.expectedDrift(state.sought, state.weather, a, b, from: p) }
    /// Bearings the direction finder has reported.
    public var bearings: [(from: Vec, degrees: Double, time: Double)] {
        state.evidence.compactMap { if case .bearing(let p, let d, let t, _) = $0 { (p, d, t) } else { nil } }
    }
    public var contacts: [Contact] { state.contacts ?? [] }
    public var lastSeen: (position: Vec, time: Double)? {
        for case .seen(let p, let t, _) in state.evidence where t <= kayak.time || state.story != nil { return (p, t) }
        return nil
    }
    /// The published survival range for what is known, in hours since they could have gone in.
    public var survivalWindow: (hoursInWater: ClosedRange<Double>, survival: ClosedRange<Double>) {
        let s = belief.guesses.map(\.separated).sorted()
        let early = s.isEmpty ? state.opened : s[s.count / 20], late = s.isEmpty ? state.opened : s[s.count * 19 / 20]
        let h = Survival.hours(waterC: state.weather.waterC, knownClothing)
        return (((state.clock - late) / 3600)...((state.clock - early) / 3600), h.survival)
    }
    /// How a suspended search stood when it stopped, for the balance tool.
    public var stopped: (hours: Double, ashore: Double, unseen: Double, inWater: Double, window: Double)? { state.log.suspended.map { (($0.time - state.opened) / 3600, $0.ashore ?? 0, $0.unseen, $0.hoursInWater, $0.windowHours) } }
    private var knownClothing: Clothing { state.messages.contains { ["family", "relayWear", "callWearYes", "callWearNo", "lateWearYes", "lateWearNo"].contains($0.line) } ? state.truth.clothing : .street }
    /// Fuel left, as a share of a full tank.
    public var fuelLeft: Double { max(0, 1 - burned / Tuning.fuelGallons) }
    /// Hours the crew can still stay out.
    public var crewHoursLeft: Double { max(0, Tuning.crewHours(seasFeet: state.weather.seasFeet(state.clock)) - state.boat.fuelUsed / 3600) }
    /// A case saved before fuel was counted by speed starts from its hours at searching speed.
    var burned: Double { state.boat.gallons ?? state.boat.fuelUsed / 3600 * Tuning.gallonsPerHour(12) }
    /// Seconds until the crew must turn for home at the speed they are making, and whether fuel or hours decides it.
    private func timeLeft() -> (seconds: Double, isFuel: Bool) {
        let home = timeHome(from: state.boat.position), seas = state.weather.seasFeet(state.clock)
        let spare = Tuning.fuelGallons * (1 - Tuning.fuelReserve) - burned - home / 3600 * Tuning.gallonsPerHour(transitKnots(seasFeet: seas))
        let fuel = spare / Tuning.gallonsPerHour(state.boat.speedKnots) * 3600, crew = crewHoursLeft * 3600 - home - 20 * 60
        return fuel < crew ? (fuel, true) : (crew, false)
    }
    /// Which word a crew uses for the fuel left: 1 is three quarters, 3 is a quarter. At 0 there is nothing to say yet.
    static func fuelStep(_ share: Double) -> Int { share > 0.87 ? 0 : share > 0.62 ? 1 : share > 0.37 ? 2 : 3 }
    static func fuelWord(_ share: Double) -> [String: String] { ["fuel": Script.list("fuel")[max(fuelStep(share), 1) - 1]] }
    /// How long the boat can search before it must turn for home. SOURCE: Joint Pub 3-50 (1991), chapter 1, 137.C asks search units for it.
    /// It is part of the call that they are on scene (Heather: "can use one message for on scene and endurance instead of 2").
    private func tellArrival() {
        state.boat.speedKnots = searchKnots(seasFeet: state.weather.seasFeet(state.clock))
        state.boat.toldFuel = Self.fuelStep(fuelLeft)
        say("onScene", ["endurance": Script.list("endurance")[min(max(Int(timeLeft().seconds / 3600), 0), 3)]])
    }

    /// The true story, only once the case is closed.
    public var revealed: (separation: Vec, separated: Double, track: [Vec], final: Vec, kayakTrack: [Vec])? {
        guard let closed = state.closed else { return nil }
        let end = state.handover?.found ?? closed
        let t = state.truth
        if t.fate == .neverLaunched { return nil }
        if state.story != nil { return revealedStory(end) }
        func run(_ d: Drifter, to: Double) -> [Vec] {
            stride(from: 0.0, through: 1.0, by: 0.02).map { t.separation + d.displacement(state.weather, t.separated, t.separated + (to - t.separated) * $0, from: t.separation) }
        }
        let path = run(t.person, to: min(end, t.ashoreAt ?? end))
        return (t.separation, t.separated, path, t.position, run(t.kayak, to: t.kayakFound))
    }

    /// The newer cases: the path of whatever was adrift, until somebody reached it. The second line is the raft's.
    private func revealedStory(_ end: Double) -> (separation: Vec, separated: Double, track: [Vec], final: Vec, kayakTrack: [Vec])? {
        let t = state.truth, s = story, chart = SeaChart.now
        guard s.harbor == nil else { return nil }
        let begin = min(t.separated, end)
        /// Follows the drift, and stops where it reaches the shore.
        func path(_ d: Drifter, from p: Vec, _ a: Double, _ b: Double) -> [Vec] {
            guard b > a else { return [p] }
            var out = [p]
            for i in 1...50 { let q = p + d.displacement(state.weather, a, a + (b - a) * Double(i) / 50, from: p); if !chart.isWater(q) { break }; out.append(q) }
            return out
        }
        let stop = min(s.found ?? end, t.ashoreAt ?? end, end)
        var track: [Vec]
        if isNewer, state.kind != .pier, let trail = s.more?.trail, !trail.isEmpty {
            // Under power, aboard and then in the water, or on a raft and then off it: the places themselves were kept.
            track = (state.kind == .floatie || state.kind == .overboard ? path(state.kind == .floatie && s.more!.isOff ? t.kayak : t.person, from: t.separation, begin, min(state.opened, stop)) : []) + trail
        } else if state.kind == .disabled {
            // An anchor may have held them for part of it, so go by the places they called in.
            let told = s.known.filter { $0.time <= stop }
            track = [t.separation] + told.map(\.position)
            track += path(t.person, from: track.last!, told.last?.time ?? begin, stop).dropFirst()
        } else { track = path(t.person, from: t.separation, begin, stop) }
        let raft = state.kind?.hasTwoSearches == true && s.lostTouch != nil ? path(t.kayak, from: t.separation, begin, min(s.raftFound ?? end, end)) : []
        return (t.separation, begin, track, track.last!, raft)
    }

    // MARK: Time

    /// Move the case forward. Returns true if a call or sighting came in, so the screen can drop to normal speed.
    @discardableResult
    public func advance(_ seconds: Double) -> Bool {
        guard !isClosed else { return false }
        Coast.now = .byID(state.coast ?? .ludington)
        let calls = state.calls, end = state.clock + seconds
        while state.clock < end, !isClosed {
            // Whole ticks keep a case identical however fast it is played.
            let due = (state.queue.map(\.time) + [closingAt ?? 0]).filter { $0 > state.clock }.min() ?? end
            let next = min(((state.clock / Tuning.tick).rounded(.down) + 1) * Tuning.tick, end, due)
            let whole = next.truncatingRemainder(dividingBy: Tuning.tick) == 0
            state.clock = next
            if whole { tick() } else { serveQueue() }
            if state.calls != calls { return true }
        }
        return state.calls != calls
    }

    private func tick() {
        let t = state.clock, dt = Tuning.tick
        // The person
        if state.truth.fate == .inWater, state.truth.ashoreAt == nil, state.handover == nil, t > state.truth.separated, state.story?.isSecured != true, state.flight?.found == nil || state.flight?.target != .person {
            let n = state.truth.position + state.truth.person.displacement(state.weather, t - dt, t, from: state.truth.position)
            if SeaChart.now.crossesBreakwater(state.truth.position, n) { } else if SeaChart.now.isWater(n) { state.truth.position = n } else {
                state.truth.ashoreAt = t
                if state.story != nil { storyAshore() } else
                if state.truth.alive(t) { schedule(.safe, in: state.random.uniform(25, 70) * 60) }
            }
        }
        moveFerry(); moveTraffic(dt); moveSailer(dt); moveBoat(dt); movePatrol(dt, .sheriff); movePatrol(dt, .city); moveNeighbors(dt); if isClosed { return }
        moveHandover(dt); if isClosed { return }
        moveStory(dt); if isClosed { return }
        noteIdle(dt)
        note(0, state.boat.isOut, state.boat.position, state.boat.heading)
        for (i, p) in [state.patrol, state.harborOne].enumerated() { note(i + 1, p?.isOut == true, p?.position ?? .zero, p?.heading ?? 0) }
        if t.truncatingRemainder(dividingBy: 20) == 0 { leaveTrails() }
        if t.truncatingRemainder(dividingBy: 60) == 0 {
            belief.step(from: t - 60, to: t, weather: state.weather, sweeps: logs(last: 6).map { $0.filter { $0.time > t - 60 } })
            checkSurvivalWindow()
        }
        serveQueue()
    }
    /// Answers come when they are due, not at the next whole step.
    private func serveQueue() {
        let t = state.clock
        nextCall()
        while !isClosed, let i = state.queue.indices.filter({ state.queue[$0].time <= t }).min(by: { state.queue[$0].time < state.queue[$1].time }) {
            handle(state.queue.remove(at: i))
        }
    }

    func schedule(_ e: Scheduled.Event, in seconds: Double, _ value: Int = 0) { state.queue.append(Scheduled(time: state.clock + seconds, event: e, value: value)) }

    private func checkSurvivalWindow() {
        let w = survivalWindow
        if !state.saidWindow, state.handover == nil, state.sought == .person || state.kind?.hasTwoSearches == true && story.found == nil && story.lostTouch != nil, w.hoursInWater.lowerBound > w.survival.upperBound {
            state.saidWindow = true
            let id = say("window")
            ask(id, [Reply(label: "Tell Sector you're still searching", line: "rogerSector", effect: .none)])
        }
    }

    // MARK: The boat

    private func leaveTrails() {
        var all = state.trails ?? [[], [], []]
        for (i, p) in positions.enumerated() { if let p, all[i].last != p { all[i].append(p) } }
        state.trails = all
    }
    private var positions: [Vec?] { let b = shownBoat; return [b.isOut ? b.position : nil] + [state.patrol, state.harborOne].map { $0?.isOut == true ? shown($0!).position : nil } }

    // The rules move boats once every ten seconds. The chart shows them ten seconds behind, between the last two steps, so they glide.
    func note(_ boat: Int, _ isOut: Bool, _ p: Vec, _ heading: Double, at t: Double? = nil) {
        guard isOut else { steps[boat] = []; return }
        steps[boat].append(Step(time: t ?? state.clock, position: p, heading: heading))
        while steps[boat].count > 2, steps[boat][1].time <= state.clock - 2 * Tuning.tick { steps[boat].removeFirst() }
    }
    private func glide(_ boat: Int) -> (position: Vec, heading: Double)? {
        let all = steps[boat], t = state.clock - Tuning.tick
        guard let first = all.first else { return nil }
        guard let i = all.firstIndex(where: { $0.time > t }) else { return (all.last!.position, all.last!.heading) }
        guard i > 0 else { return (first.position, first.heading) }
        let a = all[i - 1], b = all[i], k = (t - a.time) / max(b.time - a.time, 1e-6)
        return (a.position + (b.position - a.position) * k, b.heading)
    }
    /// 29500 as the chart draws it.
    public var shownBoat: Boat {
        var b = state.boat
        if b.isOut, let g = glide(0) { b.position = g.position; b.heading = g.heading }
        return b
    }
    /// The other boats that are out helping, as the chart draws them.
    public var shownHelpers: [Patrol] { helpers.map(shown) }
    private func shown(_ p: Patrol) -> Patrol {
        var p = p
        if let g = glide(p.owner == .sheriff ? 1 : 2) { p.position = g.position; p.heading = g.heading }
        return p
    }
    /// Past tracks for the chart, up to where each boat is now. The two local boats are taken to carry AIS, which sends out their position.
    /// Second Wind only ever gave its position by voice, so it has none.
    public var pastTracks: [(isOurs: Bool, line: [Vec])] {
        zip(state.trails ?? [], positions).enumerated().compactMap { i, t in
            let line = t.0 + (t.1.map { [$0] } ?? [])
            return line.count > 1 ? (i == 0, line) : nil
        } + neighborTracks.filter { $0.count > 1 }.map { (false, $0) }
    }

    private func moveBoat(_ dt: Double) {
        let t = state.clock, w = state.weather, seas = w.seasFeet(t)
        moveStanding()
        if state.boat.isOut { state.boat.gallons = burned + dt / 3600 * Tuning.gallonsPerHour(state.boat.speedKnots); state.boat.fuelUsed += dt }
        let transit = transitKnots(seasFeet: seas) * Unit.knot, slow = searchKnots(seasFeet: seas) * Unit.knot
        switch state.boat.phase {
        case .moored: return
        case .preparing:
            if t >= state.boat.until {
                if let wait = ferryKeepsIn() { state.boat.until = t + wait; return }
                state.boat.position = Place.dock
                state.boat.owesClear = true
                if state.plan != nil { headForSearch() } else { state.boat.phase = .standingBy; headForKayak(); if state.boat.route.isEmpty { state.boat.route = Router.route(from: state.boat.position, to: Place.harborEntrance) ?? [Place.harborEntrance] } }
            }
        case .refueling:
            if t >= state.boat.until { state.boat.phase = .moored; state.boat.fuelUsed = 0; state.boat.gallons = 0; state.boat.toldFuel = nil; state.boat.saidLow = nil; state.boat.readyAt = t; say("ready") }
        case .standingBy:       // with no plan yet, close the distance rather than wait at the harbor
            guard !state.boat.route.isEmpty else { if state.kind?.isClose == true { look(run: slow * dt, factor: 0.5) }; break }
            if follow(transit * dt, speed: transit) {
                state.boat.speedKnots = 0
                // With nowhere to go yet it only ran out of the harbor, and holds there.
                if state.boat.isStanding != true, state.boat.position.distance(to: Place.harborEntrance) < 1, scene.map({ $0.distance(to: Place.harborEntrance) > 500 }) ?? true { headForKayak(); break }
                if state.boat.isStanding != true, !storyArrived() { say("atKayak") } } else { look(run: transit * dt, factor: 0.4) }
        case .transit:
            if follow(transit * dt, speed: transit) {
                if state.boat.resuming == true { backOnPattern(); break }
                state.boat.phase = .searching; state.boat.leg = 1; state.boat.saidHalfway = false; state.boat.asked = nil; state.boat.next = nil
                state.track.append([state.boat.position]); tellArrival()
                state.nextFalseSighting = nextFalse()
            } else { look(run: transit * dt, factor: 0.4) }
        case .searching:
            markProgress(); search(slow * dt, speed: slow)
        case .assisting, .towing: moveTow(dt)
        case .investigating:
            markProgress(); closeIn(dt)
            if t >= state.boat.until { resolveSighting() }
        case .recovering:
            // A case saved by build 7 with someone aboard has no handover, and ends as it did then.
            if state.handover == nil, t >= state.boat.until { close(state.truth.alive(state.boat.until) ? (state.truth.exhaustion > t ? .foundWell : .foundPoor) : .foundDeceased) }
        case .returning:
            if follow(transit * dt, speed: transit) {
                if !Harbor.contains(state.boat.position) { goHome(); return }        // a case saved before build 11 stops at the entrance
                storyDocked(); if isClosed { return }
                state.boat.position = Place.dock; state.boat.phase = .refueling; state.boat.speedKnots = 0; state.boat.until = t + Tuning.turnaroundMinutes * 60
            }
        }
        sayClear()
        guard [.standingBy, .transit, .searching].contains(state.boat.phase) else { return }
        if isTooRough {
            say("weather", ["seas": Self.feet(seas)]); goHome()
        } else {
            if isPastUsual, state.boat.saidRough != true { state.boat.saidRough = true; say("roughOn", ["seas": Self.feet(seas)]) }
            let left = timeLeft()
            if left.seconds < 0 { say(left.isFuel ? "fuel" : "crewLimit"); goHome() }
            else if left.seconds < Tuning.lowWarningMinutes * 60, state.boat.saidLow != true { state.boat.saidLow = true; say("low") }
            else if state.boat.phase == .searching, let told = state.boat.toldFuel, Self.fuelStep(fuelLeft) > told {
                // Boats report "operations normal" as they go (Seamanship Manual M16114.5C, 11-12). Adding the fuel to it is a GUESS.
                state.boat.toldFuel = Self.fuelStep(fuelLeft); say("fuelState", Self.fuelWord(fuelLeft).merging(place(state.boat.position)) { a, _ in a })
            }
        }
    }
    /// How long the crew needs before it casts off.
    var launchMinutes: Double {
        let isReady = state.boat.readyAt.map { state.clock - $0 <= Tuning.readyFor * 60 } ?? false
        return (isReady ? Tuning.readyLaunchMinutes : Tuning.launchMinutes) + (isPastUsual ? Tuning.roughLaunchMinutes : 0)
    }
    var launchNote: String { "Crew of four, under way in about \(Int(launchMinutes)) minutes." }
    /// "Clear of the breakwaters" is said once the boat is. A boat that turned back or found its work inside never says it.
    private func sayClear() {
        guard state.boat.owesClear == true else { return }
        guard [.standingBy, .transit].contains(state.boat.phase) else { if state.boat.phase != .preparing { state.boat.owesClear = nil }; return }
        guard Harbor.isClear(state.boat.position) else { return }
        state.boat.owesClear = nil; say(state.plan != nil ? "underway" : "needPlan")
    }
    /// More than the boat was built to work in every day. It still goes, slower and with Sector's leave.
    var isPastUsual: Bool { state.weather.seasFeet(state.clock) > Tuning.boatSeaLimitFeet || state.weather.windKnots(state.clock) > Tuning.boatWindLimitKnots }
    /// More than any crew should be sent into.
    var isTooRough: Bool { state.weather.seasFeet(state.clock) > Tuning.boatSeaMostFeet || state.weather.windKnots(state.clock) > Tuning.boatWindMostKnots }
    func timeHome(from p: Vec) -> Double {
        return Router.time(from: p, Router.route(from: p, to: Place.dock) ?? [Place.dock], speed: transitKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot)
    }
    func goHome() {
        takeBackTeam(); state.boat.isStanding = nil
        state.plan = nil; state.boat.resuming = nil; state.boat.phase = .returning
        state.boat.route = Router.route(from: state.boat.position, to: Place.dock) ?? [Place.dock]
    }
    /// Move along the route. True on arrival.
    func follow(_ distance: Double, speed: Double) -> Bool {
        if ferryStopsBoat() { return false }
        let goingIn = state.boat.route.last.map(Harbor.contains) ?? false, here = Harbor.speed(speed, at: state.boat.position, goingIn: goingIn), distance = distance * here / max(speed, 0.01), speed = here
        var left = distance
        if state.boat.phase == .transit, let p = state.plan, !state.boat.route.isEmpty {       // the start point drifts too
            let start = frame(p, state.clock) + startOf(p)
            state.boat.route[state.boat.route.count - 1] = start
            if state.boat.route.count == 1, SeaChart.now.crossesBreakwater(state.boat.position, start) { state.boat.route = Router.route(from: state.boat.position, to: start) ?? [start] }
        }
        state.boat.speedKnots = speed / Unit.knot
        while let next = state.boat.route.first {
            let d = state.boat.position.distance(to: next)
            if d > 1 { state.boat.heading = state.boat.position.bearing(to: next) }
            if d > left { state.boat.position += (next - state.boat.position) * (left / d); return false }
            state.boat.position = next; left -= d; state.boat.route.removeFirst()
            note(0, true, next, state.boat.heading, at: state.clock - left / speed)
        }
        return true
    }
    func headForKayak() { state.boat.route = scene.flatMap { Router.route(from: state.boat.position, to: $0) } ?? [] }
    private func startOf(_ p: SearchPlan) -> Vec { state.boat.resuming == true ? state.boat.halted?.offset ?? p.path[0] : p.path[0] }
    func headForSearch() {
        guard let p = state.plan else { return }
        takeBackTeam(); state.boat.isStanding = nil
        state.boat.phase = .transit
        let start = frame(p, state.clock) + startOf(p)
        state.boat.route = Router.route(from: state.boat.position, to: start) ?? [start]
    }
    private func search(_ distance: Double, speed: Double) {
        guard let p = state.plan else { return }
        if ferryStopsBoat() { return }
        let t = state.clock, path = p.path, f0 = frame(p, t - Tuning.tick), f1 = frame(p, t)
        var rel = state.boat.position - f0, left = distance
        state.boat.speedKnots = speed / Unit.knot
        while state.boat.leg < path.count {
            let goal = path[state.boat.leg], d = rel.distance(to: goal)
            if d > 1 { state.boat.heading = rel.bearing(to: goal) }
            if d > left { rel += (goal - rel) * (left / d); left = 0; break }
            rel = goal; left -= d; state.boat.leg += 1
            state.track[state.track.count - 1].append(f1 + goal)
            let at = t - left / speed; note(0, true, frame(p, at) + goal, state.boat.heading, at: at)
        }
        // The pattern drifts. A leg that has drifted onto a breakwater is cut short, and the boat turns for the next one.
        if SeaChart.now.crossesBreakwater(state.boat.position, f1 + rel) { state.boat.leg += 1 } else { state.boat.position = f1 + rel }
        look(run: distance - left, factor: 1)
        guard state.boat.phase == .searching else { return }
        if state.boat.leg >= path.count {
            state.track[state.track.count - 1].append(state.boat.position)
            takeBack { $0.replies.contains { $0.effect == .square } }
            if p.kind == .victorSierra, state.kind?.isClose != true, let next = follow(p) {
                state.plan = next; state.boat.halted = nil; state.boat.next = nil; state.boat.saidHalfway = false
                say("nextUp", ["pattern": Self.word(next.kind)])
                if next.kind == .expandingSquare { state.boat.leg = 1; state.track.append([state.boat.position]) } else { headForSearch() }
                return
            }
            state.plan = nil; state.boat.halted = nil; state.boat.phase = .standingBy; state.boat.route = []; state.boat.speedKnots = 0
            let id = say("complete", ["seas": Self.feet(state.weather.seasFeet(t))])
            askAfterSearch(id)
        } else if p.passes == 2 {
            if !state.boat.saidHalfway, state.boat.leg > SearchPlan.sectorLegs { state.boat.saidHalfway = true; say("secondPass") }
            else if state.boat.leg >= path.count - 2, !state.boat.saidNext, state.kind?.isClose != true { askNext() }
            else { falseAlarm(t) }
        } else if p.kind == .victorSierra, state.boat.leg >= path.count - 2, !state.boat.saidNext, state.kind?.isClose != true { askNext()
        } else if !state.boat.saidHalfway, path.count > 5, state.boat.leg > path.count / 2 {
            state.boat.saidHalfway = true; say("halfway")
        } else { falseAlarm(t) }
    }
    /// What follows a Victor Sierra that finds nothing. The player picks; with no answer it is the expanding square, so the boat never sits idle.
    /// Either one runs around the same drifting marker, as large as deep water and fuel allow.
    /// SOURCE: Sidmouth Lifeboat procedure 57.5.4 (UK) goes to an expanding square after the second pass. The choice is Heather's. No US source found.
    private func follow(_ p: SearchPlan) -> SearchPlan? {
        let first = state.boat.next ?? .expandingSquare
        for k in [first, first == .expandingSquare ? .parallelTrack : .expandingSquare] {
            let gap = nice(sweepWidth * Tuning.nextLanes), s = belief.summary()
            var q = SearchPlan(kind: k, center: frame(p, state.clock), reference: state.clock, heading: driftHeading, spacing: gap, width: Tuning.squareLargestNM * Unit.nm)
            if k == .parallelTrack {
                q.heading = (s?.axis ?? driftHeading).rounded()
                q.length = nice(max((s?.along ?? 0) * 3.2, 2 * p.spacing)); q.width = max(nice(max((s?.across ?? 0) * 3.2, 2 * p.spacing)), 2 * gap)
            }
            q.around = p.around
            while q.width >= 2 * gap { if objectionLine(q) == nil { return q }; q.width -= gap; q.length *= 0.95 }
        }
        return nil
    }
    private func askNext() {
        state.boat.asked = true
        ask(say("askNext"), [Reply(label: "Sierra Sierra, expanding square", line: "nextSquare", effect: .square), Reply(label: "Parallel tracks", line: "nextTracks", effect: .tracks)])
    }
    private func falseAlarm(_ t: Double) {
        guard t >= state.nextFalseSighting else { return }
        state.nextFalseSighting = nextFalse(after: t)
        let way = state.random.uniform(0, 360)
        // Logs and gulls are noticed at the same distances as people, so the call gives nothing away. Kept off the case's own dice.
        var r = SeededRandom(seed: state.seed ^ UInt64(t)); let far = Spotting.sweepWidth(state.weather, t, lifeJacket: 1) * r.uniform(0.1, 1.2)
        let spot = state.boat.position + Vec.polar(way, max(far, 60)); guard !SeaChart.now.crossesBreakwater(state.boat.position, spot) else { return }
        state.falseSighting = true; startSighting(spot)
    }
    /// Lookouts on deck. The same spotting curve thins the player's map and decides the real sighting.
    private func look(run: Double, factor: Double) {
        let t = state.clock, w = state.weather
        let known = state.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j ? 1.0 : 0.0 } else { nil } }.last ?? 0.5
        state.sweeps.append(Sweep(time: t, position: state.boat.position, run: run, width: Spotting.sweepWidth(w, t, state.sought, lifeJacket: known) * factor, target: state.story == nil ? nil : state.sought))
        if state.story != nil {
            if let hit = spot(from: state.boat.position, run: run, factor: factor, air: false) { state.falseSighting = false; state.boat.sighted = hit.target; startSighting(hit.position) }
            return
        }
        let p = state.truth
        guard p.onSurface(t), !state.isRescued, !SeaChart.now.crossesBreakwater(state.boat.position, p.position) else { return }
        let d = p.position - state.boat.position
        let h = Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: run, sweep: Spotting.sweepWidth(w, t, lifeJacket: p.lifeJacket ? 1 : 0) * factor)
        if h > 0, state.random.chance(1 - exp(-h)) { state.falseSighting = false; startSighting(p.position) }
    }
    /// How far off it looks, in words the crew uses. By eye it can be a quarter out. GUESS.
    static func yards(_ meters: Double) -> (index: Int, meters: Double) {
        let i = Tuning.sightingYards.indices.min { abs(Tuning.sightingYards[$0] * 0.9144 - meters) < abs(Tuning.sightingYards[$1] * 0.9144 - meters) }!
        return (i, Tuning.sightingYards[i] * 0.9144)
    }
    func startSighting(_ spot: Vec) {
        let from = state.boat.position, bearing = from.bearing(to: spot)
        var r = SeededRandom(seed: state.seed &+ UInt64(state.clock)); let far = Self.yards(from.distance(to: spot) * r.uniform(0.75, 1.25))
        state.contacts = contacts + [Contact(boat: 0, time: state.clock, position: from + Vec.polar(bearing.rounded(), far.meters))]
        state.boat.spot = spot; state.boat.heading = bearing
        state.boat.leftOff = state.boat.phase == .searching ? state.plan.map { from - frame($0, state.clock) } : nil
        if state.boat.phase == .transit { state.track.append([state.boat.position]) }
        state.boat.phase = .investigating; state.boat.speedKnots = 6; state.boat.until = state.clock + state.random.uniform(2, 4) * 60
        let true_ = from.distance(to: spot)
        if state.story != nil, true_ > 1100 {
            // A boat or a raft shows up miles off. Then the crew gives the range in miles, and needs longer to get there.
            let miles = min(max((true_ * r.uniform(0.85, 1.15) / Unit.nm).rounded(), 1), 20)
            state.contacts![contacts.count - 1].position = from + Vec.polar(bearing.rounded(), miles * Unit.nm)
            state.boat.until = state.clock + max(120, true_ / (transitKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot))
            say("sightingFar", ["bearing": three(bearing), "miles": String(Int(miles))])
        } else { say("sighting", ["bearing": three(bearing), "range": Script.list("range")[far.index]]) }
    }
    /// The boat goes over to what it saw, and afterwards back to the place where it left the pattern.
    private func closeIn(_ dt: Double) {
        if !state.falseSighting { state.boat.spot = state.story == nil ? state.truth.position : place(of: state.boat.sighted ?? .person) }        // they have it in sight
        guard let goal = state.boat.spot ?? state.plan.flatMap({ p in state.boat.leftOff.map { frame(p, state.clock) + $0 } }) else { return }
        // Straight over, or around the end of a breakwater if one is in the way.
        let here = state.boat.position, way = SeaChart.now.crossesBreakwater(here, goal) ? Router.route(from: here, to: goal) ?? [goal] : [goal]
        let d = Router.length(from: here, way), left = max(state.boat.until - state.clock + dt, dt), step = d * min(dt / left, 1); guard d > 1 else { return }
        state.boat.heading = here.bearing(to: way[0]); state.boat.speedKnots = d / left / Unit.knot
        state.boat.position = here + (way[0] - here) * min(step / max(here.distance(to: way[0]), 1), 1)
    }
    func checked(_ what: String, isPaddler: Bool = false) {
        guard var c = state.contacts?.popLast() else { return }
        c.what = what; c.isPaddler = isPaddler; c.time = state.clock; c.position = state.boat.position; state.contacts!.append(c)
    }
    /// When the next false sighting comes. They keep well apart, whatever plans are sent in between.
    func nextFalse(after now: Double? = nil) -> Double {
        let gap = Tuning.falseSightingGap, last = (state.contacts ?? []).filter { $0.boat == 0 && ($0.what == nil || Script.list("junk").contains($0.what!)) }.map(\.time).max().map { max($0, now ?? 0) } ?? now
        return max(state.clock, last.map { $0 + gap } ?? 0) - log(max(state.random.unit(), 1e-9)) * (3600 / Tuning.falseSightingsPerHour - (last == nil ? 0 : gap))
    }
    /// What a false sighting turns out to be. All of the list comes up before any of it does again. Heather, January 1: "They found a bunch of
    /// old balloons 3 times for some reason".
    func nextJunk() -> String {
        let all = Script.list("junk"), times = all.map { j in (state.contacts ?? []).filter { $0.what == j }.count }, least = times.min() ?? 0
        return state.random.pick(zip(all, times).filter { $0.1 == least }.map(\.0))
    }
    private func resolveSighting() {
        if state.falseSighting {
            if state.boat.spot != nil {
                let what = nextJunk(); say("junk", ["junk": what]); checked(what); state.boat.spot = nil
                if let p = state.plan, let o = state.boat.leftOff {
                    let d = state.boat.position.distance(to: frame(p, state.clock) + o)
                    state.boat.until = state.clock + max(d / (searchKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot), 1); return
                }
            }
            state.boat.phase = .searching
            if state.boat.leftOff == nil, let p = state.plan { state.boat.position = clampToPath(p) }       // a case saved before build 8
            state.boat.leftOff = nil
            return
        }
        if state.story != nil, state.kind?.isOneSearch != true || state.boat.sighted == .toy && more.isOff { reached(state.boat.sighted ?? state.sought); return }
        let t = state.clock
        state.boat.position = state.truth.position; state.boat.speedKnots = 0
        let line = !state.truth.alive(t) ? "foundLost" : state.truth.exhaustion > t ? "foundWell" : "foundPoor"
        let id = say(line); checked("the \((state.kind ?? .kayak).person)", isPaddler: true)
        state.boat.phase = .recovering; state.boat.until = t + 5 * 60; state.boat.route = []
        begin(0, line == "foundLost" ? 2 : line == "foundWell" ? 0 : 1, call: id)
    }
    /// After a false alarm the boat rejoins its leg where it left it.
    private func clampToPath(_ p: SearchPlan) -> Vec {
        let f = frame(p, state.clock), last = state.track.last?.last ?? state.boat.position
        guard state.boat.leg > 0, state.boat.leg < p.path.count else { return last }
        let a = p.path[state.boat.leg - 1], b = p.path[state.boat.leg], ab = b - a, r = state.boat.position - f - a
        let k = min(max((r.x * ab.x + r.y * ab.y) / max(ab.length * ab.length, 1), 0), 1)
        return f + a + ab * k
    }

    // MARK: Orders

    /// The towing company is on Lake Michigan. None was found at Marquette.
    static let onlyLudington: Set<Order> = [.towboat]
    /// Orders that make sense now, with the reason when one is not available.
    public func available(_ o: Order) -> (allowed: Bool, note: String) { let a = allows(o); return (a.allowed, Script.shown(a.note)) }
    private func allows(_ o: Order) -> (allowed: Bool, note: String) {
        let b = state.boat
        if isClosed { return (false, "The case is closed.") }
        if Self.onlyLudington.contains(o), Coast.now.id != .ludington { return (false, "Not at this harbor yet.") }
        if o == .nearby { return nearbyAvailable() }
        if o == .nearbyJob { return jobAvailable() }
        if o == .pattern { return patternAvailable() }
        if let a = storyAvailable(o) { return a }
        switch o {
        case .resume: return resumeAvailable()
        case .medic: return medicAvailable()
        case .launch:
            if b.phase == .refueling { return (false, "Refueling. Ready at \(Clock.text(b.until)).") }
            return b.phase == .moored ? (true, launchNote) : (false, "Already under way.")
        case .search:
            if [.investigating, .recovering].contains(b.phase) { return (false, "The boat is checking a sighting.") }
            if b.phase == .returning || b.phase == .refueling { return (false, "The boat is heading in or refueling.") }
            return b.phase == .moored ? (false, "Launch the boat first.") : (true, state.plan == nil ? (b.phase == .standingBy && !b.route.isEmpty && scene != nil ? "29500 is heading for the \(sceneName)." : "29500 needs a plan.") : "Replaces the current plan.")
        case .broadcast:
            return state.log.broadcast == nil ? (true, "Asks every boat nearby to keep watch.") : (false, "Sent at \(Clock.text(state.log.broadcast!)).")
        case .county:
            return state.log.county == nil ? (true, "A car at a launch site can tell you who and when.") : (false, "Asked at \(Clock.text(state.log.county!)).\(state.messages.contains { ["car", "noCar"].contains($0.line) } ? "" : " They'll call back.")")
        case .patrol: return patrolAvailable(.sheriff)
        case .harborOne: return patrolAvailable(.city)
        case .locate: return linkAvailable()
        case .callBack, .forecast, .assist, .towboat, .sheriffTow, .helicopter, .deputies, .seek, .harborOffice, .phoneCompany, .airboat, .iceTeam, .ambulances, .updateHelo, .surgeon, .meet, .manifest, .lookout, .fireBoat, .replay, .retrace, .request1, .request2, .relieve, .standBy, .warn, .nearby, .nearbyJob, .pattern: return (false, "")
        case .recall where state.handover != nil: return bringInAvailable()
        case .recall:
            return [.standingBy, .transit, .searching].contains(b.phase) ? (true, "They refuel and can go again in about \(Int(Tuning.turnaroundMinutes)) minutes.") : (false, "The boat isn't out searching.")
        case .suspend:
            if b.phase == .investigating || b.phase == .recovering { return (false, "The boat is checking a sighting.") }
            // With two searches, one side being safe doesn't end the search for the other.
            if state.isRescued, !(state.kind?.hasTwoSearches == true && story.found != nil && story.raftFound == nil) { return (false, "Another boat has the \((state.kind ?? .kayak).person).") }
            return (true, "Ends the case. Sector will want to know why.")
        }
    }

    public func perform(_ o: Order) {
        guard available(o).allowed else { return }
        addressing(o) { carryOut(o) }; if ![.seek, .suspend, .callBack].contains(o) { expectAnswer(from: owesAnswer(o)) }
    }
    private func carryOut(_ o: Order) {
        defer { stamp(o) }
        let t = state.clock
        if o == .nearby { askNearby(); return }
        if o == .nearbyJob { giveJob(); return }
        if o == .pattern { return }        // see `send(_:to:)`
        if storyPerform(o) { return }
        switch o {
        case .medic: askLanding(boat: false)
        case .launch:
            if state.log.launched == nil { state.log.launched = t }
            say("launch")
            let seas = state.weather.seasFeet(t)
            if isTooRough { say("refuseWeather", ["seas": Self.feet(seas)]); return }
            state.boat.saidRough = isPastUsual ? true : nil
            state.boat.phase = .preparing; state.boat.until = t + launchMinutes * 60; state.boat.readyAt = nil; state.boat.owesClear = nil; state.trails?[0] = []
            schedule(.mustering, in: 5)
        case .resume: resumeSearch()
        case .search: break       // see `order(_:)`
        case .broadcast:
            state.log.broadcast = t; say("broadcast"); trafficHears()
            if storyBroadcast() { return }
            if state.truth.fate == .inWater, state.random.chance(state.isFirst ? 1 : 0.6) { schedule(.sighted, in: state.random.uniform(5, 16) * 60) }
        case .county:
            state.log.county = t; say("callCounty"); schedule(.countyRoger, in: 5)
            schedule(state.truth.fate == .neverLaunched ? .noCar : .car, in: state.random.uniform(14, 26) * 60)
        case .patrol: callPatrol(.sheriff)
        case .harborOne: callPatrol(.city)
        case .locate: askForLink()
        case .callBack, .forecast, .assist, .towboat, .sheriffTow, .helicopter, .deputies, .seek, .harborOffice, .phoneCompany, .airboat, .iceTeam, .ambulances, .updateHelo, .surgeon, .meet, .manifest, .lookout, .fireBoat, .replay, .retrace, .request1, .request2, .relieve, .standBy, .warn, .nearby, .nearbyJob, .pattern: break
        case .recall where state.handover != nil: askLanding(medic: false)
        case .recall:
            say("recall"); schedule(.returning, in: 5); goHome()
        case .suspend:
            let w = survivalWindow
            state.log.suspended = .init(time: t, unseen: belief.unseen, hoursInWater: w.hoursInWater.lowerBound, windowHours: w.survival.upperBound, ashore: belief.shareAshore)
            say("suspend"); say("suspendRoger"); close(.suspended)
        }
    }

    /// Why the crew would turn a plan down, or nil if they will take it.
    public func objection(to p: SearchPlan) -> String? { objectionLine(p).map { id, v in Script.pieces(id, v).1.map(\.text).joined() } }
    private func objectionLine(_ p: SearchPlan) -> (String, [String: String])? {
        let pts = groundTrack(p).points, c = SeaChart.now
        for (a, b) in zip(pts, pts.dropFirst()) where !c.isClear(from: a, to: b) { return ("refuseShoal", [:]) }
        guard Router.route(from: origin, to: pts[0]) != nil else { return ("refuseShoal", [:]) }
        if crossesSectors(p, except: .boat) { return ("refuseSectors", [:]) }
        let e = timing(p)
        let home = timeHome(from: pts.last!), seas = state.weather.seasFeet(state.clock), wait = state.boat.phase == .preparing ? max(0, state.boat.until - state.clock) : 0
        if e.transit - wait + e.search + home + 20 * 60 > crewHoursLeft * 3600 { return ("refuseHours", [:]) }
        let need = ((e.transit - wait + home) * Tuning.gallonsPerHour(transitKnots(seasFeet: seas)) + e.search * Tuning.gallonsPerHour(searchKnots(seasFeet: seas))) / 3600
        if need > Tuning.fuelGallons * (1 - Tuning.fuelReserve) - burned { return ("refuseFuel", [:]) }
        return nil
    }
    private var origin: Vec { state.boat.isOut ? state.boat.position : Place.dock }
    private func timing(_ p: SearchPlan) -> (transit: Double, search: Double) {
        let seas = state.weather.seasFeet(state.clock), start = frame(p, state.clock) + p.path[0]
        let wait = state.boat.phase == .preparing ? max(0, state.boat.until - state.clock) : 0
        return (wait + Router.time(from: origin, Router.route(from: origin, to: start) ?? [start], speed: transitKnots(seasFeet: seas) * Unit.knot),
                p.totalLength / (searchKnots(seasFeet: seas) * Unit.knot))
    }

    /// Send a search plan by radio. False if the crew refuses it.
    @discardableResult
    public func order(_ p: SearchPlan) -> Bool {
        let taken = addressing(.search) { give(p) }; if taken { expectAnswer(from: .rescue29) }; return taken
    }
    private func give(_ p: SearchPlan) -> Bool {
        guard available(.search).allowed else { return false }
        let f = frame(p, state.clock)
        say("search", place(f).merging(["pattern": Self.word(p.kind), "heading": three(p.heading)]) { a, _ in a })
        if let (id, v) = objectionLine(p) { state.log.refusals += 1; say(id, v); return false }
        // The chance is the plain one. How good the plan was is judged by what it adds to the aircraft's search, both plans at the same time.
        let advised = suggestion(), plain = chance(p), adds = chance(p, sparing: leavesOut)
        let best = advised.map { s in adds > 0.001 ? plain * chance(s.plan, sparing: leavesOut) / adds : chance(s.plan) } ?? 0
        state.log.plans.append(.init(time: state.clock, chance: plain, best: best, kind: p.kind, isOwn: suggestion().map { !Self.isSame($0.plan, p) } ?? true))
        state.plan = flown(p); state.boat.halted = nil; state.boat.resuming = nil
        schedule(.searchRoger, in: 5)
        if state.boat.phase != .preparing { headForSearch() }
        splitSoon(14)
        return true
    }
    static func word(_ k: PatternKind) -> String { Script.list("pattern")[PatternKind.allCases.firstIndex(of: k)!] }

    public func reply(_ i: Int) {
        guard let p = state.prompt, p.replies.indices.contains(i) else { return }
        addressing(state.messages[p.messageID].speaker) { answer(p, i) }
    }
    private func answer(_ p: Prompt, _ i: Int) {
        let r = p.replies[i]
        if isDecision(p) { noteWait(p) }
        state.prompt = nil; state.talk = nil
        defer { stamp() }
        if r.effect != .none { stayWith(p) }
        if r.tag?.hasPrefix("boatTo") == true { boatReply(r); return }
        if r.tag?.hasPrefix("ferry") == true { ferryReply(r); return }
        if r.tag == "charterAgain" { say(r.line); later("charterAgain", in: answerTime() + 3); return }
        if r.tag?.hasPrefix("team") == true { teamReply(r); return }
        if r.tag == "resume" { resumeSearch(); return }
        if r.tag == "resumeNew" { say(r.line); return }
        if r.tag?.hasPrefix("nearby") == true { nearbyReply(r); return }
        if r.tag?.hasPrefix("area.") == true { areaReply(r); return }
        if r.effect == .story { storyReply(r); return }
        if r.line != "medicAsk" { say(r.line) }        // that one needs its words filled in
        switch r.effect {
        case .none: break
        case .checkKayak: state.log.kayakChecked = state.clock; schedule(.kayakRoger, in: 4); schedule(.kayak, in: Tuning.kayakCheckMinutes * 60)
        case .countToTen: schedule(.counting, in: 12)
        case .square: state.boat.next = .expandingSquare
        case .tracks: state.boat.next = .parallelTrack
        case .beach: state.patrol?.nearKayak = false; state.patrol?.area = nil; later("patrolRoger", in: answerTime())
        case .kayakArea: state.patrol?.nearKayak = true; state.patrol?.area = nil; later("patrolRoger", in: answerTime())
        case .askView: schedule(.see, in: 12)
        case .ludington: callAmbulance(to: .ludington)
        case .pentwater: callAmbulance(to: .pentwater)
        case .manistee: callAmbulance(to: .manistee)
        case .sayAgain: schedule(.repeatCall, in: 5, p.messageID)
        default: phoneReply(r.effect)
        }
    }

    // MARK: Planning help

    /// Chance this plan finds a person who is in the water, and how long it takes.
    public func chance(_ p: SearchPlan) -> Double { chance(p, sparing: false) }
    /// `sparing` counts only what the others searching are likely to miss.
    private func chance(_ p: SearchPlan, sparing: Bool) -> Double { let t = midTime(p), s = sample(at: t); return evaluate(p, sample: sparing ? spared(s, at: t) : s) }
    /// `minutes` is for one pass.
    public func estimate(_ p: SearchPlan) -> (chance: Double, onScene: Double, minutes: Double, passes: Int) {
        let t = timing(p); return (chance(p), state.clock + t.transit, t.search / 60, flown(p).passes ?? 1)
    }
    private func midTime(_ p: SearchPlan) -> Double { let t = timing(p); return state.clock + t.transit + t.search / 2 }

    /// A few hundred guesses carried forward to a time, relative to the average drift.
    func likely(at t: Double) -> [(Vec, Double)] { sample(at: t) }
    private func sample(at t: Double) -> [(Vec, Double)] {
        let a = belief.afloat, step = max(1, a.count / 400)
        return stride(from: 0, to: a.count, by: step).map { i in
            let g = a[i], s = max(state.clock, min(g.separated, t))
            return (g.position + g.drifter.displacement(state.weather, s, t, from: g.position), g.weight)
        }
    }
    private func evaluate(_ p: SearchPlan, sample: [(Vec, Double)]) -> Double {
        let t = midTime(p), f = frame(p, t), hazard = hazards(p.path.map { $0 + f }, sweep: sweepWidth(at: t), sample)
        var total = 0.0, hit = 0.0
        for i in sample.indices { total += sample[i].1; hit += sample[i].1 * (1 - exp(-hazard[i])) }
        return total > 0 ? hit / total : 0
    }
    /// The same guesses with what the aircraft is about to look over counted as if it already had.
    private func spared(_ sample: [(Vec, Double)], at t: Double) -> [(Vec, Double)] {
        takenWater(at: t).reduce(sample) { s, a in zip(s, hazards(a.path, sweep: a.width, s)).map { ($0.0, $0.1 * exp(-$1)) } }
    }
    /// How surely a run along this line would spot each of them.
    func hazards(_ path: [Vec], sweep: Double, _ sample: [(Vec, Double)]) -> [Double] {
        var hazard = [Double](repeating: 0, count: sample.count)
        let s = sweep / Spotting.shape, peak = Tuning.detectionPeak, k = 1 / (s * 1.4142135624)
        // Along a straight leg the spotting curve has a closed form.
        for (a, b) in zip(path, path.dropFirst()) {
            let l = a.distance(to: b); guard l > 1 else { continue }
            let u = (b - a) * (1 / l), a0 = a
            for i in sample.indices {
                let d = sample[i].0 - a0, off = d.x * u.y - d.y * u.x
                if abs(off) > 5 * s { continue }
                let along = d.x * u.x + d.y * u.y
                hazard[i] += peak * exp(-off * off / (2 * s * s)) * 0.5 * (erf((l - along) * k) + erf(along * k))
            }
        }
        return hazard
    }

    func cachedSuggestionReset() { cachedSuggestion = nil }
    var likelyAxis: Double? { belief.summary()?.axis }
    /// Who the station is talking to while an order or a reply is given.
    var speakingTo: Speaker?
    /// The last suggestion leaves out the water others are about to search.
    private(set) var leavesOut = false
    private var cachedSuggestion: (time: Double, evidence: Int, phase: Boat.Phase, plan: SearchPlan, chance: Double)?
    /// The station's own recommendation, and the reason for it.
    /// The way a person is expected to drift over the next hour, from the wind alone, as a crew would work it out. North when
    /// there is next to no drift. The true drift is never used.
    public var driftHeading: Double {
        let d = expectedDrift(state.clock, state.clock + 3600, from: (Coast.now.tide == nil ? nil : datum) ?? kayak.position)
        return d.length < 90 ? 0 : normalizedDegrees(Vec.zero.bearing(to: d).rounded())
    }

    /// With the aircraft about to search too, each gets water of its own if that makes sense. Otherwise the boat is kept off what the aircraft is about to cover.
    public func suggestion() -> (plan: SearchPlan, chance: Double, why: String)? {
        if let c = cachedSuggestion, abs(c.time - state.clock) < 30, c.evidence == state.evidence.count, c.phase == state.boat.phase { return (c.plan, c.chance, why(c.plan)) }
        leavesOut = false
        guard var best = advise() else { return nil }
        let t = midTime(best.plan)
        if wouldSplit(best.plan, due: timing(best.plan).transit, sample: sample(at: t), at: t) { best.plan.around = .zero }
        else if !takenWater(at: t).isEmpty { leavesOut = true; if let b = advise() { best = b } else { leavesOut = false } }
        cachedSuggestion = (state.clock, state.evidence.count, state.boat.phase, best.plan, best.chance)
        return (best.plan, best.chance, why(best.plan))
    }
    private func advise() -> (plan: SearchPlan, chance: Double)? {
        guard let now = belief.summary() else { return nil }
        // Aim for where they will be when the boat gets there.
        let lead = SearchPlan(kind: .victorSierra, center: now.center, reference: state.clock, heading: driftHeading, spacing: Unit.nm)
        let t = midTime(lead), pts = leavesOut ? spared(sample(at: t), at: t) : sample(at: t)
        let total = pts.reduce(0) { $0 + $1.1 }; guard total > 0 else { return nil }
        let mean = pts.reduce(Vec.zero) { $0 + $1.0 * $1.1 } * (1 / total)
        let center = Drifter.expectedOrigin(state.sought, state.weather, state.clock, t, of: mean)
        let sweep = state.story != nil ? sweepWidth(at: t) : Spotting.sweepWidth(state.weather, t, lifeJacket: state.evidence.contains(.wearsLifeJacket(true)) ? 1 : 0.5)
        // An overdue boat, a ship's track and a single bearing are all lines, not circles.
        let near = state.kind?.isClose == true, isLong = state.kind == .overdue || state.kind == .hoax && story.known.isEmpty || state.kind == .overboard && story.known.isEmpty
        var options: [SearchPlan] = []
        for r in state.kind?.isClose == true ? [0.1, 0.15, 0.2, 0.3] : isLong ? [1, 2, 3] : [0.5, 0.75, 1, 1.5, 2] { options.append(SearchPlan(kind: .victorSierra, center: center, reference: state.clock, heading: driftHeading, spacing: r * Unit.nm)) }
        for k in [1.0, 1.5, 2.2] { for legs in [3.0, 4, 5, 6] {
            let s = nice(sweep * k); options.append(SearchPlan(kind: .expandingSquare, center: center, reference: state.clock, heading: now.axis.rounded(), spacing: s, width: s * legs))
        } }
        for k in [1.0, 1.5, 2.2, 3.2] { for m in [1.6, 2.4, 3.2] { for n in [1.6, 2.4, 3.2] {
            let s = nice(sweep * k), len = nice(max(now.along * m, near ? 300 : 1000)), wid = max(nice(max(now.across, near ? 60 : 200) * n), s * 2)
            options.append(SearchPlan(kind: .parallelTrack, center: center, reference: state.clock, heading: now.axis.rounded(), spacing: s, length: len, width: wid))
        } } }
        // Along the route of an overdue boat: a few long lanes, out and back. SOURCE: SAR Addendum M16130.2D, figure H-35, Trackline Single-Unit Return.
        if isLong { for l in [8.0, 12, 16, 20] { for lanes in [2.0, 3, 4] { for k in [0.7, 1, 1.5] {
            let s = nice(sweep * k); options.append(SearchPlan(kind: .parallelTrack, center: center, reference: state.clock, heading: now.axis.rounded(), spacing: s, length: l * Unit.nm, width: s * lanes))
        } } } }
        if near { for l in [300.0, 500, 800] { for w in [200.0, 300, 400] {
            options.append(SearchPlan(kind: .parallelTrack, center: center, reference: state.clock, heading: now.axis.rounded(), spacing: 0.05 * Unit.nm, length: l, width: w))
        } } }
        let budget = (isLong ? 200 : 75.0) * 60, least = near ? 3.0 * 60 : 10 * 60
        var best: (SearchPlan, Double, Double)?
        // Off the breakwater a few hundred metres is a long way, so there the plan moves out only as far as it has to.
        // There it may also move away from the breakwater, on either side of it.
        let light = Place.breakwaterLight, out = Story.beside(light, along: 0, out: 1) - light
        for shift in near ? [Vec.zero, Vec(-150, 0), Vec(-300, 0)] + [60.0, 120, 180, 260, -50, -100, -160, -220].map({ out * $0 }) : [.zero, Vec(-1200, 0)] {
            for var p in options {
                // If the plan touches shoal water, try it a little farther offshore.
                p.center += shift
                guard (least...budget).contains(timing(p).search), objectionLine(p) == nil else { continue }
                let c = evaluate(p, sample: pts), score = c - 0.02 * timing(p).search / 3600
                // The first case teaches Victor Sierra, so it gets the nod when it is close, above all one with room for both passes.
                let bonus = p.kind == .victorSierra ? (state.isFirst && state.log.plans.isEmpty ? (flown(p).passes == 2 ? 3.0 : 1.5) : 1.05) : 1
                if best == nil || score * bonus > best!.2 { best = (p, c, score * bonus) }
            }
            if best != nil, !near { break }
        }
        return best.map { ($0.0, $0.1) }
    }
    func nice(_ m: Double) -> Double { max((m / (0.05 * Unit.nm)).rounded(), 1) * 0.05 * Unit.nm }
    private func why(_ p: SearchPlan) -> String {
        if state.story != nil { return storyWhy(p) }
        let s = belief.summary()
        let size = s.map { String(format: "%.1f by %.1f miles", $0.along * 4 / Unit.nm, $0.across * 4 / Unit.nm) } ?? "wide"
        let gone = (belief.unseen < 0.97 ? " Water you've already searched counts for less, so the center has moved." : "") + teamWhy(p)
        switch p.kind {
        case .victorSierra: return "The likely area is about \(size). A Victor Sierra crosses the best estimate three times, where they are most likely to be. The first leg points the way they are drifting.\(flown(p).passes == 2 ? " The crew then turns thirty degrees right and runs it again." : "") The pattern drifts with the marker buoy, just as a person would, so it looks stretched on the chart.\(gone)"
        case .expandingSquare: return "The likely area is about \(size). An expanding square covers the middle closely first, then works outward.\(gone)"
        case .parallelTrack: return "The likely area is about \(size), too wide to trust one point. Parallel tracks cover it evenly, along the way they would have drifted.\(gone)"
        }
    }

    // MARK: Events

    private func handle(_ s: Scheduled) {
        let t = state.truth, r = Script.lists
        switch s.event {
        case .kayak:
            let age = (t.kayakFound - t.separated) / 60, w = age < 55 ? 0 : age < 110 ? 1 : 2
            let worn = t.lifeJacket || t.fate == .neverLaunched
            say("kayak", ["paddle": r["paddle"]![t.separated.truncatingRemainder(dividingBy: 2) < 1 ? 0 : 1], "jacket": r["jacket"]![worn ? 0 : 1], "water": r["water"]![w]])
            offerRoger("rogerKayak", "Thank them")
            learn(.emptyFor([0...4200, 2400...7800, 5400...18000][w].map60()), worn ? .emptyFor(0...18000) : .wearsLifeJacket(false))
        case .kayakRoger: say("kayakRoger")
        case .relayRoger: say("relayRoger")
        case .countyRoger: say("countyRoger")
        case .car:
            let slip = t.launchTime - 300
            say("car", ["site": Script.list("launch")[t.launchSite], "time": Clock.text(slip)])
            offerRoger("rogerCounty", "Thank County")
            learn(.launched(at: Truth.sites[t.launchSite], time: slip)); schedule(.family, in: state.random.uniform(6, 14) * 60)
        case .family:
            say("family", ["habit": Script.list("habit")[t.lifeJacket ? 0 : 1], "clothes": Script.list("clothes")[t.clothing == .wetsuit ? 0 : 1]])
            offerRoger("rogerCounty", "Thank County"); learn(.wearsLifeJacket(t.lifeJacket))
        case .noCar: say("noCar"); offerRoger("rogerCounty", "Thank County"); schedule(.wasHome, in: state.random.uniform(20, 50) * 60)
        case .safe:
            guard state.boat.phase != .investigating, !state.isRescued else { return }
            say("safe"); close(state.story != nil && state.truth.exhaustion < state.clock ? .foundPoor : .safeAshore)
        case .wasHome: say("wasHome"); close(.neverLaunched)
        case .sighted:
            let marks = [Place.harborEntrance, Place.farLight], i = marks[0].distance(to: t.seenPoint) < marks[1].distance(to: t.seenPoint) ? 0 : 1
            let miles = min(max((marks[i].distance(to: t.seenPoint) / Unit.nm).rounded(), 2), 20), d = Int((marks[i].bearing(to: t.seenPoint) / 45).rounded()) % 8
            let at = (t.seenTime / 600).rounded() * 600
            say("sighted", ["time": Clock.text(at), "miles": String(Int(miles)), "direction": Script.list("direction")[d], "mark": Script.list("mark")[i]])
            offerRoger("rogerKestrel", "Thank them")
            learn(.seen(at: marks[i] + Vec.polar(Double(d) * 45, miles * Unit.nm), time: at, error: 1200))
        case .mustering:
            if state.boat.phase == .preparing { say(state.boat.saidRough == true ? "roughGo" : "mustering", (state.boat.saidRough == true ? ["seas": Self.feet(state.weather.seasFeet(state.clock))] : [:]).merging(["minutes": String(max(1, Int(((state.boat.until - state.clock) / 60).rounded())))]) { a, _ in a }) }
        case .searchRoger:
            if let p = state.plan, [.preparing, .transit].contains(state.boat.phase) { if timing(p).transit < Tuning.nearlyThere { say("searchRogerNear", ["pattern": Self.word(p.kind)]) } else { say("searchRoger", ["pattern": Self.word(p.kind), "time": Clock.text(state.clock + timing(p).transit)]) } }
        case .returning: say("returning")
        case .suspendRoger: say("suspendRoger")
        case .mayday, .counting, .see, .repeatCall: handleRadio(s)
        case .patrolAnswer, .patrolStatus: handlePatrol(s.event, s.value)
        case .medicYes, .medicTell, .medicRoger: handleMedic(s.event)
        case .story where s.tag?.hasPrefix("nearby") == true: nearbyEvent(s.tag!)
        case .story: if let g = s.tag, ["shipAnswer", "charterAnswer", "ladyAnswer", "charterAgain"].contains(g) { trafficEvent(g) } else { storyEvent(s.tag ?? "") }
        default: handlePhone(s)
        }
    }
    func offerRoger(_ line: String, _ label: String) { ask(state.messages.last!.id, [Reply(label: label, line: line, effect: .none)]) }

    // MARK: The paddler's radio (build 2)

    private func scheduleRadioEvents() {
        guard state.truth.fate == .inWater else { return }
        if state.truth.phoneUntil != nil { state.phone = PhoneCall(); schedule(.phoneCall, in: state.random.uniform(6, 35) * 60) }
        guard state.truth.hasRadio else { return }
        schedule(.mayday, in: state.random.uniform(18, 45) * 60)
    }
    private func handleRadio(_ s: Scheduled) {
        let t = state.truth, now = state.clock
        if s.event == .repeatCall {
            guard let m = state.clean[s.value] else { return }
            say(m, again: true); return
        }
        guard t.ashoreAt == nil, now < t.exhaustion, state.outcome == nil, !state.isRescued else { return }
        let q = RadioPath.quality(from: t.position, height: 0.5, watts: 5, seed: state.seed)
        switch s.event {
        case .mayday:
            guard q > 0.12 else { schedule(.mayday, in: state.random.uniform(8, 15) * 60); return }
            let id = say("mayday"); takeBearings(q, long: false)
            ask(id, [Reply(label: "Ask for a count to ten", line: "askCount", effect: .countToTen), Reply(label: "Ask what they can see", line: "askSee", effect: .askView)])
        case .counting:
            let id = say("counting"); takeBearings(q, long: true)
            ask(id, (canTalkMore ? [Reply(label: "Ask what they can see", line: "askSee", effect: .askView)] : []) + [Reply(label: "Tell them help is coming", line: "rogerPaddler", effect: .none)])
        case .see:
            let light = t.position.distance(to: Place.farLight) < 7 * Unit.nm, shore = Coast.now.id == .ludington ? SeaChart.now.depth(t.position + Vec(2500, 0)) == 0 : SeaChart.now.toLand(t.position) < 2500
            let id = say("see", ["view": Script.list("view")[shore ? 1 : light ? 0 : 2]]); takeBearings(q, long: false)
            ask(id, (canTalkMore ? [Reply(label: "Ask for a count to ten", line: "askCount", effect: .countToTen)] : []) + [Reply(label: "Tell them help is coming", line: "rogerPaddler", effect: .none)])
        default: break
        }
    }
    /// Cold hands and a wet handheld only manage a few calls, so choose what to ask.
    private var canTalkMore: Bool { state.messages.filter { $0.speaker == .paddler }.count < Tuning.paddlerCalls }
    private func takeBearings(_ q: Double, long: Bool) {
        let e = long ? Tuning.bearingError : Tuning.bearingErrorShortCall
        var found: [Evidence] = []
        for (i, tower) in [Place.southTower, Place.northTower].enumerated() {
            let quality = RadioPath.quality(from: state.truth.position, to: tower, height: 0.5, watts: 5, seed: state.seed &+ UInt64(i))
            guard quality > 0.12 else { continue }
            let b = normalizedDegrees(tower.bearing(to: state.truth.position) + state.random.gaussian(0, e)).rounded()
            say("bearing", ["tower": Script.list("tower")[i], "bearing": three(b)])
            found.append(.bearing(from: tower, degrees: b, time: state.clock, error: e))
        }
        if !found.isEmpty { state.evidence += found; rebuildBelief() }
    }

    // MARK: Talking

    @discardableResult
    func say(_ line: String, _ values: [String: String] = [:]) -> Int {
        let line = Script.variant(line, state.kind), (speaker, pieces) = Script.pieces(line, values)
        return say(Message(id: state.messages.count, time: state.clock, speaker: speaker, line: line, pieces: pieces, quality: 1, lost: []), again: false)
    }
    @discardableResult
    private func say(_ m: Message, again: Bool) -> Int {
        var quality = 1.0, lost: [Int] = []
        if state.edition != .kayak {
            quality = RadioPath.quality(state, m.speaker)
            if again { quality = min(1, max(quality, 0.45) + 0.15) }
            // A weak signal drops whole stretches. The first piece usually gets through, so you know who is calling.
            let drop = max(0, (0.65 - quality) * 1.5)
            for i in m.pieces.indices where i > 0 && Script.spoken(m.pieces[i].text).count > 0 && state.random.chance(drop) { lost.append(i) }
        }
        // A time that is hard to hear is read one digit at a time.
        let pieces = again || quality < 0.65 ? Script.slowly(m.pieces) : m.pieces
        let m = Message(id: m.id, time: m.time, speaker: m.speaker, line: m.line, pieces: pieces, quality: m.quality, lost: m.lost, to: m.speaker == .station ? Script.addressee(m.line) ?? speakingTo : nil)
        let id = state.messages.count
        let clean = Message(id: id, time: state.clock, speaker: m.speaker, line: m.line, pieces: m.pieces, quality: 1, lost: [], to: m.to)
        state.messages.append(Message(id: id, time: state.clock, speaker: m.speaker, line: m.line, pieces: m.pieces, quality: quality, lost: lost, to: m.to))
        if !lost.isEmpty { state.clean[id] = clean }
        if m.speaker != .station { state.calls += 1; if let c = state.called, party(c.who) == party(m.speaker) { state.called = nil } }
        return id
    }
    func close(_ o: Outcome) {
        if holdsForWreck(o) { return }
        if o != .relieved { releaseAtTheEnd() }
        closeOut(o)
        state.outcome = o; state.closed = state.clock; state.prompt = nil; state.waiting = nil; state.queue = []; state.plan = nil
    }

    func three(_ d: Double) -> String { String(format: "%03d", Int(d.rounded()) % 360) }
    private func count(_ n: Double) -> String { String(min(max(Int(n.rounded()), 1), 20)) }
    static func feet(_ h: Double) -> String { h < 1.5 ? "under 2 feet" : "\(min(Int(h.rounded()), 12)) feet" }
    func place(_ p: Vec) -> [String: String] { let (a, b) = Clock.coordinate(p); return ["lat": a, "lon": b] }

    #if DEBUG
    /// For the balance tool and tests only.
    var truthForTesting: Truth { get { state.truth } set { state.truth = newValue } }
    #endif
}

private extension ClosedRange where Bound == Int { func map60() -> ClosedRange<Double> { Double(lowerBound)...Double(upperBound) } }

public enum Clock {
    /// 24-hour time, as on the radio.
    public static func text(_ t: Double) -> String {
        let m = (Int((t / 60).rounded(.down)) % 1440 + 1440) % 1440; return String(format: "%02d%02d", m / 60, m % 60)
    }
    /// Degrees and decimal minutes, spoken digit by digit.
    public static func coordinate(_ p: Vec, places: Int = 1) -> (String, String) {
        let k = places == 1 ? 10 : 100
        func f(_ v: Double, _ width: Int) -> String {
            var parts = Int((v * 60 * Double(k)).rounded()); let d = parts / (60 * k); parts %= 60 * k
            return String(format: "%0\(width)d %02d.%0\(places)d", d, parts / k, parts % k)
        }
        let c = SeaChart.now.coordinate(p)
        return (f(c.latitude, 2), f(-c.longitude, 2))
    }
}
