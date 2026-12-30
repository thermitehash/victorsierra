import SwiftUI
import StationCore

/// The chart up close: shoreline, breakwaters, docks and depth lines as shapes, sharp at any zoom. The printed tiles fade out
/// under it, because their lines were drawn for looking from farther off. `tools/chart/make_harbor.py` cuts the shapes into squares.
struct CloseShapes: Sendable {
    struct Square: Sendable { var land = Path(), lake = Path(), shore = Path(), middle = Path(), deep = Path(), depth = Path(), ripples = [Path(), Path(), Path()] }
    /// Points across one square, and the squares by column and row.
    let side: Double, squares: [Int: Square]
    static func key(_ i: Int, _ j: Int) -> Int { i * 10000 + j }
    /// Read once, away from the screen's own thread: `warm()` is called as the app opens.
    static let all: CloseShapes = {
        guard let u = Bundle.main.url(forResource: "close", withExtension: "bin"), let d = try? Data(contentsOf: u), let c = read(d) else { assertionFailure("Missing close.bin"); return CloseShapes(side: 32, squares: [:]) }
        return c
    }()
    /// The file as `tools/chart/extend_close.py` packs it. Nil if it is cut short.
    static func read(_ d: Data) -> CloseShapes? {
        d.withUnsafeBytes { b in
            var at = 12
            func u16(_ i: Int) -> Int { Int(UInt16(littleEndian: b.loadUnaligned(fromByteOffset: i, as: UInt16.self))) }
            func i16(_ i: Int) -> Int { Int(Int16(littleEndian: b.loadUnaligned(fromByteOffset: i, as: Int16.self))) }
            guard b.count > 12, b[0] == 0x56, b[1] == 0x53, b[2] == 0x43, b[3] == 0x31 else { return nil }
            let side = u16(4), k = 1 / Double(u16(6)), count = Int(UInt32(littleEndian: b.loadUnaligned(fromByteOffset: 8, as: UInt32.self)))
            var out: [Int: Square] = [:]; out.reserveCapacity(count)
            for _ in 0..<count {
                guard at + 6 <= b.count else { return nil }
                let i = i16(at), j = i16(at + 2), parts = u16(at + 4), x = Double(i * side), y = Double(j * side); at += 6; var s = Square()
                for _ in 0..<parts {
                    guard at + 4 <= b.count else { return nil }
                    let kind = u16(at), rows = u16(at + 2), closed = [0, 1, 3, 4].contains(kind); at += 4; var p = Path()
                    for _ in 0..<rows {
                        guard at + 2 <= b.count else { return nil }
                        let n = u16(at); at += 2; guard at + 4 * n <= b.count else { return nil }
                        for q in 0..<n { let z = CGPoint(x: x + Double(i16(at + 4 * q)) * k, y: y + Double(i16(at + 4 * q + 2)) * k); if q == 0 { p.move(to: z) } else { p.addLine(to: z) } }
                        if closed, n > 0 { p.closeSubpath() }; at += 4 * n
                    }
                    switch kind { case 0: s.land = p; case 1: s.lake = p; case 2: s.shore = p; case 3: s.middle = p; case 4: s.deep = p; case 5: s.depth = p; case 6, 7, 8: s.ripples[kind - 6] = p; default: return nil }
                }
                out[key(i, j)] = s
            }
            return CloseShapes(side: Double(side), squares: out)
        }
    }
    static func warm() { Task.detached(priority: .utility) { _ = all } }

    /// 0 where the printed tiles do, 1 where only the shapes show.
    static func shown(_ zoom: Double) -> Double { Coast.now.id != .ludington ? 0 : SeaLook.smooth(3.2, 4.4, zoom) }
    /// The squares in the window.
    @MainActor func visible(_ v: Viewport, _ size: CGSize, _ full: CGSize) -> [Square] {
        let o = v.point(SeaChart.ludington.corner, size), k = side * v.zoom
        func span(_ o: Double, _ w: Double) -> ClosedRange<Int> { let a = Int((-o / k).rounded(.down)); return a...max(a, Int(((w - o) / k).rounded(.down))) }
        let rows = span(o.y, full.height)
        return span(o.x, full.width).flatMap { i in rows.compactMap { squares[Self.key(i, $0)] } }
    }
}

/// It changes only when the chart moves, like the other printed layers.
struct CloseChart: View, Equatable {
    let view: Viewport, size: CGSize, full: CGSize
    // Measured from the printed tiles, so nothing changes color as they fade.
    private static let paper = Color(red: 0.86, green: 0.872, blue: 0.79), middle = Color(red: 0.94, green: 0.93, blue: 0.845), deep = Color(red: 0.942, green: 0.915, blue: 0.812)
    private static let land = Color(red: 0.96, green: 0.95, blue: 0.925), lake = Color(red: 0.81, green: 0.87, blue: 0.825), water = Color(red: 0.169, green: 0.29, blue: 0.333)

    var body: some View {
        let shown = CloseShapes.shown(view.zoom)
        Canvas { c, _ in
            guard shown > 0 else { return }
            let o = view.point(SeaChart.ludington.corner, size), z = view.zoom, window = CGRect(origin: .zero, size: full), squares = CloseShapes.all.visible(view, size, full)
            // Lines keep the weight of a pen while the shapes grow.
            func pen(_ w: Double, _ dash: [Double] = []) -> StrokeStyle { StrokeStyle(lineWidth: w / z, lineCap: .round, lineJoin: .round, dash: dash.map { $0 / z }) }
            c.fill(Path(window), with: .color(Self.paper))
            var g = c; g.translateBy(x: o.x, y: o.y); g.scaleBy(x: z, y: z)
            // Squares side by side leave hairlines, so each color is laid down as one shape.
            func all(_ part: (CloseShapes.Square) -> Path) -> Path { squares.reduce(into: Path()) { $0.addPath(part($1)) } }
            let even = FillStyle(eoFill: true, antialiased: true)
            func lay(_ p: Path, _ color: Color) { g.fill(p, with: .color(color), style: even); }
            lay(all(\.middle), Self.middle); lay(all(\.deep), Self.deep)
            for (i, look) in [(1.1, 0.75), (0.9, 0.55), (0.7, 0.35)].enumerated() { g.stroke(all { $0.ripples[i] }, with: .color(Self.water.opacity(look.1)), style: pen(look.0)) }
            g.stroke(all(\.depth), with: .color(Ink.print.opacity(0.75)), style: pen(1, [0.8, 4]))
            lay(all(\.land), Self.land); lay(all(\.lake), Self.lake)
            let r = Art.harborAt; if CGRect(x: o.x + r.minX * z, y: o.y + r.minY * z, width: r.width * z, height: r.height * z).intersects(window) { g.draw(Art.harbor, in: r) }
            g.stroke(all(\.shore), with: .color(Ink.print), style: pen(1.7))
            // Every fifth minute of latitude and longitude.
            c.stroke(Path { p in for y in Print.rows(view, size) { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: full.width, y: y)) }; for x in Print.columns(view, size) { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: full.height)) } }, with: .color(Ink.print.opacity(0.5)), lineWidth: 0.8)
            // The grain of the paper slides with the chart.
            let side = 256.0, dx = (o.x.truncatingRemainder(dividingBy: side)) - side, dy = (o.y.truncatingRemainder(dividingBy: side)) - side
            for x in stride(from: dx, to: full.width, by: side) { for y in stride(from: dy, to: full.height, by: side) { c.draw(Art.grain, in: CGRect(x: x, y: y, width: side, height: side)) } }
        }
        .opacity(shown).allowsHitTesting(false)
    }
}
