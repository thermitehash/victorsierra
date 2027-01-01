import SwiftUI
import StationCore

/// The wind over the water, drawn as wind barbs where the depths were, or how high the waves are. Each stands at one place on the chart, and more come in as it is zoomed.
struct Winds {
    let time: Double, sky: SkyView
    var isSeas = false
    /// Points from one barb to the next, and how long its shaft is. GUESS, by eye.
    static let apart: CGFloat = 74, shaft: CGFloat = 25
    /// Metres from the harbor to the last of them. GUESS: as far as this coast's weather is told.
    static let reach = 220_000.0

    @MainActor func draw(_ c: GraphicsContext, _ view: Viewport, _ size: CGSize, _ window: CGRect, clear: [CGRect]) {
        // The step doubles as the chart goes out, so they stay put when it is slid.
        let step = pow(2, log2(Self.apart / view.scale).rounded(.up)), a = view.position(CGPoint(x: window.minX, y: window.maxY), size), b = view.position(CGPoint(x: window.maxX, y: window.minY), size), home = Coast.now.entrance
        var ink = Path(), flags = Path(), feet: [Int: (GraphicsContext.ResolvedText, GraphicsContext.ResolvedText)] = [:]
        for j in Int((a.y / step).rounded(.down))...Int((b.y / step).rounded(.up)) { for i in Int((a.x / step).rounded(.down))...Int((b.x / step).rounded(.up)) {
            // Every other row is moved half a step.
            let p = Vec((Double(i) + (j.isMultiple(of: 2) ? 0 : 0.5)) * step, Double(j) * step); guard p.distance(to: home) < Self.reach else { continue }
            let q = view.point(p, size), box = CGRect(x: q.x, y: q.y, width: 0, height: 0).insetBy(dx: -12, dy: -12)
            guard !clear.contains(where: { $0.intersects(box) }), Self.isWater(p) else { continue }
            if isSeas {
                guard let n = sky.seas(at: p, taken: time) else { continue }
                // Upright, blue and with their unit, so nobody takes them for depths.
                let t = feet[n] ?? { let t = Text("\(n) ft").font(.radio(17, bold: true)); return (c.resolve(t.foregroundColor(Self.pale)), c.resolve(t.foregroundColor(Ink.blue))) }(); feet[n] = t
                for d in [CGPoint(x: -1, y: -1), CGPoint(x: 1, y: -1), CGPoint(x: -1, y: 1), CGPoint(x: 1, y: 1)] { c.draw(t.0, at: CGPoint(x: q.x + d.x, y: q.y + d.y)) }
                c.draw(t.1, at: q); continue
            }
            Self.add(sky.wind(at: p, taken: time), at: q, to: &ink, &flags)
        } }
        // A pale edge keeps them readable over clouds and rain.
        let pale = GraphicsContext.Shading.color(Self.pale), line = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
        c.stroke(ink, with: pale, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)); c.stroke(flags, with: pale, lineWidth: 3)
        c.stroke(ink, with: .color(Ink.print), style: line); c.fill(flags, with: .color(Ink.print))
    }
    private static let pale = Color(red: 0.97, green: 0.95, blue: 0.88).opacity(0.75)
    /// SOURCE: WMO, GDPFS Manual, Appendix II-4: the shaft lies along the wind, and the barbs stand on its left north of the equator, 120 degrees from it.
    static func add(_ w: WindBarb, at q: CGPoint, to ink: inout Path, _ flags: inout Path) {
        ink.addEllipse(in: CGRect(x: q.x - 1.5, y: q.y - 1.5, width: 3, height: 3))
        guard w.knots > 0 else { ink.addEllipse(in: CGRect(x: q.x - 5, y: q.y - 5, width: 10, height: 10)); return }
        let r = w.from * .pi / 180, out = CGVector(dx: sin(r), dy: -cos(r)), left = CGVector(dx: -out.dy, dy: out.dx)
        func at(_ along: CGFloat, _ side: CGFloat) -> CGPoint { CGPoint(x: q.x + out.dx * along + left.dx * side, y: q.y + out.dy * along + left.dy * side) }
        ink.move(to: q); ink.addLine(to: at(shaft, 0))
        var s = shaft
        for _ in 0..<w.pennants { flags.addLines([at(s, 0), at(s - 2.5, 10), at(s - 5, 0)]); flags.closeSubpath(); s -= 7 }
        for _ in 0..<w.full { ink.move(to: at(s, 0)); ink.addLine(to: at(s + 5.5, 9.5)); s -= 4.5 }
        // A lone short one stands a little in from the end, so it can't be taken for a long one.
        if w.half > 0 { if s == shaft { s -= 4.5 }; ink.move(to: at(s, 0)); ink.addLine(to: at(s + 2.9, 5)) }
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
