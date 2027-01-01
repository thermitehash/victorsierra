import SwiftUI
import StationCore

/// The aircraft's searchlight. On the night chart it lights up what it falls on: the water, the shore, boats, buoys and marks show in their daytime colors inside
/// the light, and everything around it stays dark (Heather: "Night sun can light up dark scenes at night"). Searching, it sweeps from side to side ahead of the
/// nose, and over someone it holds still on their mark. The sweep follows the clock alone, and the light shows only what the chart already has on it, so it never
/// gives away anything the crew hasn't called in. `Game.look` says when it is on.
///
/// Nothing that is drawn needs to know about the light. Whatever draws itself by `Plot.night` gets lit.
extension Plot {
    /// SOURCE for the beam: 4 to 20 degrees wide, about a kilometer of reach (Spectrolab SX-16 data sheet). How far ahead it points and how fast it sweeps are GUESSES.
    /// Like the aircraft, the lit water is drawn larger than life until the chart is very close.
    private static let ahead = 300.0, across = 35.0, sweep = 40.0, seconds = 7.0
    private static let warm = Color(red: 1, green: 0.95, blue: 0.76)
    struct Ray { let from: CGPoint, spot: CGPoint, wide: CGFloat, strength: Double, hasBeam: Bool }

    static func isLit(_ g: Game?) -> Bool { g.map { g in g.shownAssets.contains { g.look(of: $0)?.light == true } } ?? false }

    private func rays(_ s: CGSize) -> [Ray] {
        guard let g = model.game else { return [] }
        let time: Double = still ? 0 : model.waterTime
        return g.shownAssets.compactMap { a -> Ray? in
            guard a.kind == .helicopter, let look = g.look(of: a), look.light else { return nil }
            let q = view.point(model.position(of: a), s), isOver = a.phase == .working
            let faces: Double = model.eased(GameModel.turner(a), a.heading)
            let swing: Double = isOver ? 0 : Self.sweep * sin(time * 2 * .pi / Self.seconds)
            let way: Double = (faces + swing) * .pi / 180
            // Someone in the water or in a raft is where the crew called them in. A boat or a floe is right below.
            let called: CGPoint? = isOver && [.person, .raft].contains(g.heatSubject) ? g.contacts.last { $0.isPaddler && $0.position.distance(to: a.position) < 0.5 * Unit.nm }.map { view.point($0.position, s) } : nil
            let far: CGFloat = isOver ? 0 : max(62, CGFloat(Self.ahead * view.scale)), fog: CGFloat = look.fogged ? 1.4 : 1
            let wide: CGFloat = max(isOver ? 40 : 30, CGFloat(Self.across * view.scale)) * fog
            let spot = called ?? CGPoint(x: q.x + far * CGFloat(sin(way)), y: q.y - far * CGFloat(cos(way)))
            return Ray(from: q, spot: spot, wide: wide, strength: look.fogged ? 0.5 : 1, hasBeam: !isOver || called != nil)
        }
    }

    /// Where the light falls, as how solid it is: all of the dark goes in the middle, and less and less toward the edge.
    func lit(_ c: inout GraphicsContext, _ s: CGSize) { _ = model.pulse; for r in rays(s) { fall(&c, r, .white, beam: 0.45, pool: 1) } }

    /// On the night chart, the pieces in the light are drawn again by day. By day the chart isn't dark, so there the light is only a pale shape.
    func searchlight(_ c: inout GraphicsContext, _ s: CGSize) {
        let all = rays(s); guard !all.isEmpty else { return }
        if night {
            c.drawLayer { l in
                l.clipToLayer { m in lit(&m, s) }
                Plot(model: model, view: view, night: false, still: still, isInLight: true).drawPieces(&l, s)
            }
        }
        // The air and the spray glow a little too.
        c.drawLayer { l in
            l.blendMode = night ? .plusLighter : .normal
            for r in all { fall(&l, r, Self.warm, beam: night ? 0.2 : 0.4, pool: night ? 0.04 : 0.5) }
        }
    }
    private func fall(_ c: inout GraphicsContext, _ r: Ray, _ color: Color, beam: Double, pool: Double) {
        if r.hasBeam {
            let dx: CGFloat = r.spot.x - r.from.x, dy: CGFloat = r.spot.y - r.from.y, long: CGFloat = max((dx * dx + dy * dy).squareRoot(), 1)
            let side = CGPoint(x: -dy / long, y: dx / long), half: CGFloat = r.wide * 0.6
            var cone = Path()
            cone.move(to: CGPoint(x: r.from.x + side.x * 1.5, y: r.from.y + side.y * 1.5)); cone.addLine(to: CGPoint(x: r.spot.x + side.x * half, y: r.spot.y + side.y * half))
            cone.addLine(to: CGPoint(x: r.spot.x - side.x * half, y: r.spot.y - side.y * half)); cone.addLine(to: CGPoint(x: r.from.x - side.x * 1.5, y: r.from.y - side.y * 1.5)); cone.closeSubpath()
            let near: Double = beam * r.strength
            c.fill(cone, with: .linearGradient(Gradient(colors: [color.opacity(near), color.opacity(0)]), startPoint: r.from, endPoint: r.spot))
        }
        let top: Double = pool * r.strength, q = r.spot, w = r.wide
        let stops: [Gradient.Stop] = [Gradient.Stop(color: color.opacity(top), location: 0), Gradient.Stop(color: color.opacity(top * 0.92), location: 0.6), Gradient.Stop(color: color.opacity(0), location: 1)]
        c.fill(Path(ellipseIn: CGRect(x: q.x - w, y: q.y - w, width: 2 * w, height: 2 * w)), with: .radialGradient(Gradient(stops: stops), center: q, startRadius: 0, endRadius: w))
    }
}
