import Foundation

/// A boat or an aircraft that a station can send or ask for, as its pages list it. Heather: "Show boats and aircraft only with count but better icons.
/// On click open submenu listing all with better images and details. Type, ownership, stats, etc."
/// The ids, names and models come from `StationSheet`, which holds what the orders need. Only types, owners and figures stand here. The two boats of nearby stations share one line there, so they are written out.
/// Every boat has the same four figures (Heather: "For boat make them all show the same stats"). One with a "~" is an estimate, and never at odds with the rules. Every source is in docs/SOURCES.md under "Each station's boats and aircraft".
public struct StationAsset: Identifiable, Equatable, Sendable {
    public struct Fact: Equatable, Sendable {
        public let name: String, value: String
        /// For a small phone.
        public var short: String { value.replacingOccurrences(of: " seas", with: "") }
        var spoken: String { "\(name) \(value.replacingOccurrences(of: "~", with: "about "))" }
    }
    public enum Kind: Sendable { case boat, aircraft, team }
    public let id: String, name: String, type: String, kind: Kind
    /// Whose it is. The station's own boat needs no other word than "Yours".
    public let owner: String, isOurs: Bool
    public let facts: [Fact]
    /// Its model in `fleet.json` and the number of its color set. Nil for the helicopter, which has a painting, and for a team.
    public let model: String?, paint: Int
    public var isAircraft: Bool { kind == .aircraft }
    /// Shown on the ice instead of the water.
    public var isOnIce: Bool { kind == .team || id == StationSheet.Role.airboat.rawValue }
    public var whose: String { isOurs ? "Yours" : owner }
    /// The whole card in one breath, for VoiceOver.
    public var spoken: String { "\(name). \(type). \(whose). " + facts.map(\.spoken).joined(separator: ", ") }

    init(_ id: String, _ name: String, _ type: String, owner: String, isOurs: Bool = false, kind: Kind = .boat, model: String?, paint: Int = 0, _ facts: KeyValuePairs<String, String>) {
        self.id = id; self.name = name; self.type = type; self.owner = owner; self.isOurs = isOurs; self.kind = kind; self.model = model; self.paint = paint
        self.facts = facts.map { Fact(name: $0.key, value: $0.value) }
    }
}

extension Posting {
    /// Its boats first, its own at the top, then its aircraft, then its team on foot. Empty until the posting is built.
    public var fleet: [StationAsset] { coast.map(Self.fleet(at:)) ?? [] }
    public var boats: [StationAsset] { fleet.filter { $0.kind == .boat } }
    public var aircraft: [StationAsset] { fleet.filter(\.isAircraft) }
    /// A crew on foot, with a card but not in the count of boats and aircraft.
    public var teams: [StationAsset] { fleet.filter { $0.kind == .team } }

    private static func fleet(at c: Coast.ID) -> [StationAsset] {
        let sheet = StationSheet.at(c)
        func boat(_ speed: String, _ range: String, seas: String, crew: String) -> KeyValuePairs<String, String> { ["Top speed": "\(speed) kn", "Range": "\(range) nm", "Rated for": "\(seas) ft seas", "Crew": crew] }
        /// The helicopter's model is made to be seen from above, so its card has its painting.
        func from(_ r: StationSheet.Role, _ type: String, owner: String, isOurs: Bool = false, paint: Int = 0, _ facts: KeyValuePairs<String, String>) -> StationAsset {
            let a = sheet.asset(r)!
            return .init(r.rawValue, a.name, type, owner: owner, isOurs: isOurs, kind: r == .iceTeam ? .team : [.aircraft1, .aircraft2, .searchPlane].contains(r) ? .aircraft : .boat, model: a.model == "jayhawk" ? nil : a.model, paint: paint, facts)
        }
        func jayhawk() -> StationAsset {
            from(.aircraft1, "Rescue helicopter", owner: sheet.asset(.aircraft1)!.home, ["Cruises at": "125 kn", "Range": "700 nm", "Lifts": "By hoist", "Crew": "4"])
        }
        func hercules() -> StationAsset { from(.searchPlane, "Long-range search plane", owner: sheet.asset(.searchPlane)!.home, ["Cruises at": "320 kn", "Range": "4,900 nm", "Crew": "7"]) }
        switch c {
        case .ludington: return [
            from(.boat1, "29-foot response boat", owner: "Station Ludington", isOurs: true, boat("45", "200", seas: "6", crew: "4")),
            .init("manistee", "47284", "47-foot motor lifeboat", owner: "Station Manistee", model: "lifeboat47", boat("25", "200", seas: "30", crew: "4")),
            .init("muskegon", "Muskegon boat", "45-foot response boat", owner: "Station Muskegon", model: "response45", paint: 1, boat("42", "250", seas: "8", crew: "4")),
            from(.policeBoat, "25-foot patrol boat", owner: "County sheriff", boat("~45", "~175", seas: "~6", crew: "2")),
            from(.fireBoat, "26-foot fire and police boat", owner: "City of Ludington", boat("~40", "~150", seas: "~4", crew: "~3")),
            from(.airboat, "Runs on ice and water", owner: "County sheriff", boat("~30", "~50", seas: "~3", crew: "~2")),
            jayhawk(),
            hercules(),
            from(.iceTeam, "On foot, with a skiff", owner: "Station Ludington", isOurs: true, ["Goes out": "~600 yd", "Rated for": "2 ft seas", "Brings back": "2 a trip", "Crew": "4"]),
        ]
        case .littlecreek: return [
            from(.boat1, "45-foot response boat", owner: "Station Little Creek", isOurs: true, boat("42", "250", seas: "8", crew: "4")),
            from(.policeBoat, "City police boat", owner: "Virginia Beach police", paint: 2, boat("~45", "~175", seas: "~6", crew: "~2")),
            from(.fireBoat, "38-foot fire boat", owner: "City of Virginia Beach", boat("48", "~200", seas: "~4", crew: "~4")),
            from(.cutter, "154-foot cutter", owner: "On patrol offshore", boat("28", "2,500", seas: "~13", crew: "24")),
            jayhawk(),
            hercules(),
        ]
        case .marquette: return []
        }
    }
}
