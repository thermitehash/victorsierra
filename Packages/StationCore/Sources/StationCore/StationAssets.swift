import Foundation

/// A boat or an aircraft that a station can send or ask for, as its pages list it. Heather: "Show boats and aircraft only with count but better icons.
/// On click open submenu listing all with better images and details. Type, ownership, stats, etc."
/// The ids, names and models come from `StationSheet`, which holds what the orders need. Only types, owners and figures stand here. The two boats of nearby stations share one line there, so they are written out.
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
        let sheet = StationSheet.at(c)
        /// An aircraft has a painting instead of a model.
        func from(_ r: StationSheet.Role, _ type: String, owner: String, _ reach: StationAsset.Reach, paint: Int = 0, _ facts: KeyValuePairs<String, String>) -> StationAsset {
            let a = sheet.asset(r)!
            return .init(r.rawValue, a.name, type, owner: owner, reach, model: r == .aircraft1 ? nil : a.model, paint: paint, facts)
        }
        func jayhawk() -> StationAsset {
            from(.aircraft1, "Rescue helicopter", owner: sheet.asset(.aircraft1)!.home, .sector, ["Cruises at": "125 kn", "Range": "700 nm", "Lifts": "By hoist", "Crew": "4"])
        }
        switch c {
        case .ludington: return [
            from(.boat1, "29-foot response boat", owner: "Station Ludington", .ours, ["Top speed": "45 kn", "Range": "200 nm", "Rated for": "6 ft seas", "Crew": "4"]),
            .init("manistee", "47284", "47-foot motor lifeboat", owner: "Station Manistee", .sector, model: "lifeboat47", ["Top speed": "25 kn", "Range": "200 nm", "Rated for": "30 ft seas"]),
            .init("muskegon", "Muskegon boat", "45-foot response boat", owner: "Station Muskegon", .sector, model: "response45", paint: 1, ["Top speed": "42 kn", "Range": "250 nm", "Rated for": "8 ft seas"]),
            from(.policeBoat, "25-foot patrol boat", owner: "County sheriff", .direct, ["Works": "Lake and harbor", "Busiest": "Summer", "Crew": "2"]),
            from(.fireBoat, "26-foot fire and police boat", owner: "City of Ludington", .direct, ["Carries": "Water cannon", "Works": "The harbor"]),
            jayhawk(),
        ]
        case .littlecreek: return [
            from(.boat1, "45-foot response boat", owner: "Station Little Creek", .ours, ["Top speed": "42 kn", "Range": "250 nm", "Rated for": "8 ft seas", "Crew": "4"]),
            from(.policeBoat, "City police boat", owner: "Virginia Beach police", .direct, paint: 2, ["Works": "Near shore"]),
            from(.fireBoat, "38-foot fire boat", owner: "City of Virginia Beach", .direct, ["Top speed": "48 kn", "Carries": "2 water cannons"]),
            from(.cutter, "154-foot cutter", owner: "On patrol offshore", .sector, ["Top speed": "28 kn", "Range": "2,500 nm", "Stays out": "5 days"]),
            jayhawk(),
        ]
        case .marquette: return []
        }
    }
}
