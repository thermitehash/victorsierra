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
    public static let ludington = SeaChart("ludington-depth", west: -86.92, north: 44.17, height: 41100, middle: (43.80 + 44.17) / 2, cases: (.zero, Vec(44800, 41100)))
    /// Cases there begin between Big Bay and Laughing Whitefish Point.
    public static let marquette = SeaChart("marquette-depth", west: -88, north: 47.05, height: 72200, middle: 46.725, cases: (Vec(27000, 5500), Vec(80000, 47000)))
    /// Cases there begin between Hampton Roads and ten miles outside the capes.
    public static let littlecreek = SeaChart("littlecreek-depth", west: -76.45, north: 37.45, height: 100000, middle: 37, cases: (Vec(13300, 27800), Vec(56800, 74400)))
    /// The north shore of Puerto Rico and the ocean off it, for weekly events.
    static let sanjuan = SeaChart("sanjuan-depth", west: -66.36, north: 18.72, height: 40000, middle: 18.54, cases: (Vec(3000, 8000), Vec(52000, 38000)))
    /// The south coast of Cornwall from Mount's Bay to the Dodman, for weekly events.
    static let falmouth = SeaChart("falmouth-depth", west: -5.45, north: 50.30, height: 55600, middle: 50.05, cases: (Vec(3000, 3000), Vec(57000, 52000)))
    /// The Hauraki Gulf, for weekly events.
    static let auckland = SeaChart("auckland-depth", west: 174.65, north: -36.40, height: 61100, middle: -36.675, cases: (Vec(3000, 3000), Vec(68300, 58100)))
    /// The chart of the coast in play.
    public static var now: SeaChart { Coast.now.chart }

    public let width: Double, height: Double
    /// The north-west corner, where the printed chart starts.
    public let corner: Vec
    /// Where cases begin, as its south-west and north-east corners. The water beyond is there to search and drift into.
    let cases: (low: Vec, high: Vec)
    /// The longitude where x is 0, and a latitude with its y.
    private let west: Double, north: Double, northY: Double
    private let header: Header
    private let cells: [Int16]
    private let metresPerDegreeLongitude: Double
    private let metresPerDegreeLatitude = 60 * Unit.nm

    private init(_ name: String, west: Double, north: Double, height northY: Double, middle: Double, cases: (Vec, Vec)) {
        self.west = west; self.north = north; self.northY = northY; self.cases = cases
        func load(_ ext: String) -> Data {
            guard let url = Bundle.module.url(forResource: name, withExtension: ext), let d = try? Data(contentsOf: url)
            else { fatalError("The depth grid \(name) is missing from the app") }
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
        metresPerDegreeLongitude = 60 * Unit.nm * cos(middle * .pi / 180)
    }

    public func position(latitude: Double, longitude: Double) -> Vec {
        Vec((longitude - west) * metresPerDegreeLongitude, northY - (north - latitude) * metresPerDegreeLatitude)
    }
    public func coordinate(_ p: Vec) -> (latitude: Double, longitude: Double) {
        (north - (northY - p.y) / metresPerDegreeLatitude, west + p.x / metresPerDegreeLongitude)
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
    func startsCases(_ p: Vec) -> Bool { p.x >= cases.low.x && p.y >= cases.low.y && p.x < cases.high.x && p.y < cases.high.y }
    /// Depth in metres; 0 on land. Off the chart to the north and south, the last row carries on.
    public func depth(_ p: Vec) -> Double {
        let i = Int(((p.x - corner.x) / header.cellMetres).rounded(.down)), j = Int(((corner.y - p.y) / header.cellMetres).rounded(.down))
        guard (0..<header.width).contains(i) else { return 0 }
        return Double(cells[min(max(j, 0), header.height - 1) * header.width + i]) / 10
    }
    /// Metres to the nearest land, counted cell by cell, so a few percent rough. For coasts that bend; Ludington's runs nearly straight and has `shoreX`.
    func toLand(_ p: Vec) -> Double {
        let i = Int(((p.x - corner.x) / header.cellMetres).rounded(.down)), j = Int(((corner.y - p.y) / header.cellMetres).rounded(.down))
        return Double(landDistance[min(max(j, 0), header.height - 1) * header.width + min(max(i, 0), header.width - 1)]) * header.cellMetres
    }
    private lazy var landDistance: [Float] = {
        let w = header.width, h = header.height, d = Float(2).squareRoot()
        var a = cells.map { $0 > 0 ? Float(1e6) : 0 }
        func pull(_ k: Int, _ i: Int, _ j: Int, _ by: Float) { if i >= 0, i < w, j >= 0, j < h { a[k] = min(a[k], a[j * w + i] + by) } }
        for j in 0..<h { for i in 0..<w { let k = j * w + i; pull(k, i - 1, j, 1); pull(k, i, j - 1, 1); pull(k, i - 1, j - 1, d); pull(k, i + 1, j - 1, d) } }
        for j in (0..<h).reversed() { for i in (0..<w).reversed() { let k = j * w + i; pull(k, i + 1, j, 1); pull(k, i, j + 1, 1); pull(k, i + 1, j + 1, d); pull(k, i - 1, j + 1, d) } }
        return a
    }()
    /// The way that leads off the land, as a true bearing.
    func offshore(_ p: Vec) -> Double {
        let e = 2 * header.cellMetres
        return Vec.zero.bearing(to: Vec(toLand(p + Vec(e, 0)) - toLand(p - Vec(e, 0)), toLand(p + Vec(0, e)) - toLand(p - Vec(0, e))))
    }
    public func isWater(_ p: Vec) -> Bool { depth(p) > 0 }
    /// True when a straight run stays in at least `minDepth` metres of water.
    public func isClear(from a: Vec, to b: Vec, minDepth: Double = 1.5) -> Bool {
        let n = max(1, Int(a.distance(to: b) / 60))
        for k in 0...n where depth(a + (b - a) * (Double(k) / Double(n))) < minDepth { return false }
        return !crossesBreakwater(a, b)
    }
    /// True when a straight run would cross a breakwater. They are far thinner than the squares of the depth grid.
    public func crossesBreakwater(_ a: Vec, _ b: Vec) -> Bool {
        let k = self === SeaChart.ludington ? Place.ludingtonWalls : self === SeaChart.marquette ? Place.marquetteWalls : self === SeaChart.sanjuan ? EventCoast.sanjuan.walls : nil
        guard let k, min(a.x, b.x) < k.east, max(a.x, b.x) > k.west, min(a.y, b.y) < k.north, max(a.y, b.y) > k.south else { return false }
        func side(_ p: Vec, _ q: Vec, _ r: Vec) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
        return k.lines.contains { w in zip(w, w.dropFirst()).contains { c, d in side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0 } }
    }
}

/// Real places on the coast in play.
public enum Place {
    /// Ludington's own chart, for the cases that only happen there.
    static let c = SeaChart.ludington
    /// The car ferry's two docks, in Ludington and Manitowoc.
    public static let ferryDocks = [FerryTimes.dock, FerryTimes.manitowoc]
    /// Just outside the breakwaters, where a boat clears the harbor.
    public static var harborEntrance: Vec { Coast.now.entrance }
    /// Where 29500 ties up, inside the harbor (see `Harbor`).
    public static var dock: Vec { Harbor.dock }
    public static var station: Vec { Coast.now.station }
    /// Where the rescue aircraft is kept.
    /// SOURCE for Little Creek: Air Station Elizabeth City flies the same aircraft, from 36.2606 north, 76.1746 west (airnav.com/airport/KECG).
    /// Air Station Traverse City, at Cherry Capital Airport. It covers Lake Michigan and Lake Superior, and stands about 130 miles from Marquette.
    public static var airStation: Vec { switch Coast.now.id { case .ludington: homeStation; case .marquette: awayStation; case .littlecreek: elizabethCity; default: Coast.now.event!.airStation } }
    private static let elizabethCity = SeaChart.littlecreek.position(latitude: 36.2606, longitude: -76.1746)
    private static let homeStation = c.position(latitude: 44.7406, longitude: -85.5822), awayStation = SeaChart.marquette.position(latitude: 44.7406, longitude: -85.5822)
    /// In nautical miles. SOURCE: SAR Addendum M16130.2D, table 5-6, page 5-17: radius of action of the H-60, which flies from there.
    public static let aircraftRadius = 300
    /// The light that shows farthest along the coast.
    public static var farLight: Vec { Coast.now.farLight }
    /// The light at the end of the harbor's breakwater.
    public static var breakwaterLight: Vec { Coast.now.breakwaterLight }
    /// Ludington's two breakwaters, each from its light to the shore. SOURCE: USACE topobathy lidar of 2019, 1 metre grid, from NOAA's
    /// public bucket (`tools/chart/make_harbor.py`). The chart draws them from the same survey.
    public static let breakwaters = [
        [(43.95355, -86.46955), (43.95674, -86.46444), (43.95667, -86.46183)],
        [(43.95193, -86.46920), (43.94864, -86.46522), (43.94837, -86.46016)]
    ].map { $0.map { c.position(latitude: $0.0, longitude: $0.1) } }
    struct Walls {
        let lines: [[Vec]], west: Double, east: Double, south: Double, north: Double
        init(_ l: [[Vec]]) { let x = l.joined().map(\.x), y = l.joined().map(\.y); lines = l; west = x.min()!; east = x.max()!; south = y.min()!; north = y.max()! }
    }
    static let ludingtonWalls = Walls(breakwaters)
    /// Marquette's lower harbor breakwater and the one at Presque Isle, as the chart draws them (`tools/chart/make_chart.py`). The lights at their
    /// ends are from Coast Pilot 6, chapter 13. The bend and the shore ends are roughly placed.
    static let marquetteWalls = Walls([
        [(46.5455, -87.3765), (46.5385, -87.3775), (46.53389, -87.37472)],
        [(46.5800, -87.3835), (46.57444, -87.37444)]
    ].map { $0.map { SeaChart.marquette.position(latitude: $0.0, longitude: $0.1) } })
    /// Sheltered water just inside Ludington's entrance, where a boat turns once it is past the lights.
    static let basin = c.position(latitude: 43.9528, longitude: -86.4667)
    /// The lights printed on the chart.
    public static var lights: [Vec] { Coast.now.lights }
    /// Radio towers with direction finding.
    public static var southTower: Vec { Coast.now.towers[0] }
    public static var northTower: Vec { Coast.now.towers[1] }
}
