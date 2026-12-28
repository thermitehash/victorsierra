import Foundation

/// A position or displacement in metres: x is east, y is north, from the chart's south-west corner.
public struct Vec: Codable, Equatable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    public static let zero = Vec(0, 0)
    public var length: Double { (x * x + y * y).squareRoot() }
    public static func + (a: Vec, b: Vec) -> Vec { Vec(a.x + b.x, a.y + b.y) }
    public static func - (a: Vec, b: Vec) -> Vec { Vec(a.x - b.x, a.y - b.y) }
    public static func * (a: Vec, k: Double) -> Vec { Vec(a.x * k, a.y * k) }
    public static func += (a: inout Vec, b: Vec) { a = a + b }
    public func distance(to b: Vec) -> Double { (self - b).length }
    /// True bearing to another point, 0 to 360.
    public func bearing(to b: Vec) -> Double { normalizedDegrees(atan2(b.x - x, b.y - y) * 180 / .pi) }
    /// A vector of the given length pointing along a true bearing.
    public static func polar(_ degrees: Double, _ length: Double) -> Vec {
        let r = degrees * .pi / 180
        return Vec(sin(r) * length, cos(r) * length)
    }
    /// Turned clockwise, as seen on a chart.
    public func rotated(clockwise degrees: Double) -> Vec {
        let r = degrees * .pi / 180, c = cos(r), s = sin(r)
        return Vec(x * c + y * s, -x * s + y * c)
    }
}

public func normalizedDegrees(_ d: Double) -> Double { let m = d.truncatingRemainder(dividingBy: 360); return m < 0 ? m + 360 : m }
/// Signed difference a - b in -180...180.
public func angleDifference(_ a: Double, _ b: Double) -> Double { let d = normalizedDegrees(a - b); return d > 180 ? d - 360 : d }

public enum Unit {
    public static let nm = 1852.0
    public static let knot = 1852.0 / 3600
    public static let foot = 0.3048
}

/// The sea chart as the rules see it: where the water is, and how deep.
public final class SeaChart: @unchecked Sendable {
    struct Header: Codable { let width: Int, height: Int, cellMetres: Double, north: Double, west: Double }
    public static let ludington = SeaChart()

    public let width: Double, height: Double
    public let west: Double, north: Double, south: Double
    private let header: Header
    private let cells: [Int16]
    private let metresPerDegreeLongitude: Double
    private let metresPerDegreeLatitude = 60 * Unit.nm

    private init() {
        func load(_ ext: String) -> Data {
            guard let url = Bundle.module.url(forResource: "ludington-depth", withExtension: ext), let d = try? Data(contentsOf: url)
            else { fatalError("The Ludington depth grid is missing from the app") }
            return d
        }
        header = try! JSONDecoder().decode(Header.self, from: load("json"))
        cells = load("bin").withUnsafeBytes { raw in raw.bindMemory(to: Int16.self).map { Int16(littleEndian: $0) } }
        precondition(cells.count == header.width * header.height)
        width = Double(header.width) * header.cellMetres
        height = Double(header.height) * header.cellMetres
        west = header.west; north = header.north
        shoreline = Self.findShore(header, cells, width)
        // Matches tools/chart/make_grid.py, which uses the middle of its latitude range.
        metresPerDegreeLongitude = 60 * Unit.nm * cos((43.80 + 44.17) / 2 * .pi / 180)
        south = header.north - height / (60 * Unit.nm)
    }

    public func position(latitude: Double, longitude: Double) -> Vec {
        Vec((longitude - west) * metresPerDegreeLongitude, height - (north - latitude) * metresPerDegreeLatitude)
    }
    public func coordinate(_ p: Vec) -> (latitude: Double, longitude: Double) {
        (north - (height - p.y) / metresPerDegreeLatitude, west + p.x / metresPerDegreeLongitude)
    }
    /// Where the lake meets the land, going east along one latitude.
    func shoreX(_ y: Double) -> Double { shoreline[min(max(Int(((height - y) / header.cellMetres).rounded(.down)), 0), header.height - 1)] }
    private let shoreline: [Double]
    private static func findShore(_ header: Header, _ cells: [Int16], _ width: Double) -> [Double] { (0..<header.height).map { j in
        // Skip specks: land counts once it runs for half a kilometre.
        let row = j * header.width, need = max(1, Int(500 / header.cellMetres)); var run = 0
        for i in 0..<header.width { run = cells[row + i] <= 0 ? run + 1 : 0; if run >= need { return Double(i - need + 1) * header.cellMetres } }
        return width
    } }
    public func contains(_ p: Vec) -> Bool { p.x >= 0 && p.y >= 0 && p.x < width && p.y < height }
    /// Depth in metres; 0 on land. Off the chart to the north, south and west counts as deep water.
    public func depth(_ p: Vec) -> Double {
        let i = Int((p.x / header.cellMetres).rounded(.down)), j = Int(((height - p.y) / header.cellMetres).rounded(.down))
        if i >= header.width { return 0 }
        if i < 0 { return 100 }
        return Double(cells[min(max(j, 0), header.height - 1) * header.width + i]) / 10
    }
    public func isWater(_ p: Vec) -> Bool { depth(p) > 0 }
    /// True when a straight run stays in at least `minDepth` metres of water.
    public func isClear(from a: Vec, to b: Vec, minDepth: Double = 1.5) -> Bool {
        let n = max(1, Int(a.distance(to: b) / 60))
        for k in 0...n where depth(a + (b - a) * (Double(k) / Double(n))) < minDepth { return false }
        return true
    }
}

/// Real places near Ludington. The station itself is fictional.
public enum Place {
    static let c = SeaChart.ludington
    /// Just outside the Ludington breakwaters, where a boat clears the harbor.
    public static let harborEntrance = c.position(latitude: 43.9528, longitude: -86.4740)
    public static let station = c.position(latitude: 43.9528, longitude: -86.4620)
    public static let bigSablePoint = c.position(latitude: 44.0577, longitude: -86.5144)
    /// The light at the end of the north breakwater.
    public static let breakwaterLight = c.position(latitude: 43.9536, longitude: -86.4694)
    /// Open water west of Big Sable Point, used to route boats around it.
    static let offBigSable = c.position(latitude: 44.0610, longitude: -86.5480)
    /// Where the high bluffs south of Ludington begin. Roughly placed.
    static let bluffsNorth = c.position(latitude: 43.900, longitude: -86.450)
    /// Radio towers with direction finding. Positions are invented for the game.
    public static let southTower = c.position(latitude: 43.9560, longitude: -86.4400)
    public static let northTower = c.position(latitude: 44.1450, longitude: -86.4050)
}
