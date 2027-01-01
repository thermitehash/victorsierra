import Foundation

/// A buoy as a vector drawing: outlines in points on the chart, each with its colors. The middle of its waterline is at 0, 0, and y runs down the screen.
/// There is one model for each real shape. What the Light List says of a buoy gives it its colors, its lantern and its bell.
/// SOURCE for the shapes and colors: 33 CFR 62.25 to 62.43. GUESS: the proportions, by eye from the usual steel buoys, and far larger than life.
public struct BuoyArt: Sendable {
    public struct RGB: Sendable, Equatable {
        public let r: Double, g: Double, b: Double
        init(_ hex: Int) { r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255 }
        init(r: Double, g: Double, b: Double) { self.r = min(max(r, 0), 1); self.g = min(max(g, 0), 1); self.b = min(max(b, 0), 1) }
        func lit(_ k: Double, _ add: Double = 0) -> RGB { RGB(r: r * k + add, g: g * k + add, b: b * k + add) }
        /// The same night as the boats: duller, and a little blue.
        var atNight: RGB { RGB(r: r * 0.46, g: g * 0.46, b: b * 0.534) }
    }
    /// One outline. It is filled, or drawn as a line when it has a width. Its colors run from left to right between `from` and `to`.
    public struct Part: Sendable { public let points: [Vec], width: Double, from: Double, to: Double, colors: [RGB] }
    public private(set) var parts: [Part] = []
    /// How high the lantern is above the waterline, half the width of the hull in the water, and where its number is painted: the middle and the width there.
    public private(set) var lantern = 0.0, beam = 2.9, plate = Vec(0, 0), plateWidth = 4.6
    /// Numbers are white on red and green, and black on yellow.
    public private(set) var number = RGB(0xF4F1E6)

    /// The chart is seen from 50 degrees above the water here, lower than the boats, or a can and a nun would both be dots.
    static let high = 0.643, flat = 0.766
    private static let red = RGB(0xC22A1E), green = RGB(0x12824C), yellow = RGB(0xE0AC16), white = RGB(0xE4E2D8), orange = RGB(0xDD6418), blue = RGB(0x27539B), steel = RGB(0x94989A), black = RGB(0x1D1F21), bronze = RGB(0x9A7434)
    private let night: Bool

    public init(_ seen: Buoy.Seen, night: Bool) {
        self.night = night
        let lens: RGB = switch seen.lamp?.color { case .red: RGB(0xFF5A48); case .green: RGB(0x6FE3A0); case .yellow: RGB(0xFFD75E); default: RGB(0xF2EAD2) }
        let rings = seen.sound == .bell || seen.sound == .gong
        switch seen.looks {
        case .redPillar: pillar(Self.red, Self.red, lens, rings)
        case .greenPillar: pillar(Self.green, Self.green, lens, rings)
        case .yellowPillar: pillar(Self.yellow, Self.yellow, lens, rings); number = Self.black
        case .redOverGreenPillar: pillar(Self.red, Self.green, lens, rings)
        case .greenOverRedPillar: pillar(Self.green, Self.red, lens, rings)
        case .stripedPillar: pillar(Self.white, Self.red, lens, rings, striped: true)
        case .nun: nun(Self.red, Self.red)
        case .yellowNun: nun(Self.yellow, Self.yellow); number = Self.black
        case .redOverGreenNun: nun(Self.red, Self.green)
        case .can: can(Self.green)
        case .notice: notice(nil)
        case .litNotice: notice(lens)
        case .mooring: mooring(seen.lamp == nil ? nil : lens)
        case .data: data(lens)
        }
        if night { number = number.lit(0.62) }
    }

    // MARK: The shapes

    /// A round hull with a tower of steel angles on it, plates at the top that give it its color from far off, and a lantern.
    private mutating func pillar(_ top: RGB, _ low: RGB, _ lens: RGB, _ bell: Bool, striped: Bool = false) {
        beam = 4.1; plate = Vec(0, -5.5); plateWidth = 3.1
        if striped { stripes(4.1, 4.1, -6, 1.7); lid(4.1, 1.7, Self.white) } else { band(4.1, 4.1, -6, 1.5, top); band(4.1, 3.6, 1.5, 2, top); lid(3.6, 2, top) }
        disc(2.9, 2.1, Self.steel)
        // The far legs, the bell between them, and the near legs.
        func leg(_ k: Int, _ t: Double) -> Vec { let a = Double(k) * .pi / 2 + 0.6, r = 2.7 - 1.3 * t; return Self.spot(r * cos(a), r * sin(a), 2.3 + 11 * t) }
        func side(_ k: Int) {
            let mine = striped ? (k % 2 == 0 ? Self.white : Self.red) : low
            line([leg(k, 0), leg(k, 1)], 0.6, mine); line([leg(k, 0), leg(k + 1, 0.5)], 0.34, mine, 0.7); line([leg(k, 0.5), leg(k + 1, 0.5)], 0.4, mine, 0.8)
        }
        side(0); side(1)
        if bell { band(1.45, 0.75, 4.2, 6, Self.bronze); lid(0.75, 6, Self.bronze) }
        side(2); side(3)
        if striped { stripes(1.95, 1.65, 8.4, 13); lid(1.65, 13, Self.white) } else { band(1.95, 1.65, 8.4, 13, top); lid(1.65, 13, top) }
        lamp(13.5, lens)
        if striped { ball(17.9, 1.35, Self.red); plateWidth = 0 }        // letters across the stripes can't be read, and the chart prints them beside it
    }
    /// Red and pointed.
    private mutating func nun(_ top: RGB, _ low: RGB) {
        plate = Vec(0, -0.9); plateWidth = 4.4
        band(2.9, 2.9, -6, 3.2, low); band(2.9, 2.05, 3.2, 6.1, top); band(2.05, 1.3, 6.1, 8.5, low == top ? top : low); band(1.3, 0.5, 8.5, 10.7, top); lid(0.5, 10.7, top); seam(2.9, 3.2)
        eye(10.9)
    }
    /// Green and flat.
    private mutating func can(_ c: RGB, stands: Bool = true) {
        plate = Vec(0, -1.1); plateWidth = 4.6
        band(2.9, 2.9, -6, 8, c); lid(2.9, 8, c); seam(2.9, 7.4); if stands { eye(8.2) }
    }
    /// White with orange bands and an open diamond, for what boaters must know.
    private mutating func notice(_ lens: RGB?) {
        can(Self.white, stands: false); hoop(2.92, 6.6, 7.5, Self.orange); hoop(2.92, 0.5, 1.4, Self.orange); plateWidth = 0
        func front(_ u: Double, _ z: Double) -> Vec { Self.spot(2.95 * sin(u / 2.95), -2.95 * cos(u / 2.95), z) }
        let corners = [(0.0, 5.9), (1.5, 4.0), (0.0, 2.1), (-1.5, 4.0), (0.0, 5.9)]; line(corners.map { front($0.0, $0.1) }, 0.55, Self.orange, 1)
        guard let lens else { eye(8.2); return }
        line([Self.spot(0, 0, 8), Self.spot(0, 0, 10)], 0.7, Self.steel); lamp(9.8, lens)
    }
    /// A white drum with a blue band, to tie up to. Some carry a small light on a post.
    private mutating func mooring(_ lens: RGB?) { beam = 3.9; band(3.9, 3.9, -4, 3.4, Self.white); hoop(3.92, 1.1, 2.2, Self.blue); lid(3.9, 3.4, Self.white); disc(1, 3.5, Self.steel); plateWidth = 0
        guard let lens else { eye(3.7); return }
        line([Self.spot(0, 0, 3.6), Self.spot(0, 0, 7.4)], 0.7, Self.steel); lamp(7.2, lens)
    }
    /// A weather buoy: a wide hull, and a mast with its instruments.
    private mutating func data(_ lens: RGB) {
        beam = 5.2; plate = Vec(0, 3); plateWidth = 5; number = Self.black
        band(5.2, 5.2, -3, 1.2, Self.yellow); band(5.2, 4.7, 1.2, 1.6, Self.yellow); lid(4.7, 1.6, Self.yellow); band(2.3, 1.7, 1.6, 3.8, Self.yellow); lid(1.7, 3.8, Self.yellow)
        for k in 0..<3 { let a = Double(k) * 2.094 + 0.5; line([Self.spot(3.4 * cos(a), 3.4 * sin(a), 1.6), Self.spot(0, 0, 9.5)], 0.45, Self.yellow) }
        line([Self.spot(0, 0, 3.8), Self.spot(0, 0, 12.5)], 0.55, Self.steel); band(1.3, 1.3, 7.6, 9.1, Self.white); lid(1.3, 9.1, Self.white); line([Self.spot(-1.9, 0, 11.6), Self.spot(1.9, 0, 11.6)], 0.36, Self.steel)
        ball(12, 0.5, Self.white, x: -1.9); line([Self.spot(1.9, 0, 11.6), Self.spot(1.9, 0, 12.5)], 0.8, Self.black); lamp(12.3, lens)
    }
    private mutating func lamp(_ z: Double, _ lens: RGB) {
        band(0.95, 0.95, z, z + 0.3, Self.black); lid(0.95, z + 0.3, Self.black); band(0.78, 0.74, z + 0.3, z + 1.9, lens); band(0.85, 0.6, z + 1.9, z + 2.2, Self.black); lid(0.6, z + 2.2, Self.black); lantern = (z + 1.1) * Self.high
    }
    /// The ring a ship's crane lifts it by.
    private mutating func eye(_ z: Double) { let c = Self.spot(0, 0, z + 0.3); line((0...12).map { let a = Double($0) * .pi / 6; return Vec(c.x + 0.6 * cos(a), c.y + 0.5 * sin(a)) }, 0.32, Self.steel) }

    // MARK: Round pieces in the light

    /// Where a point of the model is on the screen: x to the right, y away from the eye, z up.
    private static func spot(_ x: Double, _ y: Double, _ z: Double) -> Vec { Vec(x, -(y * flat + z * high)) }
    private static func circle(_ r: Double, _ z: Double) -> [Vec] { (0..<32).map { let a = Double($0) * .pi / 16; return spot(r * cos(a), r * sin(a), z) } }
    /// The sun of the boats (`tools/art/fleet_preview.py`), from the top left. It stands behind what we see of a buoy, so the light off the water counts for more here.
    private static func light(_ x: Double, _ y: Double, _ z: Double) -> Double { 0.50 + 0.62 * max(0, -0.50 * x + 0.52 * y + 0.69 * z) + 0.30 * max(0, -y) * max(0, 1 - 0.55 * (x + 0.45) * (x + 0.45)) }
    private func seen(_ c: RGB, _ k: Double, _ add: Double = 0) -> RGB { night ? c.lit(k, add * 0.4).atNight : c.lit(k, add) }

    /// A piece of a cylinder or a cone.
    private mutating func band(_ r0: Double, _ r1: Double, _ z0: Double, _ z1: Double, _ c: RGB) {
        let slope = (r0 - r1) / max(z1 - z0, 0.01), long = (1 + slope * slope).squareRoot(), r = max(r0, r1)
        let colors = (0...8).map { i -> RGB in
            let u = Double(i) / 4 - 1, y = -(max(1 - u * u, 0)).squareRoot()
            return seen(c, Self.light(u / long, y / long, slope / long), 0.10 * exp(-pow((u + 0.5) / 0.18, 2)))        // wet paint shines
        }
        parts.append(Part(points: Self.hull(Self.circle(r0, z0) + Self.circle(r1, z1)), width: 0, from: -r, to: r, colors: colors))
    }
    /// The flat top, with a worn bright edge toward the light.
    private mutating func lid(_ r: Double, _ z: Double, _ c: RGB) {
        disc(r, z, c); guard r > 1 else { return }
        parts.append(Part(points: (8...24).map { let a = Double($0) * .pi / 16 - 0.6; return Self.spot(r * 0.97 * cos(a), r * 0.97 * sin(a), z) }, width: 0.22, from: -r, to: r, colors: [seen(c, 1.05, 0.28), seen(c, 1, 0.08)]))
    }
    private mutating func disc(_ r: Double, _ z: Double, _ c: RGB) { parts.append(Part(points: Self.circle(r, z), width: 0, from: -r, to: r, colors: [seen(c, 1.08, 0.03), seen(c, 0.90)])) }
    /// Paint round the near side of something already drawn.
    private mutating func hoop(_ r: Double, _ z0: Double, _ z1: Double, _ c: RGB) {
        let a = (16...32).map { Double($0) * .pi / 16 }; band(r, r, z0, z1, c); let p = parts.removeLast()
        parts.append(Part(points: a.map { Self.spot(r * cos($0), r * sin($0), z0) } + a.reversed().map { Self.spot(r * cos($0), r * sin($0), z1) }, width: 0, from: p.from, to: p.to, colors: p.colors))
    }
    private mutating func seam(_ r: Double, _ z: Double) { parts.append(Part(points: (16...32).map { let a = Double($0) * .pi / 16; return Self.spot(r * cos(a), r * sin(a), z) }, width: 0.22, from: -r, to: r, colors: [seen(Self.black, 1).lit(1), seen(Self.black, 1)])) }
    private mutating func stripes(_ r0: Double, _ r1: Double, _ z0: Double, _ z1: Double) {
        for k in 0..<4 {
            let a = (0...5).map { Double.pi * (1 + (Double(k) + Double($0) / 5) / 4) }, m = a[0] + .pi / 8
            parts.append(Part(points: a.map { Self.spot(r0 * cos($0), r0 * sin($0), z0) } + a.reversed().map { Self.spot(r1 * cos($0), r1 * sin($0), z1) }, width: 0, from: -r0, to: r0, colors: [seen(k % 2 == 0 ? Self.red : Self.white, Self.light(cos(m), sin(m), 0))]))
        }
    }
    private mutating func ball(_ z: Double, _ r: Double, _ c: RGB, x: Double = 0) {
        let m = Self.spot(x, 0, z); parts.append(Part(points: (0..<24).map { let a = Double($0) * .pi / 12; return Vec(m.x + r * cos(a), m.y + r * sin(a)) }, width: 0, from: x - r, to: x + r, colors: [seen(c, 1.02), seen(c, 1.05, 0.12), seen(c, 0.85), seen(c, 0.6)]))
    }
    private mutating func line(_ p: [Vec], _ w: Double, _ c: RGB, _ k: Double = 0.92) { parts.append(Part(points: p, width: w, from: -4, to: 4, colors: [seen(c, k)])) }

    /// The outline around a set of points (Andrew's monotone chain).
    private static func hull(_ all: [Vec]) -> [Vec] {
        let p = all.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        func half(_ q: [Vec]) -> [Vec] {
            var h: [Vec] = []
            for v in q { while h.count > 1 { let a = h[h.count - 2], b = h[h.count - 1]; if (b.x - a.x) * (v.y - a.y) - (b.y - a.y) * (v.x - a.x) > 0 { break }; h.removeLast() }; h.append(v) }
            return Array(h.dropLast())
        }
        return half(p) + half(p.reversed())
    }
}
