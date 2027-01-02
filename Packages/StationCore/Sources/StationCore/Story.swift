import Foundation

/// Everything the five newer kinds of case need beside `Truth`, both what is hidden and what the station has been told.
///
/// `Truth` keeps its shape. In these cases `person` and `position` are the thing being looked for: the swimmer, the person who
/// missed the raft, the sailboat, the boat with the dead engine, or the ice floe. `kayakPosition` is the first place reported.
struct Story: Codable, Equatable {
    var target: Target
    /// How many people the case is about.
    var people: Int
    /// Questions already asked, and orders already used, by tag.
    var used: [String] = []
    /// Places the station has been given for it, newest last: the 90 percent circle and the time it was true.
    var known: [Known] = []
    struct Known: Codable, Equatable { var position: Vec, radius: Double, time: Double }
    var assets: [Asset] = []
    var heloSweeps: [Sweep] = []
    // Added in build 11. Optional, so older saves still open.
    /// What the aircraft was last told: where to look, and for what. It works from this until the station updates it.
    var brief: Brief?
    struct Brief: Codable, Equatable { var center: Vec, time: Double, long: Double, wide: Double, axis: Double, sought: Target, news: String; var clear: Clear?
        /// The pattern that the player gave it. Without one the crew lays lanes over the whole area. Added after build 23.
        var plan: SearchPlan?
    }
    var heloTrail: [Vec]?
    /// Rescue 6033 with someone in sight, then with people aboard, and what is kept of that.
    var hold: Hold?, lift: Lift?, air: Air?
    /// The aircraft leading 29500 in. Added after build 22.
    var lead: Lead?
    /// The flooding boat goes down slowly enough for 29500 to get there. Then when the pump is running, and whether it is keeping up.
    var isSlow: Bool?, pumpAt: Double?, pumped: Bool?
    /// The same from the aircraft. Added in build 22.
    var airPump: AirPump?
    /// Low on fuel, and the stop for more. Added after build 22.
    var fuel: Fuel?
    /// A civilian medical helicopter meeting the aircraft at an airport.
    var medevac: Medevac?
    /// When the thing in `Truth`, and the raft, were reached.
    var found: Double?, raftFound: Double?, aboard = 0, worst: Int?
    /// It is known exactly where they are, so nobody has to search.
    var isLocated = false
    /// Tied to a rescue boat, so it no longer drifts.
    var isSecured = false

    // Engine dead, storm coming
    var stormAt = 0.0, holds = false, tugAnswers = false, choice: Choice?, parted: Double?, told: Double?
    struct Choice: Codable, Equatable { var isTow: Bool, landing: Landing, at: Double }
    // Swept off the breakwater
    /// Which caller can see the swimmer now: 0 is by the light, 1 is on the beach. Each says a side; the one who can see is right.
    var isLakeSide = true, watcher = 0, hasRing = false, deputiesAt: String?, deputiesDue: Double?
    // Boat taking on water
    /// Little Creek: when the tide sets the boat against the bridge-tunnel, and whether the station knows. Optional, so older saves still open.
    var pinned: Double?, toldPinned: Bool?
    var turns = 0, sinks = 0.0, lostTouch: Double?, seeking: Target?, raftSpot: Known?, debris: Known?
    // Overdue sailboat
    var departed = 0.0, broke = 0.0, speed = 0.0, harbor: Landing?, knowsDeparture = false, seen: Known?, isMichiganSide: Bool?, phoneAt: Double?
    /// When an ambulance is due at the station's dock for the ones already found.
    var early: Double?
    /// Seconds the boat waited at the dock for one.
    var dockWait: Double?
    /// The aircraft over the overdue sailboat. Added in build 11.
    var sail: Sail?
    /// The aircraft waiting for the station to let it go. Added in build 13.
    var release: Release?
    // Ice fishermen
    var breaks = 0.0, off = 0, isTogether = false, inWater: Double?, lost = 0, staged: Double?
    /// Someone is watching the floe, and when the aircraft was talked in to it. Added in build 19.
    var inSight: Bool?, guided: Double?

    /// The six newest kinds. Added in build 14, so optional.
    var more: More?
    // Little Creek's own cases
    var bay: Bay?

    var remaining: Int { people - off - lost }
}

/// A helper the station asks for but does not steer: a helicopter, a tow, the county's airboat, an ice team.
public struct Asset: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case helicopter, towboat, tug, sheriff, airboat, iceTeam, goodBoat, fireBoat, searchShip, cutter, lifeboat47, response45, secondBoat, secondAircraft
        public var isAircraft: Bool { self == .helicopter || self == .secondAircraft }
    }
    public enum Phase: String, Codable, Sendable { case getting, coming, searching, working, leaving, waiting, gone }
    public let kind: Kind
    public internal(set) var phase = Phase.getting, position: Vec, heading = 270.0, speedKnots = 0.0
    var until = 0.0, route: [Vec] = [], plan: SearchPlan?, leg = 0, since: Double?, sighted: Target?
    init(_ k: Kind, at p: Vec, until: Double) { kind = k; position = p; self.until = until }
    /// Something to draw on the chart.
    public var isOut: Bool { ![.getting, .gone].contains(phase) }
    public var name: String {
        switch kind { case .helicopter: "RESCUE 6033"; case .towboat: "MUSKEGON TOW"; case .tug: Script.shown("TUG LAKE RUNNER"); case .sheriff: "MARINE PATROL"; case .airboat: "COUNTY AIRBOAT"; case .iceTeam: "ICE TEAM"; case .goodBoat: "BLUE HERON"; case .fireBoat: "HARBOR ONE"; case .searchShip: "THOMAS HARLAN"; case .cutter: "CUTTER PETREL"; case .lifeboat47: Neighbor.Home.manistee.name; case .response45: Neighbor.Home.muskegon.name; case .secondBoat: Neighbor.Home.boat2.name; case .secondAircraft: Neighbor.Home.air2.name }
    }
}

extension Tuning {
    // MARK: The five newer cases
    /// SOURCE: SAR Addendum M16130.2D: search aircraft are ready within 30 minutes (B-0); a hoist basket; about 125 knots and six hours
    /// aloft (table 5-6). Ten to twenty five minutes to get away and four minutes a hoist are GUESSES.
    /// Closer than this, a crew says that it is on its way and calls again on scene, without a time. GUESS.
    static let nearlyThere = 5 * 60.0
    static let heloReady = 12.0...28.0, heloKnots = 125.0, heloSearchKnots = 80.0, heloHours = 3.5, hoistMinutes = 4.0
    /// Air Station Traverse City.
    static var heloHome: Vec { Place.airStation }
    /// SOURCE for how careful towing in a sea has to be: Boat Crew Seamanship Manual M16114.5C, chapter 17. The speeds are GUESSES.
    static func towKnots(seasFeet s: Double) -> Double { s < 2 ? 9 : s < 4 ? 7 : 5 }
    static let towRigMinutes = 8.0, takeOffMinutes = 6.0, partedPerHour = 1.5     // GUESS
    /// Who would really tow at Ludington. No tug or towing company was found based there. SOURCE for the nearest commercial tow boat:
    /// it is on the Muskegon channel and covers Muskegon and Grand Haven (boatingindustry.com, p=9568). SOURCE for the sheriff's boat:
    /// it brought in a powerless 23-foot boat with four aboard from two miles off (Mason County Press, May 26, 2024). SOURCE for tugs:
    /// they push barges in and out of the port (Mason County Press, April 19 and July 24, 2026). A tug answering the call is a GUESS, and
    /// so are all the speeds, limits and odds here. Names are invented.
    static let muskegon = Place.c.position(latitude: 43.2273, longitude: -86.3465)
    static func towHelp(_ k: Asset.Kind) -> (ready: Double, knots: Double, windLimit: Double, seaLimit: Double) {
        switch k { case .tug: (15, 11, 38, 10); case .sheriff: (10, 26, 22, 4); default: (20, 24, 27, 6) }
    }
    static let tugInPort = 0.45, towboatFree = 0.85, sheriffReachNM = 6.0
    /// Minutes a tired swimmer without a life jacket lasts in breaking waves. SOURCE for the idea: cold incapacitation takes 5 to 30
    /// minutes (SAR Addendum, cold water notes). The exact range is a GUESS. Something that floats makes it several times longer.
    static let roughSwim = 14.0...38.0, ringFactor = 3.5
    static let deputyMinutes = 6.0...11.0                                          // GUESS
    /// SOURCE: ice skiffs go only to a known place and not in waves above 2 feet (SAR Addendum, 4.9). The reach is a GUESS.
    static let iceTeamMinutes = 18.0, iceTeamReach = 550.0, iceTeamTrip = 11.0, iceTeamSeats = 2
    /// SOURCE: sheriffs' airboats took 2 to 4 people a trip in Saginaw Bay (2023) and Lake Erie (2022). Reach, wind and times are GUESSES.
    static let airboatMinutes = 24.0, airboatReach = 3200.0, airboatTrip = 14.0, airboatSeats = 3, airboatWindKnots = 24.0, airboatFree = 0.75
}

extension Story {
    static var c: SeaChart { SeaChart.now }
    static var isHome: Bool { Coast.now.id == .ludington }
    /// Metres to the shore from a place on the lake.
    static func toShore(_ p: Vec) -> Double { isHome ? c.shoreX(p.y) - p.x : c.toLand(p) }
    static let manitowoc = Place.c.position(latitude: 44.0915, longitude: -87.6350)

    /// Draws cases until a believable one appears. With a weekly event's recorded weather only the hour, the place and the people are drawn.
    static func generate(_ kind: CaseKind, _ r: inout SeededRandom, weather: Weather? = nil) -> (weather: Weather, truth: Truth, story: Story, opened: Double) {
        while true {
            let made: (Weather, Truth, Story, Double)?
            switch kind {
            case .disabled: made = disabled(&r, weather)
            case .breakwater: made = breakwater(&r, weather)
            case .sinking: made = sinking(&r, weather)
            case .overdue: made = overdue(&r)
            case .ice: made = ice(&r)
            case .tug, .pier, .floatie, .fire, .hoax, .overboard: made = newer(kind, &r)
            case .kayak: preconditionFailure("The kayak has its own start")
            default: made = bay(kind, &r, weather)
            }
            if let m = made { return m }
        }
    }
    /// Two days of wind that follows `speed` and `from`, given by the hour.
    static func weather(_ r: inout SeededRandom, month: Int, visibility: Double, _ speed: (Double) -> Double, from: (Double) -> Double) -> Weather {
        let c = (Coast.now.id == .littlecreek ? Coast.now.climate : Tuning.climate)[month - 1]; var s: [Double] = [], f: [Double] = []
        for h in 0...48 { s.append(max(speed(Double(h)) + r.gaussian(0, 0.6), 1)); f.append(normalizedDegrees(from(Double(h)) + r.gaussian(0, 4))) }
        return Weather(month: month, day: Int(r.uniform(1, 28.99)), speedKnots: s, fromDegrees: f, waterC: min(max(r.gaussian(c.mean, c.sd), c.low), c.high), visibilityNM: visibility)
    }
    static func truth(_ target: Target, at p: Vec, _ r: inout SeededRandom, opened: Double, since: Double, reported: Vec, jacket: Bool = true, current: Double = 1) -> Truth {
        let v = Vec(r.gaussian(0, Tuning.currentResidual), r.gaussian(0, Tuning.currentResidual)) * current
        let d = Drifter(target == .person && jacket ? .personInJacket : target.leeway, current: v, &r), raft = Drifter(.raft, current: v, &r)
        return Truth(fate: .inWater, launchSite: 0, launchTime: opened, separated: since, separation: p, kayakFound: opened, kayakPosition: reported, seenPoint: p, seenTime: opened,
                     person: d, lifeJacket: jacket, clothing: .street, hasRadio: false, exhaustion: 1e9, death: 1e9, position: p, ashoreAt: nil, kayak: raft, phoneUntil: nil)
    }
    static func minute(_ t: Double) -> Double { (t / 60).rounded() * 60 }

    private static func disabled(_ r: inout SeededRandom, _ given: Weather?) -> (Weather, Truth, Story, Double)? {
        let sea = Coast.now.event?.offing, open = minute(r.uniform(sea == nil ? 12 : 9, 16) * 3600), storm = open / 3600 + r.uniform(1.4, 4.6), base = r.uniform(7, 12), peak = r.uniform(31, 36)
        let first = r.uniform(190, 235), later = r.uniform(270, 310)
        // A line of storms: half an hour from a breeze to a gale, and several hours of it.
        func rise(_ h: Double) -> Double { min(max((h - storm + 0.7) / 1.0, 0), 1) }
        let w = given ?? weather(&r, month: r.pick([6, 7, 7, 8, 8, 9]), visibility: 8) { base + (peak - base) * rise($0) } from: { first + (later - first) * rise($0) }
        let p = Place.harborEntrance + (sea.map { Vec.polar(r.uniform($0.arc.lowerBound, $0.arc.upperBound), r.uniform($0.miles.lowerBound, $0.miles.upperBound) * Unit.nm) } ?? Vec.polar(isHome ? r.uniform(225, 330) : r.uniform(-10, 85), r.uniform(4, 13) * Unit.nm))
        guard c.startsCases(p), c.depth(p) > 6, toShore(p) > sea?.clear ?? 5500, Router.route(from: Place.harborEntrance, to: p) != nil, w.seasFeet(open) < (sea == nil ? 3 : 4) else { return nil }
        guard let s = stride(from: open, to: open + 8 * 3600, by: 60).first(where: { w.windKnots($0) > Tuning.stormKnots }), s > open + 70 * 60 else { return nil }
        var story = Story(target: .powerboat, people: Int(r.uniform(2, 5.99)))
        story.stormAt = s; story.tugAnswers = r.chance(Tuning.tugInPort)
        story.known = [Known(position: p, radius: 60, time: open)]
        return (w, truth(.powerboat, at: p, &r, opened: open, since: open, reported: p), story, open)
    }

    /// A place beside the outer leg of the north breakwater, or of Marquette's: so far from the light toward the shore, and so far out into the lake.
    /// A negative `out` is on the harbor side.
    static func beside(_ light: Vec, along: Double, out: Double) -> Vec {
        if let b = Coast.now.event?.beside { return b(light, along, out) }
        // Marquette's breakwater runs out from the north, with the lake to the east of it.
        let home = Coast.now.id == .ludington, a = (home ? Place.breakwaters[0][1] : Place.marquetteWalls.lines[0][1]) - light, u = a * (1 / a.length); return light + u * along + Vec(-u.y, u.x) * (home ? out : -out)
    }

    private static func breakwater(_ r: inout SeededRandom, _ given: Weather?) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(16, 22), from = r.uniform(205, 255), open = minute(r.uniform(12, 18) * 3600)
        let w = given ?? weather(&r, month: r.pick([6, 7, 8, 9, 9, 10]), visibility: 8) { _ in wind } from: { _ in from }
        guard (3.4...5.2).contains(w.seasFeet(open)), w.seasFeet(open + 2 * 3600) < 5.6, w.windKnots(open) < 23 else { return nil }
        let lake = r.chance(0.6), light = Place.breakwaterLight
        let p = beside(light, along: r.uniform(60, 420), out: lake ? r.uniform(60, 190) : -r.uniform(12, 30))
        guard c.depth(p) > 2 || Coast.now.event != nil && c.isWater(p) else { return nil }
        let since = open - r.uniform(100, 200)
        var t = truth(.person, at: p, &r, opened: open, since: since, reported: beside(light, along: 200, out: 0), jacket: false, current: 0.4)
        // Inside the breakwater the water is sheltered, and they are holding on to the rocks.
        if !lake { t.person.isStill = true }
        let last = r.uniform(Tuning.roughSwim.lowerBound, Tuning.roughSwim.upperBound) * 60 * min(max(w.waterC / 18, 0.6), 1.15) * (lake ? 1 : 1.5)
        t.exhaustion = since + last * 0.75; t.death = since + last; t.position = p + t.person.displacement(w, since, open, from: p)
        // Nobody is ashore already when the call comes.
        if Coast.now.event != nil, !c.isWater(t.position) { return nil }
        // The waves run along the breakwater toward the beach, not through it.
        guard !(1...12).contains(where: { c.crossesBreakwater(p, p + t.person.displacement(w, since, since + Double($0) * 900, from: p)) }) else { return nil }
        var story = Story(target: .person, people: 1)
        story.isLakeSide = lake; story.watcher = r.chance(0.5) ? 0 : 1
        return (w, t, story, open)
    }

    /// The places a skipper gives a distance from: the harbor, and Big Sable Light or Granite Island. They stand in this order in the word list "mark".
    static var marks: [Vec] { Coast.now.event?.marks ?? [Place.harborEntrance, Coast.now.id == .marquette ? granite : Place.farLight] }
    /// SOURCE for its light's position: Coast Pilot 6, chapter 13.
    private static let granite = SeaChart.marquette.position(latitude: 46.72083, longitude: -87.41139)

    /// Little Creek: a boat taking on water near the bridge-tunnel, with the tide carrying it. Usually it is carried onto the bridge.
    /// SOURCE for the idea: a boat taking on water and adrift by the Chesapeake Bay Bridge-Tunnel, December 4, 2022 (docs/SOURCES.md). The people, the boat and
    /// the numbers are invented.
    private static func sinkingAtTheBridge(_ r: inout SeededRandom, _ given: Weather?) -> (Weather, Truth, Story, Double)? {
        let coast = Coast.now, wind = r.uniform(8, 16), from = r.uniform(0, 360), open = minute(r.uniform(8, 15.5) * 3600)
        let w = given ?? weather(&r, month: r.pick([4, 5, 6, 7, 8, 9, 10, 11, 12, 12]), visibility: r.pick([10, 8, 6])) { _ in wind } from: { _ in from }
        guard w.seasFeet(open) < 4.2, w.seasFeet(open + 5 * 3600) < 4.8 else { return nil }
        // Most of them flood slowly enough to be carried somewhere, and most of those onto the bridge. The odds are a GUESS.
        let slow = r.chance(0.65), jacket = r.chance(0.5), meets = slow && r.chance(0.75)
        var sinks = open + (slow ? r.uniform(60, 105) : r.uniform(8, 20)) * 60
        let afloat = sinks
        for _ in 0..<400 {
            sinks = afloat
            let mark = marks[Int(r.uniform(0, 1.99))], miles = Double(Int(r.uniform(3, 9.99))), way = Double(Int(r.uniform(0, 7.99))) * 45
            let said = mark + Vec.polar(way, miles * Unit.nm), p = mark + Vec.polar(way + r.gaussian(0, 5), miles * Unit.nm + r.gaussian(0, 600))
            guard c.startsCases(p), c.isWater(said), c.depth(p) > 5, c.toLand(p) > 1500, Router.route(from: Place.harborEntrance, to: p) != nil else { continue }
            var t = truth(.person, at: p, &r, opened: open, since: sinks, reported: said, jacket: jacket)
            // Down the tide a minute at a time, until it sinks or meets the bridge.
            let hull = Drifter(.powerboat, current: t.person.current, &r); var q = p, at = open, pinned: Double?, dry = false
            while at < sinks {
                let n = q + hull.displacement(w, at, min(at + 60, sinks), from: q)
                if let hit = coast.trestle(from: q, to: n) { q = hit + (q - n) * (10 / max(q.distance(to: n), 1)); pinned = at; break }
                if !c.isWater(n) { dry = true; break }
                q = n; at += 60
            }
            guard !dry, !meets || pinned.map({ $0 > open + 12 * 60 }) == true else { continue }
            // Beaten against the piles, it goes down sooner. GUESS.
            if let pinned { sinks = min(sinks, pinned + r.uniform(25, 45) * 60) }
            t.separated = sinks; t.separation = q; t.position = q
            guard ![t.person, t.kayak].contains(where: { d in (1...8).contains { !c.isWater(q + d.displacement(w, sinks, sinks + Double($0) * 1800, from: q)) } }) else { continue }
            var story = Story(target: .person, people: Int(r.uniform(3, 5.99)))
            story.sinks = sinks; story.pinned = pinned; story.isSlow = slow; story.turns = slow ? 9 : Int(r.uniform(2, 4.99)); story.seeking = .raft
            story.known = [Known(position: said, radius: 1.3 * Unit.nm, time: open)]
            return (w, t, story, open)
        }
        return nil       // slack water: another hour is drawn
    }
    private static func sinking(_ r: inout SeededRandom, _ given: Weather?) -> (Weather, Truth, Story, Double)? {
        if Coast.now.id == .littlecreek { return sinkingAtTheBridge(&r, given) }
        let wind = r.uniform(13, 19), from = r.uniform(180, 360), open = minute(r.uniform(9, 16) * 3600)
        let w = given ?? weather(&r, month: r.pick([5, 6, 7, 8, 9, 9, 10]), visibility: r.pick([10, 8, 6])) { _ in wind } from: { _ in from }
        guard (2...4.6).contains(w.seasFeet(open)), w.seasFeet(open + 5 * 3600) < 5.2 else { return nil }
        // They know roughly where they are: miles and a direction from something ashore.
        let sea = Coast.now.event?.offing, mark = r.pick(marks), miles = Double(Int(r.uniform(sea?.miles.lowerBound ?? 6, (sea?.miles.upperBound ?? 13) + 0.99))), way = Double(r.pick(sea != nil ? sea!.points : isHome ? [5, 6, 6, 7] : [0, 1, 1, 2])) * 45
        let said = mark + Vec.polar(way, miles * Unit.nm), p = mark + Vec.polar(way + r.gaussian(0, 9), miles * Unit.nm + r.gaussian(0, 1300))
        guard c.startsCases(p), c.startsCases(said), c.depth(p) > 15, toShore(p) > sea?.clear ?? (isHome ? 7000 : 5000), Router.route(from: Place.harborEntrance, to: p) != nil else { return nil }
        // Half of them flood slowly enough for a rescue boat to reach them. GUESS.
        let slow = r.chance(0.5), sinks = open + (slow ? r.uniform(55, 100) : r.uniform(5, 16)) * 60, jacket = r.chance(0.5)
        var t = truth(.person, at: p, &r, opened: open, since: sinks, reported: said, jacket: jacket)
        // The boat itself drifts until it goes down.
        t.separation = p + Drifter(.powerboat, current: t.person.current, &r).displacement(w, open, sinks, from: p); t.position = t.separation
        let ashore = [t.person, t.kayak].contains { d in (1...16).contains { !c.isWater(t.separation + d.displacement(w, sinks, sinks + Double($0) * 1800, from: t.separation)) } }
        guard !ashore else { return nil }
        // How long they last is settled when they go in, because a life jacket may have gone on by then.
        var story = Story(target: .person, people: Int(r.uniform(3, 5.99)))
        story.sinks = sinks; story.isSlow = slow; story.turns = slow ? 9 : Int(r.uniform(2, 4.99)); story.seeking = .raft
        story.known = [Known(position: said, radius: 2.6 * Unit.nm, time: open)]
        return (w, t, story, open)
    }

    private static func overdue(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(8, 14), from = r.uniform(180, 340), veer = r.gaussian(0, 1.5)
        let w = weather(&r, month: r.pick([6, 6, 7, 7, 8]), visibility: r.pick([10, 10, 8])) { _ in wind } from: { from + veer * $0 }
        let open = minute(r.uniform(16.5, 18) * 3600), left = minute(r.uniform(5, 6.8) * 3600), speed = r.uniform(4.8, 6.4) * Unit.knot
        let a = manitowoc, b = Place.harborEntrance, whole = a.distance(to: b), course = a.bearing(to: b)
        let share = r.uniform(0.3, 0.88), broke = left + share * whole / speed
        guard left + whole / speed < open - 1.2 * 3600, w.seasFeet(open) < 3.4 else { return nil }
        let p = a + Vec.polar(course, share * whole) + Vec.polar(course + 90, r.gaussian(0, 1900))
        var t = truth(.sailboat, at: p, &r, opened: open, since: broke, reported: a)
        t.position = p + t.person.displacement(w, broke, open, from: p)
        var story = Story(target: .sailboat, people: 2)
        story.departed = left; story.broke = broke; story.speed = speed
        if r.chance(0.18) { story.harbor = r.pick([.pentwater, .manistee]); t.fate = .neverLaunched }
        for k in 1...20 where !c.isWater(p + t.person.displacement(w, broke, broke + (open + 9 * 3600 - broke) * Double(k) / 20, from: p)) { return nil }
        guard c.contains(t.position), c.depth(t.position) > 5, Router.route(from: b, to: t.position) != nil else { return nil }
        return (w, t, story, open)
    }

    private static func ice(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(15, 21), from = r.uniform(65, 115), open = minute(r.uniform(8.5, 13) * 3600)
        let w = weather(&r, month: r.pick([2, 2, 3]), visibility: 8) { _ in wind } from: { _ in from }
        let y = Place.breakwaterLight.y + r.uniform(1500, 7000), p = Vec(c.shoreX(y) - r.uniform(180, 420), y)
        guard c.isWater(p), w.windKnots(open) < 23, w.seasFeet(open) < 2.6 else { return nil }
        let t = truth(.floe, at: p, &r, opened: open, since: open, reported: p, current: 0.4)
        for k in 1...12 where !c.isWater(p + t.person.displacement(w, open, open + Double(k) * 1500, from: p)) { return nil }
        var story = Story(target: .floe, people: Int(r.uniform(3, 7.99)))
        story.breaks = open + r.uniform(1.7, 3.6) * 3600
        story.known = [Known(position: p + Vec(r.gaussian(0, 60), r.gaussian(0, 60)), radius: 250, time: open)]
        return (w, t, story, open)
    }
}

extension Belief {
    /// Guesses for one of the newer cases, from what the station has been told and nothing else.
    static func build(_ s: GameState, logs: [[Sweep]], seed: UInt64) -> Belief {
        guard let story = s.story else { preconditionFailure("Only the newer cases have a story") }
        var r = SeededRandom(seed: seed)
        let w = s.weather, now = s.clock, n = Tuning.particleCount, chart = SeaChart.now, sought = s.sought
        var starts: [Guess] = []
        func around(_ k: Story.Known) -> Vec { let sd = k.radius / Tuning.ninetyPercent; return k.position + Vec(r.gaussian(0, sd), r.gaussian(0, sd)) }
        func current(_ share: Double = 1) -> Vec { Vec(r.gaussian(0, Tuning.currentResidual), r.gaussian(0, Tuning.currentResidual)) * share }
        func add(_ p: Vec, _ d: Drifter, _ t: Double, _ weight: Double = 1) { if chart.isWater(p) { starts.append(Guess(position: p, drifter: d, weight: weight, ashore: false, separated: t)) } }
        let jacket = s.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j } else { nil } }.last
        switch s.kind ?? .kayak {
        case .tug, .pier, .floatie, .fire, .hoax, .overboard: starts = newer(s, story, &r)
        case .disabled, .ice, .kayak:
            let k = story.known.last!
            for _ in 0..<n { var d = Drifter(sought.leeway, current: current(s.kind == .ice ? 0.4 : 1), &r); if story.holds { d.isStill = true }; add(around(k), d, k.time) }
        case .breakwater:
            // Each caller points to one side. The one who can still see them counts for more, once asked.
            let light = Place.breakwaterLight, says = [story.watcher == 0 ? story.isLakeSide : !story.isLakeSide, story.watcher == 1 ? story.isLakeSide : !story.isLakeSide]
            var lake = 0.5
            for i in 0..<2 where story.used.contains("bwCaller\(i)") {
                let trust = i == story.watcher ? 0.9 : 0.42, odds = lake / (1 - lake) * (says[i] ? trust / (1 - trust) : (1 - trust) / trust); lake = odds / (1 + odds)
            }
            if let k = story.known.last { for _ in 0..<n { add(around(k), Drifter(.person, current: current(0.4), &r), k.time) }; break }
            for _ in 0..<n {
                var d = Drifter(.person, current: current(0.4), &r)
                if r.chance(lake) { add(Story.beside(light, along: r.uniform(0, 500), out: r.uniform(30, 260)), d, s.opened - 150) } else { d.isStill = true; add(Story.beside(light, along: r.uniform(0, 480), out: -r.uniform(5, 70)), d, s.opened - 150) }
            }
        case .sinking:
            let end = story.lostTouch ?? now, k = story.debris ?? story.known.last!
            for _ in 0..<n {
                let v = current(), sank = story.debris?.time ?? end + r.uniform(0, 12) * 60
                let raft = Drifter(.raft, current: v, &r), person = Drifter(jacket == false ? .person : .personInJacket, current: v, &r)
                // Whoever is found first shows where the boat went down: run its drift backward.
                let spot: Vec
                if let f = story.raftSpot { spot = (sought == .raft ? person : raft).origin(of: f.position, w, sank, f.time) + Vec(r.gaussian(0, 60), r.gaussian(0, 60)) }
                else {
                    let at = around(k), hull = Drifter(.powerboat, current: v, &r)
                    // Held against the bridge, the boat goes down where it is.
                    spot = story.toldPinned == true ? at : at + hull.displacement(w, k.time, max(sank, k.time), from: at)
                }
                add(spot, sought == .raft ? raft : person, sank)
            }
        case .overdue:
            if story.isLocated, let k = story.known.last { for _ in 0..<n { add(around(k), Drifter(.sailboat, current: current(), &r), k.time) }; break }
            let a = Story.manitowoc, b = Place.harborEntrance, whole = a.distance(to: b), course = a.bearing(to: b)
            var tries = 0
            while starts.count < n, tries < 60 * n {
                tries += 1
                let left = story.knowsDeparture ? story.departed + r.gaussian(0, 240) : r.uniform(4, 10) * 3600, speed = r.uniform(4.2, 7) * Unit.knot
                let broke = left + r.uniform(0.02, 1) * whole / speed, side = r.gaussian(0, 2300)
                func track(_ t: Double) -> Vec { let k = min(max((t - left) * speed / whole, 0), 1); return a + Vec.polar(course, k * whole) + Vec.polar(course + 90, side * sin(.pi * k)) }
                guard broke < now else { continue }
                let d = Drifter(.sailboat, current: current(), &r), p = track(broke)
                var weight = 1.0
                func at(_ t: Double) -> Vec { t < broke ? track(t) : p + d.displacement(w, broke, t, from: p) }
                if let f = story.seen { let off = at(f.time).distance(to: f.position) / f.radius; weight *= exp(-off * off / 2); if broke < f.time { weight *= 0.05 } }
                if let east = story.isMichiganSide, let t = story.phoneAt {
                    // A phone reaches a tower within about a dozen miles.
                    let off = max((east ? at(t).distance(to: b) : at(t).distance(to: a)) - Tuning.cellReach, 0) / 2500; weight *= exp(-off * off / 2)
                    if !east { let later = max(at(now).distance(to: b), 0); if later < Tuning.cellReach * 0.8 { weight *= 0.3 } }
                }
                if weight < 1, !r.chance(max(weight, 0.0005)) { continue }
                add(p, d, broke)
            }
        default: starts = bayStarts(s, story, &r)
        }
        if starts.isEmpty { starts = [Guess(position: s.truth.kayakPosition, drifter: Drifter(sought.leeway, current: .zero, &r), weight: 1, ashore: false, separated: s.opened)] }
        return build(starts: starts, from: min(starts.map(\.separated).min()!, now), now: now, weather: w, evidence: [], logs: logs, seed: seed &+ 1)
    }
}
