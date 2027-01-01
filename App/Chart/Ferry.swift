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
        c.drawLayer { l in
            l.opacity = 1 - symbols
            Self.hullShadow(&l, q, long, long * 59 / 410, f.heading); Fleet.draw(&l, Fleet.Look(model: "ferry"), at: q, long: long, heading: f.heading, night: night)
        }
    }
    /// The water it stirs, which goes under the dock.
    func ferryWash(_ c: inout GraphicsContext, _ s: CGSize, _ f: Ferry, _ symbols: Double) {
        let q = view.point(f.position, s), long = ferryLength(f)
        guard symbols < 1, CGRect(origin: .zero, size: s).insetBy(dx: -long, dy: -long).contains(q) else { return }
        c.drawLayer { l in l.opacity = 1 - symbols; ferryWater(&l, q, f, long, s) }
    }
    /// Its berth in Pere Marquette Lake, at its real size, once the chart is close enough for the ship to be at its own size too.
    func ferryDock(_ c: inout GraphicsContext, _ s: CGSize) {
        let shown = Coast.now.id == .ludington ? SeaLook.smooth(8, 11, view.zoom) : 0, q = view.point(Self.berth, s), side = 130 * view.scale
        guard shown > 0, CGRect(origin: .zero, size: s).insetBy(dx: -side, dy: -side).contains(q) else { return }
        c.drawLayer { l in l.opacity = shown; Fleet.draw(&l, Fleet.Look(model: "ferrydock"), at: q, long: side, heading: 0, night: night) }
    }
    /// The middle of the model, see `ferrydock` in `tools/art/markers.py`.
    private static let berth = SeaChart.ludington.position(latitude: 43.9490, longitude: -86.4516) + Vec(3.5, 39)
    /// The dark edge a big hull leaves on the water.
    static func hullShadow(_ c: inout GraphicsContext, _ q: CGPoint, _ long: Double, _ wide: Double, _ heading: Double) {
        var k = c; k.translateBy(x: q.x + 1.2, y: q.y + 1.2); k.rotate(by: .degrees(heading)); k.addFilter(.blur(radius: 1.6))
        let a = long / 2, b = wide / 2 * 1.04
        k.fill(Path { p in
            p.move(to: CGPoint(x: -b, y: a)); p.addLine(to: CGPoint(x: b, y: a)); p.addLine(to: CGPoint(x: b, y: -a * 0.5))
            p.addQuadCurve(to: CGPoint(x: 0, y: -a), control: CGPoint(x: b, y: -a * 0.82)); p.addQuadCurve(to: CGPoint(x: -b, y: -a * 0.5), control: CGPoint(x: -b, y: -a * 0.82)); p.closeSubpath()
        }, with: .color(.black.opacity(0.4)))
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
        // At its dock the name goes past the walkway and the braces.
        if view.zoom > 8, Place.ferryDocks.contains(where: { $0.distance(to: f.position) < 130 }) { return 72 * view.scale }
        return min(across * long / 2 + 9 * long / 125, (18 * across + 9 * long / 125) / up) + 6
    }
    /// What the ship does to the water, always the same on both sides and never on land. Under way, a soft wake behind it that grows with its speed. Backing, its
    /// propellers push a little white water forward along both sides, and nothing behind it. Turning on its anchor, a small stir on both sides of the stern.
    /// Heather, on the first version: "Wake unrealistic. Too big. Goes on shore. One sided. Comes from back when reversing."
    private func ferryWater(_ c: inout GraphicsContext, _ q: CGPoint, _ f: Ferry, _ long: Double, _ s: CGSize) {
        let both = (f.port + f.starboard) / 2, astern = max(-both, 0) / 0.6, stir = abs(f.port - f.starboard) / 1.2, start = max(both, 0) / 0.7 * (1 - SeaLook.smooth(1, 5, f.speedKnots))
        let way = astern > 0 || stir > 0 ? 0 : SeaLook.smooth(1, 9, f.speedKnots)
        guard astern + stir + start + way > 0.01 else { return }
        let m = long / 125, time = still ? 0 : model.waterTime, light = night ? 0.5 : 1.0
        c.drawLayer { w in
            if CloseShapes.shown(view.zoom) > 0 {
                let o = view.point(SeaChart.ludington.corner, s), z = view.zoom, ashore = CloseShapes.all.visible(view, s, s).reduce(into: Path()) { $0.addPath($1.land) }
                w.clip(to: ashore.applying(CGAffineTransform(a: z, b: 0, c: 0, d: z, tx: o.x, ty: o.y)), style: FillStyle(eoFill: true), options: .inverse)
            }
            w.translateBy(x: q.x, y: q.y); w.rotate(by: .degrees(f.heading)); w.scaleBy(x: m, y: m)
            // In metres from here on: x to starboard, y aft of the middle.
            func foam(_ x: Double, _ y: Double, _ wide: Double, _ deep: Double, _ amount: Double) {
                guard amount > 0.01 else { return }
                // The chart's water is nearly as pale as foam, so the stirred water around it is a little darker.
                for (tone, size, strength) in [(Color(red: 0.24, green: 0.40, blue: 0.42), 1.5, 0.42), (.white, 1, 1)] {
                    var k = w; k.translateBy(x: x, y: y); k.scaleBy(x: wide * size, y: deep * size); let a = light * amount * strength
                    k.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(Gradient(colors: [tone.opacity(a), tone.opacity(a * 0.5), tone.opacity(0)]), center: .zero, startRadius: 0, endRadius: 1))
                }
            }
            // The ship is seen a little from the south, so its hull stands in front of the water on its far side. That foam starts farther out, or the wake looks one-sided.
            let h = f.heading * .pi / 180, aft = 3.5 * max(-cos(h), 0); func far(_ side: Double) -> Double { 4.5 * max(-side * sin(h), 0) }
            for i in 0..<7 where way > 0 {
                let k = Double(i) / 6, sway = 0.5 * sin(time * 1.3 + Double(i) * 2)
                foam(sway, 60 + aft + (8 + 52 * way) * k, 5 + 5 * k, 7 + 5 * way, 0.95 * way * (1 - k * 0.85))
            }
            for i in 0..<4 {
                let k = Double(i) / 3, pulse = 0.85 + 0.15 * sin(time * 2.1 + Double(i) * 1.9)
                for side in [-1.0, 1] {
                    foam(side * (11.5 + 2.5 * k + far(side)), 54 - 24 * k, 5.0 - 1.2 * k, 7, 0.95 * astern * (1 - 0.75 * k) * pulse)
                    if i < 2 { foam(side * (11 + 2 * k + far(side)), 56 - 7 * k, 5, 7, 0.9 * stir * (1 - astern) * (1 - 0.5 * k) * pulse) }
                }
                foam(0, 64 + aft + 7 * k, 5, 6, 0.75 * start * (1 - 0.8 * k) * pulse)
            }
        }
    }
}
