import SwiftUI
import StationCore

/// The lettering and marks printed on the chart. They stay one size at every zoom, while the shoreline and depth lines grow.
/// More depths fill in as there is room for them. `tools/chart/make_chart.py` chooses where they go.
/// Latitude and longitude run along the edge of the window, and no depth is printed under them.
struct Print: View {
    let view: Viewport, size: CGSize, full: CGSize, compass: Bool

    var body: some View {
        Canvas { c, _ in
            let corner = view.point(SeaChart.ludington.corner, size), window = CGRect(origin: .zero, size: full).insetBy(dx: -20, dy: -20)
            func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: corner.x + x * view.zoom, y: corner.y + y * view.zoom) }
            func number(_ t: String, _ size: CGFloat) -> GraphicsContext.ResolvedText { c.resolve(Text(t).font(.printed(size)).foregroundColor(Ink.print)) }

            var kept: [CGRect] = []
            func edge(_ t: String, _ size: CGFloat, _ q: CGPoint, _ a: UnitPoint) {
                let r = number(t, size), m = r.measure(in: full), b = CGRect(x: q.x - a.x * m.width, y: q.y - a.y * m.height, width: m.width, height: m.height)
                guard !kept.contains(where: { $0.intersects(b) }) else { return }
                kept.append(b.insetBy(dx: -8, dy: -5)); c.draw(r, at: q, anchor: a)
            }
            let rose = CGRect(x: 14, y: size.height - 110, width: 96, height: 96)
            if compass { kept.append(rose.insetBy(dx: -6, dy: -4)) }
            // The bottom corner of the phone is round, so the note moves in when the radio is away.
            edge("Game chart. Not for navigation.", 9.5, CGPoint(x: size.width - (size.width < full.width ? 10 : 36), y: size.height - 6), .bottomTrailing)
            let every = view.zoom < 0.03 ? 300 : view.zoom < 0.12 ? 60 : view.zoom < 0.2 ? 30 : view.zoom < 0.35 ? 10 : 5
            for l in Self.latitudes where l.minute % every == 0 { let y = view.point(l.at, size).y; if y > 20, y < size.height - 24 { edge(l.text, 9, CGPoint(x: 8, y: y - 2), .bottomLeading) } }
            for l in Self.longitudes where l.minute % every == 0 { let x = view.point(l.at, size).x; if x > 40, x < size.width - 40 { edge(l.text, 9, CGPoint(x: x + 3, y: size.height - 6), .bottomLeading) } }

            // A few dozen different numbers are on screen at once, so each is prepared once.
            var fathoms: [Int: (text: GraphicsContext.ResolvedText, width: CGFloat)] = [:], feet = fathoms
            for d in Sounding.all {
                if d.zoom > view.zoom { break }        // they are listed in the order they appear
                let q = at(d.x, d.y); guard window.contains(q), !kept.contains(where: { $0.contains(q) }) else { continue }
                let a = fathoms[d.fathoms] ?? { let t = number("\(d.fathoms)", 10); return (t, t.measure(in: size).width) }(); fathoms[d.fathoms] = a
                guard d.feet > 0 else { c.draw(a.text, at: q); continue }
                let b = feet[d.feet] ?? { let t = number("\(d.feet)", 6.5); return (t, t.measure(in: size).width) }(); feet[d.feet] = b
                let left = q.x - (a.width + b.width) / 2
                c.draw(a.text, at: CGPoint(x: left, y: q.y), anchor: .leading); c.draw(b.text, at: CGPoint(x: left + a.width, y: q.y + 3), anchor: .leading)
            }
            for n in Art.names where n.zoom <= view.zoom { let q = at(n.at.x, n.at.y); if window.insetBy(dx: -130, dy: -30).contains(q) { c.draw(n.image, in: CGRect(origin: CGPoint(x: q.x - n.anchor.x, y: q.y - n.anchor.y), size: n.size)) } }
            if view.zoom > 0.15 { for l in Place.lights { light(c, view.point(l, size)) } }
            // The compass comes out only while there are directions to read.
            if compass { c.draw(Art.rose, in: rose) }
        }.allowsHitTesting(false)
    }
    /// The magenta flare that marks a light.
    private func light(_ c: GraphicsContext, _ q: CGPoint) {
        c.fill(Path { p in
            p.move(to: q); p.addLine(to: CGPoint(x: q.x - 13, y: q.y + 9)); p.addQuadCurve(to: CGPoint(x: q.x - 17, y: q.y + 2), control: CGPoint(x: q.x - 19, y: q.y + 8)); p.closeSubpath()
        }, with: .color(Color(red: 0.64, green: 0.14, blue: 0.42).opacity(0.85)))
        c.fill(Path(ellipseIn: CGRect(x: q.x - 2, y: q.y - 2, width: 4, height: 4)), with: .color(Ink.print))
    }
    /// Where the lines of latitude and longitude cross the window.
    static func rows(_ v: Viewport, _ s: CGSize) -> [Double] { latitudes.map { v.point($0.at, s).y }.filter { $0 > -50 && $0 < s.height + 50 } }
    static func columns(_ v: Viewport, _ s: CGSize) -> [Double] { longitudes.map { v.point($0.at, s).x }.filter { $0 > -50 && $0 < s.width + 400 } }
    private struct Mark { let at: Vec, text: String, minute: Int }
    private static func name(_ minutes: Int) -> String { "\(minutes / 60)° \(String(format: "%02d", minutes % 60))′" }
    private static let latitudes: [Mark] = stride(from: 38 * 60, through: 51 * 60, by: 5).map { (m: Int) -> Mark in
        Mark(at: SeaChart.ludington.position(latitude: Double(m) / 60, longitude: -86.5), text: name(m), minute: m)
    }
    private static let longitudes: [Mark] = stride(from: 70 * 60, through: 103 * 60, by: 5).map { (m: Int) -> Mark in
        Mark(at: SeaChart.ludington.position(latitude: 44, longitude: -Double(m) / 60), text: name(m), minute: m)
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
