import SwiftUI
import StationCore

/// The Great Lakes around the printed chart: only shorelines and a few names, for looking as far as the aircraft's base and its range.
/// It lies under the printed chart and takes over from it far out. `tools/chart/make_wide.py` draws the outlines.
struct WideChart: View, Equatable {
    let view: Viewport, size: CGSize, full: CGSize
    /// How far the chart can be slid, in chart points.
    static let edge = CGRect(x: -27_000, y: -18_700, width: 66_800, height: 37_700)
    /// 1 where the printed chart shows, 0 far out, where its fine lines would be a smudge.
    static func printed(_ zoom: Double) -> Double { Coast.now.id != .ludington ? 1 : SeaLook.smooth(0.1, 0.18, zoom) }

    private static let land: Path = {
        struct File: Decodable { let land: [[Double]] }
        guard let u = Bundle.main.url(forResource: "wide", withExtension: "json"), let d = try? Data(contentsOf: u), let f = try? JSONDecoder().decode(File.self, from: d) else { assertionFailure("Missing wide.json"); return Path() }
        return Path { p in for r in f.land where r.count > 5 {
            p.move(to: CGPoint(x: r[0], y: r[1])); for i in stride(from: 2, to: r.count - 1, by: 2) { p.addLine(to: CGPoint(x: r[i], y: r[i + 1])) }
            p.closeSubpath()
        } }
    }()
    /// Whether a place, in chart points, is on a lake. The printed chart knows its own water better.
    static func isLake(_ q: CGPoint) -> Bool { land.boundingRect.contains(q) && !land.contains(q, eoFill: true) }
    static var isThere: Bool { !land.isEmpty }
    /// From where to where each name shows, by zoom.
    private static let names: [(text: String, x: Double, y: Double, from: Double, to: Double, isWater: Bool)] = [
        ("Lake Michigan", 1500, 3800, 0.012, 0.2, true), ("Lake Huron", 11308, -437, 0.012, 0.3, true), ("Lake Superior", 210, -9167, 0.012, 0.3, true), ("Lake Erie", 13879, 6838, 0.012, 0.3, true), ("Lake Ontario", 20730, 2618, 0.012, 0.3, true),
        ("Ludington", 2822, 1720, 0.03, 0.15, false), ("Milwaukee", -187, 4408, 0.03, 0.15, false), ("Chicago", 350, 7769, 0.012, 9, false), ("Green Bay", -418, 58, 0.03, 0.15, false), ("Detroit", 9970, 6460, 0.012, 9, false),
        ("Sault Ste. Marie", 7166, -5646, 0.02, 9, false), ("Duluth", -8598, -6490, 0.012, 9, false), ("Cleveland", 12937, 8875, 0.02, 9, false), ("Muskegon", 3247, 3841, 0.05, 0.15, false), ("Marquette", 970, -5792, 0.03, 9, false), ("Toronto", 17631, 2618, 0.012, 9, false),
    ]
    // Measured from the printed chart, so the two run into each other.
    private static let paper = Color(red: 0.94, green: 0.915, blue: 0.815), ground = Color(red: 0.945, green: 0.93, blue: 0.9), shallow = Color(red: 0.86, green: 0.872, blue: 0.79)
    /// Where the printed chart lies in the window, and whether it fills it.
    @MainActor static func sheet(_ v: Viewport, _ size: CGSize) -> CGRect { let o = v.point(SeaChart.ludington.corner, size), r = Art.sheet, z = v.zoom; return CGRect(x: o.x + r.minX * z, y: o.y + r.minY * z, width: r.width * z, height: r.height * z) }
    @MainActor static func isCovered(_ v: Viewport, _ size: CGSize, _ full: CGSize) -> Bool { sheet(v, size).insetBy(dx: 60, dy: 60).contains(CGRect(origin: .zero, size: full)) }

    var body: some View {
        Canvas { c, _ in
            let o = view.point(SeaChart.ludington.corner, size), z = view.zoom, window = CGRect(origin: .zero, size: full)
            // Under the middle of the printed chart there is nothing to see.
            if Self.printed(z) == 1, Self.isCovered(view, size, full) { return }
            c.fill(Path(window), with: .color(Self.paper))
            var g = c; g.translateBy(x: o.x, y: o.y); g.scaleBy(x: z, y: z)
            g.stroke(Self.land, with: .color(Self.shallow), style: StrokeStyle(lineWidth: max(90, 5 / z), lineJoin: .round)); g.fill(Self.land, with: .color(Self.ground), style: FillStyle(eoFill: true)); g.stroke(Self.land, with: .color(Ink.print.opacity(0.8)), style: StrokeStyle(lineWidth: 0.9 / z, lineJoin: .round))
            for n in Self.names where z >= n.from && z <= n.to {
                let q = CGPoint(x: o.x + n.x * z, y: o.y + n.y * z); guard window.insetBy(dx: -80, dy: -20).contains(q) else { continue }
                c.draw(Text(n.text).font(.printed(n.isWater ? 15 : 11)).foregroundColor(n.isWater ? Ink.blue.opacity(0.75) : Ink.print), at: CGPoint(x: q.x, y: q.y - (n.isWater ? 0 : 9)))
                if !n.isWater { c.fill(Path(ellipseIn: CGRect(x: q.x - 1.8, y: q.y - 1.8, width: 3.6, height: 3.6)), with: .color(Ink.print)) }
            }
        }.allowsHitTesting(false)
    }
}
