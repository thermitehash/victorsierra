import Foundation

/// A real buoy as a vector drawing: outlines in points on the chart, each with its colors. The middle of its waterline is at 0, 0, and y runs down the screen.
/// There is one model for each real shape, measured in feet. What the Light List says of a buoy gives it its colors, its lantern and its bell, and time at sea gives it its wear.
/// SOURCE for shapes and colors: 33 CFR 62.25 to 62.43. SOURCE for proportions, detail and wear: photographs of steel buoys in service and on buoy tenders (docs/SOURCES.md, "Buoys").
/// They are measured by eye from those, and every buoy is drawn far larger than life.
public struct BuoyArt: Sendable {
    public struct RGB: Sendable, Equatable {
        public let r: Double, g: Double, b: Double
        init(_ hex: Int) { r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255 }
        init(r: Double, g: Double, b: Double) { self.r = min(max(r, 0), 1); self.g = min(max(g, 0), 1); self.b = min(max(b, 0), 1) }
        func lit(_ k: Double, _ add: Double = 0) -> RGB { RGB(r: r * k + add, g: g * k + add, b: b * k + add) }
        func mixed(_ o: RGB, _ k: Double) -> RGB { RGB(r: r + (o.r - r) * k, g: g + (o.g - g) * k, b: b + (o.b - b) * k) }
        /// The same night as the boats: duller, and a little blue.
        var atNight: RGB { RGB(r: r * 0.46, g: g * 0.46, b: b * 0.534) }
    }
    /// One outline. It is filled, or drawn as a line when it has a width. Its colors run evenly from `from` to `to`.
    public struct Part: Sendable { public let points: [Vec], width: Double, from: Vec, to: Vec, colors: [RGB], alpha: Double }
    /// Where the number is painted: its middle, the direction it runs and the direction its letters stand, and how wide and high it may be. It goes on after the first `order` parts, and the rest is wear on top of it.
    public struct Plate: Sendable { public let at: Vec, along: Vec, up: Vec, width: Double, high: Double, color: RGB, order: Int }
    public let parts: [Part], plate: Plate?
    /// How high the lantern is above the waterline, and half the width of the hull in the water.
    public let lantern: Double, beam: Double

    /// The eye is 38 degrees above the water here, lower than for the boats, or a can and a nun would both be dots. A flat circle is `flat` as deep as it is wide.
    public static let flat = 0.616

    /// `wear` picks how this one has weathered, so neighbors don't have the same stains.
    public init(_ seen: Buoy.Seen, wear: Int = 0, night: Bool) { let y = BuoyYard(seen, wear: wear, night: night); parts = y.parts; plate = y.plate; lantern = y.lantern; beam = y.beam }
}

/// Builds one buoy, piece by piece, from the far side to the near one.
private final class BuoyYard {
    typealias RGB = BuoyArt.RGB; typealias Part = BuoyArt.Part; typealias Plate = BuoyArt.Plate
    var parts: [Part] = [], plate: Plate?, lantern = 0.0, beam = 2.9
    private static let flat = BuoyArt.flat, high = 0.788
    private static let red = RGB(0xA63238), green = RGB(0x2C7355), yellow = RGB(0xC79A32), white = RGB(0xC9C6BA), orange = RGB(0xBB6638), blue = RGB(0x2F5488), steel = RGB(0x7B7D78), zinc = RGB(0xA3A49C), black = RGB(0x1B1D1E), bronze = RGB(0x7E6636)
    private static let rust = RGB(0x7A3A18), chalk = RGB(0xE2DED2), slime = RGB(0x2C3420)
    private let night: Bool
    private var k = 0.9, dice: UInt64

    init(_ seen: Buoy.Seen, wear: Int, night: Bool) {
        self.night = night; dice = UInt64(wear + 1) &* 0x9E37_79B9_7F4A_7C15
        let lens: RGB = switch seen.lamp?.color { case .red: RGB(0xB8453C); case .green: RGB(0x4FA27C); case .yellow: RGB(0xC9A64E); default: RGB(0xC9CCC6) }
        let bell = seen.sound == .bell || seen.sound == .gong
        switch seen.looks {
        case .redPillar: pillar(Self.red, Self.red, lens, bell)
        case .greenPillar: pillar(Self.green, Self.green, lens, bell)
        case .yellowPillar: pillar(Self.yellow, Self.yellow, lens, bell, letters: Self.black)
        case .redOverGreenPillar: pillar(Self.red, Self.green, lens, bell)
        case .greenOverRedPillar: pillar(Self.green, Self.red, lens, bell)
        case .stripedPillar: pillar(Self.red, Self.white, lens, bell, striped: true)
        case .nun: nun(Self.red, Self.red)
        case .yellowNun: nun(Self.yellow, Self.yellow, letters: Self.black)
        case .redOverGreenNun: nun(Self.red, Self.green)
        case .can: can(Self.green, top: 6.6)
        case .notice: notice(nil)
        case .litNotice: notice(lens)
        case .mooring: mooring(seen.lamp == nil ? nil : lens)
        case .data: data(lens)
        }
    }

    // MARK: The models, in feet

    /// The steel lighted buoy, 8 feet across: a drum with lifting eyes and hatches on its deck, a tower of angle iron, and at the top crossed plates that throw radar back and carry the color and the number.
    private func pillar(_ top: RGB, _ low: RGB, _ lens: RGB, _ bell: Bool, striped: Bool = false, letters: RGB = RGB(0xE9E6DA)) {
        k = 0.9; beam = 4 * k; let deck = 2.3, r = 2.45, foot = 2.75
        // The hull. Its edge is rounded off, and its deck slopes a little to shed water.
        band(4, 4, -7, deck - 0.2, top, striped: striped ? low : nil); band(4, 3.8, deck - 0.2, deck, top, striped: striped ? low : nil)
        disc(3.8, deck, top.mixed(Self.chalk, 0.10)); wearHull(4, deck - 0.2, top); wearDeck(3.8, deck, 1, top)
        for s in [1.25, 1.05, 0.85] { let p = circle(foot * s, deck); parts.append(Part(points: p, width: 0, from: .zero, to: Vec(1, 0), colors: [paint(Self.black, 1)], alpha: 0.13)) }        // the tower's shade
        for (x, y) in [(-2.3, -1.6), (2.45, 1.0)] { plug(x, y, deck, 0.62, top) }
        eye(-3.35, -0.9, deck, top); eye(3.45, -0.4, deck, top)
        // The tower: far side, bell, near side. Its legs are the four edges of the plates above.
        let angles = [70.0, 160, 250, 340].map { $0 * .pi / 180 }, plates = 9.3, crown = 14.4
        func leg(_ i: Int, _ z: Double) -> Vec { let a = angles[i % 4], s = foot + (r - foot) * (z - deck) / (plates - deck); return at(s * cos(a), s * sin(a), z) }
        let tower = striped ? top : low
        func side(_ i: Int, _ dim: Double) {
            let c = striped ? (i % 2 == 0 ? low : top) : low
            line([leg(i, deck), leg(i + 1, 5.4)], 0.16, c, dim * 0.82); line([leg(i + 1, deck), leg(i, 5.4)], 0.16, c, dim * 0.95)
            line([leg(i, 5.4), leg(i + 1, 5.4)], 0.24, c, dim); line([leg(i, 5.4), leg(i + 1, 7.4)], 0.16, c, dim * 0.82); line([leg(i + 1, 5.4), leg(i, 7.4)], 0.16, c, dim * 0.95)
            line([leg(i, 7.4), leg(i + 1, 7.4)], 0.20, c, dim); line([leg(i, 7.4), leg(i + 1, plates)], 0.14, c, dim * 0.9); line([leg(i, deck), leg(i, plates)], 0.34, c, dim)
        }
        side(3, 0.52); side(0, 0.58)
        line([at(0, 0, deck), at(0, 0, plates)], 0.4, tower, 0.45)
        if bell { band(1.25, 1.05, 4.3, 5.0, Self.bronze); band(1.05, 0.5, 5.0, 6.1, Self.bronze); disc(0.5, 6.1, Self.bronze) }
        side(1, 0.86); side(2, 0.98); line([leg(3, deck), leg(3, plates)], 0.34, tower, 0.9)
        // The joints, from the far leg to the near one, and the feet welded to the deck.
        for i in [1, 3, 2] { for z in [5.4, 7.4, 9.1] { joint(leg(i, z), striped && i == 2 ? low : tower, 0.22, dim: i == 1 ? 0.75 : 0.92) } }
        for i in 0..<4 where i != 0 { let p = leg(i, deck); grime(p, 0.55); let pad = [(-0.42, -0.1), (0.1, -0.34), (0.44, 0.02), (-0.08, 0.28)].map { (q: (Double, Double)) -> Vec in p + Vec(q.0, -q.1) * k }; flatPiece(pad, tower, 0.6, 0.85); for q in pad { bolt(q + (p - q) * 0.28) }; grime(p, 0.24); line([p, leg(i, deck + 0.5)], 0.34, tower, 0.8); grime(leg(i, deck + 0.12), 0.18) }
        // Two bays of crossed plates, the lower first. Each has a floor, and the floor above keeps it in shade.
        let mid = plates + 2.1, o = { (z: Double) in self.at(0, 0, z) }
        func edge(_ i: Int, _ z: Double) -> Vec { at(r * cos(angles[i]), r * sin(angles[i]), z) }
        for (n, z) in [(0, plates), (1, mid)] {
            let up = n == 0 ? mid : crown, left = striped ? top : n == 0 ? low : top, right = striped ? low : left
            flatPiece([edge(1, z), o(z), edge(2, z)], left, 0.92, 1.02); flatPiece([edge(2, z), o(z), edge(3, z)], right, 0.92, 1.02)
            for i in 1...2 { let p = edge(i, z), q = edge(i + 1, z), m = o(z), floor = Skin(u: 0...1, v: 0...1, foot: 0.4, color: right, light: { _ in 1 }, on: { s, t in m + ((p - m) * (1 - s) + (q - m) * s) * t }); for _ in 0..<5 { stain(floor, roll(0.1, 0.9), roll(0.25, 0.85), roll(0.2, 0.7), roll(0.06, 0.2), Self.chalk, 0.8) } }
            wall(edge(1, z), o(z), o(up), edge(1, up), left, normal: angles[2]); wall(o(z), edge(3, z), edge(3, up), o(up), right, normal: angles[2]); wall(edge(2, z), o(z), o(up), edge(2, up), right, normal: angles[3])
            line([o(z), o(up)], 0.10, right, 0.45)
            for (p, q) in [(edge(1, z), o(z)), (o(z), edge(3, z)), (o(z), edge(2, z)), (o(z), o(up))] { parts.append(Part(points: [p, q], width: 0.16 * k, from: .zero, to: Vec(1, 0), colors: [paint(Self.rust, 0.5)], alpha: 0.45)); for _ in 0..<3 { grime(p + (q - p) * roll(0.12, 0.85), roll(0.06, 0.14)) } }
            spill(edge(1, up), o(up), edge(1, z), left); spill(o(up), edge(3, up), o(z), right)
            line([edge(1, z), edge(2, z), edge(3, z)], 0.17, right, 1.0)
        }
        // The flat panel with the number covers the near bay at the top.
        let a = edge(2, mid + 0.1), b = edge(3, mid + 0.1), c = edge(3, crown - 0.1), d = edge(2, crown - 0.1), face = striped ? Self.white : top
        flatPiece([a, b, c, d], face, 0.84, 0.98, from: a, to: c); let n = angles[2] + .pi / 4
        if !striped { let w = (b - a).length, m = (a + c) * 0.5 + Vec(0, 0.42 * Self.high * k); plate = Plate(at: m, along: (b - a) * (1 / w), up: Vec(0, -1) * Self.high, width: w * 0.8, high: 1.75 * k, color: paint(letters, 0.92), order: parts.count) }
        let front = sheet(a, b, d, 3.4, 2.8, face, Self.light(cos(n), sin(n), 0)); weather(front, rust: 2, chalk: 1.3, runs: 1.6)
        for s in [0.12, 0.28, 0.5, 0.72, 0.88] { for p in [a + (b - a) * s + (d - a) * 0.05, a + (b - a) * s + (d - a) * 0.93] { bolt(p) } }
        for s in [0.1, 1.7, 3.3] { run(front, s, 2.8, roll(0.8, 2), 0.07, Self.rust, 0.8) }
        for i in [1, 2, 3] {
            line([edge(i, plates), edge(i, crown)], 0.16, i == 3 ? (striped ? low : top) : top, i == 1 ? 0.8 : 1.12)
            for z in [plates, mid, crown - 0.5] { grime(edge(i, z + 0.05), 0.11); bolt(edge(i, z + 0.16)) }
        }
        // The round plate on top, where the birds sit, and its rim.
        disc(2.6, crown, top.mixed(Self.chalk, 0.16)); wearDeck(2.5, crown, 1.7, top); rim(2.6, crown, 0.2, top)
        lamp(crown, lens, post: 0.7)
        if striped { ball(17.9, 0.95, Self.red); line([at(0, 0, 16.4), at(0, 0, 17.1)], 0.16, Self.black) }
    }
    /// The nun, 5 feet across: a drum that narrows to a blunt point, of rolled plates with welds between.
    private func nun(_ top: RGB, _ low: RGB, letters: RGB = RGB(0xE9E6DA)) {
        k = 0.95; beam = 2.5 * k; let split = 5.6, neck = 2.3, tip = 10.6, wide = { (z: Double) in 2.5 + (0.55 - 2.5) * (z - 2.3) / 8.3 }
        band(2.5, 2.5, -6, neck, low); band(2.5, wide(split), neck, split, low); band(wide(split), 0.55, split, tip, top); band(0.55, 0.38, tip, tip + 0.25, top); disc(0.38, tip + 0.25, top.mixed(Self.chalk, 0.5))
        plate = Plate(at: at(0, -wide(3.9), 3.9), along: Vec(1, 0), up: Vec(0, -0.98), width: 2.6 * k, high: 1.9 * k, color: paint(letters, 0.9), order: parts.count)
        wearHull(2.5, neck, low); weather(drum(2.5, wide(split), neck, split, low), rust: 1.3); weather(drum(wide(split), 0.55, split, tip, top), rust: 1.2, chalk: 1.4, runs: 1.4); weld(2.5, neck, low); weld(wide(split), split, top); weld(wide(8), 8, top)
        let on = { (a: Double, z: Double) in self.at(wide(z) * cos(a), wide(z) * sin(a), z) }, cone = drum(2.5, 0.55, neck, tip, top)
        for _ in 0..<4 { run(cone, roll(3.5, 5.9), tip, roll(1.5, 4.5), 0.12, Self.chalk, 0.7) }
        for s in [-1.0, 1] { let m = on(1.5 * .pi + s * 1.25, 4.4) + Vec(s * 0.12, 0); line((0...10).map { (i: Int) -> Vec in let a = Double(i) * .pi / 5; return m + Vec(0.22 * cos(a), 0.34 * sin(a)) }, 0.17, low, 0.8); grime(m + Vec(-s * 0.16, 0.1), 0.24, flat: 1); grime(m + Vec(-s * 0.18, 0.24), 0.16, flat: 1); run(cone, 1.5 * .pi + s * 1.2, 4.1, 1.6, 0.08, Self.rust, 0.8) }
    }
    /// The can, 5 feet across: a plain drum with a raised edge, and a bail to lift it by.
    private func can(_ c: RGB, top: Double, wide r: Double = 2.5, scale: Double = 1.05, letters: RGB? = RGB(0xE9E6DA)) {
        k = scale; beam = r * k; band(r, r, -6, top, c)
        if let letters { plate = Plate(at: at(0, -r, top * 0.56), along: Vec(1, 0), up: Vec(0, -Self.high), width: 3.2 * k, high: 2.1 * k, color: paint(letters, 0.9), order: parts.count) }
        wearHull(r, top, c); weather(drum(r, r, 2.4, top, c), rust: 1.3, chalk: 1.3, runs: 1.3); weld(r, top * 0.5, c)
        for _ in 0..<5 { run(drum(r, r, 0.3, top, c), roll(3.4, 5.9), top, roll(0.8, 3), 0.12, Self.chalk, 0.6) }
        disc(r, top, c.mixed(Self.chalk, 0.12)); wearDeck(r * 0.95, top, 1.6, c); rim(r, top, 0.2, c)
        if letters != nil {
            for x in [-0.9, 0.9] { grime(at(x, 0, top), 0.34) }
            line([at(-0.9, 0, top), at(-0.75, 0, top + 1.1), at(0.75, 0, top + 1.1), at(0.9, 0, top)], 0.24, c, 0.95); bare([at(-0.4, 0, top + 1.1), at(0.5, 0, top + 1.1)], 0.2); for x in [-0.9, 0.9] { grime(at(x, 0, top + 0.08), 0.15); bolt(at(x * 1.25, -0.1, top)) }
        }
    }
    /// White with orange bands and an open diamond, for what boaters must know. Smaller than the channel buoys.
    private func notice(_ lens: RGB?) {
        can(Self.white, top: 5.2, wide: 1.9, scale: 1.15, letters: nil); let on = { (a: Double, z: Double) in self.at(1.91 * cos(a), 1.91 * sin(a), z) }
        for (z0, z1) in [(4.3, 4.8), (0.9, 1.4)] { hoop(1.91, z0, z1, Self.orange) }
        line([(0.0, 4.0), (0.52, 2.85), (0.0, 1.7), (-0.52, 2.85), (0.0, 4.0)].map { on(1.5 * .pi + $0.0, $0.1) }, 0.3, Self.orange, 0.92)
        weather(drum(1.91, 1.91, 0.9, 4.9, Self.white), rust: 1.2)
        if let lens { lamp(5.2, lens, post: 1.0) } else { grime(at(0, 0, 5.2), 0.42); bare([at(-0.4, 0, 5.2), at(-0.3, 0, 5.75), at(0.3, 0, 5.75), at(0.4, 0, 5.2)], 0.17); for x in [-0.4, 0.4] { grime(at(x, 0, 5.24), 0.12) } }
    }
    /// A white drum with a blue band, to tie up to. Some carry a small light on a post.
    private func mooring(_ lens: RGB?) {
        k = 0.95; beam = 3.6 * k; let top = 2.7
        band(3.6, 3.6, -5, top, Self.white); hoop(3.61, 1.1, 1.9, Self.blue); wearHull(3.6, top, Self.white)
        disc(3.6, top, Self.white); wearDeck(3.4, top, 1.2, Self.white); rim(3.6, top, 0.3, Self.white.mixed(Self.steel, 0.6)); let edge = Skin(u: 0...2 * .pi, v: -0.15...0.15, foot: 0.28, color: Self.steel, light: { _ in 0.95 }, on: { a, v in self.at((3.6 + v) * cos(a), (3.6 + v) * sin(a), top) }); for _ in 0..<16 { stain(edge, roll(0, 2 * .pi), roll(-0.1, 0.1), roll(0.1, 0.6), 0.14, roll(0, 1) < 0.6 ? Self.rust : Self.chalk, 0.9) }
        stain(Skin(u: -3...3, v: -3...3, foot: 1, color: Self.white, light: { _ in 1 }, on: { s, t in self.at(s, t, top) }), 0, 0, 1.4, 1.3, Self.rust, 1); disc(0.9, top + 0.1, Self.steel.lit(0.85)); wearDeck(0.85, top + 0.1, 0.5, Self.steel); for i in 0..<8 { let a = Double(i) * .pi / 4 + 0.2; bolt(at(0.72 * cos(a), 0.72 * sin(a), top + 0.14)) }
        bare([at(-0.5, 0, top + 0.1), at(-0.42, 0, top + 1), at(0.42, 0, top + 1), at(0.5, 0, top + 0.1)], 0.26); for x in [-0.5, 0.5] { grime(at(x, 0, top + 0.15), 0.2) }
        if let lens { lamp(top, lens, post: 3) }
    }
    /// A weather buoy: a wide round hull, and a mast with its instruments and solar panels.
    private func data(_ lens: RGB) {
        k = 0.9; beam = 5 * k; let deck = 2.0
        band(5, 5, -3, deck - 0.3, Self.yellow); band(5, 4.5, deck - 0.3, deck, Self.yellow); disc(4.5, deck, Self.yellow.mixed(Self.chalk, 0.12)); wearHull(5, deck - 0.3, Self.yellow); wearDeck(4.4, deck, 1.2, Self.yellow); plug(-2.6, -1.4, deck, 0.7, Self.yellow); plug(2.7, -1.2, deck, 0.7, Self.yellow)
        let legs = [0.5, 2.6, 4.7]; for (i, a) in legs.enumerated() { line([at(2.6 * cos(a), 2.6 * sin(a), deck), at(0.7 * cos(a), 0.7 * sin(a), 10.5)], 0.26, Self.white, i == 2 ? 0.9 : 0.65) }
        for z in [4.6, 7.4] { let s = 2.6 - 1.9 * (z - deck) / 8.5, p = legs.map { self.at(s * cos($0), s * sin($0), z) }; line(p + [p[0]], 0.17, Self.white, 0.8) }
        for (i, a) in legs.enumerated() { let p = at(2.6 * cos(a), 2.6 * sin(a), deck); grime(p, 0.5); if i == 2 { joint(p, Self.white, 0.3, dim: 0.85) }; for z in [4.6, 7.4] { let s = 2.6 - 1.9 * (z - deck) / 8.5; joint(at(s * cos(a), s * sin(a), z), Self.white, 0.2, dim: i == 2 ? 0.95 : 0.75, drips: false) } }
        // The panel leans back on two struts, with its cable running down the mast.
        for x in [-1.1, 1.0] { bare([at(x, -1.35, 4.9), at(x * 0.5, 0.3, 4.2)], 0.14) }
        solar(at(-1.75, -1.75, 4.1), at(1.65, -1.9, 4.1), at(1.55, -1.15, 6.7), at(-1.65, -1.0, 6.7), across: 4, up: 3)
        line([at(0.3, -1.8, 4.2), at(0.9, -1.9, 3.1), at(0.6, -1.5, deck)], 0.09, Self.black, 1); grime(at(0.6, -1.5, deck), 0.25)
        disc(1.1, 10.5, Self.white); wearDeck(1.05, 10.5, 1.2, Self.white); bare([at(0, 0, 10.5), at(0, 0, 12.0)], 0.22); bare([at(-2, 0, 11.6), at(2, 0, 11.6)], 0.15); grime(at(0, 0, 11.6), 0.2, flat: 1); grime(at(0, 0, 10.55), 0.3)
        ball(12, 0.32, Self.white, x: -2); grime(at(-2, 0, 11.68), 0.12); line([at(2, 0, 11.6), at(2, 0, 12.5)], 0.3, Self.black); grime(at(2, 0, 11.6), 0.13)
        lamp(11.9, lens, post: 0.4)
    }
    /// A small lantern on a galvanized post: a clear cover with the lamp inside, a dull cap, and a spike against birds.
    private func lamp(_ z: Double, _ lens: RGB, post: Double) {
        let b = z + post, foot = circle(0.72, z)
        parts.append(Part(points: foot, width: 0, from: .zero, to: Vec(1, 0), colors: [paint(Self.black, 1)], alpha: 0.35))
        disc(0.62, z + 0.06, Self.steel); for i in 0..<6 { let a = Double(i) * .pi / 3 + 0.3; bolt(at(0.48 * cos(a), 0.48 * sin(a), z + 0.1)) }
        grime(at(0, 0, z + 0.05), 0.4); bare([at(0, 0, z), at(0, 0, b)], 0.3)
        band(0.52, 0.52, b, b + 0.24, Self.steel); weather(drum(0.52, 0.52, b, b + 0.24, Self.steel), rust: 2); disc(0.52, b + 0.24, Self.steel.lit(0.8))
        // The cover has gone a little cloudy, and the lamp shows dark through it.
        let glass = lens.mixed(RGB(0xB9C0BC), 0.45); band(0.42, 0.42, b + 0.24, b + 1.08, glass); parts.append(Part(points: [at(-0.17, -0.3, b + 0.34), at(0.2, -0.3, b + 0.34), at(0.2, -0.3, b + 0.98), at(-0.17, -0.3, b + 0.98)], width: 0, from: .zero, to: Vec(1, 0), colors: [paint(lens.lit(0.28), 1)], alpha: 0.75))
        parts.append(Part(points: [at(-0.3, -0.3, b + 0.34), at(-0.24, -0.3, b + 1.0)], width: 0.08 * k, from: .zero, to: Vec(1, 0), colors: [paint(Self.chalk, 1.1)], alpha: 0.6))
        for a in [3.5, 4.4, 5.5] { bare([at(0.46 * cos(a), 0.46 * sin(a), b + 0.2), at(0.46 * cos(a), 0.46 * sin(a), b + 1.1)], 0.06) }
        band(0.54, 0.44, b + 1.08, b + 1.3, Self.steel.lit(0.82)); disc(0.44, b + 1.3, Self.zinc.lit(0.85)); let cap = Skin(u: -0.4...0.4, v: -0.4...0.4, foot: 1, color: Self.zinc, light: { _ in 0.95 }, on: { x, y in self.at(x * 0.75, y * 0.75, b + 1.3) })
        for _ in 0..<3 { stain(cap, roll(-0.3, 0.3), roll(-0.3, 0.3), roll(0.1, 0.25), roll(0.1, 0.2), Self.chalk, 0.9) }; stain(cap, 0.15, -0.2, 0.16, 0.1, Self.rust, 0.7)
        bare([at(0, 0, b + 1.3), at(0, 0, b + 1.7)], 0.06); lantern = (b + 0.65) * Self.high * k
    }
    /// Steel without paint, a bar of it. The zinc has gone dull and blotchy, with white bloom, and rust where water sits at its ends.
    private func bare(_ p: [Vec], _ w: Double, old: Double = 1) {
        func lay(_ q: [Vec], _ width: Double, _ c: RGB, _ alpha: Double = 1) { parts.append(Part(points: q, width: width * k, from: .zero, to: Vec(1, 0), colors: [paint(c, 1)], alpha: alpha)) }
        let off = Vec(-0.2, -0.12) * (w * k); lay(p, w, Self.steel.lit(0.50)); lay(p.map { $0 + off * 0.5 }, w * 0.72, Self.steel.lit(0.86)); lay(p.map { $0 + off }, w * 0.26, Self.zinc, 0.7)
        for (a, b) in zip(p, p.dropFirst()) {
            let long = (b - a).length / k; guard long > 0.05 else { continue }
            for _ in 0..<Int(2 + long * 2.5) {
                let t = roll(0, 0.9), n = roll(0, 1), c = n < 0.4 ? Self.chalk.lit(0.85) : n < 0.7 ? Self.steel.lit(0.55) : Self.rust.lit(0.9), e = min(1, t + roll(0.05, 0.4) / max(long, 0.4))
                let side = Vec(roll(-0.18, 0.18), roll(-0.1, 0.1)) * (w * k); lay([a + (b - a) * t + side, a + (b - a) * e + side], w * roll(0.25, 0.6), c, 0.4 * old)
            }
            for (q, d) in [(a, b), (b, a)] { lay([q, q + (d - q) * min(0.25, 0.35 / long)], w * 0.95, Self.rust, 0.42 * old); lay([q, q + (d - q) * min(0.12, 0.16 / long)], w, Self.rust.lit(0.6), 0.5 * old) }
        }
    }
    private func bolt(_ p: Vec) {
        for (d, r, c, alpha) in [(Vec(0.03, 0.04), 0.085, Self.black, 0.6), (.zero, 0.062, Self.rust.mixed(Self.steel, 0.35), 1.0), (Vec(-0.018, -0.018), 0.026, Self.zinc, 0.7)] {
            parts.append(Part(points: (0..<6).map { let a = Double($0) * .pi / 3; return p + (d + Vec(r * cos(a), r * sin(a))) * k }, width: 0, from: .zero, to: Vec(1, 0), colors: [paint(c, 1)], alpha: alpha))
        }
    }
    /// Dirt and rust that gather in a corner.
    private func grime(_ p: Vec, _ r: Double, flat: Double = 0.62) {
        let spot = Skin(u: -3...3, v: -3...3, foot: 1, color: Self.black, light: { _ in 0.9 }, on: { x, y in p + Vec(x, -y * flat) * self.k })
        stain(spot, 0, 0, r * 1.25, r * 1.2, Self.rust.lit(0.55), 0.55); stain(spot, roll(-0.3, 0.3) * r, roll(-0.3, 0.2) * r, r * 0.8, r * 0.7, Self.rust, 0.75)
    }
    /// Where bars meet: a welded plate with bolts in it, chipped along its edge, with dirt in the corners and rust running down from it.
    private func joint(_ p: Vec, _ c: RGB, _ r: Double, dim: Double, drips: Bool = true) {
        let spot = Skin(u: -3...3, v: -3...3, foot: 1, color: c, light: { _ in dim }, on: { x, y in p + Vec(x, -y) * self.k })
                let plate: [Vec] = [(-0.62, 1.25), (0.62, 1.25), (1.05, 0.35), (1.05, -0.35), (0.62, -1.25), (-0.62, -1.25), (-1.05, -0.35), (-1.05, 0.35)].map { (q: (Double, Double)) -> Vec in p + Vec(q.0 * r * roll(0.96, 1.04), -q.1 * r * roll(0.96, 1.04)) * k }
        parts.append(Part(points: plate, width: 0, from: plate[1], to: plate[5], colors: [paint(c.mixed(Self.chalk, 0.18), dim * 1.05), paint(c, dim * 0.7)], alpha: 1)); parts.append(Part(points: plate + [plate[0]], width: 0.05 * k, from: .zero, to: Vec(1, 0), colors: [paint(Self.rust.lit(0.7), 1)], alpha: 0.7))
        stain(spot, roll(-0.3, 0.3) * r, roll(-0.6, 0) * r, r * roll(0.3, 0.55), r * roll(0.25, 0.6), Self.rust, 0.7)
        for (x, y) in [(-0.35, 0.7), (0.35, 0.7), (-0.35, -0.7), (0.35, -0.7)] { bolt(p + Vec(x * r, -y * r) * k) }
        if drips { run(spot, roll(-0.2, 0.2) * r, -r * 1.1, roll(0.5, 1.3), 0.08, Self.rust, 0.7) }
    }
    /// A solar panel, its corners given from the lower left round to the upper left: cells under glass in a dull frame, hazed with salt and marked by birds.
    private func solar(_ a: Vec, _ b: Vec, _ c: Vec, _ d: Vec, across: Int, up: Int) {
        let on = { (u: Double, v: Double) -> Vec in let low = a + (b - a) * u, top = d + (c - d) * u; return low + (top - low) * v }, glass = RGB(0x171D28)
        parts.append(Part(points: [a, b, c, d].map { $0 + Vec(0.12, 0.16) * k }, width: 0, from: .zero, to: Vec(1, 0), colors: [paint(Self.steel, 0.35)], alpha: 1))
        flatPiece([a, b, c, d], Self.steel, 0.72, 1.0)
        let m = 0.045, sx = (1 - 2 * m) / Double(across), sy = (1 - 2 * m) / Double(up)
        parts.append(Part(points: [on(m, m), on(1 - m, m), on(1 - m, 1 - m), on(m, 1 - m)], width: 0, from: .zero, to: Vec(1, 0), colors: [paint(RGB(0x59626A), 1)], alpha: 1))
        for i in 0..<across { for j in 0..<up {
            // Cells with clipped corners, no two quite the same blue.
            let x = m + sx * Double(i), y = m + sy * Double(j), e = 0.05, q = 0.16, tone = glass.mixed(RGB(0x24324E), roll(0.1, 0.6))
            let cell: [Vec] = [(e + q, e), (1 - e - q, e), (1 - e, e + q), (1 - e, 1 - e - q), (1 - e - q, 1 - e), (e + q, 1 - e), (e, 1 - e - q), (e, e + q)].map { (c: (Double, Double)) -> Vec in on(x + sx * c.0, y + sy * c.1) }
            parts.append(Part(points: cell, width: 0, from: cell[5], to: cell[1], colors: [paint(tone, 1.25), paint(tone, 0.85)], alpha: 1))
            for t in [0.33, 0.67] { parts.append(Part(points: [on(x + sx * t, y + sy * e), on(x + sx * t, y + sy * (1 - e))], width: 0.022 * k, from: .zero, to: Vec(1, 0), colors: [paint(Self.zinc, 1)], alpha: 0.5)) }
        } }
        // The sky in the glass.
        for (l, w, alpha) in [(0.08, 0.34, 0.13), (0.16, 0.16, 0.12), (0.62, 0.08, 0.10)] { parts.append(Part(points: [on(l, m), on(l + w, m), on(min(l + w + 0.24, 1 - m), 1 - m), on(l + 0.24, 1 - m)], width: 0, from: .zero, to: Vec(1, 0), colors: [paint(RGB(0xC9DCE8), 1)], alpha: alpha)) }
        let wide = (b - a).length / k, tall = (d - a).length / k, face = Skin(u: 0...wide, v: 0...tall, foot: 1, color: glass, light: { _ in 1 }, on: { u, v in on(u / wide, v / tall) })
        for _ in 0..<7 { stain(face, roll(0, wide), roll(0, tall * 0.25), roll(0.3, 0.8), roll(0.1, 0.3), Self.chalk, 0.30) }; for _ in 0..<4 { run(face, roll(0, wide), tall * roll(0.7, 1), roll(0.5, 1.6), 0.07, Self.chalk, 0.5) }
        for _ in 0..<4 { let u = roll(0.1, 0.9) * wide, v = roll(0.4, 0.95) * tall; stain(face, u, v, roll(0.07, 0.18), roll(0.07, 0.16), Self.chalk, 1.3); run(face, u, v, roll(0.3, 0.8), 0.05, Self.chalk, 0.9) }
        for (p, q) in [(a, b), (b, c), (c, d), (d, a)] { bare([p, q], 0.11, old: 0.7) }
        for p in [a, b, c, d] { bolt(p + ((a + c) * 0.5 - p) * 0.05) }
    }
    private func plug(_ x: Double, _ y: Double, _ z: Double, _ r: Double, _ c: RGB) {
        let ring = { (z: Double, s: Double) in (0..<20).map { let a = Double($0) * .pi / 10; return self.at(x + s * cos(a), y + s * sin(a), z) } }
        add(ring(z, r * 1.2), [Self.black], 0.25); add(ring(z + 0.16, r), [c.lit(0.95), c.lit(0.75)], 1, across: r); add(ring(z + 0.16, r * 0.55), [Self.rust], 0.35); for p in stride(from: 0, to: 20, by: 2) { bolt(ring(z + 0.18, r * 0.84)[p]) }; grime(at(x + r * 0.9, y - r * 0.5, z), 0.3); grime(at(x - r, y - r * 0.3, z), 0.22)
    }
    /// A plate with a hole in it, for the crane's hook. The hook has worn it bare at the top.
    private func eye(_ x: Double, _ y: Double, _ z: Double, _ c: RGB) {
        for s in [-0.4, 0.4] { grime(at(x + 0.25 * s, y + s, z), 0.28) }
        line([at(x - 0.1, y - 0.4, z), at(x - 0.1, y - 0.25, z + 0.95), at(x + 0.1, y + 0.25, z + 0.95), at(x + 0.1, y + 0.4, z)], 0.3, c, 0.8); bare([at(x - 0.1, y - 0.2, z + 0.97), at(x + 0.1, y + 0.2, z + 0.97)], 0.26)
        for s in [-0.4, 0.4] { grime(at(x + 0.25 * s, y + s, z + 0.08), 0.13) }
    }

    // MARK: Steel in the light

    /// Where a point of the model is on the screen: x to the right, y away from the eye, z up.
    private func at(_ x: Double, _ y: Double, _ z: Double) -> Vec { Vec(x * k, -(y * Self.flat + z * Self.high) * k) }
    private func circle(_ r: Double, _ z: Double) -> [Vec] { (0..<36).map { let a = Double($0) * .pi / 18; return at(r * cos(a), r * sin(a), z) } }
    /// The sun of the boats (`tools/art/fleet_preview.py`), from the top left. It stands behind what we see of a buoy, so the light off the water counts for more here.
    private static func light(_ x: Double, _ y: Double, _ z: Double) -> Double {
        let sun: Double = -0.50 * x + 0.52 * y + 0.69 * z, off: Double = x + 0.45, water: Double = max(0, -y) * max(0, 1 - 0.6 * off * off)
        return 0.48 + 0.62 * max(0, sun) + 0.34 * water
    }
    private func paint(_ c: RGB, _ k: Double) -> RGB { night ? c.lit(k).atNight : c.lit(k) }
    private func roll(_ a: Double, _ b: Double) -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return a + (b - a) * Double(dice % 10_000) / 10_000 }
    /// `across`: half the width, in feet, that the colors run over from left to right.
    private func add(_ p: [Vec], _ c: [RGB], _ alpha: Double = 1, width: Double = 0, across r: Double = 1) {
        parts.append(Part(points: p, width: width * k, from: Vec(p[0].x - 2 * r * k, 0), to: Vec(p[0].x, 0), colors: c.map { paint($0, 1) }, alpha: alpha))
    }
    /// A bar of angle iron: its shaded side, and a narrower lit one.
    private func line(_ p: [Vec], _ w: Double, _ c: RGB, _ dim: Double = 0.85) {
        parts.append(Part(points: p, width: w * k, from: .zero, to: Vec(1, 0), colors: [paint(c, dim * 0.72)], alpha: 1)); let off = Vec(-0.2, -0.16) * (w * k)
        parts.append(Part(points: p.map { $0 + off }, width: w * k * 0.5, from: .zero, to: Vec(1, 0), colors: [paint(c.mixed(Self.chalk, 0.12), dim * 1.08)], alpha: 1))
    }

    /// A piece of a drum or a cone. With `striped` it has upright stripes in two colors.
    private func band(_ r0: Double, _ r1: Double, _ z0: Double, _ z1: Double, _ c: RGB, striped: RGB? = nil) {
        let slope = (r0 - r1) / max(z1 - z0, 0.01), long = (1 + slope * slope).squareRoot(), r = max(r0, r1) * k
        func colors(_ c: RGB) -> [RGB] {
            (0...10).map { (i: Int) -> RGB in
                let u: Double = Double(i) / 5 - 1, y: Double = -max(1 - u * u, 0).squareRoot()
                return paint(c, Self.light(u / long, y / long, slope / long))
            }
        }
        parts.append(Part(points: Self.hull(circle(r0, z0) + circle(r1, z1)), width: 0, from: Vec(-r, 0), to: Vec(r, 0), colors: colors(c), alpha: 1))
        guard let striped else { return }
        for s in [0, 2] {
            let a: [Double] = (0...6).map { (i: Int) -> Double in let t: Double = Double(s) + Double(i) / 6; return Double.pi * (1.06 + t / 4) }
            let low: [Vec] = a.map { at(r0 * cos($0), r0 * sin($0), z0) }, high: [Vec] = a.reversed().map { at(r1 * cos($0), r1 * sin($0), z1) }
            parts.append(Part(points: low + high, width: 0, from: Vec(-r, 0), to: Vec(r, 0), colors: colors(striped), alpha: 1))
        }
    }
    /// Paint round the near side of something already drawn.
    private func hoop(_ r: Double, _ z0: Double, _ z1: Double, _ c: RGB) {
        let a = (18...36).map { Double($0) * .pi / 18 }; band(r, r, z0, z1, c); let p = parts.removeLast()
        let low: [Vec] = a.map { at(r * cos($0), r * sin($0), z0) }, high: [Vec] = a.reversed().map { at(r * cos($0), r * sin($0), z1) }
        parts.append(Part(points: low + high, width: 0, from: p.from, to: p.to, colors: p.colors, alpha: 0.9))
    }
    private func disc(_ r: Double, _ z: Double, _ c: RGB) { parts.append(Part(points: circle(r, z), width: 0, from: Vec(-r * k, 0), to: Vec(r * k, 0), colors: [paint(c, 1.0), paint(c, 0.86)], alpha: 1)) }
    private func rim(_ r: Double, _ z: Double, _ w: Double, _ c: RGB) {
        let p = circle(r, z); parts.append(Part(points: p + [p[0]], width: w * k, from: Vec(-r * k, 0), to: Vec(r * k, 0), colors: [paint(c.mixed(Self.chalk, 0.25), 1.05), paint(c, 0.8)], alpha: 1))
    }
    private func weld(_ r: Double, _ z: Double, _ c: RGB) { parts.append(Part(points: (18...36).map { let a = Double($0) * .pi / 18; return at(r * cos(a), r * sin(a), z) }, width: 0.09 * k, from: .zero, to: Vec(1, 0), colors: [paint(c, 0.42)], alpha: 0.6)) }
    private func flatPiece(_ p: [Vec], _ c: RGB, _ dark: Double, _ light: Double, from: Vec? = nil, to: Vec? = nil) { parts.append(Part(points: p, width: 0, from: from ?? p[0], to: to ?? p[p.count - 1], colors: [paint(c, light), paint(c, dark)], alpha: 1)) }
    /// A plate standing up under another, which shades its upper part.
    private func wall(_ a: Vec, _ b: Vec, _ c: Vec, _ d: Vec, _ color: RGB, normal n: Double) {
        let l = Self.light(cos(n), sin(n), 0) * 0.92, m = (c + d) * 0.5; parts.append(Part(points: [a, b, c, d], width: 0, from: m, to: Vec(m.x, (a.y + b.y) / 2), colors: [paint(color, l * 0.45), paint(color, l * 0.78), paint(color, l)], alpha: 1))
    }
    private func ball(_ z: Double, _ r: Double, _ c: RGB, x: Double = 0) {
        let m = at(x, 0, z), s = r * k; parts.append(Part(points: (0..<24).map { let a = Double($0) * .pi / 12; return Vec(m.x + s * cos(a), m.y + s * sin(a)) }, width: 0, from: Vec(m.x - s * 0.7, m.y - s * 0.7), to: Vec(m.x + s * 0.7, m.y + s * 0.7), colors: [paint(c, 1.15), paint(c, 0.95), paint(c, 0.5)], alpha: 1))
    }

    // MARK: Years at sea

    /// A surface to weather: a place on it is two numbers, `u` along and `v` up, both inside their ranges. `foot` is how much `u` grows in a foot.
    private struct Skin { let u: ClosedRange<Double>, v: ClosedRange<Double>, foot: Double, color: RGB, light: (Double) -> Double, on: (Double, Double) -> Vec
        func at(_ a: Double, _ b: Double) -> Vec { on(min(max(a, u.lowerBound), u.upperBound), min(max(b, v.lowerBound), v.upperBound)) }
    }
    /// The near side of a drum or a cone that is `r0` wide at the bottom and `r1` at the top.
    private func drum(_ r0: Double, _ r1: Double, _ z0: Double, _ z1: Double, _ c: RGB) -> Skin {
        let slope = (r0 - r1) / max(z1 - z0, 0.01), long = (1 + slope * slope).squareRoot()
        return Skin(u: 1.02 * Double.pi...1.98 * Double.pi, v: z0...z1, foot: 2 / (r0 + r1), color: c, light: { Self.light(cos($0) / long, sin($0) / long, slope / long) }, on: { a, z in let r: Double = r0 + (r1 - r0) * (z - z0) / (z1 - z0); return self.at(r * cos(a), r * sin(a), z) })
    }
    /// A flat plate from `a` along to `b` and up to `d`, as big as it says in feet.
    private func sheet(_ a: Vec, _ b: Vec, _ d: Vec, _ wide: Double, _ tall: Double, _ c: RGB, _ light: Double) -> Skin { Skin(u: 0...wide, v: 0...tall, foot: 1, color: c, light: { _ in light }, on: { u, v in a + (b - a) * (u / wide) + (d - a) * (v / tall) }) }

    /// A blot with an uneven edge, thicker in the middle. Its size is in feet.
    private func stain(_ k: Skin, _ u: Double, _ v: Double, _ w: Double, _ h: Double, _ c: RGB, _ alpha: Double) {
        let n = w * h > 0.03 ? 18 : 8, p1 = roll(0, 6.28), p2 = roll(0, 6.28), p3 = roll(0, 6.28), ink = paint(c, k.light(min(max(u, k.u.lowerBound), k.u.upperBound)))
        for s in w * h > 0.03 ? [1.0, 0.8, 0.6, 0.38] : [1.0, 0.6] {
            let p: [Vec] = (0..<n).map { (i: Int) -> Vec in
                let a: Double = Double(i) * 2 * .pi / Double(n), rough: Double = 1 + 0.26 * sin(2 * a + p1) + 0.2 * sin(3 * a + p2) + 0.16 * sin(5 * a + p3)
                return k.at(u + w * s * rough * cos(a) * k.foot, v + h * s * rough * sin(a))
            }
            parts.append(Part(points: p, width: 0, from: .zero, to: Vec(1, 0), colors: [ink], alpha: w * h > 0.03 ? alpha * 0.36 : alpha * 0.6))
        }
    }
    /// What the rain has washed down from `v`: a streak that thins out.
    private func run(_ k: Skin, _ u: Double, _ v: Double, _ long: Double, _ w: Double, _ c: RGB, _ alpha: Double) {
        let ink = paint(c, k.light(min(max(u, k.u.lowerBound), k.u.upperBound))), x = w * k.foot
        for s in [1.0, 0.7, 0.4] { parts.append(Part(points: [k.at(u - x * s, v), k.at(u + x * s, v), k.at(u + x * 0.6 * s, v - long * s * 0.55), k.at(u, v - long * s), k.at(u - x * 0.5 * s, v - long * s * 0.6)], width: 0, from: .zero, to: Vec(1, 0), colors: [ink], alpha: alpha * 0.45)) }
    }
    /// Years of sun, rain, knocks and birds on one surface: paint bleached and dulled in patches, specks, chips down to rust, and streaks.
    private func weather(_ k: Skin, rust: Double = 1, chalk: Double = 1, runs: Double = 1) {
        let wide = (k.u.upperBound - k.u.lowerBound) / k.foot, tall = k.v.upperBound - k.v.lowerBound, area = wide * tall
        func u() -> Double { roll(k.u.lowerBound, k.u.upperBound) }; func v() -> Double { roll(k.v.lowerBound, k.v.upperBound) }
        for _ in 0..<Int(3 + area * 0.5) { stain(k, u(), v(), roll(0.3, 1.1), roll(0.25, 0.9), roll(0, 1) < 0.55 * chalk ? k.color.mixed(Self.chalk, 0.6) : k.color.lit(0.62), 0.30) }
        for _ in 0..<Int(4 + area * 2.6) { let n = roll(0, 1); stain(k, u(), v(), roll(0.03, 0.10), roll(0.03, 0.12), n < 0.45 ? Self.chalk : n < 0.7 ? k.color.lit(0.5) : Self.rust, 0.45) }
        for _ in 0..<Int(runs * (3 + wide * 1.5)) { let n = roll(0, 1); run(k, u(), k.v.upperBound - roll(0, tall * 0.5), roll(0.3, 0.9) * tall, roll(0.03, 0.14), n < 0.4 * chalk ? Self.chalk : n < 0.7 ? k.color.lit(0.5) : Self.rust, 0.30) }
        for _ in 0..<Int(rust * (1.5 + area * 0.28)) { let a = u(), b = v(), s = roll(0.07, 0.2); stain(k, a, b, s * 1.5, s * 1.3, k.color.mixed(Self.chalk, 0.75), 0.7); stain(k, a, b, s, s * 0.9, Self.rust, 1.2); run(k, a, b, roll(0.3, 1), s * 0.5, Self.rust, 0.45) }
    }
    /// Droppings that have run down the back of a bay.
    private func spill(_ a: Vec, _ b: Vec, _ down: Vec, _ c: RGB) { weather(sheet(down, down + (b - a), a, 2.4, 2.5, c, 0.55), rust: 0.4, runs: 1.3) }
    /// A hull at sea: rust from the deck's edge, and the sea's own line, pale salt over dark growth.
    private func wearHull(_ r: Double, _ top: Double, _ c: RGB) {
        let h = min(top, 2.6), k = drum(r, r, -1.5, h, c), above = drum(r, r, 0.3, h, c); weather(above, rust: 1.6)
        for _ in 0..<Int(r * 2.2) { run(above, roll(k.u.lowerBound, k.u.upperBound), h, roll(0.6, 2), roll(0.04, 0.16), Self.rust, 0.75) }
        for (z, c, alpha) in [(0.95, Self.chalk, 0.22), (0.75, Self.slime, 0.30), (0.52, Self.slime, 0.45), (0.30, Self.slime, 0.8)] {
            let turn: [Double] = (0...40).map { Double.pi * (1 + Double($0) / 40) }, p1 = roll(0, 6), p2 = roll(0, 6)
            let edge: [Vec] = turn.map { (a: Double) -> Vec in let up: Double = 0.1 * sin(5 * a + p1) + 0.07 * sin(13 * a + p2) + roll(-0.015, 0.015); return at(r * 1.004 * cos(a), r * 1.004 * sin(a), z + up) }
            let foot: [Vec] = turn.reversed().map { at(r * 1.004 * cos($0), r * 1.004 * sin($0), -1.5) }
            parts.append(Part(points: edge + foot, width: 0, from: .zero, to: Vec(1, 0), colors: [paint(c, 0.8)], alpha: alpha))
        }
    }
    /// A deck or a top plate: birds, and water that stands and rusts.
    private func wearDeck(_ r: Double, _ z: Double, _ birds: Double, _ c: RGB) {
        // `v` runs out from the middle, in feet, so nothing falls over the edge.
        let k = Skin(u: 0...r * 2 * .pi, v: 0...r * 0.97, foot: 1, color: c, light: { _ in 0.97 }, on: { u, v in self.at(v * cos(u / r), v * sin(u / r), z) }), flat = Skin(u: -r...r, v: -r...r, foot: 1, color: c, light: { _ in 0.97 }, on: { x, y in let d = max((x * x + y * y).squareRoot() / (r * 0.97), 1); return self.at(x / d, y / d, z) })
        weather(k, rust: 1.2, runs: 0)
        for _ in 0..<Int(5 * birds) { let a = roll(0, 2 * .pi), d = r * roll(0, 0.85); stain(flat, d * cos(a), d * sin(a), r * roll(0.10, 0.3), r * roll(0.08, 0.26), Self.chalk, 0.8) }
        for _ in 0..<Int(26 * birds) { let a = roll(0, 2 * .pi), d = r * roll(0, 0.93); stain(flat, d * cos(a), d * sin(a), roll(0.04, 0.16), roll(0.04, 0.14), Self.chalk, 0.9) }
        for _ in 0..<5 { let a = roll(0, 2 * .pi), d = r * roll(0.5, 0.95); stain(flat, d * cos(a), d * sin(a), r * roll(0.05, 0.16), r * roll(0.04, 0.1), Self.rust, 0.8) }
    }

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
