import Foundation

/// The rain and cloud over one case, everywhere on its chart. It is worked out from the case's own weather, date and dice, so it is never
/// stored, never downloaded, and the same whenever it is looked at. What the player sees of it is what a real radar, satellite or airport
/// would make of it: see `SkyPicture` and `Metar`.
///
/// The kinds of sky are chosen to agree with what the case already says. How each is laid out (sizes, speeds, how much of the sky it fills)
/// is a GUESS, shaped after ordinary examples.
struct Sky: Sendable {
    enum Scene: Equatable, Sendable {
        /// A line of thunderstorms that reaches the harbor at this time.
        case line(at: Double)
        /// A low deck with rain in it. The airport beside the harbor closes at this time.
        case lowCloud(closes: Double)
        case fog, showers, fair
    }
    let scene: Scene, weather: Weather, seed: UInt64, coast: Coast.ID, harbor: Vec
    /// The way everything in the sky is carried, metres a second.
    let steer: Vec
    /// How much of a fair sky has cloud in it, 0 to 1.
    let cover: Double
    let isIced: Bool

    init(_ s: GameState) {
        isIced = s.kind == .ice; weather = s.weather; coast = s.coast ?? .ludington; harbor = Coast.byID(coast).entrance
        // Its own dice, so that looking at the sky never changes the case.
        seed = s.seed &* 0x9E37 &+ UInt64(s.weather.month * 100 + s.weather.day) &* 6151; var r = SeededRandom(seed: seed); _ = r.next()
        if s.kind == .disabled, let at = s.story?.stormAt, at > 0 { scene = .line(at: at) }
        // The squall had just come through when the call was made, see `Story.bay`.
        else if s.kind == .squall { scene = .line(at: s.opened - 0.6 * 3600) }
        else if s.kind == .tug { scene = .lowCloud(closes: s.story?.more?.closes ?? s.opened + 3600) }
        else if s.weather.visibilityNM < 1 { scene = .fog }
        else if s.kind != .ice, s.weather.visibilityNM <= 4 || s.weather.visibilityNM <= 6 && r.chance(0.5) { scene = .showers }
        else { scene = .fair }
        cover = r.uniform(0.15, 0.6)
        if case .line(let at) = scene {
            // GUESS: 28 to 38 knots, the way the wind blows once it is through.
            steer = Vec.polar(weather.windFrom(at + 3600) + 180, r.uniform(28, 38) * Unit.knot)
        } else {
            // GUESS: a mile or two up the wind is stronger, and has turned clockwise.
            steer = Vec.polar(weather.windFrom(s.opened) + 180 + r.uniform(10, 30), max(weather.windKnots(s.opened) * 1.6, 12) * Unit.knot)
        }
    }

    /// Metres past the front of the line: more than zero is still ahead of it.
    func ahead(_ p: Vec, _ t: Double, of at: Double) -> Double {
        let v = max(steer.length, 1), u = steer * (1 / v), d = p - harbor, along = d.x * u.y - d.y * u.x
        // It bends and bulges, but it crosses the harbor when it should.
        func bump(_ a: Double) -> Double { 11_000 * noise(Vec(a / 45_000, 7.3)) + 5000 * noise(Vec(a / 13_000, 3.1)) + 1800 * noise(Vec(a / 4500, 5.7)) }
        let bend = bump(along) - bump(0) + along * along / 900_000
        return d.x * u.x + d.y * u.y + (at - t) * v + bend
    }
    /// How far the line reaches either way from the harbor, 1 in the middle and 0 past its ends.
    private func reach(_ p: Vec) -> Double {
        let u = steer * (1 / max(steer.length, 1)), d = p - harbor
        return 1 - Self.smooth(130_000, 210_000, abs(d.x * u.y - d.y * u.x))
    }

    /// The rain falling at a place, as a radar right above it would measure it, and how high the rain cloud stands, metres.
    func rain(_ p: Vec, _ t: Double) -> (dBZ: Double, top: Double) {
        let q = p - steer * t
        switch scene {
        case .line(let at):
            let x = ahead(p, t, of: at), r = reach(p); guard x < 2000, x > -110_000, r > 0 else { return (0, 0) }
            let n = fractal(q * (1 / 9000.0), 3), front = Self.smooth(1500, -1500, x) * Self.smooth(-20_000, -7000, x)
            let core = (38 + 34 * n) * front, wide = (12 + 30 * fractal(q * (1 / 30_000.0), 3)) * Self.smooth(0, -9000, x) * Self.smooth(-110_000, -45_000, x)
            return (min(max(core, wide), 63) * r, front > 0.4 ? 9000 + 6000 * n : 7500)
        case .lowCloud:
            let n = fractal(q * (1 / 26_000.0), 4); return (n < 0.47 ? 0 : min(14 + (n - 0.47) * 95, 36), 4500)
        case .showers:
            let n = fractal(q * (1 / 14_000.0), 3); return (n < 0.6 ? 0 : min(14 + (n - 0.6) * 170, 46), 5000 + 9000 * max(n - 0.6, 0))
        case .fog, .fair: return (0, 0)
        }
    }

    /// How much cloud a satellite sees at a place, 0 to 1, and the height of its top, metres.
    func cloud(_ p: Vec, _ t: Double) -> (amount: Double, top: Double) {
        let q = p - steer * t
        /// Puffs of fair weather cloud, and thin streaks far above them.
        func fair(_ share: Double) -> (Double, Double) {
            let puff = Self.smooth(0.66 - 0.28 * share, 0.98 - 0.28 * share, fractal(warped(q, 9000), 5))
            let u = steer * (1 / max(steer.length, 1)), high = Self.smooth(0.55, 0.9, fractal(Vec((q.x * u.x + q.y * u.y) / 120_000, (q.x * u.y - q.y * u.x) / 24_000), 3)) * 0.45
            return (max(puff * 0.85, high), (puff * 2200 + high * 9500) / max(puff + high, 0.001))
        }
        switch scene {
        case .line(let at):
            // The top of the storm spreads out ahead of it.
            let x = ahead(p, t, of: at), n = fractal(warped(q, 24_000), 5), edge = 34_000 + 30_000 * n, r = Self.smooth(0, 0.5, reach(p))
            let shield = Self.smooth(edge, edge - 22_000, x) * Self.smooth(-190_000, -110_000, x) * r
            let f = fair(cover); return shield > f.0 ? (shield * (0.8 + 0.2 * n), 6500 + 4000 * n + 4500 * Self.smooth(20_000, -5000, x) * Self.smooth(-60_000, -10_000, x) * n) : f
        case .lowCloud: let n = fractal(warped(q, 26_000), 5); return (0.72 + 0.28 * Self.smooth(0.3, 0.55, n), 1800 + 4500 * Self.smooth(0.42, 0.65, n))
        case .showers:
            // The tall clouds stand where the rain falls.
            let n = fractal(q * (1 / 14_000.0), 3), f = fair(0.8), tall = Self.smooth(0.42, 0.66, n), a = max(tall * (0.8 + 0.2 * f.0), f.0); return (a, f.1 * (1 - tall) + (4000 + 14_000 * max(n - 0.45, 0) + 1500 * f.0) * tall)
        case .fog: let f = fair(cover * 0.4), g = fog(p); return g > f.0 ? (g * 0.92, 150) : f
        case .fair: return fair(cover)
        }
    }
    /// How thick the fog is, 1 at the harbor. It hardly moves.
    func fog(_ p: Vec) -> Double {
        guard scene == .fog else { return 0 }
        let near = 1 - Self.smooth(12_000, 85_000, p.distance(to: harbor)); return Self.smooth(0.42, 0.62, 0.45 * fractal(p * (1 / 22_000.0), 4) + 0.62 * near)
    }

    // MARK: Noise

    /// The place in units of `size`, pushed about by a slower noise, so clouds curl instead of lining up with the squares the noise is made on.
    private func warped(_ q: Vec, _ size: Double) -> Vec { let a = q * (1 / size), b = a * 0.45; return a + Vec(noise(b + Vec(31.7, 4.4)) - 0.5, noise(b + Vec(8.1, 57.3)) - 0.5) * 2.4 }

    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let q = min(max((x - a) / (b - a), 0), 1); return q * q * (3 - 2 * q) }
    private func corner(_ i: Int, _ j: Int) -> Double {
        var z = seed ^ (UInt64(bitPattern: Int64(i)) &* 0x9E37_79B9_7F4A_7C15) ^ (UInt64(bitPattern: Int64(j)) &* 0xC2B2_AE3D_27D4_EB4F)
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9; z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB; return Double((z ^ (z >> 31)) >> 11) * 0x1p-53
    }
    /// Smooth, 0 to 1, with one bump to each unit.
    func noise(_ p: Vec) -> Double {
        let fx = p.x.rounded(.down), fy = p.y.rounded(.down), i = Int(fx), j = Int(fy); var a = p.x - fx, b = p.y - fy
        a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b)
        return (corner(i, j) * (1 - a) + corner(i + 1, j) * a) * (1 - b) + (corner(i, j + 1) * (1 - a) + corner(i + 1, j + 1) * a) * b
    }
    /// Bumps with smaller bumps on them, 0 to 1. Each size is turned a little, so the squares never show.
    func fractal(_ p: Vec, _ sizes: Int) -> Double {
        var q = p, sum = 0.0, k = 1.0, all = 0.0
        for _ in 0..<sizes { sum += noise(q) * k; all += k; k *= 0.5; q = Vec(q.x * 1.64 + q.y * 1.22 + 19.7, q.y * 1.64 - q.x * 1.22 + 7.1) }
        return min(max((sum / all - 0.5) * 1.35 + 0.5, 0), 1)
    }
}

/// A weather radar whose picture the station can look at.
/// SOURCE: NOAA, NCEI, nexrad-stations.txt. Heights are in feet above the sea.
public struct RadarSite: Sendable {
    public let code: String, name: String, latitude: Double, longitude: Double, feet: Double
    public static func of(_ c: Coast.ID) -> RadarSite {
        switch c {
        case .ludington: RadarSite(code: "KGRR", name: "Grand Rapids", latitude: 42.893889, longitude: -85.544889, feet: 875)
        case .marquette: RadarSite(code: "KMQT", name: "Marquette", latitude: 46.531111, longitude: -87.548333, feet: 1525)
        case .littlecreek: RadarSite(code: "KAKQ", name: "Wakefield", latitude: 36.98405, longitude: -77.007361, feet: 255)
        default: Coast.byID(c).event!.radar
        }
    }
    /// Metres. GUESS: the usual long picture of a single radar, 248 nautical miles.
    static let range = 248 * Unit.nm
    /// SOURCE: NEXRAD Technical Information: the lowest scan looks up at half a degree, and the beam is 0.925 degrees wide.
    static let tilt = 0.5, beam = 0.925
    /// Metres above the ground at the radar of a ray that leaves at so many degrees. The beam climbs because it is tilted and because the earth
    /// curves away under it. SOURCE: the usual four-thirds earth formula.
    static func height(_ range: Double, _ degrees: Double) -> Double { range * sin(degrees * .pi / 180) + range * range / (2 * 4 / 3 * 6_371_000) }
    /// The middle of the lowest beam above a place, in feet.
    public func beamFeet(over p: Vec, on c: SeaChart) -> Double { Self.height(p.distance(to: c.position(latitude: latitude, longitude: longitude)), Self.tilt) / Unit.foot }
}

/// One picture of the sky, laid over a square of the chart, with its own time. It is always a few minutes old.
public struct SkyPicture: Sendable {
    public enum Layer: String, CaseIterable, Sendable { case radar, clouds }
    /// Which square of the chart a picture covers. The bigger the square, the coarser the picture.
    public struct Area: Hashable, Sendable {
        /// Metres on a side.
        public let side: Double, middle: Vec
        public static func == (a: Area, b: Area) -> Bool { a.side == b.side && a.middle == b.middle }
        public func hash(into h: inout Hasher) { h.combine(side); h.combine(middle.x); h.combine(middle.y) }
        /// The square for a window this many metres across. It is bigger than the window and stays the same for small moves.
        public init(around p: Vec, across: Double) {
            side = pow(2, log2(max(across * 1.35, 8000)).rounded(.up)); let step = side / 8
            middle = Vec((p.x / step).rounded() * step, (p.y / step).rounded() * step)
        }
    }
    public static let pixels = 256
    public let layer: Layer, area: Area, time: Double
    /// Four bytes to a pixel, red, green, blue and alpha, with the colors already multiplied by alpha. The first row is the north edge.
    public let bytes: [UInt8]
}

/// What it takes to draw the sky, copied out of the case so the drawing can happen away from the main thread.
public struct SkyView: Sendable {
    let sky: Sky
    /// The radar scans oftener while there is rain about. SOURCE: NEXRAD Technical Information: patterns of 4.3 to 6 minutes in rain and 7 to 11 without.
    /// GUESS: 5 and 7, and two minutes until the picture is out.
    var scan: Double { sky.scene == .fair || sky.scene == .fog ? 420 : 300 }
    /// Seconds from one picture to the next.
    public func every(_ l: SkyPicture.Layer) -> Double { l == .radar ? scan : 300 }
    /// The times the pictures of a layer were taken, newest first, for looking back over this many seconds.
    public func times(_ l: SkyPicture.Layer, at clock: Double, back: Double) -> [Double] { let t = time(l, at: clock), e = every(l); return stride(from: 0, through: back, by: e).map { t - $0 } }
    /// The last picture taken by some moment in the past, and never one that isn't out yet.
    public func time(_ l: SkyPicture.Layer, by past: Double, at clock: Double) -> Double { min((past / every(l)).rounded(.down) * every(l), time(l, at: clock)) }
    /// When the newest picture was taken.
    public func time(_ l: SkyPicture.Layer, at clock: Double) -> Double {
        let every = every(l), late = l == .radar ? 120.0 : 300      // SOURCE: NESDIS, ABI scan modes: the United States every five minutes. GUESS: five more until it arrives
        return ((clock - late) / every).rounded(.down) * every
    }
    /// The satellite sees by sunlight, and by warmth when there is none.
    public func isByWarmth(_ t: Double) -> Bool { let d = t - (t / 86400).rounded(.down) * 86400, sun = sky.weather.daylight; return d < sun.lowerBound + 1800 || d > sun.upperBound - 1800 }
    /// Whether the newest radar picture has any rain within this many metres of the harbor.
    public func hasRain(at clock: Double, within r: Double = 185_200) -> Bool { hasRain(taken: time(.radar, at: clock), within: r) }
    public func hasRain(taken t: Double, within r: Double = 185_200) -> Bool {
        return stride(from: -r, through: r, by: r / 24).contains { x in stride(from: -r, through: r, by: r / 24).contains { y in x * x + y * y < r * r && echo(sky.harbor + Vec(x, y), t) >= Self.least } }
    }

    static let least = 10.0
    private var site: Vec { let s = RadarSite.of(sky.coast); return Coast.byID(sky.coast).chart.position(latitude: s.latitude, longitude: s.longitude) }
    /// What the radar makes of the rain at a place. Nothing is seen past its range, and shallow rain far off is under its beam.
    func echo(_ p: Vec, _ t: Double) -> Double {
        let o = site, d = p - o, r = d.length; guard r < RadarSite.range, r > 500 else { return 0 }
        // One wedge of its sweep: half a degree wide, and half a kilometre deep.
        let q = o + Vec.polar((o.bearing(to: p) * 2).rounded(.down) / 2 + 0.25, (r / 500).rounded(.down) * 500 + 250), rain = sky.rain(q, t)
        guard rain.dBZ > 5 else { return 0 }
        let low = RadarSite.height(r, RadarSite.tilt - RadarSite.beam / 2), high = RadarSite.height(r, RadarSite.tilt + RadarSite.beam / 2)
        let filled = min((rain.top - low) / max(high - low, 1), 1); guard filled > 0.02 else { return 0 }
        return rain.dBZ + 10 * log10(filled)
    }

    /// The colors of a weather radar, every five from 10 dBZ. SOURCE for what they stand for: NOAA JetStream, "Reflectivity".
    /// The colors are the ones long used on American radar pages, from memory.
    public static let colors: [(from: Double, red: UInt8, green: UInt8, blue: UInt8)] = [
        (10, 1, 159, 244), (15, 3, 0, 244), (20, 2, 253, 2), (25, 1, 197, 1), (30, 0, 142, 0), (35, 253, 248, 2), (40, 229, 188, 0), (45, 253, 149, 0), (50, 253, 0, 0), (55, 212, 0, 0), (60, 188, 0, 0)]

    public func picture(_ l: SkyPicture.Layer, _ a: SkyPicture.Area, at clock: Double) -> SkyPicture { picture(l, a, taken: time(l, at: clock)) }
    /// The picture that was taken at this time.
    public func picture(_ l: SkyPicture.Layer, _ a: SkyPicture.Area, taken t: Double) -> SkyPicture {
        let n = SkyPicture.pixels, cell = a.side / Double(n), warm = isByWarmth(t), corner = a.middle + Vec(-a.side / 2, a.side / 2)
        var out = [UInt8](repeating: 0, count: n * n * 4)
        func put(_ k: Int, _ r: Double, _ g: Double, _ b: Double, _ alpha: Double) { out[k] = UInt8(r * alpha); out[k + 1] = UInt8(g * alpha); out[k + 2] = UInt8(b * alpha); out[k + 3] = UInt8(255 * alpha) }
        var before = [Double](repeating: 0, count: n)       // the row to the north, for the light on the clouds
        for j in 0..<n { for i in 0..<n {
            let p = corner + Vec((Double(i) + 0.5) * cell, -(Double(j) + 0.5) * cell), k = (j * n + i) * 4
            switch l {
            case .radar:
                let e = echo(p, t); guard e >= Self.least else { continue }
                let c = Self.colors[min(Int((e - Self.least) / 5), Self.colors.count - 1)]; put(k, Double(c.red), Double(c.green), Double(c.blue), 0.72)
            case .clouds:
                let c = sky.cloud(p, t)
                if warm {
                    // Cold, high tops are bright. Low cloud and fog are about as warm as the ground, so they hardly show.
                    // SOURCE: CIMSS Satellite Blog, "Fog and Low Cloud Detection at Night".
                    let cold = Sky.smooth(300, 11_000, c.top), alpha = c.amount * (0.03 + 0.87 * cold); put(k, 150 + 100 * cold, 154 + 96 * cold, 162 + 90 * cold, alpha)
                } else {
                    // Lit from the north, as relief on a map is, so the bumps stand up.
                    let h = c.amount * (0.45 + 0.55 * min(c.top / 9000, 1)), slope = (before[i] - h) / max(cell / 1000, 0.5); before[i] = h
                    let lit = min(max(0.93 - 2.6 * slope, 0.6), 1); put(k, 236 * (lit * 1.2 - 0.2), 243 * (lit * 1.1 - 0.1), 255 * (lit * 0.84 + 0.16), min(c.amount * 1.05, 0.8))
                }
            }
        } }
        return SkyPicture(layer: l, area: a, time: t, bytes: out)
    }
}

extension Game {
    var sky: Sky { Sky(state) }
    /// Everything the chart needs to draw the radar and the clouds. It holds only the weather, and nothing about the people.
    public var skyView: SkyView { SkyView(sky: sky) }
}
