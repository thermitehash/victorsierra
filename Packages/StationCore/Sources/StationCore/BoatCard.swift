import Foundation

/// Something on the chart the player can tap for more about it.
public enum Ship: Hashable, CaseIterable, Sendable {
    case ours, sheriff, city, finder, kayak
    // Helpers in the newer kinds of case
    case helicopter, towboat, tug, sheriffTow, airboat, iceTeam, goodBoat, fireBoat, searchShip, cutter
    /// From Station Manistee and Station Muskegon.
    case lifeboat47, response45
    /// The station's own second boat and aircraft.
    case secondBoat, secondAircraft
    /// The long-range search plane.
    case searchPlane
    /// The car ferry, and everything else passing by, by its number in `Traffic`.
    case ferry, passing(Int)
    private static let fixed: [Ship] = [.ours, .sheriff, .city, .finder, .kayak, .helicopter, .towboat, .tug, .sheriffTow, .airboat, .iceTeam, .goodBoat, .fireBoat, .searchShip, .ferry, .cutter, .lifeboat47, .response45, .secondBoat, .secondAircraft, .searchPlane]
    public static let allCases = fixed + (0..<60).map { .passing($0) }
    public var number: Int { if case .passing(let i) = self { Self.fixed.count + i } else { Self.fixed.firstIndex(of: self)! } }
    public init(_ k: Asset.Kind) {
        switch k { case .helicopter: self = .helicopter; case .towboat: self = .towboat; case .tug: self = .tug; case .sheriff: self = .sheriffTow; case .airboat: self = .airboat; case .iceTeam: self = .iceTeam; case .goodBoat: self = .goodBoat; case .fireBoat: self = .fireBoat; case .searchShip: self = .searchShip; case .cutter: self = .cutter; case .lifeboat47: self = .lifeboat47; case .response45: self = .response45; case .secondBoat: self = .secondBoat; case .secondAircraft: self = .secondAircraft; case .searchPlane: self = .searchPlane }
    }
}

/// What the station knows about one of them. Its own boat reports everything. The others show only what they send out by AIS,
/// what they have said on the radio, and what is published about them.
public struct BoatCard: Equatable, Sendable {
    public let ship: Ship, name: String, kind: String, state: String
    public let position: Vec, speedKnots: Double?, heading: Double?, fuel: Double?, crewHours: Double?
    public let source: String
    /// What it is searching with, for the aircraft.
    public var look: String? = nil
    init(ship: Ship, name: String, kind: String, state: String, position: Vec, speedKnots: Double?, heading: Double?, fuel: Double?, crewHours: Double?, source: String) {
        self.ship = ship; self.name = Script.shown(name); self.kind = Script.shown(kind); self.state = Script.shown(state); self.position = position
        self.speedKnots = speedKnots; self.heading = heading; self.fuel = fuel; self.crewHours = crewHours; self.source = Script.shown(source)
    }
}

/// A boat being towed in, and by whom. The chart draws it on its line behind the tower.
public struct Tow: Equatable, Sendable { public let by: Ship, position: Vec, heading: Double, name: String, isSail: Bool }

/// How a towed boat follows. The line pulls it toward the boat ahead, so it cuts inside a turn and settles in behind, and never swings out.
public enum Towline {
    /// The heading of a towed boat after the boat ahead has gone `distance` metres on `course`. Exact for any distance, so it holds in fast mode too.
    public static func pulled(_ heading: Double, toward course: Double, by distance: Double, length: Double) -> Double {
        let off = min(max(angleDifference(heading, course), -179), 179)
        return normalizedDegrees(course + 2 * atan(tan(off * .pi / 360) * exp(-distance / max(length, 1))) * 180 / .pi)
    }
}
extension Game {
    /// The boat in tow, if any: behind 29500, a tug, the tow boat or the sheriff's boat.
    public var tow: Tow? {
        guard !isClosed, let s = state.story, [.disabled, .overdue, .sinking, .crossing, .squall].contains(state.kind) else { return nil }
        let name = Script.shown(state.kind == .overdue ? "WINDROSE" : state.kind == .sinking ? "SILVER LINING" : state.kind == .crossing ? "WAYWARD TERN" : state.kind == .squall ? "SMALL BOAT" : "LAZY DAZE")
        if state.boat.phase == .towing, s.choice?.isTow == true { return Tow(by: .ours, position: shownBoat.position, heading: shownBoat.heading, name: name, isSail: [.overdue, .crossing].contains(state.kind)) }
        return s.assets.first { [.tug, .towboat, .sheriff, .lifeboat47, .response45, .secondBoat].contains($0.kind) && $0.phase == .leaving && $0.since != nil }
            .map { Tow(by: Ship($0.kind), position: $0.position, heading: $0.heading, name: name, isSail: [.overdue, .crossing].contains(state.kind)) }
    }
    /// Who speaks for a helper on the radio.
    private func voice(_ k: Asset.Kind) -> Speaker {
        switch k {
        case .helicopter: .helo
        case .towboat: .towboat
        case .tug: .tug
        case .sheriff: .patrol
        case .airboat: .county
        case .iceTeam: .iceTeam
        case .goodBoat: .goodBoat
        case .fireBoat: .harborOne
        case .searchShip: .mate
        case .cutter: .cutter
        case .lifeboat47: .manisteeBoat
        case .response45: .muskegonBoat
        case .secondBoat: .boat2
        case .secondAircraft: .aircraft2
        case .searchPlane: .searchPlane
        }
    }
    public func card(_ s: Ship) -> BoatCard? {
        switch s {
        case .ours:
            let b = shownBoat; guard b.isOut, !isClosed else { return nil }
            let legs = state.plan.map { $0.path.count - 1 }
            let doing: String, person = (state.kind ?? .kayak).person, isSinking = state.kind == .sinking
            switch b.phase {
            case .assisting where [.cruise, .collier, .rocks].contains(state.kind): doing = state.kind == .cruise ? "Alongside the ship" : state.kind == .rocks ? "Taking people off the rocks" : "Standing by the ship"
            case .assisting: doing = state.story?.choice == nil ? "Alongside, waiting for your answer" : state.story?.choice?.isTow == true ? "Passing the towline" : "Taking everyone off"
            case .towing: doing = "\(state.story?.choice?.isTow == true ? "Towing them" : "Bringing them") to \(state.story?.choice?.landing.name ?? "the harbor")"
            case .investigating where [.disabled, .overdue].contains(state.kind) && lastLook?.what == nil: doing = "Going alongside"
            case .transit: doing = "On the way to the search"
            case .searching: doing = legs.map { "Searching, leg \(min(max(state.boat.leg, 1), $0)) of \($0)" } ?? "Searching"
            case .investigating: doing = lastLook?.what == nil ? "Checking something in the water" : "Going back to the search"
            case .recovering: doing = state.handover?.moored != nil ? "At the dock" : state.handover?.landing.map { "Taking \(isSinking ? "them" : "the \(person)") to \($0.name)" } ?? (isSinking ? "Survivors aboard" : "\(person.capitalized) aboard")
            case .returning: doing = "Heading home"
            default: doing = b.owesClear == true ? state.plan == nil ? "Leaving the harbor. Ready for a plan" : "Leaving the harbor" : b.route.isEmpty ? "Waiting for a plan" : state.kind == .overdue ? "Heading for the sailboat" : [.disabled, .sinking].contains(state.kind) ? "Heading for their position" : "Heading for the \(sceneName)"
            }
            return BoatCard(ship: s, name: "29500", kind: "29-foot rescue boat, crew of 4", state: doing, position: b.position, speedKnots: b.speedKnots, heading: b.heading, fuel: fuelLeft, crewHours: crewHoursLeft, source: "Your own boat, live.")
        case .sheriff, .city:
            guard !isClosed, let p = shownHelpers.first(where: { $0.owner == (s == .sheriff ? .sheriff : .city) }) else { return nil }
            let doing: String
            switch p.phase {
            case .recovering where state.kind == .pier: doing = "Taking them aboard"
            case .recovering: doing = "\((state.kind ?? .kayak).person.capitalized) aboard"
            case .returning: doing = "Heading home"
            default: doing = p.isOnTheWay ? "On the way to the search" : state.kind == .pier ? "Searching off the light" : areaWords(p)
            }
            let last = state.messages.last { $0.speaker == (s == .sheriff ? .patrol : .harborOne) }
            return BoatCard(ship: s, name: p.owner.name, kind: s == .sheriff ? "25-foot sheriff's boat, 2 aboard" : "26-foot fire and police boat", state: doing, position: p.position, speedKnots: p.speedKnots, heading: p.heading, fuel: nil, crewHours: nil,
                            source: "Position from its AIS signal." + (last.map { " Last call \(Clock.text($0.time))." } ?? ""))
        case .finder:
            guard let f = finder else { return nil }
            return BoatCard(ship: s, name: "SECOND WIND", kind: "Fishing boat that found the kayak", state: f.isHere ? "Standing by the kayak" : "Signed off", position: kayak.position, speedKnots: nil, heading: nil, fuel: nil, crewHours: nil, source: "Position by radio. Last call \(Clock.text(f.heard)).")
        case .ferry:
            guard let f = ferry else { return nil }
            return BoatCard(ship: s, name: "WOLVERINE", kind: "Car ferry, 410 feet", state: f.note, position: f.position, speedKnots: f.speedKnots, heading: f.heading, fuel: nil, crewHours: nil, source: "Position from its AIS signal.")
        case .passing(let i):
            guard let p = passing.first(where: { $0.id == i }) else { return nil }
            let speaker: Speaker? = p.name == Traffic.voyager ? .freighter : p.name == Traffic.coho ? .charter : p.name == Traffic.lady ? .lady : i == Traffic.sailer ? .sailboat : nil, last = state.messages.last { $0.speaker == speaker }
            return BoatCard(ship: s, name: p.name, kind: p.what, state: p.note, position: p.position, speedKnots: p.speedKnots, heading: p.heading, fuel: nil, crewHours: nil,
                            source: "Position from its AIS signal. Not under your orders." + (last.map { " Last call \(Clock.text($0.time))." } ?? ""))
        case .helicopter, .towboat, .tug, .sheriffTow, .airboat, .iceTeam, .goodBoat, .fireBoat, .searchShip, .cutter, .lifeboat47, .response45, .secondBoat, .secondAircraft, .searchPlane:
            guard let a = shownAssets.last(where: { Ship($0.kind) == s }) else { return nil }
            let last = state.messages.last { $0.speaker == voice(a.kind) }
            let what = switch a.kind {
            case .helicopter: "Rescue helicopter from Traverse City, crew of 4"
            case .towboat: "Commercial tow boat from Muskegon"
            case .tug: "Harbor tug, here with a barge"
            case .sheriff: "25-foot sheriff's boat, 2 aboard"
            case .airboat: "Sheriff's airboat, runs on ice and water"
            case .iceTeam: "Your crew of 4, on foot with a skiff"
            case .cutter: "Patrol cutter, 154 feet"
            case .goodBoat: "Motorboat that answered your call"
            case .fireBoat: "City fire department boat, with a pump"
            case .searchShip: "Lake freighter, 630 feet"
            case .lifeboat47: "47-foot motor lifeboat from Station Manistee, crew of 4"
            case .response45: "45-foot response boat from Station Muskegon, crew of 4"
            case .secondBoat: "\(StationSheet.here.asset(.boat2)?.what ?? "Rescue boat"), crew of 4"
            case .secondAircraft: "\(StationSheet.here.asset(.aircraft2)?.what ?? "Rescue helicopter"), crew of 4"
            case .searchPlane: "Long-range search plane from Elizabeth City, crew of 7"
            }
            let ashore = a.phase == .waiting
            var c = BoatCard(ship: s, name: a.name, kind: what, state: note(a), position: a.position, speedKnots: ashore ? nil : a.speedKnots, heading: ashore ? nil : a.heading, fuel: endurance(a.kind)?.fuel, crewHours: endurance(a.kind)?.hours,
                            source: ([.airboat, .iceTeam, .goodBoat].contains(a.kind) ? "Position by radio." : "Position from its AIS signal.") + (last.map { " Last call \(Clock.text($0.time))." } ?? ""))
            c.look = a.kind == .searchPlane ? planeWords : look(of: a)?.words; return c
        case .kayak where state.story != nil:
            guard !isClosed, SeaChart.now.contains(kayak.position) else { return nil }
            let what = switch state.kind ?? .kayak {
            case .disabled: "Motorboat with a dead engine"
            case .breakwater: "Someone swept off by a wave"
            case .sinking: "Motorboat, taking on water"
            case .overdue: "White 30-foot sailboat, 2 aboard"
            case .ice: "Ice fishermen on a drifting floe"
            case .tug: "Tug pushing a barge"
            case .pier: "Charter fishing boat, sunk"
            case .floatie: "Yellow inflatable raft, two children"
            case .fire: "Motorboat, 5 aboard"
            case .hoax: "A mayday with no name"
            case .overboard: "Crewman missing from a ship"
            case .kayak: "Yellow kayak"
            default: bayCardWords
            }
            let l = sceneLabel
            if let w = tow { return BoatCard(ship: s, name: w.name, kind: what, state: "In tow", position: w.position, speedKnots: nil, heading: w.heading, fuel: nil, crewHours: nil, source: "Position from the boat towing it.") }
            return BoatCard(ship: s, name: l.title, kind: what, state: l.second, position: kayak.position, speedKnots: nil, heading: nil, fuel: nil, crewHours: nil, source: "The latest place you were given. It has drifted since then, unless it is at anchor.")
        case .kayak:
            return BoatCard(ship: s, name: "KAYAK", kind: "Yellow kayak, found empty", state: "Reported at \(Clock.text(kayak.time))", position: kayak.position, speedKnots: nil, heading: nil, fuel: nil, crewHours: nil, source: "Where Second Wind reported it.")
        }
    }
}
