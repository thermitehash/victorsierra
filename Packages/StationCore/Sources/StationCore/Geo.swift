import Foundation

/// A position or displacement in metres: x is east, y is north, from the south-west corner of the first chart (see `SeaChart`).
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

/// The sea chart as the rules see it: where the water is, and how deep. It runs from Wisconsin to Michigan.
///
/// Positions are measured from the south-west corner of the smaller chart that builds 1 to 3 had, so saved cases keep their
/// places. The chart now reaches past that corner, so x and y can be negative.
public final class SeaChart: @unchecked Sendable {
    struct Header: Codable { let width: Int, height: Int, cellMetres: Double, originX: Double, originY: Double }
    public static let ludington = SeaChart()

    public let width: Double, height: Double
    /// The north-west corner, where the printed chart starts.
    public let corner: Vec
    /// The first chart, where cases begin. The water beyond it is there to search and drift into.
    static let caseWidth = 44800.0, caseHeight = 41100.0, caseWest = -86.92, caseNorth = 44.17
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
        corner = Vec(-header.originX, height - header.originY)
        shoreline = Self.findShore(header, cells, width - header.originX)
        // Matches tools/chart/make_grid.py, which uses the middle of its latitude range.
        metresPerDegreeLongitude = 60 * Unit.nm * cos((43.80 + 44.17) / 2 * .pi / 180)
    }

    public func position(latitude: Double, longitude: Double) -> Vec {
        Vec((longitude - Self.caseWest) * metresPerDegreeLongitude, Self.caseHeight - (Self.caseNorth - latitude) * metresPerDegreeLatitude)
    }
    public func coordinate(_ p: Vec) -> (latitude: Double, longitude: Double) {
        (Self.caseNorth - (Self.caseHeight - p.y) / metresPerDegreeLatitude, Self.caseWest + p.x / metresPerDegreeLongitude)
    }
    /// Where the lake meets the Michigan shore, going east along one latitude from the middle of the lake.
    func shoreX(_ y: Double) -> Double { shoreline[min(max(Int(((corner.y - y) / header.cellMetres).rounded(.down)), 0), header.height - 1)] }
    /// The lake shore beside this place, for the chart.
    public func shore(beside y: Double) -> Double { shoreX(y) }
    private let shoreline: [Double]
    private static func findShore(_ header: Header, _ cells: [Int16], _ end: Double) -> [Double] { (0..<header.height).map { j in
        // Skip specks: land counts once it runs for half a kilometre.
        let row = j * header.width, need = max(1, Int(500 / header.cellMetres)); var run = 0
        let middle = Int(header.originX / header.cellMetres)
        for i in middle..<header.width { run = cells[row + i] <= 0 ? run + 1 : 0; if run >= need { return Double(i - middle - need + 1) * header.cellMetres } }
        return end
    } }
    public func contains(_ p: Vec) -> Bool { p.x >= corner.x && p.y >= corner.y - height && p.x < corner.x + width && p.y < corner.y }
    /// Inside the part of the chart where cases begin.
    func startsCases(_ p: Vec) -> Bool { p.x >= 0 && p.y >= 0 && p.x < Self.caseWidth && p.y < Self.caseHeight }
    /// Depth in metres; 0 on land. Off the chart to the north and south, the last row carries on.
    public func depth(_ p: Vec) -> Double {
        let i = Int(((p.x - corner.x) / header.cellMetres).rounded(.down)), j = Int(((corner.y - p.y) / header.cellMetres).rounded(.down))
        guard (0..<header.width).contains(i) else { return 0 }
        return Double(cells[min(max(j, 0), header.height - 1) * header.width + i]) / 10
    }
    public func isWater(_ p: Vec) -> Bool { depth(p) > 0 }
    /// True when a straight run stays in at least `minDepth` metres of water.
    public func isClear(from a: Vec, to b: Vec, minDepth: Double = 1.5) -> Bool {
        let n = max(1, Int(a.distance(to: b) / 60))
        for k in 0...n where depth(a + (b - a) * (Double(k) / Double(n))) < minDepth { return false }
        return !crossesBreakwater(a, b)
    }
    /// True when a straight run would cross one of the Ludington breakwaters, which are far thinner than the squares of the depth grid.
    public func crossesBreakwater(_ a: Vec, _ b: Vec) -> Bool {
        guard min(a.x, b.x) < Place.wallEast, max(a.x, b.x) > Place.wallWest, min(a.y, b.y) < Place.wallNorth, max(a.y, b.y) > Place.wallSouth else { return false }
        func side(_ p: Vec, _ q: Vec, _ r: Vec) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
        return Place.breakwaters.contains { w in zip(w, w.dropFirst()).contains { c, d in side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0 } }
    }
}

/// Real places near Ludington. The station itself is fictional.
public enum Place {
    static let c = SeaChart.ludington
    /// The car ferry's two docks, in Ludington and Manitowoc.
    public static let ferryDocks = [FerryTimes.dock, FerryTimes.manitowoc]
    /// Just outside the Ludington breakwaters, where a boat clears the harbor.
    public static let harborEntrance = c.position(latitude: 43.9528, longitude: -86.4740)
    /// Where 29500 ties up, on the north side of the channel (see `Harbor`).
    public static let dock = Harbor.stationDock
    public static let station = c.position(latitude: 43.9528, longitude: -86.4620)
    /// Air Station Traverse City, at Cherry Capital Airport, which covers Lake Michigan.
    public static let airStation = c.position(latitude: 44.7406, longitude: -85.5822)
    /// In nautical miles. SOURCE: SAR Addendum M16130.2D, table 5-6, page 5-17: radius of action of the H-60, which flies from there.
    public static let aircraftRadius = 300
    public static let bigSablePoint = c.position(latitude: 44.0577, longitude: -86.5144)
    /// The light at the end of the north breakwater.
    public static let breakwaterLight = c.position(latitude: 43.95355, longitude: -86.46955)
    /// The two breakwaters, each from its light to the shore. SOURCE: USACE topobathy lidar of 2019, 1 metre grid, from NOAA's
    /// public bucket (`tools/chart/make_harbor.py`). The chart draws them from the same survey.
    public static let breakwaters = [
        [(43.95355, -86.46955), (43.95674, -86.46444), (43.95667, -86.46183)],
        [(43.95193, -86.46920), (43.94864, -86.46522), (43.94837, -86.46016)]
    ].map { $0.map { c.position(latitude: $0.0, longitude: $0.1) } }
    static let wallWest = breakwaters.joined().map(\.x).min()!, wallEast = breakwaters.joined().map(\.x).max()!
    static let wallSouth = breakwaters.joined().map(\.y).min()!, wallNorth = breakwaters.joined().map(\.y).max()!
    /// Sheltered water just inside the entrance, where a boat turns once it is past the lights.
    static let basin = c.position(latitude: 43.9528, longitude: -86.4667)
    /// The lights printed on the chart. SOURCE for the last three: their Wikipedia pages, read December 29, 2026.
    public static let lights = [bigSablePoint, breakwaterLight,
                                c.position(latitude: 43.65167, longitude: -86.53889),      // Little Sable Point
                                c.position(latitude: 44.2517, longitude: -86.3464),        // Manistee North Pierhead
                                c.position(latitude: 44.09275, longitude: -87.64359)]      // Manitowoc Breakwater
    /// Open water west of Big Sable Point, used to route boats around it.
    static let offBigSable = c.position(latitude: 44.0610, longitude: -86.5480)
    /// Where the high bluffs south of Ludington begin. Roughly placed.
    static let bluffsNorth = c.position(latitude: 43.900, longitude: -86.450)
    /// Radio towers with direction finding. Positions are invented for the game.
    public static let southTower = c.position(latitude: 43.9560, longitude: -86.4400)
    public static let northTower = c.position(latitude: 44.1450, longitude: -86.4050)
}
