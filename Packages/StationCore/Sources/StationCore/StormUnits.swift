import Foundation

/// Everybody the search desk can send or ask. SOURCE, unless a line says otherwise: Marine Board report on the Edmund Fitzgerald, 1977, pages 34 to 47.
/// The numbers of the aircraft are invented, and so are all the merchant ships.
public enum StormUnit: String, Codable, CaseIterable, Sendable {
    case plane, helo1, helo2, canada, guardPlane, eastPlane, woodrush, naugatuck, patrolBoat, lifeboat, tolliver, ship1, ship2, ship3

    public var isAircraft: Bool { [.plane, .helo1, .helo2, .canada, .guardPlane, .eastPlane].contains(self) }
    public var isMerchant: Bool { [.tolliver, .ship1, .ship2, .ship3].contains(self) }
    /// Who can be given water to search.
    public var canSearch: Bool { ![.lifeboat, .ship3].contains(self) }

    /// What it is, for its page.
    public var what: String {
        switch self {
        case .plane: "HU-16 Albatross, a seaplane, from Traverse City. Carries flares."
        case .helo1: "HH-52 helicopter with a searchlight, from Traverse City"
        case .helo2: "HH-52 helicopter, from Traverse City"
        case .canada: "Canadian C-130 plane, through the rescue center at Trenton"
        case .guardPlane: "C-130 plane, Michigan Air National Guard"
        case .eastPlane: "C-130 plane, from Elizabeth City, North Carolina"
        case .woodrush: "180-foot buoy tender, at Duluth, 300 miles away"
        case .naugatuck: "110-foot tug, at Sault Ste. Marie"
        case .patrolBoat: "40-foot patrol boat, at Sault Ste. Marie"
        case .lifeboat: "36-foot motor lifeboat, at Grand Marais"
        case .tolliver: "Ore ship, following the Aiden Marsh"
        case .ship1, .ship2, .ship3: "Ore ship, at anchor in Whitefish Bay"
        }
    }
    /// Speed while searching, in knots. SOURCE for the HH-52, 85 knots cruising: history.uscg.mil. The others are a GUESS.
    var searchKnots: Double {
        switch self {
        case .plane: 130; case .helo1, .helo2: 65; case .canada, .guardPlane, .eastPlane: 160
        case .woodrush, .naugatuck: 11; case .patrolBoat: 14; case .lifeboat: 7; case .tolliver, .ship1, .ship2, .ship3: 8
        }
    }
    /// Seconds from an order at `t` until it is under way, where nothing else holds it. SOURCE: the real night's own delays, 51 minutes to load flares, 68 and 94 for the
    /// helicopters, about 3 hours 20 for Trenton, and 2 hours 53 for the Woodrush on six-hour standby. The two C-130s flew on the 11th. GUESS for how long they needed.
    func leaves(orderedAt t: Double) -> Double {
        switch self {
        case .plane: t + 51 * 60
        case .helo1: t + 68 * 60
        case .helo2: t + 94 * 60
        case .canada: t + 200 * 60
        case .guardPlane: max(t + 6 * 3600, 31 * 3600 - 15 * 60)
        case .eastPlane: max(t + 6 * 3600, 30 * 3600 + 15 * 60)
        case .woodrush: t + 173 * 60
        case .naugatuck: max(t + 4 * 3600, 33 * 3600)              // an oil line had to be repaired first
        case .patrolBoat: max(t + 30 * 60, 32 * 3600)
        case .lifeboat: t + 20 * 60
        case .tolliver: t + 15 * 60
        case .ship1, .ship2, .ship3: t + 30 * 60                   // to get the anchor up
        }
    }
    /// Seconds from there to the scene. SOURCE: that night, 47 minutes for the plane, 76 for a helicopter, about 24 hours for the Woodrush and 3 hours 45 for the Naugatuck.
    var transit: Double {
        switch self {
        case .plane: 47 * 60; case .helo1, .helo2: 76 * 60; case .canada: 75 * 60; case .guardPlane: 60 * 60; case .eastPlane: 165 * 60
        case .woodrush: 24 * 3600; case .naugatuck: 225 * 60; case .patrolBoat: 210 * 60; case .lifeboat: 5 * 3600
        case .tolliver, .ship1, .ship2, .ship3: 200 * 60
        }
    }
    /// Seconds it can search before it has to leave, and how long until it is back after that. Nil stays. SOURCE for the helicopter: 474 miles of range leaves about
    /// two and a half hours here. GUESS: the planes' hours, and that the helicopters fuel at the Sault, which is nearer.
    var sortie: (search: Double, away: Double)? {
        switch self {
        case .plane: (6 * 3600, 4 * 3600); case .helo1, .helo2: (2.5 * 3600, 2.5 * 3600); case .canada, .guardPlane, .eastPlane: (7 * 3600, 7 * 3600)
        case .patrolBoat: (5 * 3600, 15 * 3600); default: nil
        }
    }
    /// How wide a strip of water it can search for a raft or a swamped lifeboat, in nautical miles. GUESS, from the shape of the published tables: by day about a mile and
    /// a half from the air in a calm, half that in steep seas, and a fraction of it at night by flares or searchlight. Ships see less, from lower down.
    func sweep(_ t: Double) -> Double {
        let feet = StormWeather.seasFeet(t), rough = feet > 12 ? 0.35 : feet > 6 ? 0.55 : feet > 3 ? 0.8 : 1
        let night = !StormWeather.isDark(t) ? 1 : self == .plane || self == .helo1 ? 0.3 : 0.2
        return (isAircraft ? 1.5 : 1.0) * rough * night
    }
}

/// A square of water somebody is to search.
public struct StormArea: Codable, Equatable, Sendable {
    public var center: Vec, side: Double
    public init(center: Vec, side: Double) { self.center = center; self.side = side }
    public static let sides: [Double] = [6, 12, 20].map { $0 * Unit.nm }
    public func holds(_ p: Vec) -> Bool { abs(p.x - center.x) <= side / 2 && abs(p.y - center.y) <= side / 2 }
}

/// How one of them stands.
public struct StormCrew: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable { case base, preparing, enroute, searching, refueling, watching, out }
    public internal(set) var phase = Phase.base
    /// When this phase ends.
    public internal(set) var until: Double?
    public internal(set) var since = 0.0
    public internal(set) var area: StormArea?
    public internal(set) var areaSince: Double?
    var asked = false, chosen = false
    public var isOut: Bool { [.enroute, .searching, .watching].contains(phase) }
    public var isOrdered: Bool { phase != .base }
}
