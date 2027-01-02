import SwiftUI
import StationCore

/// The lighthouses standing on the chart. They come in at the same zoom as the station's model, each on its real spot. After dark and in fog a lamp keeps
/// its real color and rhythm, and in fog the horns send out rings. What each one shows is in `<coast>-marks.json`.
/// Each named one is modeled after photographs (`tools/art/towers.py`) and drawn by `Fleet`. The small lights on breakwaters, piers and jetties share five models.
@MainActor
enum Tower {
    /// How far above its foot the lamp is, in points. `lamp` in `tools/art/towers.py`, as the chart sees it from above.
    static let lamps: [String: CGFloat] = ["pole-red": 8.5, "pole-green": 8.5, "tower-red": 10.3, "post-red": 11.8, "post-green": 11.8, "pentwater-north-light": 9.8, "marquette-breakwater-light": 9.5, "big-sable-light": 18.8, "ludington-light": 15.7, "little-sable-light": 19.0, "manistee-light": 12.1, "manitowoc-light": 11.3, "muskegon-light": 16.4, "point-betsie-light": 9.9, "frankfort-light": 16.4, "grand-haven-light": 12.1, "holland-light": 15.0, "white-river-light": 10.7, "south-manitou-light": 18.4, "mission-point-light": 10.6, "milwaukee-light": 13.7, "port-washington-light": 15.7, "sheboygan-light": 12.3, "kewaunee-light": 13.7, "algoma-light": 13.0, "sturgeon-bay-light": 13.0, "green-bay-light": 17.1, "pentwater-south-pierhead-light": 13.3, "rawley-point-light": 18.8, "presque-isle-light": 14.0, "big-bay-point-light": 16.1, "granite-island-light": 12.0, "grand-island-light": 13.1, "thimble-shoal-light": 12.6, "old-point-comfort-light": 14.5, "cape-henry-light": 19.7, "marquette-light": 14.3, "puerto-san-juan-light": 14.6, "st-anthony-light": 11.6, "black-rock-light": 11.6, "lizard-light": 11.4, "tiritiri-light": 14.9, "rangitoto-light": 14.6, "bean-rock-light": 12.0]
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
                Fleet.draw(&l, mark: look, at: q, night: night)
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
