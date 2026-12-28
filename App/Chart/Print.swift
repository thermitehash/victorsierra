import SwiftUI
import StationCore

/// The lettering and marks printed on the chart. They stay one size at every zoom, while the shoreline and depth lines grow.
/// More depths fill in as there is room for them. `tools/chart/make_chart.py` chooses where they go.
struct Print: View, Animatable {
    var view: Viewport
    let size: CGSize

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(view.center.x, AnimatablePair(view.center.y, view.zoom)) }
        set { view.center = Vec(newValue.first, newValue.second.first); view.zoom = newValue.second.second }
    }
    var body: some View {
        Canvas { c, s in
            let corner = view.point(Vec(0, SeaChart.ludington.height), s), window = CGRect(origin: .zero, size: s).insetBy(dx: -20, dy: -20)
            func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: corner.x + x * view.zoom, y: corner.y + y * view.zoom) }
            func number(_ t: String, _ size: CGFloat) -> GraphicsContext.ResolvedText { c.resolve(Text(t).font(.printed(size)).foregroundColor(Ink.print)) }

            // A few dozen different numbers are on screen at once, so each is prepared once.
            var fathoms: [Int: (text: GraphicsContext.ResolvedText, width: CGFloat)] = [:], feet = fathoms
            for d in Sounding.all where d.zoom <= view.zoom {
                let q = at(d.x, d.y); guard window.contains(q) else { continue }
                let a = fathoms[d.fathoms] ?? { let t = number("\(d.fathoms)", 10); return (t, t.measure(in: s).width) }(); fathoms[d.fathoms] = a
                guard d.feet > 0 else { c.draw(a.text, at: q); continue }
                let b = feet[d.feet] ?? { let t = number("\(d.feet)", 6.5); return (t, t.measure(in: s).width) }(); feet[d.feet] = b
                let left = q.x - (a.width + b.width) / 2
                c.draw(a.text, at: CGPoint(x: left, y: q.y), anchor: .leading); c.draw(b.text, at: CGPoint(x: left + a.width, y: q.y + 3), anchor: .leading)
            }
            for l in Self.latitudes { let q = view.point(l.at, s); c.draw(number(l.text, 9), at: CGPoint(x: q.x + 6, y: q.y - 2), anchor: .bottomLeading) }
            for l in Self.longitudes { let q = view.point(l.at, s); c.draw(number(l.text, 9), at: CGPoint(x: q.x + 3, y: q.y - 4), anchor: .bottomLeading) }
            let end = at(Art.printed.width, Art.printed.height); c.draw(number("Game chart. Not for navigation.", 9.5), at: CGPoint(x: end.x - 10, y: end.y - 20), anchor: .bottomTrailing)
            let r = at(470, 560); c.draw(Art.rose, in: CGRect(x: r.x - 48, y: r.y - 48, width: 96, height: 96))
            for n in Art.names { let q = at(n.at.x, n.at.y); c.draw(n.image, in: CGRect(origin: CGPoint(x: q.x - n.anchor.x, y: q.y - n.anchor.y), size: n.size)) }
            for l in [Place.bigSablePoint, Place.breakwaterLight] { light(c, view.point(l, s)) }
        }.allowsHitTesting(false)
    }
    /// The magenta flare that marks a light.
    private func light(_ c: GraphicsContext, _ q: CGPoint) {
        c.fill(Path { p in
            p.move(to: q); p.addLine(to: CGPoint(x: q.x - 13, y: q.y + 9)); p.addQuadCurve(to: CGPoint(x: q.x - 17, y: q.y + 2), control: CGPoint(x: q.x - 19, y: q.y + 8)); p.closeSubpath()
        }, with: .color(Color(red: 0.64, green: 0.14, blue: 0.42).opacity(0.85)))
        c.fill(Path(ellipseIn: CGRect(x: q.x - 2, y: q.y - 2, width: 4, height: 4)), with: .color(Ink.print))
    }
    private static let latitudes = [(43, 50), (43, 55), (44, 0), (44, 5), (44, 10)].compactMap { d, m in
        mark(SeaChart.ludington.position(latitude: Double(d) + Double(m) / 60, longitude: -86.5), "\(d)° \(String(format: "%02d", m))′") { Vec(0, $0.y) }
    }
    private static let longitudes = stride(from: 20, to: 60, by: 5).compactMap { m in
        mark(SeaChart.ludington.position(latitude: 44, longitude: -(86 + Double(m) / 60)), "86° \(m)′") { Vec($0.x, 0) }
    }
    private static func mark(_ p: Vec, _ t: String, _ edge: (Vec) -> Vec) -> (at: Vec, text: String)? {
        (0...SeaChart.ludington.width).contains(p.x) && (0...SeaChart.ludington.height).contains(p.y) ? (edge(p), t) : nil
    }
}

/// One printed depth, in chart points, and the zoom from which there is room for it.
struct Sounding {
    let x: Double, y: Double, fathoms: Int, feet: Int, zoom: Double
    static let all: [Sounding] = {
        guard let u = Bundle.main.url(forResource: "soundings", withExtension: "json"), let d = try? Data(contentsOf: u), let rows = try? JSONDecoder().decode([[Double]].self, from: d) else { assertionFailure("Missing soundings"); return [] }
        return rows.map { Sounding(x: $0[0], y: $0[1], fathoms: Int($0[2]), feet: Int($0[3]), zoom: $0[4]) }
    }()
}
