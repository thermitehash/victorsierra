import SwiftUI
import StationCore

extension Plot {
    /// The car ferry Wolverine. Close in it is a long dark hull seen from above, far bigger than the boats. Farther out it is the
    /// plotter's symbol for another vessel, and it changes at the same zoom as they do.
    func ferry(_ c: inout GraphicsContext, _ s: CGSize, _ f: Ferry, _ symbols: Double) {
        let q = view.point(f.position, s)
        if symbols > 0 { c.drawLayer { l in l.opacity = symbols; l.otherVessel(at: q, heading: f.heading, vector: SeaLook.vector(f.speedKnots, view.zoom)) } }
        guard symbols < 1 else { return }
        c.drawLayer { l in
            l.opacity = 1 - symbols
            l.translateBy(x: q.x, y: q.y); l.rotate(by: .degrees(f.heading))
            // 410 feet by 59. Drawn larger than life like the other pieces, in the same proportion. Smaller near a dock, where it
            // would cover the station, and its true size once the chart is close enough for that.
            let port = (Place.ferryDocks.map { $0.distance(to: f.position) }.min() ?? 0) * view.scale
            let long: CGFloat = max(34 + 44 * min(port / 160, 1), 125 * view.scale), wide: CGFloat = long * 59 / 410
            let hull = Path { p in
                p.move(to: CGPoint(x: 0, y: -long / 2))
                p.addQuadCurve(to: CGPoint(x: wide / 2, y: -long * 0.27), control: CGPoint(x: wide * 0.42, y: -long * 0.42))
                p.addLine(to: CGPoint(x: wide / 2, y: long * 0.45)); p.addQuadCurve(to: CGPoint(x: -wide / 2, y: long * 0.45), control: CGPoint(x: 0, y: long * 0.53))
                p.addLine(to: CGPoint(x: -wide / 2, y: -long * 0.27)); p.addQuadCurve(to: CGPoint(x: 0, y: -long / 2), control: CGPoint(x: -wide * 0.42, y: -long * 0.42))
            }
            if f.speedKnots > 0 {
                let wake = Path { $0.move(to: CGPoint(x: -wide * 0.3, y: long * 0.5)); $0.addLine(to: CGPoint(x: wide * 0.3, y: long * 0.5)); $0.addLine(to: CGPoint(x: wide, y: long * 1.1)); $0.addLine(to: CGPoint(x: -wide, y: long * 1.1)); $0.closeSubpath() }
                l.fill(wake, with: .linearGradient(Gradient(colors: [.white.opacity(night ? 0.3 : 0.55), .clear]), startPoint: CGPoint(x: 0, y: long * 0.5), endPoint: CGPoint(x: 0, y: long * 1.1)))
            }
            l.drawLayer { d in d.addFilter(.blur(radius: 1.6)); d.fill(hull.offsetBy(dx: 1, dy: 1), with: .color(.black.opacity(0.45))) }
            l.fill(hull, with: .color(Color(white: night ? 0.10 : 0.17)))
            let deck = Path(roundedRect: CGRect(x: -wide * 0.36, y: -long * 0.27, width: wide * 0.72, height: long * 0.68), cornerRadius: 2)
            l.fill(deck, with: .color(Color(white: night ? 0.45 : 0.90))); l.stroke(deck, with: .color(.black.opacity(0.35)), lineWidth: 0.5)
            // Pilothouse and stack
            l.fill(Path(roundedRect: CGRect(x: -wide * 0.42, y: -long * 0.24, width: wide * 0.84, height: long * 0.05), cornerRadius: 1), with: .color(Color(white: night ? 0.3 : 0.6)))
            l.fill(Path(ellipseIn: CGRect(x: -wide * 0.17, y: long * 0.04, width: wide * 0.34, height: long * 0.085)), with: .color(Color(white: 0.12)))
        }
    }
}
