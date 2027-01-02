import SwiftUI
import StationCore

/// The lettering and marks printed on the chart (`ChartMark`). They stay one size at every zoom, while the shoreline and depth lines grow.
/// More depths fill in as there is room for them. `tools/chart/make_chart.py` chooses where they go.
/// Latitude and longitude run along the edge of the window, and no depth is printed under them.
struct Print: View {
    let view: Viewport, size: CGSize, full: CGSize, compass: Bool
    /// The wind takes the place of the depths while the weather is on the chart.
    var wind: Winds?
    /// The month times 100 plus the day of the case, because buoys go in for the winter. 0 when no case is open.
    var day = 0
    /// Room for the plan's keys, which lie along the bottom while the radio is away.
    var foot: CGFloat = 0

    var body: some View {
        Canvas { c, _ in
            let corner = view.point(SeaChart.now.corner, size), window = CGRect(origin: .zero, size: full).insetBy(dx: -20, dy: -20)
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
            edge("Game chart. Not for navigation.", 9.5, CGPoint(x: size.width - (size.width < full.width ? 10 : 36), y: size.height - 6 - foot), .bottomTrailing)
            let every = view.zoom < 0.03 ? 300 : view.zoom < 0.12 ? 60 : view.zoom < 0.2 ? 30 : view.zoom < 0.35 ? 10 : 5
            for l in Self.latitudes where l.minute % every == 0 { let y = view.point(l.at, size).y; if y > 20, y < size.height - 24 { edge(l.text, 9, CGPoint(x: 8, y: y - 2), .bottomLeading) } }
            for l in Self.longitudes where l.minute % every == 0 { let x = view.point(l.at, size).x; if x > 40, x < size.width - 40 { edge(l.text, 9, CGPoint(x: x + 3, y: size.height - 6), .bottomLeading) } }

            // A light's lettering is small and full of numbers itself, so no depth is printed through it or under its tower.
            for n in Art.names where n.mark.kind == .light && n.zoom <= view.zoom {
                let q = at(n.at.x, n.at.y), b = CGRect(x: q.x - n.anchor.x, y: q.y - n.anchor.y, width: n.size.width, height: n.size.height)
                if window.intersects(b) { kept.append(b.insetBy(dx: -4, dy: -4)); if n.mark.isAway != true { kept.append(CGRect(x: q.x - 15, y: q.y - 24, width: 30, height: 32)) } }
            }
            let names = Art.names.filter { $0.zoom <= view.zoom }.map { n in let q = at(n.at.x, n.at.y); return CGRect(x: q.x - n.anchor.x, y: q.y - n.anchor.y, width: n.size.width, height: n.size.height) }
            kept += buoys(c, window, clear: names, kept)
            // A few dozen different numbers are on screen at once, so each is prepared once.
            var fathoms: [Int: (text: GraphicsContext.ResolvedText, width: CGFloat)] = [:], feet = fathoms
            if let wind {
                // The names were there first.
                wind.draw(c, view, size, window, clear: kept + names)
            }
            for d in Sounding.all where wind == nil {
                if d.zoom > view.zoom { break }        // they are listed in the order they appear
                let q = at(d.x, d.y); guard window.contains(q), !kept.contains(where: { $0.contains(q) }) else { continue }
                let a = fathoms[d.fathoms] ?? { let t = number("\(d.fathoms)", 10); return (t, t.measure(in: size).width) }(); fathoms[d.fathoms] = a
                guard d.feet > 0 else { c.draw(a.text, at: q); continue }
                let b = feet[d.feet] ?? { let t = number("\(d.feet)", 6.5); return (t, t.measure(in: size).width) }(); feet[d.feet] = b
                let left = q.x - (a.width + b.width) / 2
                c.draw(a.text, at: CGPoint(x: left, y: q.y), anchor: .leading); c.draw(b.text, at: CGPoint(x: left + a.width, y: q.y + 3), anchor: .leading)
            }
            for n in Art.names where n.zoom <= view.zoom { let q = at(n.at.x, n.at.y); if window.insetBy(dx: -130, dy: -30).contains(q) { c.draw(n.image, in: CGRect(origin: CGPoint(x: q.x - n.anchor.x, y: q.y - n.anchor.y), size: n.size)) } }
            // Close in, the towers themselves stand there (`Lights.swift`). A dark one never had a flare.
            if view.zoom > 0.15 {
                c.drawLayer { k in k.opacity = SeaLook.landmarks(view.zoom); if k.opacity > 0 { for l in Art.ground.lights where l.mark.lamp != nil && l.mark.isAway != true && (!l.mark.isSmall || view.zoom > Self.smallLights) { light(k, view.point(l.at, size)) } } }
                for l in Art.ground.lights where l.mark.isAway == true { light(c, view.point(l.at, size)) }
            }
            // The compass comes out only while there are directions to read.
            if compass { c.draw(Art.rose, in: rose) }
        }.allowsHitTesting(false)
    }
    /// The zoom from which the small lights of a harbor have flares. Farther out, they would lie on top of each other.
    private static let smallLights = 1.0
    /// The magenta flare that marks a light.
    private func light(_ c: GraphicsContext, _ q: CGPoint) {
        c.fill(Path { p in
            p.move(to: q); p.addLine(to: CGPoint(x: q.x - 13, y: q.y + 9)); p.addQuadCurve(to: CGPoint(x: q.x - 17, y: q.y + 2), control: CGPoint(x: q.x - 19, y: q.y + 8)); p.closeSubpath()
        }, with: .color(Color(red: 0.64, green: 0.14, blue: 0.42).opacity(0.85)))
        c.fill(Path(ellipseIn: CGRect(x: q.x - 2, y: q.y - 2, width: 4, height: 4)), with: .color(Ink.print))
    }
    /// Where the lines of latitude and longitude cross the window.
    @MainActor static func rows(_ v: Viewport, _ s: CGSize) -> [Double] { latitudes.map { v.point($0.at, s).y }.filter { $0 > -50 && $0 < s.height + 50 } }
    @MainActor static func columns(_ v: Viewport, _ s: CGSize) -> [Double] { longitudes.map { v.point($0.at, s).x }.filter { $0 > -50 && $0 < s.width + 400 } }
    private struct Mark { let at: Vec, text: String, minute: Int }
    /// Without a sign, as on a paper chart: the numbers grow to the south at Auckland, and to the east.
    private static func name(_ minutes: Int) -> String { "\(abs(minutes) / 60)° \(String(format: "%02d", abs(minutes) % 60))′" }
    /// Every five minutes across the chart, and at Ludington across the wide one under it too. They are worked out once for each coast.
    private struct Lines { let coast: Coast.ID, latitudes: [Mark], longitudes: [Mark] }
    @MainActor private static var lines = make()
    @MainActor private static var latitudes: [Mark] { if lines.coast != Coast.now.id { lines = make() }; return lines.latitudes }
    @MainActor private static var longitudes: [Mark] { if lines.coast != Coast.now.id { lines = make() }; return lines.longitudes }
    private static func make() -> Lines {
        let c = SeaChart.now, isWide = Coast.now.id == .ludington, a = c.coordinate(c.corner), b = c.coordinate(c.corner + Vec(c.width, -c.height))
        return Lines(coast: Coast.now.id,
                     latitudes: five(isWide ? 38 : b.latitude, isWide ? 51 : a.latitude).map { Mark(at: c.position(latitude: Double($0) / 60, longitude: a.longitude), text: name($0), minute: $0) },
                     longitudes: five(isWide ? 70 : -b.longitude, isWide ? 103 : -a.longitude).map { Mark(at: c.position(latitude: a.latitude, longitude: -Double($0) / 60), text: name($0), minute: $0) })
    }
    private static func five(_ from: Double, _ to: Double) -> [Int] { Array(stride(from: Int((from * 12).rounded(.up)) * 5, through: Int((to * 12).rounded(.down)) * 5, by: 5)) }
}

/// One printed depth, in chart points, and the zoom from which there is room for it.
struct Sounding {
    let x: Double, y: Double, fathoms: Int, feet: Int, zoom: Double
    @MainActor static var all: [Sounding] { Art.ground.soundings }
}
