import SwiftUI
import StationCore

/// The aircraft's searchlight on the water. Searching, it sweeps from side to side ahead of the nose, and over someone it holds still on their mark. The sweep follows
/// the clock alone, so it never points at anything the crew hasn't called in. `Game.look` says when it is on.
extension Plot {
    /// SOURCE for the beam: 4 to 20 degrees wide, about a kilometer of reach (Spectrolab SX-16 data sheet). How far ahead it points and how fast it sweeps are GUESSES.
    private static let ahead = 300.0, across = 35.0, sweep = 40.0, seconds = 7.0

    func searchlight(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game, _ time: Double?) {
        for a in g.shownAssets where a.kind == .helicopter {
            guard let look = g.look(of: a), look.light else { continue }
            let q = view.point(model.position(of: a), s), isOver = a.phase == .working
            let faces: Double = model.eased(GameModel.turner(a), a.heading)
            let swing: Double = isOver ? 0 : Self.sweep * sin((time ?? 0) * 2 * .pi / Self.seconds)
            let way: Double = (faces + swing) * .pi / 180
            // The aircraft is drawn larger than life, so the light keeps clear of its nose until the chart is close enough for the true distance.
            let far: CGFloat = isOver ? 0 : max(46, CGFloat(Self.ahead * view.scale)), wide: CGFloat = isOver ? 27 : max(13, CGFloat(Self.across * view.scale))
            // Someone in the water or in a raft is where the crew called them in. A boat or a floe is right below.
            let called: CGPoint? = isOver && [.person, .raft].contains(g.heatSubject) ? g.contacts.last { $0.isPaddler && $0.position.distance(to: a.position) < 0.5 * Unit.nm }.map { view.point($0.position, s) } : nil
            let spot = called ?? CGPoint(x: q.x + far * CGFloat(sin(way)), y: q.y - far * CGFloat(cos(way)))
            let strength: Double = look.fogged ? 0.45 : 1
            c.drawLayer { l in
                l.blendMode = night ? .plusLighter : .normal
                if !isOver || called != nil { beam(&l, from: q, to: spot, wide: wide, strength) }
                pool(&l, spot, wide * (look.fogged ? 1.7 : 1), strength)
            }
        }
    }
    private static let light = Color(red: 1, green: 0.95, blue: 0.76)
    /// The lit water: bright in the middle with a soft edge.
    private func pool(_ c: inout GraphicsContext, _ q: CGPoint, _ r: CGFloat, _ strength: Double) {
        let top: Double = (night ? 0.62 : 0.8) * strength
        let stops: [Gradient.Stop] = [Gradient.Stop(color: Self.light.opacity(top), location: 0), Gradient.Stop(color: Self.light.opacity(top * 0.75), location: 0.55), Gradient.Stop(color: Self.light.opacity(0), location: 1)]
        c.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .radialGradient(Gradient(stops: stops), center: q, startRadius: 0, endRadius: r))
    }
    /// The beam in the air between, much fainter than what it lights.
    private func beam(_ c: inout GraphicsContext, from a: CGPoint, to b: CGPoint, wide: CGFloat, _ strength: Double) {
        let dx: CGFloat = b.x - a.x, dy: CGFloat = b.y - a.y, long: CGFloat = max((dx * dx + dy * dy).squareRoot(), 1)
        let side = CGPoint(x: -dy / long, y: dx / long), half: CGFloat = wide * 0.8
        var cone = Path()
        cone.move(to: CGPoint(x: a.x + side.x * 1.5, y: a.y + side.y * 1.5)); cone.addLine(to: CGPoint(x: b.x + side.x * half, y: b.y + side.y * half))
        cone.addLine(to: CGPoint(x: b.x - side.x * half, y: b.y - side.y * half)); cone.addLine(to: CGPoint(x: a.x - side.x * 1.5, y: a.y - side.y * 1.5)); cone.closeSubpath()
        let near: Double = (night ? 0.34 : 0.5) * strength
        c.fill(cone, with: .linearGradient(Gradient(colors: [Self.light.opacity(near), Self.light.opacity(near * 0.35)]), startPoint: a, endPoint: b))
    }
}
