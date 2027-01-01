import SwiftUI
import StationCore

extension Plot {
    /// The car ferry Wolverine. Close in it is its own model seen from above, far bigger than the boats (`Fleet`). Farther out it is the
    /// plotter's symbol for another vessel, and it changes at the same zoom as they do.
    func ferry(_ c: inout GraphicsContext, _ s: CGSize, _ f: Ferry, _ symbols: Double) {
        let q = view.point(f.position, s)
        if symbols > 0 { c.drawLayer { l in l.opacity = symbols; l.otherVessel(at: q, heading: f.heading, vector: SeaLook.vector(f.speedKnots, view.zoom)) } }
        guard symbols < 1 else { return }
        let long = ferryLength(f)
        if f.port != 0 || f.starboard != 0 || f.anchor != nil { c.drawLayer { l in l.opacity = 1 - symbols; docking(&l, q, f, long, s) } }
        vessel(&c, q, Fleet.Look(model: "ferry"), long: long, faces: f.heading, knots: f.speedKnots, opacity: 1 - symbols)
    }
    /// 410 feet by 59. Drawn larger than life like the other pieces, in the same proportion. Smaller near a dock, where it
    /// would cover the station, and its true size once the chart is close enough for that.
    private func ferryLength(_ f: Ferry) -> Double {
        let port = (Place.ferryDocks.map { $0.distance(to: f.position) }.min() ?? 0) * view.scale
        return max(34 + 44 * min(port / 160, 1), 125 * view.scale)
    }
    /// How far to the side its name must start to be clear of the hull, which depends on how the ship lies.
    func ferryReach(_ f: Ferry) -> Double {
        guard SeaLook.symbols(view.zoom) < 1 else { return 0 }
        let long = ferryLength(f), a = f.heading * .pi / 180, across = abs(sin(a)), up = max(abs(cos(a)), 0.01)
        return min(across * long / 2 + 9 * long / 125, (18 * across + 9 * long / 125) / up) + 6
    }
    /// What the water shows as it turns on its anchor and backs in: white water from each propeller, aft when it pushes ahead and forward along the hull
    /// when it pulls astern, and where the anchor went down.
    private func docking(_ c: inout GraphicsContext, _ q: CGPoint, _ f: Ferry, _ long: Double, _ s: CGSize) {
        let m = long / 125, white = Color.white.opacity(night ? 0.5 : 0.95)
        // Only where the ship is near its own size, or the anchor would seem to lie off its bow.
        if let a = f.anchor, view.scale > 0.6 {
            let p = view.point(a, s)
            for r in [13.0, 19.0] { c.stroke(Path(ellipseIn: CGRect(x: p.x - r * m, y: p.y - r * m, width: 2 * r * m, height: 2 * r * m)), with: .color(white.opacity(0.7)), lineWidth: 1.2) }
        }
        c.drawLayer { w in
            // The water it throws stops at the shore.
            if CloseShapes.shown(view.zoom) > 0 {
                let ashore = CloseShapes.all.visible(view, s, s).reduce(into: Path()) { $0.addPath($1.land) }
                let o = view.point(SeaChart.ludington.corner, s)
                w.clip(to: ashore.applying(CGAffineTransform(a: view.zoom, b: 0, c: 0, d: view.zoom, tx: o.x, ty: o.y)), style: FillStyle(eoFill: true), options: .inverse)
            }
            w.translateBy(x: q.x, y: q.y); w.rotate(by: .degrees(f.heading)); w.addFilter(.blur(radius: max(1.2 * m, 0.5)))
            for (x, push) in [(-5.0, f.port), (5.0, f.starboard)] where push != 0 {
                // Ahead, the stream runs out behind the stern. Astern, it comes forward along the side.
                let from = push > 0 ? 58.0 : 54.0, to = push > 0 ? 58 + 60 * push : 54 + 75 * push, x0 = push > 0 ? x : x * 2.1, wide = push > 0 ? 4.5 : 4.0
                let stream = Path { p in
                    p.move(to: CGPoint(x: (x0 - wide) * m, y: from * m)); p.addLine(to: CGPoint(x: (x0 + wide) * m, y: from * m))
                    p.addLine(to: CGPoint(x: (x0 * 1.25 + wide * 1.8) * m, y: to * m)); p.addLine(to: CGPoint(x: (x0 * 1.25 - wide * 1.8) * m, y: to * m)); p.closeSubpath()
                }
                w.fill(stream, with: .linearGradient(Gradient(colors: [white, white.opacity(0)]), startPoint: CGPoint(x: 0, y: from * m), endPoint: CGPoint(x: 0, y: to * m)))
            }
        }
    }
}
