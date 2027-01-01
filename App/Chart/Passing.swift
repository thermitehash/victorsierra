import SwiftUI
import StationCore

extension Plot {
    /// Vessels passing by. Far out each is the plotter's symbol for another vessel, like every boat. Close in it is its own model seen from above, see `Fleet`.
    func passing(_ c: inout GraphicsContext, _ s: CGSize, _ p: Passing, _ symbols: Double, faces: Double? = nil) {
        let faces = faces ?? p.heading
        let q = view.point(p.position, s); guard CGRect(origin: .zero, size: s).insetBy(dx: -120, dy: -120).contains(q) else { return }
        if symbols > 0 { c.drawLayer { l in l.opacity = symbols; l.otherVessel(at: q, heading: faces, vector: SeaLook.vector(p.speedKnots, view.zoom)) } }
        guard symbols < 1 else { return }
        // Larger than life until the chart is close enough to show them at their own size.
        let look = Fleet.look(p), least = switch p.kind { case .freighter: 88.0; case .barge: 58.0; case .charter, .sail: Fleet.long(look) }
        vessel(&c, q, look, long: max(least, p.length * view.scale), faces: faces, knots: p.speedKnots, opacity: 1 - symbols)
    }
    /// A ship under way: its wake, a soft dark edge on the water, and the ship.
    func vessel(_ c: inout GraphicsContext, _ q: CGPoint, _ look: Fleet.Look, long: Double, faces: Double, knots: Double, opacity: Double) {
        let m = Fleet.book.models[look.model], wide = long * (m.map { $0.beam / $0.length } ?? 0.2), run = min(max(26, long * 0.5), 60)
        c.drawLayer { l in
            l.opacity = opacity
            if knots > 3 {
                l.drawLayer { w in
                    w.translateBy(x: q.x, y: q.y); w.rotate(by: .degrees(faces))
                    let wake = Path { $0.move(to: CGPoint(x: -wide * 0.3, y: long * 0.48)); $0.addLine(to: CGPoint(x: wide * 0.3, y: long * 0.48)); $0.addLine(to: CGPoint(x: wide * 0.8, y: long * 0.5 + run)); $0.addLine(to: CGPoint(x: -wide * 0.8, y: long * 0.5 + run)); $0.closeSubpath() }
                    w.fill(wake, with: .linearGradient(Gradient(colors: [.white.opacity(night ? 0.3 : 0.5), .clear]), startPoint: CGPoint(x: 0, y: long * 0.48), endPoint: CGPoint(x: 0, y: long * 0.5 + run)))
                }
            }
            if long > 70 { Self.hullShadow(&l, q, long, wide, faces) } else { l.drawLayer { d in d.opacity = 0.5; d.addFilter(.blur(radius: 1.4)); d.addFilter(.colorMultiply(.black)); Fleet.draw(&d, look, at: CGPoint(x: q.x + 1, y: q.y + 1), long: long, heading: faces, night: night) } }
            Fleet.draw(&l, look, at: q, long: long, heading: faces, night: night)
        }
    }
}
