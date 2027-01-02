import Foundation

/// The water that moves by itself: a mean flow and five tides at every place on a grid, and the height of the sea at the bay's mouth.
/// The lakes have none, so a coast without a tide drifts exactly as it did before there was one.
///
/// SOURCE: NOAA's Chesapeake Bay Operational Forecast System (CBOFS), hourly surface currents of July 2026, fitted by `tools/tide/fit_tide.py`.
/// Against 24 hours of December 20, 2026, which the fit never saw, it is right to 0.12 to 0.19 m/s, with a correlation of 0.91 to 0.96.
public final class Tide: @unchecked Sendable {
    private struct Header: Codable { let rows: Int, columns: Int, south: Double, west: Double, step: [Double], speeds: [Double], height: [Double] }
    private let header: Header, cells: [Float], corner: Vec, step: Vec
    /// Hours from the start of 2016 in universal time, which the fit counts in, to the start of 2026 there. Cases have no year, and their days of the week are 2026's.
    private static let year2026 = 3653.0 * 24

    init(_ name: String, on chart: SeaChart, utc: @escaping @Sendable (Int) -> Double = Coast.eastern) {
        self.utc = utc
        func load(_ ext: String) -> Data {
            guard let u = Bundle.module.url(forResource: name, withExtension: ext), let d = try? Data(contentsOf: u) else { fatalError("The tide \(name) is missing from the app") }
            return d
        }
        header = try! JSONDecoder().decode(Header.self, from: load("json"))
        cells = load("bin").withUnsafeBytes { $0.bindMemory(to: Int16.self).map { Float(Int16(littleEndian: $0)) / 1000 } }
        precondition(cells.count == header.rows * header.columns * 22)
        corner = chart.position(latitude: header.south, longitude: header.west)
        step = chart.position(latitude: header.south + header.step[0], longitude: header.west + header.step[1]) - corner
    }

    /// How much each part counts at one moment. The same for every place, so it is worked out once for thousands of guesses.
    final class Moment: Sendable { let parts: [Float], height: Double; init(parts: [Float], height: Double) { self.parts = parts; self.height = height } }
    /// `t` is in seconds after midnight on the day of the case, in local time: four hours behind universal time in summer and five in winter, as in `Weather.daylight`.
    /// To the nearest minute, and kept, because thousands of guesses ask for the same few hours.
    func moment(_ t: Double, _ w: Weather) -> Moment {
        let days = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334][w.month - 1] + w.day - 1, minute = Int((t / 60).rounded()), key = days * 100_000 + minute
        lock.lock(); defer { lock.unlock() }
        if let m = kept[key] { return m }
        if kept.count > 6000 { kept = [:] }
        let m = work(Double(minute) * 60, days, w.month); kept[key] = m; return m
    }
    private let utc: @Sendable (Int) -> Double
    private let lock = NSLock(); private var kept: [Int: Moment] = [:]
    private func work(_ t: Double, _ days: Int, _ month: Int) -> Moment {
        let h = Self.year2026 + Double(days) * 24 + t / 3600 + -utc(month)
        let all = [1.0] + header.speeds.flatMap { s -> [Double] in let a = (s * h).truncatingRemainder(dividingBy: 360) * .pi / 180; return [cos(a), sin(a)] }
        return Moment(parts: all.map(Float.init), height: zip(all, header.height).reduce(0) { $0 + $1.0 * $1.1 })
    }
    /// The current as a velocity, m/s, between the four nearest points of the grid. Past its edges the last ones carry on.
    func current(_ p: Vec, _ m: Moment) -> Vec {
        let x = min(max((p.x - corner.x) / step.x, 0), Double(header.columns) - 1.001), y = min(max((p.y - corner.y) / step.y, 0), Double(header.rows) - 1.001)
        let i = Int(x), j = Int(y), fx = Float(x - Double(i)), fy = Float(y - Double(j))
        var east: Float = 0, north: Float = 0
        cells.withUnsafeBufferPointer { c in m.parts.withUnsafeBufferPointer { a in
            for (dj, di, k) in [(0, 0, (1 - fx) * (1 - fy)), (0, 1, fx * (1 - fy)), (1, 0, (1 - fx) * fy), (1, 1, fx * fy)] {
                let at = ((j + dj) * header.columns + i + di) * 22; var e: Float = 0, n: Float = 0
                for q in 0..<11 { e += a[q] * c[at + 2 * q]; n += a[q] * c[at + 2 * q + 1] }
                east += k * e; north += k * n
            }
        } }
        return Vec(Double(east), Double(north))
    }
    /// How far the tide alone carries something while its own drift moves it by `own`. In steps of ten minutes at most, each with the current at its middle.
    func carry(_ p: Vec, _ w: Weather, _ a: Double, _ b: Double, own: (Double, Double) -> Vec) -> Vec {
        let n = max(1, Int((abs(b - a) / 600).rounded(.up))), h = (b - a) / Double(n); var q = p
        for k in 0..<n {
            let t = a + Double(k) * h, d = own(t, t + h), m = moment(t + h / 2, w), first = current(q, m)
            q += d + (abs(h) > 90 ? current(q + d * 0.5 + first * (h / 2), m) : first) * h
        }
        return q - p
    }
}

/// The tide as the station reads it from the tables: at one named place, never where the trouble is.
public struct TideReport: Equatable, Sendable {
    /// Flooding is into the bay, ebbing is out to sea.
    public let state: String, knots: Double, toward: Double, slack: Double, feet: Double, place: String
    /// "Ebbing 1.8 kt toward the southeast. It turns at about 1540."
    public var words: String { (state == "Slack" ? "slack. The next turn is" : "\(state.lowercased()) \(String(format: "%.1f", knots)) kt toward the \(Game.pointNames[Game.point(toward)].lowercased()). It turns") + " at about \(Clock.text((slack / 600).rounded() * 600))." }
    /// "Ebbing 1.8 kt"
    public var text: String { state == "Slack" ? "Slack" : "\(state) \(String(format: "%.1f", knots)) kt" }
}

extension Game {
    /// Nil where there is no tide.
    public var tide: TideReport? {
        guard let tide = Coast.now.tide else { return nil }
        let w = state.weather, spot = Coast.now.tidePlace, flood = Coast.now.floodToward
        func along(_ t: Double) -> Double { let v = tide.current(spot.position, tide.moment(t, w)), u = Vec.polar(flood, 1); return (v.x * u.x + v.y * u.y) / Unit.knot }
        let now = along(clock), v = tide.current(spot.position, tide.moment(clock, w)); var t = clock
        repeat { t += 300 } while (along(t) > 0) == (now > 0) && t < clock + 14 * 3600
        // Tidal current tables call it slack while it runs at less than about a quarter of a knot. GUESS for the number.
        return TideReport(state: abs(now) < 0.25 ? "Slack" : now > 0 ? "Flooding" : "Ebbing", knots: v.length / Unit.knot, toward: normalizedDegrees(Vec.zero.bearing(to: v)), slack: t, feet: tide.moment(clock, w).height / Unit.foot, place: spot.name)
    }
    /// How the tide is expected to run, for arrows on the chart. Velocities in m/s; empty on the lakes.
    public func currents(at places: [Vec]) -> [Vec] {
        guard let tide = Coast.now.tide else { return [] }
        let m = tide.moment(clock, state.weather); return places.map { tide.current($0, m) }
    }
}
