import SwiftUI
import StationCore

/// What the aircraft's heat camera shows, warm things white. It is drawn from the case's weather, and shows water alone until the crew has reported someone.
struct HeatPicture: View {
    let subject: HeatSubject?, look: AirLook, seasFeet: Double, time: Double
    var body: some View {
        Canvas { c, s in
            // Fog evens out the warmth it lets through, so everything turns the same gray.
            let clear: Double = look.fogged ? 0.3 : 1
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(white: look.fogged ? 0.36 : 0.2)))
            waves(&c, s, clear)
            if let subject { c.drawLayer { l in l.opacity = look.fogged ? 0.6 : 1; warm(&l, s, subject) } }
            marks(&c, s)
        }
        .overlay(alignment: .bottomLeading) { Text("HEAT").font(.radio(9.5, bold: true)).foregroundStyle(Color(white: 0.95)).padding(.leading, 4).padding(.bottom, 1) }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .accessibilityElement().accessibilityLabel(subject == nil ? "Heat camera: only water" : "Heat camera: something warm in the middle").accessibilityIdentifier("heat-picture")
    }
    private func waves(_ c: inout GraphicsContext, _ s: CGSize, _ clear: Double) {
        let tall: Double = 0.8 + min(seasFeet, 8) * 0.35
        for row in 0..<13 {
            let y0: Double = Double(row) * Double(s.height) / 12, tone: Double = 0.30 + 0.07 * sin(Double(row) * 2.4)
            var line = Path()
            for k in 0...26 {
                let x: Double = Double(k) * Double(s.width) / 26
                let y: Double = y0 + tall * sin(x * 0.16 + Double(row) * 1.9 + time * 0.9) + tall * 0.6 * sin(x * 0.37 - Double(row) + time * 1.3)
                if k == 0 { line.move(to: CGPoint(x: x, y: y)) } else { line.addLine(to: CGPoint(x: x, y: y)) }
            }
            c.stroke(line, with: .color(Color(white: tone).opacity(0.75 * clear)), lineWidth: 2.2)
        }
    }
    private func warm(_ c: inout GraphicsContext, _ s: CGSize, _ k: HeatSubject) {
        let bob: Double = sin(time * 1.1) * 1.2, m = CGPoint(x: s.width / 2, y: s.height / 2 + bob)
        func blob(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ white: Double) {
            let r = CGRect(x: m.x + x - w / 2, y: m.y + y - h / 2, width: w, height: h)
            c.fill(Path(ellipseIn: r.insetBy(dx: -1.5, dy: -1.5)), with: .color(Color(white: white).opacity(0.35))); c.fill(Path(ellipseIn: r), with: .color(Color(white: white)))
        }
        switch k {
        // Little more than a head. What is under the water doesn't show.
        case .person: blob(0, 0, 4.5, 4.5, 0.97); blob(-3.5, 2.5, 4, 2, 0.5); blob(3.5, 2.5, 4, 2, 0.5)
        case .raft: blob(0, 0, 27, 20, 0.45); blob(-5, -2, 5, 5, 0.97); blob(4, 3, 5, 5, 0.97)
        case .boat: blob(0, 0, 44, 15, 0.5); blob(-3, 0, 5, 5, 0.97); blob(6, -2, 5, 5, 0.97)
        // Ice is colder than the water around it.
        case .ice: blob(0, 0, 58, 32, 0.1); blob(-9, -3, 4, 7, 0.97); blob(1, 3, 4, 7, 0.97); blob(10, -1, 4, 7, 0.97)
        }
    }
    /// The four corners of the camera's aiming mark.
    private func marks(_ c: inout GraphicsContext, _ s: CGSize) {
        let m = CGPoint(x: s.width / 2, y: s.height / 2), w: CGFloat = s.width * 0.17, h: CGFloat = s.height * 0.17, l: CGFloat = 5
        var p = Path()
        for (x, y) in [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)] as [(CGFloat, CGFloat)] {
            let q = CGPoint(x: m.x + x * w, y: m.y + y * h)
            p.move(to: CGPoint(x: q.x - x * l, y: q.y)); p.addLine(to: q); p.addLine(to: CGPoint(x: q.x, y: q.y - y * l))
        }
        c.stroke(p, with: .color(Color(white: 0.95).opacity(0.8)), lineWidth: 1)
    }
}
