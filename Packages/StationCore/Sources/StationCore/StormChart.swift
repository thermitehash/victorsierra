import Foundation

/// The chart for the November storm: eastern Lake Superior from Michipicoten Island to Sault Ste. Marie, both shores.
/// SOURCE: public elevation tiles, by `tools/storm/make_chart.py`. Positions are in metres east and north of its south-west corner.
public struct StormChart: Sendable {
    private struct File: Decodable { let south, west, metresPerDegreeLongitude, width, height, cell: Double, columns: Int, rows: Int, lake: String, land: [[Double]] }
    public struct Place: Identifiable, Sendable {
        public enum Kind: Sendable { case town, light, island, water }
        public let name: String, kind: Kind, position: Vec
        public var id: String { name }
    }
    public static let shared = StormChart()

    public let width: Double, height: Double
    /// Closed outlines of everything that isn't the lake.
    public let land: [[Vec]]
    public let places: [Place]
    private let south: Double, west: Double, east: Double, cell: Double, columns: Int, rows: Int, lake: [UInt8]

    private init() {
        guard let u = Bundle.module.url(forResource: "storm-chart", withExtension: "json"), let d = try? Data(contentsOf: u), let f = try? JSONDecoder().decode(File.self, from: d), let bits = Data(base64Encoded: f.lake)
        else { fatalError("The storm's chart is missing from the app") }
        width = f.width; height = f.height; south = f.south; west = f.west; east = f.metresPerDegreeLongitude; cell = f.cell; columns = f.columns; rows = f.rows; lake = [UInt8](bits)
        land = f.land.map { r in stride(from: 0, to: r.count, by: 2).map { Vec(r[$0], r[$0 + 1]) } }
        func p(_ a: Double, _ b: Double) -> Vec { Vec((b - f.west) * f.metresPerDegreeLongitude, (a - f.south) * 60 * Unit.nm) }
        places = [
            Place(name: "Sault Ste. Marie", kind: .town, position: p(46.50, -84.35)), Place(name: "Grand Marais", kind: .town, position: p(46.67, -85.98)),
            Place(name: "Whitefish Point", kind: .light, position: p(46.771, -84.957)), Place(name: "Crisp Point", kind: .light, position: p(46.753, -85.257)),
            Place(name: "Caribou Island", kind: .island, position: p(47.37, -85.81)), Place(name: "Michipicoten Island", kind: .island, position: p(47.75, -85.80)),
            Place(name: "Whitefish Bay", kind: .water, position: p(46.60, -84.83)), Place(name: "Lake Superior", kind: .water, position: p(47.20, -86.50)),
        ]
    }
    public func position(latitude a: Double, longitude b: Double) -> Vec { Vec((b - west) * east, (a - south) * 60 * Unit.nm) }
    public func coordinate(_ p: Vec) -> (latitude: Double, longitude: Double) { (south + p.y / (60 * Unit.nm), west + p.x / east) }
    public func place(_ n: String) -> Vec { places.first { $0.name == n }!.position }
    /// Whether this is open lake, to the nearest half kilometre.
    public func isLake(_ p: Vec) -> Bool {
        let i = Int((p.x / cell).rounded(.down)), j = Int(((height - p.y) / cell).rounded(.down))
        guard i >= 0, i < columns, j >= 0, j < rows else { return false }
        let n = j * columns + i; return lake[n / 8] & (128 >> UInt8(n % 8)) != 0
    }
}
