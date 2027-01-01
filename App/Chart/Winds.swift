import SwiftUI
import StationCore

/// The wind over the water, drawn as wind barbs where the depths were, or how high the waves are. Each stands at one place on the chart, and more come in as it is zoomed.
struct Winds {
    let time: Double, sky: SkyView
    var isSeas = false
    /// Points from one barb to the next, and how long its shaft is. GUESS, by eye.
    static let apart: CGFloat = 45, heightsApart: CGFloat = 36, shaft: CGFloat = 19
    /// Metres from the harbor to the last of them. GUESS: as far as this coast's weather is told.
    static let reach = 220_000.0

    @MainActor func draw(_ c: GraphicsContext, _ view: Viewport, _ size: CGSize, _ window: CGRect, clear: [CGRect]) {
        // The step doubles as the chart goes out, so they stay put when it is slid.
        let step = pow(2, log2((isSeas ? Self.heightsApart : Self.apart) / view.scale).rounded(.up)), a = view.position(CGPoint(x: window.minX, y: window.maxY), size), b = view.position(CGPoint(x: window.maxX, y: window.minY), size), home = Coast.now.entrance
        var ink = Path(), flags = Path(), heights: [(feet: Int, at: CGPoint)] = []
        for j in Int((a.y / step).rounded(.down))...Int((b.y / step).rounded(.up)) { for i in Int((a.x / step).rounded(.down))...Int((b.x / step).rounded(.up)) {
            // Every other row is moved half a step.
            let p = Vec((Double(i) + (j.isMultiple(of: 2) ? 0 : 0.5)) * step, Double(j) * step); guard p.distance(to: home) < Self.reach else { continue }
            let q = view.point(p, size), box = CGRect(x: q.x, y: q.y, width: 0, height: 0).insetBy(dx: -12, dy: -12)
            guard !clear.contains(where: { $0.intersects(box) }), Self.isWater(p) else { continue }
            if isSeas {
                // The map is of open water, and says nothing about the harbor behind the breakwaters. GUESS: 1,200 metres around its mouth.
                guard p.distance(to: home) > 1200, let n = sky.seas(at: p, taken: time) else { continue }
                heights.append((n, q)); continue
            }
            Self.add(sky.wind(at: p, taken: time), at: q, to: &ink, &flags)
        } }
        // A pale edge keeps them readable over clouds and rain.
        let pale = GraphicsContext.Shading.color(Self.pale), line = StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round)
        c.stroke(ink, with: pale, style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round)); c.stroke(flags, with: pale, lineWidth: 2)
        c.stroke(ink, with: .color(Ink.print), style: line); c.fill(flags, with: .color(Ink.print))
        // The wave heights have the depths' lettering. They are mostly 1 and 2, which are short figures in it, so at 12 points they look as tall as
        // depths do at 10. The panel says what they are.
        c.fill(heights.reduce(into: Path()) { $0.addEllipse(in: CGRect(x: $1.at.x - 6, y: $1.at.y - 6, width: 12, height: 12)) }, with: .color(Self.pale.opacity(0.7)))
        var figures: [Int: GraphicsContext.ResolvedText] = [:]
        for h in heights { let t = figures[h.feet] ?? c.resolve(Text("\(h.feet)").font(.printed(12)).foregroundColor(Ink.print)); figures[h.feet] = t; c.draw(t, at: h.at) }
    }
    private static let pale = Color(red: 0.97, green: 0.95, blue: 0.88).opacity(0.75)
    /// SOURCE: WMO, GDPFS Manual, Appendix II-4: the shaft lies along the wind, and the barbs stand on its left north of the equator, 120 degrees from it.
    static func add(_ w: WindBarb, at q: CGPoint, to ink: inout Path, _ flags: inout Path) {
        ink.addEllipse(in: CGRect(x: q.x - 1, y: q.y - 1, width: 2, height: 2))
        guard w.knots > 0 else { ink.addEllipse(in: CGRect(x: q.x - 4, y: q.y - 4, width: 8, height: 8)); return }
        let r = w.from * .pi / 180, out = CGVector(dx: sin(r), dy: -cos(r)), left = CGVector(dx: -out.dy, dy: out.dx)
        func at(_ along: CGFloat, _ side: CGFloat) -> CGPoint { CGPoint(x: q.x + out.dx * along + left.dx * side, y: q.y + out.dy * along + left.dy * side) }
        ink.move(to: q); ink.addLine(to: at(shaft, 0))
        var s = shaft
        for _ in 0..<w.pennants { flags.addLines([at(s, 0), at(s - 1.9, 7.5), at(s - 3.8, 0)]); flags.closeSubpath(); s -= 5.3 }
        for _ in 0..<w.full { ink.move(to: at(s, 0)); ink.addLine(to: at(s + 4.2, 7.2)); s -= 3.5 }
        // A lone short one stands a little in from the end, so it can't be taken for a long one.
        if w.half > 0 { if s == shaft { s -= 3.5 }; ink.move(to: at(s, 0)); ink.addLine(to: at(s + 2.2, 3.8)) }
    }

    /// The chart's own grid where there is one, and the outlines of the lakes past it. Each place is looked up once.
    @MainActor static func isWater(_ p: Vec) -> Bool {
        let c = SeaChart.now; if c.contains(p) { return c.isWater(p) }
        guard Coast.now.id == .ludington else { return false }
        let spot = Spot(x: p.x, y: p.y); if let k = lakes[spot] { return k }
        let q = CGPoint(x: (p.x - c.corner.x) * Viewport.base, y: (c.corner.y - p.y) * Viewport.base), wet = WideChart.isLake(q)
        if lakes.count > 4000 { lakes = [:] }; lakes[spot] = wet; return wet
    }
    private struct Spot: Hashable { let x: Double, y: Double }
    @MainActor private static var lakes: [Spot: Bool] = [:]
}
