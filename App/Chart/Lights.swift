import SwiftUI
import StationCore

/// The lighthouses standing on the chart. They come in at the same zoom as the station's model, each on its real spot. After dark and in fog a lamp keeps
/// its real color and rhythm, and in fog the horns send out rings. What each one shows is in `<coast>-marks.json`.
/// The small lights on breakwaters, piers and jetties share five pictures.
@MainActor
enum Tower {
    /// How far above its foot the lamp is, in points. `tools/art/lighthouses.py` prints them.
    static let lamps: [String: CGFloat] = ["pole-red": 8.5, "pole-green": 8.5, "tower-red": 10.3, "post-red": 11.8, "post-green": 11.8, "big-sable-light": 19.6, "ludington-light": 13.5, "little-sable-light": 19.3, "manistee-light": 11.6, "manitowoc-light": 12.5, "muskegon-light": 13.2, "point-betsie-light": 11.3, "frankfort-light": 15.4, "grand-haven-light": 10.3, "holland-light": 11.6, "white-river-light": 10.8, "south-manitou-light": 18.8, "mission-point-light": 10.0, "milwaukee-light": 14.1, "port-washington-light": 14.0, "sheboygan-light": 11.9, "kewaunee-light": 11.6, "sturgeon-bay-light": 12.2, "green-bay-light": 14.1, "pentwater-north-light": 9.8, "rawley-point-light": 19.6, "marquette-light": 17.5, "marquette-breakwater-light": 9.5, "presque-isle-light": 11.7, "big-bay-point-light": 14.0, "granite-island-light": 11.3, "grand-island-light": 11.3, "cape-henry-light": 19.8, "thimble-shoal-light": 11.7, "old-point-comfort-light": 13.2]
    private static var kept: [String: Image] = [:]
    /// Unpacked when a tower first comes into sight.
    static func picture(_ id: String, night: Bool) -> Image {
        let name = "\(id)-\(night ? "night" : "day")"
        if let i = kept[name] { return i }
        let i = Image(uiImage: Art.load(name, "png")); kept[name] = i; return i
    }
    static func color(_ l: StationCore.Lamp.Color) -> Color {
        switch l { case .white, .whiteAndRed: Color(red: 1, green: 0.93, blue: 0.78); case .red: Color(red: 1, green: 0.24, blue: 0.18); case .green: Color(red: 0.27, green: 0.90, blue: 0.55); case .yellow: Color(red: 1, green: 0.80, blue: 0.22) }
    }
}

extension Plot {
    func lighthouses(_ c: inout GraphicsContext, _ s: CGSize) {
        let shown = 1 - SeaLook.landmarks(view.zoom); guard shown > 0 else { return }
        let window = CGRect(origin: .zero, size: s).insetBy(dx: -80, dy: -80), w = model.game?.state.weather, fog = (w?.visibilityNM ?? 10) < Horn.fog
        let isLit = night || fog || model.game.map { $0.state.weather.isDark($0.clock) } == true
        // While time stands still, a lamp would be stuck wherever it was, so it simply shines.
        let time = still || model.game == nil || model.rate == .paused ? nil : Optional(model.waterTime)
        c.drawLayer { l in
            l.opacity = shown
            for t in Art.ground.lights where t.mark.isAway != true {
                let q = view.point(t.at, s), look = t.mark.tower ?? t.mark.id; guard window.contains(q) else { continue }
                l.draw(Tower.picture(look, night: night), in: CGRect(x: q.x - 40, y: q.y - 40, width: 80, height: 80))
                let top = CGPoint(x: q.x, y: q.y - Tower.lamps[look, default: 12])
                if isLit, let lamp = t.mark.lamp { shine(&l, top, Tower.color(lamp.color(at: time)), time.map { lamp.brightness(at: $0) } ?? 1, isSmall: t.mark.isSmall) }
                if fog, let time, let horn = t.mark.horn { rings(&l, top, horn, time) }
            }
        }
    }
    /// The lamp and its glow. At night it lights the water around it, and in daylight fog it is only a spark.
    private func shine(_ c: inout GraphicsContext, _ q: CGPoint, _ color: Color, _ bright: Double, isSmall: Bool) {
        let size: CGFloat = isSmall ? 0.5 : 1
        func glow(_ r: CGFloat, _ inner: Color, _ a: Double) {
            guard a > 0.01 else { return }
            // Typed out, because Xcode 26.3 can't work out this closure by itself.
            let steps: [Gradient.Stop] = (0...8).map { (k: Int) -> Gradient.Stop in
                let out = Double(k) / 8, left: Double = 1 - out
                return Gradient.Stop(color: inner.opacity(a * pow(left, 2.2)), location: CGFloat(out))
            }
            c.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .radialGradient(Gradient(stops: steps), center: q, startRadius: 0, endRadius: r))
        }
        glow((night ? 75 : 26) * size, color, (night ? 0.62 : 0.5) * bright + (night ? 0.03 : 0))
        glow(isSmall ? 6 : 9, bright > 0.5 ? Color(red: 1, green: 1, blue: 0.96) : color, 0.95 * bright)
    }
    /// Each blast sends out four rings that fade as they widen.
    private func rings(_ c: inout GraphicsContext, _ q: CGPoint, _ horn: Horn, _ time: Double) {
        for age in horn.ages(at: time) { for k in 0..<4 {
            let a = age - Double(k) * horn.length / 4; guard a > 0, a < 2.6 else { continue }
            let r = CGFloat(10 + 26 * a), fade = 0.75 * (1 - a / 2.6), ring = CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)
            c.stroke(Path(ellipseIn: ring), with: .color((night ? Ink.paper : Ink.blue).opacity(fade)), lineWidth: 1.5)
        } }
    }
}
