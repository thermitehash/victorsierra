import SwiftUI
import StationCore

extension Plot {
    /// Vessels passing by. Far out each is the plotter's symbol for another vessel, like every boat. Close in it is a model seen from
    /// above: a long hull for a freighter, a tug behind its barge, a sail, or the same gray boat as the other local ones.
    func passing(_ c: inout GraphicsContext, _ s: CGSize, _ p: Passing, _ symbols: Double, faces: Double? = nil) {
        let faces = faces ?? p.heading
        let q = view.point(p.position, s); guard CGRect(origin: .zero, size: s).insetBy(dx: -120, dy: -120).contains(q) else { return }
        if symbols > 0 { c.drawLayer { l in l.opacity = symbols; l.otherVessel(at: q, heading: faces, vector: SeaLook.vector(p.speedKnots, view.zoom)) } }
        guard symbols < 1 else { return }
        // Larger than life until the chart is close enough to show them at their own size.
        let long = max([.freighter: 88.0, .barge: 58, .charter: 24, .sail: 24][p.kind]!, p.length * view.scale), isLiner = p.id == -4, hullColor = isLiner ? Color(white: 0.93) : p.kind == .freighter ? Color(red: 0.36, green: 0.15, blue: 0.11) : p.kind == .barge ? Color(white: 0.2) : Color(white: 0.93)
        let wide = long * [.freighter: 0.108, .barge: 0.25, .charter: 0.34, .sail: 0.3][p.kind]!
        c.drawLayer { l in
            l.opacity = 1 - symbols; l.translateBy(x: q.x, y: q.y); l.rotate(by: .degrees(faces))
            func hull(_ w: CGFloat, _ top: CGFloat, _ bottom: CGFloat, bow: CGFloat) -> Path {
                Path { h in
                    h.move(to: CGPoint(x: 0, y: top)); h.addQuadCurve(to: CGPoint(x: w / 2, y: top + bow), control: CGPoint(x: w * 0.42, y: top + bow * 0.3)); h.addLine(to: CGPoint(x: w * 0.46, y: bottom))
                    h.addLine(to: CGPoint(x: -w * 0.46, y: bottom)); h.addLine(to: CGPoint(x: -w / 2, y: top + bow)); h.addQuadCurve(to: CGPoint(x: 0, y: top), control: CGPoint(x: -w * 0.42, y: top + bow * 0.3))
                }
            }
            let top = -long / 2, body = hull(wide, top, long / 2, bow: p.kind == .freighter ? wide * 0.9 : p.kind == .barge ? wide * 0.35 : long * 0.42)
            if p.speedKnots > 3 {
                let wake = Path { $0.move(to: CGPoint(x: -wide * 0.3, y: long / 2)); $0.addLine(to: CGPoint(x: wide * 0.3, y: long / 2)); $0.addLine(to: CGPoint(x: wide * 0.8, y: long * 0.5 + 26)); $0.addLine(to: CGPoint(x: -wide * 0.8, y: long * 0.5 + 26)); $0.closeSubpath() }
                l.fill(wake, with: .linearGradient(Gradient(colors: [.white.opacity(night ? 0.3 : 0.5), .clear]), startPoint: CGPoint(x: 0, y: long / 2), endPoint: CGPoint(x: 0, y: long / 2 + 26)))
            }
            l.drawLayer { d in d.addFilter(.blur(radius: 1.4)); d.fill(body.offsetBy(dx: 1, dy: 1), with: .color(.black.opacity(0.45))) }
            l.fill(body, with: .color(hullColor)); l.stroke(body, with: .color(.black.opacity(0.5)), lineWidth: 0.6)
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) { let b = Path(roundedRect: CGRect(x: x - w / 2, y: y, width: w, height: h), cornerRadius: min(w, h) * 0.18); l.fill(b, with: .color(color)); l.stroke(b, with: .color(.black.opacity(0.35)), lineWidth: 0.4) }
            switch p.kind {
            case .freighter where isLiner:
                // Decks nearly from bow to stern, two pools and the funnel.
                box(0, top + long * 0.14, wide * 0.84, long * 0.8, Color(white: 0.84)); box(0, top + long * 0.2, wide * 0.6, long * 0.12, Color(white: 0.97))
                for y in [0.4, 0.55] { box(0, top + long * y, wide * 0.4, long * 0.07, Color(red: 0.35, green: 0.62, blue: 0.72)) }
                box(0, top + long * 0.72, wide * 0.4, long * 0.08, Color(red: 0.16, green: 0.24, blue: 0.4))
            case .freighter:
                // Hatches along the deck, the unloading boom over them, and the house at the stern.
                for i in 0..<14 { box(0, top + long * (0.13 + 0.046 * Double(i)), wide * 0.72, long * 0.03, Color(red: 0.55, green: 0.33, blue: 0.27)) }
                box(0, top + long * 0.36, wide * 0.16, long * 0.44, Color(white: 0.75)); box(0, top + long * 0.82, wide * 0.8, long * 0.11, Color(white: 0.92))
            case .barge:
                box(0, top + long * 0.1, wide * 0.7, long * 0.5, Color(red: 0.42, green: 0.44, blue: 0.42)); box(0, top + long * 0.7, wide * 0.44, long * 0.28, Color(red: 0.62, green: 0.2, blue: 0.14)); box(0, top + long * 0.76, wide * 0.26, long * 0.1, Color(white: 0.92))
            case .charter:
                box(0, top + long * 0.36, wide * 0.66, long * 0.27, Color(red: 0.24, green: 0.33, blue: 0.4)); box(0, top + long * 0.68, wide * 0.7, long * 0.24, Color(red: 0.72, green: 0.68, blue: 0.6))
            case .sail:
                box(0, top + long * 0.62, wide * 0.5, long * 0.2, Color(red: 0.55, green: 0.4, blue: 0.26))
                let sail = Path { $0.move(to: CGPoint(x: 0, y: top + long * 0.3)); $0.addQuadCurve(to: CGPoint(x: long * 0.2, y: long * 0.42), control: CGPoint(x: long * 0.24, y: 0)); $0.closeSubpath() }
                l.fill(sail, with: .color(.white)); l.stroke(sail, with: .color(.black.opacity(0.45)), lineWidth: 0.5)
            }
            if night { l.blendMode = .multiply; l.fill(body, with: .color(Color(red: 0.45, green: 0.48, blue: 0.58))) }
        }
    }
}
