import SwiftUI
import StationCore

/// One place for every size, switch point and weather rule in the approved look.
enum SeaLook {
    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let q = min(max((x - a) / (b - a), 0), 1); return q * q * (3 - 2 * q) }

    // Zoom (Viewport.zoom, 48.5 pt per nautical mile at 1)
    /// 0 = models, 1 = a plotter's symbols. Everything turns together: boats, buoys, the station and the lights. Through build 21 the boats waited until 0.76 to 0.64
    /// (Heather: "Why are these boats not converting to symbols on zoom out?"). A model at its real place would hide the harbor any farther out.
    static func symbols(_ zoom: Double) -> Double { smooth(3, 2.4, zoom) }
    /// The same, for what stands on land.
    static func landmarks(_ zoom: Double) -> Double { symbols(zoom) }
    /// 1 = the moving water is gone. It stays much longer than the models.
    static func flat(_ zoom: Double) -> Double { smooth(0.76, 0.64, zoom) }
    /// How long a symbol's speed line is, in points: six minutes of travel. Close in, where that would cross the whole screen, it stops growing.
    static func vector(_ knots: Double, _ zoom: Double) -> Double { knots * 0.1 * 48.5 * min(zoom, 0.76) }
    /// Waves are locked to the chart and zoom with it. Past this point a finer set of waves, half as long, takes over.
    /// It happens again each time the chart gets twice as close, four times at most, so waves stay about ten to twenty points long.
    /// Through build 21 it happened once, and in the harbor each wave was over a hundred metres long (Heather: "Dark wave action is unnatural").
    static func fine(_ zoom: Double) -> Double {
        guard zoom > 2.4 else { return smooth(1.4, 2.4, zoom) }
        let x = log2(zoom / 2.4), n = x.rounded(.down); return min(1 + n + smooth(0.6, 1, x - n), 4)
    }

    // Frame sizes in points, the same at every zoom (the boat itself is 24 pt long, the kayak 14.4)
    static let wakeFrame = CGSize(width: 20, height: 44), wakeCentre = CGPoint(x: 10, y: 14)

    // Weather. Tuned by eye at 3 ft and 15 kt (GUESS); the direction and heights come from the rules.
    // How long and how strong the waves are, and when they have white caps, is in `Sea.metal`.

    /// Roll in degrees, never past 4 for the boat. `beam` is the angle between the wind and the heading.
    static func roll(_ t: Double, feet: Double, beam: Double, phase: Double = 0, gain: Double = 1) -> Double {
        let size = min(0.4 + 0.55 * feet, 4) * (0.35 + 0.65 * abs(sin(beam * .pi / 180)))
        return gain * size * (0.7 * sin(2 * .pi * t / 3.6 + phase) + 0.3 * sin(2 * .pi * t / 2.3 + phase * 2.1))
    }
    /// How far the boat and kayak rock now, and nothing at all when the phone asks for less motion.
    static func roll(_ w: Water?, _ p: Vec, heading: Double, at t: Double?, phase: Double = 0, gain: Double = 1) -> Double {
        guard let t, let sea = w?.at(p) else { return 0 }
        return roll(t, feet: sea.feet, beam: Vec.zero.bearing(to: sea.wind) + 180 - heading, phase: phase, gain: gain)
    }
    /// The wake shortens and fades as the boat slows, and is gone when it stops.
    static func wake(_ knots: Double) -> (length: Double, opacity: Double) { (0.6 + 0.4 * smooth(4, 20, knots), 0.9 * smooth(2, 9, knots)) }
}

extension GraphicsContext {
    /// AIS target for a search and rescue vessel (IMO SN.1/Circ.243/Rev.2): triangle on its heading, circle and cross inside,
    /// solid heading line twice the triangle's length, short-dashed speed vector showing six minutes of travel.
    mutating func rescueVessel(at q: CGPoint, heading: Double, vector: Double) {
        var c = self; c.translateBy(x: q.x, y: q.y); c.rotate(by: .degrees(heading))       // up is ahead
        let black = Color(red: 0.09, green: 0.094, blue: 0.106)
        func tri(_ tip: Double, _ base: Double, _ half: Double) -> Path { Path { $0.move(to: CGPoint(x: 0, y: -tip)); $0.addLine(to: CGPoint(x: half, y: base)); $0.addLine(to: CGPoint(x: -half, y: base)); $0.closeSubpath() } }
        func line(_ a: Double, _ b: Double) -> Path { Path { $0.move(to: CGPoint(x: 0, y: -a)); $0.addLine(to: CGPoint(x: 0, y: -b)) } }
        c.stroke(line(8, 40), with: .color(black), lineWidth: 0.75)
        if vector > 8 { c.stroke(line(8, vector), with: .color(black), style: StrokeStyle(lineWidth: 2, dash: [3.2, 3.6])) }
        c.fill(tri(10.6, 9.1, 6.6), with: .color(black))
        c.fill(tri(9, 8.4, 5.7), with: .color(Color(red: 0.87, green: 0.345, blue: 0.11)))
        c.fill(tri(5.4, 6.9, 3.9), with: .color(Color(red: 0.98, green: 0.94, blue: 0.86)))
        let r = 2.5, y = 3.3
        c.stroke(Path(ellipseIn: CGRect(x: -r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(black), lineWidth: 0.75)
        c.stroke(Path { $0.move(to: CGPoint(x: -r, y: y)); $0.addLine(to: CGPoint(x: r, y: y)); $0.move(to: CGPoint(x: 0, y: y - r)); $0.addLine(to: CGPoint(x: 0, y: y + r)) }, with: .color(black), lineWidth: 0.75)
    }

    /// Another vessel reporting its position (same circular): a sharp triangle with a heading line and a dashed course line.
    mutating func otherVessel(at q: CGPoint, heading: Double, vector: Double) {
        var c = self; c.translateBy(x: q.x, y: q.y); c.rotate(by: .degrees(heading))
        let ink = Color(red: 0.05, green: 0.36, blue: 0.24)
        let hull = Path { $0.move(to: CGPoint(x: 0, y: -9)); $0.addLine(to: CGPoint(x: 4.8, y: 7)); $0.addLine(to: CGPoint(x: -4.8, y: 7)); $0.closeSubpath() }
        c.stroke(Path { $0.move(to: CGPoint(x: 0, y: -9)); $0.addLine(to: CGPoint(x: 0, y: -18)) }, with: .color(ink), lineWidth: 1)
        if vector > 18 { c.stroke(Path { $0.move(to: CGPoint(x: 0, y: -18)); $0.addLine(to: CGPoint(x: 0, y: -vector)) }, with: .color(ink), style: StrokeStyle(lineWidth: 1.4, dash: [3.2, 3.6])) }
        c.fill(hull, with: .color(Color(red: 0.93, green: 0.95, blue: 0.9))); c.stroke(hull, with: .color(ink), style: StrokeStyle(lineWidth: 1.6, lineJoin: .miter))
    }

    /// The station when its model would hide the harbor: a small house with the same brick roof. Our own mark, not a printed chart symbol.
    mutating func stationSymbol(at q: CGPoint) {
        let black = Color(red: 0.09, green: 0.094, blue: 0.106)
        let house = Path { $0.move(to: CGPoint(x: q.x - 6, y: q.y - 1)); $0.addLine(to: CGPoint(x: q.x + 6, y: q.y - 1)); $0.addLine(to: CGPoint(x: q.x + 6, y: q.y + 7)); $0.addLine(to: CGPoint(x: q.x - 6, y: q.y + 7)); $0.closeSubpath() }
        let roof = Path { $0.move(to: CGPoint(x: q.x, y: q.y - 8)); $0.addLine(to: CGPoint(x: q.x + 9, y: q.y - 0.5)); $0.addLine(to: CGPoint(x: q.x - 9, y: q.y - 0.5)); $0.closeSubpath() }
        fill(house, with: .color(Color(red: 0.96, green: 0.95, blue: 0.91))); stroke(house, with: .color(black), lineWidth: 1.2)
        fill(roof, with: .color(Color(red: 0.6, green: 0.2, blue: 0.15))); stroke(roof, with: .color(black), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
    }

    /// Event mark (same circular): a rectangle with a diagonal line, explained by the label beside it. For the empty kayak.
    mutating func eventMark(at q: CGPoint) {
        let black = Color(red: 0.09, green: 0.094, blue: 0.106)
        fill(Path(CGRect(x: q.x - 7.1, y: q.y - 5.3, width: 14.2, height: 10.6)), with: .color(black))
        fill(Path(CGRect(x: q.x - 5.7, y: q.y - 3.9, width: 11.4, height: 7.8)), with: .color(Color(red: 0.94, green: 0.745, blue: 0.235)))
        stroke(Path { $0.move(to: CGPoint(x: q.x - 6.2, y: q.y + 4.4)); $0.addLine(to: CGPoint(x: q.x + 6.2, y: q.y - 4.4)) }, with: .color(black), lineWidth: 1.3)
    }
}

/// Where there is water. It changes only when the chart moves, so the waves can run over it without drawing it again.
private struct OpenWater: View, Equatable {
    let view: Viewport, size: CGSize, full: CGSize
    var coast = Coast.now.id
    /// Water behind breakwaters and in the harbor lake, where only small waves get in. In metres east and north of 43.9490 N, 86.4516 W, and how much of the
    /// waves is left. The edges lie on land and along the breakwaters. GUESS: how much.
    private static let quiet: [(Path, Double)] = {
        func area(_ p: [(Double, Double)]) -> Path {
            let c = SeaChart.ludington, o = c.position(latitude: 43.9490, longitude: -86.4516)
            return Path { $0.addLines(p.map { CGPoint(x: (o.x + $0.0 - c.corner.x) * Viewport.base, y: (c.corner.y - o.y - $0.1) * Viewport.base) }); $0.closeSubpath() }
        }
        return [(area([(-1436, 505), (-1327, 600), (-1210, 700), (-1095, 800), (-860, 850), (-780, 850), (-700, 560), (-700, 290), (-640, -80), (-1050, -60), (-1124, 0), (-1211, 100), (-1297, 200), (-1384, 300), (-1436, 380)]), 0.4),
                (area([(-700, 560), (-700, 290), (-550, 200), (-330, -300), (-60, -900), (100, -1600), (300, -2400), (560, -3200), (700, -4200), (700, -5500), (5000, -5500), (5000, 2500), (-600, 2500)]), 0.12)]
    }()
    private func calm(_ c: GraphicsContext, _ o: CGPoint, _ z: Double) {
        guard coast == .ludington else { return }
        var g = c; g.translateBy(x: o.x, y: o.y); g.scaleBy(x: z, y: z)
        for (area, left) in Self.quiet { g.fill(area, with: .color(.black.opacity(1 - left))) }
    }
    var body: some View {
        Canvas { c, _ in
            let o = view.point(SeaChart.now.corner, size)
            let window = CGRect(origin: .zero, size: full), z = view.zoom
            // Up close the shoreline comes from the same shapes as the chart, or the waves would wash over the breakwaters.
            if CloseShapes.shown(z) > 0.5 {
                c.fill(Path(window), with: .color(.white)); calm(c, o, z)
                var g = c; g.translateBy(x: o.x, y: o.y); g.scaleBy(x: z, y: z)
                g.fill(CloseShapes.all.visible(view, size, full).reduce(into: Path()) { $0.addPath($1.land) }, with: .color(.black), style: FillStyle(eoFill: true))
                return
            }
            for w in Art.water { let q = CGRect(x: o.x + w.at.minX * z, y: o.y + w.at.minY * z, width: w.at.width * z, height: w.at.height * z); if q.intersects(window) { c.draw(w.image, in: q) } }
            calm(c, o, z)
        }
    }
}

/// The wind and the waves at a few places across the window, for the shader to blend between. The places are fixed on the chart, so nothing swims when it is slid.
struct SeaField {
    struct Frame: Equatable {
        /// Metres between places.
        static let step = 5000.0
        let column: Int, row: Int, columns: Int, rows: Int
        /// Row 0 is the northernmost.
        init(from a: Vec, to b: Vec) {
            column = Int((min(a.x, b.x) / Self.step).rounded(.down)); row = Int((max(a.y, b.y) / Self.step).rounded(.up))
            columns = Int((max(a.x, b.x) / Self.step).rounded(.up)) - column + 1; rows = row - Int((min(a.y, b.y) / Self.step).rounded(.down)) + 1
        }
        var corner: Vec { Vec(Double(column), Double(row)) * Self.step }
    }
    let frame: Frame
    /// Three for each place: the wind to the east and to the south in knots, and the waves in feet.
    let values: [Float]
    init(frame f: Frame, water: Water?) {
        frame = f
        values = (0..<f.rows).flatMap { j in (0..<f.columns).flatMap { i -> [Float] in
            guard let s = water?.at(f.corner + Vec(Double(i), -Double(j)) * Frame.step) else { return [6.9, -4, 1.5] }
            return [Float(s.wind.x), Float(-s.wind.y), Float(s.feet)]
        } }
    }
}

/// The moving water, between the chart picture and the ink. The mask is the open water, placed exactly like the chart picture.
/// Every part of it runs with the wind there and is as rough as the waves there, see `Water`.
struct SeaLayer: View {
    let model: GameModel, view: Viewport, size: CGSize, full: CGSize, still: Bool
    /// Waves are counted from here, near where cases happen.
    private static var middle: Vec { Place.harborEntrance + Vec(9000 * Coast.now.seaward, 4000) }
    var body: some View {
        _ = model.beat
        let fade = 1 - SeaLook.flat(view.zoom)
        func chart(_ p: Vec) -> CGPoint { let d = p - Self.middle; return CGPoint(x: d.x * Viewport.base, y: -d.y * Viewport.base) }
        return Group {
            if fade > 0 {
                let f = model.seaField(from: view.position(.zero, size), to: view.position(CGPoint(x: full.width, y: full.height), size)), corner = chart(f.frame.corner)
                OpenWater(view: view, size: size, full: full).equatable()
                .colorEffect(ShaderLibrary.sea(.float2(size.width / 2, size.height / 2), .float2(chart(view.center)), .float(view.zoom), .float(SeaLook.fine(view.zoom)),
                                               .float4(Double(corner.x), Double(corner.y), SeaField.Frame.step * Viewport.base, Double(f.frame.columns)), .floatArray(f.values),
                                               .float(still ? 0 : model.waterTime), .float(fade), .image(Art.sea)))
            }
        }.allowsHitTesting(false)
    }
}
