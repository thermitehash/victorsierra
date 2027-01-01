import Foundation

/// A command on the world map: a station or sector ashore, or a ship.
/// SOURCES for the ranks, crews and lengths are in docs/SOURCES.md, one line each.
public struct Posting: Identifiable, Equatable, Sendable {
    public enum ID: String, Codable, CaseIterable, Sendable {
        case ludington, chesapeake, newEngland, florida, pugetSound, iceTug, guam, columbiaBar, alaskaTender, mackinaw, oceanCutter, alaska, alabama, largeCutter
    }
    public enum Status: Sendable { case here, open, locked, later }
    public let id: ID, name: String, place: String
    public let latitude: Double, longitude: Double
    public let isShip: Bool, rank: Rank
    /// What it has to work with, and the work it does.
    public let assets: String, work: String
    public var isFinal = false
    /// The waters its cases are played on. Nil until the posting is built.
    public var coast: Coast.ID?
    public var isBuilt: Bool { coast != nil }
    /// Its kinds of case, easiest first.
    public var cases: [CaseKind] { coast.map(CaseKind.all(at:)) ?? [] }

    public static let all: [Posting] = [
        .init(id: .ludington, name: "Station Ludington", place: "Lake Michigan", latitude: 43.95, longitude: -86.47, isShip: false, rank: .ensign, assets: "A 29-foot response boat", work: "Search and rescue", coast: .ludington),
        .init(id: .chesapeake, name: "Station Little Creek", place: "Chesapeake Bay, Virginia", latitude: 36.93, longitude: -76.18, isShip: false, rank: .juniorLieutenant, assets: "A 45-foot response boat", work: "Rescue in strong tides", coast: .littlecreek),
        .init(id: .newEngland, name: "New England", place: "Massachusetts", latitude: 41.52, longitude: -70.67, isShip: false, rank: .juniorLieutenant, assets: "Response boats", work: "Rescue in cold water and fog"),
        .init(id: .florida, name: "Station Miami Beach", place: "Florida", latitude: 25.77, longitude: -80.14, isShip: false, rank: .lieutenant, assets: "Response boats", work: "Rescue, contraband"),
        .init(id: .pugetSound, name: "Station Seattle", place: "Puget Sound", latitude: 47.66, longitude: -122.40, isShip: false, rank: .lieutenant, assets: "Response boats", work: "Rescue, harbor security"),
        .init(id: .iceTug, name: "Icebreaking tug", place: "Great Lakes", latitude: 41.51, longitude: -81.69, isShip: true, rank: .lieutenant, assets: "140 feet, crew of 17", work: "Ice, rescue"),
        .init(id: .guam, name: "Patrol cutter", place: "Guam", latitude: 13.45, longitude: 144.67, isShip: true, rank: .lieutenant, assets: "A patrol cutter", work: "Boardings, rescue"),
        .init(id: .columbiaBar, name: "Station Cape Disappointment", place: "Columbia River Bar", latitude: 46.28, longitude: -124.05, isShip: false, rank: .lieutenantCommander, assets: "Boats built for surf", work: "Rescue in heavy surf"),
        .init(id: .alaskaTender, name: "Buoy tender", place: "Kodiak, Alaska", latitude: 57.73, longitude: -152.52, isShip: true, rank: .lieutenantCommander, assets: "Crew of 48", work: "Buoys, rescue"),
        .init(id: .mackinaw, name: "Cutter Mackinaw", place: "Cheboygan, Michigan", latitude: 45.65, longitude: -84.47, isShip: true, rank: .commander, assets: "240 feet, crew of 55", work: "Heavy ice, buoys, rescue"),
        .init(id: .oceanCutter, name: "270-foot cutter", place: "Portsmouth, Virginia", latitude: 36.83, longitude: -76.30, isShip: true, rank: .commander, assets: "270 feet", work: "Drug patrols, fisheries, rescue"),
        .init(id: .alaska, name: "Alaska", place: "A whole sector", latitude: 61.22, longitude: -149.90, isShip: false, rank: .captain, assets: "Stations, cutters and aircraft", work: "Rescue over great distances", isFinal: true),
        .init(id: .alabama, name: "Alabama Gulf Coast", place: "Sector Mobile", latitude: 30.25, longitude: -88.08, isShip: false, rank: .captain, assets: "Six boat stations", work: "Rescue, harbor security", isFinal: true),
        .init(id: .largeCutter, name: "418-foot cutter", place: "Alameda, California", latitude: 37.78, longitude: -122.30, isShip: true, rank: .captain, assets: "418 feet, crew up to 170", work: "Long patrols, Bering Sea"),
    ]
    /// The posting whose cases are played on these waters. Marquette has only events.
    public static func at(_ coast: Coast.ID) -> ID? { all.first { $0.coast == coast }?.id }
    /// Every kind of case at any station, in the order the stations open.
    static let everyCase: [CaseKind] = all.flatMap(\.cases).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    public static func byID(_ id: ID) -> Posting { all.first { $0.id == id }! }
}
