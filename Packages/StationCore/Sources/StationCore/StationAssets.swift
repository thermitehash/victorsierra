import Foundation

/// A boat or an aircraft that a station can send or ask for, as its pages list it. Heather: "Show boats and aircraft only with count but better icons.
/// On click open submenu listing all with better images and details. Type, ownership, stats, etc."
/// The ids, names and models are those of `StationSheet`, which holds what the orders need. Once both are on main, this reads them from there and keeps only owners and figures.
/// Only published figures stand here, never the rules' guesses. Every source is in docs/SOURCES.md under "Each station's boats and aircraft".
public struct StationAsset: Identifiable, Equatable, Sendable {
    /// How the station gets it.
    public enum Reach: Sendable {
        case ours, sector, direct
        public var words: String { switch self { case .ours: "Yours"; case .sector: "Ask Sector"; case .direct: "Ask them" } }
    }
    public struct Fact: Equatable, Sendable { public let name: String, value: String }
    public let id: String, name: String, type: String
    /// Whose it is. The station's own boat needs no other word than "Yours".
    public let owner: String, reach: Reach
    /// The ones that matter most first: a small phone shows three.
    public let facts: [Fact]
    /// Its model in `fleet.json` and the number of its color set. Nil for an aircraft, which has a picture.
    public let model: String?, paint: Int
    public var isAircraft: Bool { model == nil }
    public var whose: String { reach == .ours ? reach.words : "\(owner). \(reach.words)" }
    /// The whole card in one breath, for VoiceOver.
    public var spoken: String { "\(name). \(type). \(whose). " + facts.map { "\($0.name) \($0.value)" }.joined(separator: ", ") }

    init(_ id: String, _ name: String, _ type: String, owner: String, _ reach: Reach, model: String?, paint: Int = 0, _ facts: KeyValuePairs<String, String>) {
        self.id = id; self.name = name; self.type = type; self.owner = owner; self.reach = reach; self.model = model; self.paint = paint
        self.facts = facts.map { Fact(name: $0.key, value: $0.value) }
    }
}

extension Posting {
    /// Its boats first, its own at the top, then its aircraft. Empty until the posting is built.
    public var fleet: [StationAsset] { coast.map(Self.fleet(at:)) ?? [] }
    public var boats: [StationAsset] { fleet.filter { !$0.isAircraft } }
    public var aircraft: [StationAsset] { fleet.filter(\.isAircraft) }

    private static func fleet(at c: Coast.ID) -> [StationAsset] {
        func jayhawk(_ home: String) -> StationAsset {
            .init("aircraft1", "Rescue 6033", "Rescue helicopter", owner: home, .sector, model: nil, ["Cruises at": "125 kn", "Range": "700 nm", "Lifts": "By hoist", "Crew": "4"])
        }
        switch c {
        case .ludington: return [
            .init("boat1", "29500", "29-foot response boat", owner: "Station Ludington", .ours, model: "response29", ["Top speed": "45 kn", "Range": "200 nm", "Rated for": "6 ft seas", "Crew": "4"]),
            .init("manistee", "47284", "47-foot motor lifeboat", owner: "Station Manistee", .sector, model: "lifeboat47", ["Top speed": "25 kn", "Range": "200 nm", "Rated for": "30 ft seas"]),
            .init("muskegon", "Muskegon boat", "45-foot response boat", owner: "Station Muskegon", .sector, model: "response45", paint: 1, ["Top speed": "42 kn", "Range": "250 nm", "Rated for": "8 ft seas"]),
            .init("policeBoat", "Marine Patrol", "25-foot patrol boat", owner: "County sheriff", .direct, model: "patrol25", ["Works": "Lake and harbor", "Busiest": "Summer", "Crew": "2"]),
            .init("fireBoat", "Harbor One", "26-foot fire and police boat", owner: "City of Ludington", .direct, model: "fireboat26", ["Carries": "Water cannon", "Works": "The harbor"]),
            jayhawk("Air Station Traverse City"),
        ]
        case .littlecreek: return [
            .init("boat1", "45791", "45-foot response boat", owner: "Station Little Creek", .ours, model: "response45", ["Top speed": "42 kn", "Range": "250 nm", "Rated for": "8 ft seas", "Crew": "4"]),
            .init("policeBoat", "Marine Patrol", "City police boat", owner: "Virginia Beach police", .direct, model: "patrol25", paint: 2, ["Works": "Near shore"]),
            .init("fireBoat", "Fire Boat 12", "38-foot fire boat", owner: "City of Virginia Beach", .direct, model: "fireboat38", ["Top speed": "48 kn", "Carries": "2 water cannons"]),
            .init("cutter", "Patrol cutter", "154-foot cutter", owner: "On patrol offshore", .sector, model: "cutter", ["Top speed": "28 kn", "Range": "2,500 nm", "Stays out": "5 days"]),
            jayhawk("Air Station Elizabeth City"),
        ]
        case .marquette: return []
        }
    }
}
