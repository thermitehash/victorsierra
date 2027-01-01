import SwiftUI
import StationCore

/// The real buoys. Zoomed out they are the printed symbols of a paper chart. They turn into the buoys themselves, drawn in code (`BuoyArt`), at the same zoom as the lighthouses, and then
/// they ride the waves of the water around them. Which there are, and when each is in the water, is in `<coast>-buoys.json` (`Buoy`).
@MainActor
enum Floats {
    struct One { let buoy: Buoy, at: Vec, phase: Double }
    /// A coast's buoys from north to south, so a nearer one covers one behind it.
    static var all: [One] { let c = Coast.now.id; if kept?.coast != c { kept = (c, Buoy.all(c).map { b in let p = Coast.byID(c).chart.position(latitude: b.latitude, longitude: b.longitude); return One(buoy: b, at: p, phase: (p.x * 0.013 + p.y * 0.017).truncatingRemainder(dividingBy: 2 * .pi)) }.sorted { $0.at.y > $1.at.y }) }; return kept!.all }
    private static var kept: (coast: Coast.ID, all: [One])?
    /// Whether a printed name lies where the buoy at `q` would stand. Then the buoy waits until the chart is close enough for both.
    static func isCovered(_ q: CGPoint, by names: [CGRect], _ zoom: Double) -> Bool { let k = size(zoom), b = CGRect(x: q.x - 5 * k, y: q.y - 13 * k, width: 10 * k, height: 16 * k); return names.contains { $0.insetBy(dx: 1, dy: 2).intersects(b) } }

    /// A buoy's vector drawing (`BuoyArt`), set down once at the sharpness of the screen. It has hundreds of small pieces, so it isn't drawn anew for every frame.
    struct Drawing { let image: Image, beam: CGFloat, lantern: CGFloat }
    /// What an image covers, in points from the middle of the waterline.
    static let frame = CGRect(x: -9, y: -17, width: 18, height: 27)
    private static var drawings: [String: Drawing] = [:]
    /// Nil when it isn't made yet and may not be made now.
    static func drawing(_ b: Buoy, _ s: Buoy.Seen, night: Bool, large: Bool, mayMake: Bool) -> Drawing? {
        let key = "\(b.id) \(s.looks.rawValue) \(s.lamp == nil) \(b.tag ?? "") \(night) \(large)"; if let d = drawings[key] { return d }
        guard mayMake else { return nil }
        if drawings.count > 200 { drawings = [:] }
        let art = BuoyArt(b, s, night: night), d = Drawing(image: Image(uiImage: picture(art, numbered: large, scale: large ? 6.6 : 3.6)), beam: CGFloat(art.beam), lantern: CGFloat(art.lantern))
        drawings[key] = d; return d
    }
    private static func picture(_ a: BuoyArt, numbered: Bool, scale: CGFloat) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = scale; f.opaque = false; f.preferredRange = .standard
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        func color(_ c: BuoyArt.RGB) -> CGColor { CGColor(srgbRed: CGFloat(c.r), green: CGFloat(c.g), blue: CGFloat(c.b), alpha: 1) }
        func point(_ v: Vec) -> CGPoint { CGPoint(x: v.x, y: v.y) }
        return UIGraphicsImageRenderer(size: frame.size, format: f).image { r in
            let c = r.cgContext; c.translateBy(x: -frame.minX, y: -frame.minY); c.setLineJoin(.round)
            for (i, p) in a.parts.enumerated() {
                if numbered, let plate = a.plate, plate.order == i { letter(c, plate) }
                c.saveGState(); c.setAlpha(CGFloat(p.alpha)); c.beginPath(); c.addLines(between: p.points.map(point)); if p.width == 0 { c.closePath() }
                if p.colors.count == 1 {
                    if p.width > 0 { c.setStrokeColor(color(p.colors[0])); c.setLineWidth(CGFloat(p.width)); c.strokePath() } else { c.setFillColor(color(p.colors[0])); c.fillPath() }
                } else if let g = CGGradient(colorsSpace: space, colors: p.colors.map(color) as CFArray, locations: nil) {
                    if p.width > 0 { c.setLineWidth(CGFloat(p.width)); c.replacePathWithStrokedPath() }
                    c.clip(); c.drawLinearGradient(g, start: point(p.from), end: point(p.to), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                }
                c.restoreGState()
            }
        }
    }
    /// The number, painted on the steel and leaning with it.
    private static func letter(_ c: CGContext, _ p: BuoyArt.Plate) {
        guard let font = UIFont(name: "DINishVS-SemiBold", size: 20) else { assertionFailure("Missing type"); return }
        let t = NSAttributedString(string: p.text, attributes: [.font: font, .foregroundColor: UIColor(red: CGFloat(p.color.r), green: CGFloat(p.color.g), blue: CGFloat(p.color.b), alpha: 0.9)]), box = t.size()
        let size = min(CGFloat(p.high) / font.capHeight, CGFloat(p.width) / max(box.width, 1)), middle = font.ascender - font.capHeight / 2
        c.saveGState(); c.concatenate(CGAffineTransform(a: CGFloat(p.along.x), b: CGFloat(p.along.y), c: CGFloat(-p.up.x), d: CGFloat(-p.up.y), tx: CGFloat(p.at.x), ty: CGFloat(p.at.y))); c.scaleBy(x: size, y: size)
        t.draw(at: CGPoint(x: -box.width / 2, y: -middle)); c.restoreGState()
    }
    /// A buoy grows as the chart comes close, so the number painted on it can be read. It is full size at the nearest zoom a chart has, which is 5 for some, and from 10 on the others.
    static func size(_ zoom: Double) -> CGFloat { 1 + 1.2 * SeaLook.smooth(3.2, min(Viewport.closest, 10), zoom) }

    /// The waves and the wind at each buoy. They are asked for dozens of times a second and change slowly, so each answer is kept for ten seconds of the case.
    private static var seas: [String: (feet: Double, wind: Vec, current: Vec)] = [:], seasKey = ""
    static func sea(_ o: One, _ model: GameModel) -> (feet: Double, wind: Vec, current: Vec) {
        guard let g = model.game, let w = model.water else { return (1, Vec(6, -4), .zero) }
        let key = "\(Coast.now.id.rawValue) \(g.state.seed) \(g.state.opened) \(Int(g.clock / 10)) \(model.skyBack)"; if key != seasKey { seas = [:]; seasKey = key }
        if let s = seas[o.buoy.id] { return s }
        let a = w.at(o.at), s = (feet: o.buoy.waves(feet: a.feet, wind: a.wind), wind: a.wind, current: g.currents(at: [o.at]).first ?? .zero); seas[o.buoy.id] = s; return s
    }

    /// The lettering, set in type once. It sits with the buoy at its left or right edge.
    private static var lettering: [String: (image: Image, size: CGSize)] = [:]
    static func letters(_ t: String) -> (image: Image, size: CGSize)? {
        if let l = lettering[t] { return l }
        guard let font = UIFont(name: "IM_FELL_English_Italic", size: 10.5) else { assertionFailure("Missing type"); return nil }
        let type: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(Ink.print)], lines = t.components(separatedBy: "\n").map { $0 as NSString }
        let size = CGSize(width: (lines.map { $0.size(withAttributes: type).width }.max() ?? 0).rounded(.up) + 2, height: 11 * CGFloat(lines.count) + 4)
        let f = UIGraphicsImageRendererFormat(); f.scale = 3; f.opaque = false; f.preferredRange = .standard
        let l = (image: Image(uiImage: UIGraphicsImageRenderer(size: size, format: f).image { _ in for (i, s) in lines.enumerated() { s.draw(at: CGPoint(x: 1, y: CGFloat(i) * 11 - 1), withAttributes: type) } }), size: size)
        lettering[t] = l; return l
    }
}

// MARK: Printed on the chart

extension Print {
    /// The symbols and their lettering, for the month and day of the case. Returns the places they take, which no depth is printed under.
    /// `names` are the printed names, and `edges` the numbers along the window's edge, which were there first.
    func buoys(_ c: GraphicsContext, _ window: CGRect, clear names: [CGRect], _ edges: [CGRect]) -> [CGRect] {
        guard view.zoom > 0.3 else { return [] }
        let printed = SeaLook.symbols(view.zoom); var taken: [CGRect] = [], symbols = c; symbols.opacity = printed
        for o in Floats.all where o.buoy.zoom <= view.zoom {
            let q = view.point(o.at, size); guard window.contains(q), let seen = o.buoy.seen(month: day / 100, day: day % 100), !Floats.isCovered(q, by: names, view.zoom) else { continue }
            let left = o.buoy.side == "left", grown = Floats.size(view.zoom), gap = 9 + 5 * (grown - 1); taken.append(CGRect(x: q.x - 11 * grown, y: q.y - 17 * grown, width: 22 * grown, height: 26 * grown))
            if printed > 0 { Self.symbol(symbols, at: q, seen, left: left) }
            guard let from = o.buoy.letters, from <= view.zoom, let t = o.buoy.lettering(seen), let l = Floats.letters(t) else { continue }
            let r = CGRect(x: left ? q.x - gap - l.size.width : q.x + gap, y: q.y - l.size.height / 2 - 3, width: l.size.width, height: l.size.height)
            guard !names.contains(where: { $0.intersects(r) }), !edges.contains(where: { $0.intersects(r) }) else { continue }
            c.draw(l.image, in: r); taken.append(r.insetBy(dx: -8, dy: -6))        // a depth is measured from its middle
        }
        return taken
    }
    /// A small circle where the buoy is, with a diamond standing on it that leans 25 degrees toward its lettering, and a magenta disc under one with a light. Red is printed in magenta.
    /// SOURCE: NOAA Nautical Chart Manual, volume 1, 5.4.1 and 5.4.2.
    private static func symbol(_ c: GraphicsContext, at q: CGPoint, _ seen: Buoy.Seen, left: Bool) {
        let magenta = Color(red: 0.72, green: 0.13, blue: 0.42), green = Color(red: 0.12, green: 0.55, blue: 0.33), yellow = Color(red: 0.93, green: 0.76, blue: 0.20), line = StrokeStyle(lineWidth: 0.7, lineJoin: .round)
        if seen.lamp != nil { c.fill(Path(ellipseIn: CGRect(x: q.x - 5, y: q.y - 5, width: 10, height: 10)), with: .color(magenta.opacity(0.5))) }
        var d = c; d.translateBy(x: q.x, y: q.y); d.rotate(by: .degrees(left ? -25 : 25))
        func part(_ p: [CGPoint]) -> Path { Path { $0.addLines(p); $0.closeSubpath() } }
        let foot = CGPoint(x: 0, y: -1.5), top = CGPoint(x: 0, y: -12.5), west = CGPoint(x: -2.9, y: -7), east = CGPoint(x: 2.9, y: -7), whole = part([foot, west, top, east]), upper = part([west, top, east]), lower = part([west, foot, east])
        switch seen.looks {
        case .redPillar, .nun: d.fill(whole, with: .color(magenta))
        case .greenPillar, .can: d.fill(whole, with: .color(green))
        case .yellowPillar, .yellowNun, .data: d.fill(whole, with: .color(yellow))
        case .stripedPillar: d.fill(whole, with: .color(Ink.paper)); d.fill(part([foot, west, top]), with: .color(magenta))
        case .redOverGreenPillar, .redOverGreenNun: d.fill(upper, with: .color(magenta)); d.fill(lower, with: .color(green))
        case .greenOverRedPillar: d.fill(upper, with: .color(green)); d.fill(lower, with: .color(magenta))
        case .notice, .litNotice, .mooring: d.fill(whole, with: .color(Ink.paper))
        }
        d.stroke(whole, with: .color(Ink.print), style: line)
        let ring = Path(ellipseIn: CGRect(x: q.x - 1.5, y: q.y - 1.5, width: 3, height: 3)); c.fill(ring, with: .color(Ink.paper)); c.stroke(ring, with: .color(Ink.print), lineWidth: 0.7)
    }
}

// MARK: Floating in it

extension Plot {
    func buoys(_ c: inout GraphicsContext, _ s: CGSize) {
        let shown = 1 - SeaLook.symbols(view.zoom); guard shown > 0 else { return }
        let window = CGRect(origin: .zero, size: s).insetBy(dx: -40, dy: -40), w = model.game?.state.weather, fog = (w?.visibilityNM ?? 10) < Horn.fog
        let isLit = night || fog || model.game.map { $0.state.weather.isDark($0.clock) } == true
        // While time stands still, a lamp would be stuck wherever it was, so it simply shines.
        let time = still || model.game == nil || model.rate == .paused ? nil : Optional(model.waterTime)
        let names = printedNames(s); let size = Floats.size(view.zoom), large = size > 1.15; var l = c; l.opacity = shown
        // A few new ones a frame, so a crowded channel doesn't hold up the chart. When nothing moves there may be no next frame.
        var left = time == nil ? Int.max : 2
        for o in Floats.all where o.buoy.zoom <= view.zoom {
            let q = view.point(o.at, s); guard window.contains(q), let seen = o.buoy.seen(month: w?.month ?? 0, day: w?.day ?? 0), !Floats.isCovered(q, by: names, view.zoom) else { continue }
            let sea = Floats.sea(o, model), bob = still ? Bob.still : Bob(at: model.waterTime, feet: sea.feet, wind: sea.wind, current: sea.current, phase: o.phase)
            var made = Floats.drawing(o.buoy, seen, night: night, large: large, mayMake: false)
            if made == nil, left > 0 { left -= 1; made = Floats.drawing(o.buoy, seen, night: night, large: large, mayMake: true) }
            guard let d = made else { continue }
            ride(l, q, size, d, bob, feet: sea.feet)
            guard isLit, let lamp = seen.lamp else { continue }
            let a = bob.lean * .pi / 180, up = d.lantern, top = CGPoint(x: q.x + size * up * sin(a), y: q.y + size * (bob.dip - bob.rise - up * cos(a)))
            // Each keeps its own clock, so two with the same rhythm don't flash together.
            let own = time.map { $0 + o.phase * 7 }
            glow(&l, top, Tower.color(lamp.color(at: own)), own.map { lamp.brightness(at: $0) } ?? 1)
        }
    }
    /// One buoy in the water. It turns about its waterline and sinks and rises through it: what is below the water isn't drawn.
    private func ride(_ c: GraphicsContext, _ q: CGPoint, _ size: CGFloat, _ d: Floats.Drawing, _ b: Bob, feet: Double) {
        var c = c; c.translateBy(x: q.x, y: q.y); c.scaleBy(x: size, y: size); c.translateBy(x: 0, y: -b.rise)
        let r = d.beam, flat: CGFloat = BuoyArt.flat * r
        // Its shade on the water, longer as the water drops away from it.
        var shade = c; shade.addFilter(.blur(radius: 1.2))
        shade.fill(Path(ellipseIn: CGRect(x: 1.2 - r, y: 1.4 - flat, width: 2 * r + 1.6, height: 2 * flat + 0.6)), with: .color(Color(red: 0.02, green: 0.12, blue: 0.16).opacity(night ? 0.5 : 0.38)))
        var dry = c
        dry.clip(to: Path { p in
            p.move(to: CGPoint(x: -20, y: -30)); p.addLine(to: CGPoint(x: 20, y: -30)); p.addLine(to: CGPoint(x: 20, y: 0)); p.addLine(to: CGPoint(x: r + 0.6, y: 0))
            p.addCurve(to: CGPoint(x: -r - 0.6, y: 0), control1: CGPoint(x: r + 0.6, y: flat * 1.33), control2: CGPoint(x: -r - 0.6, y: flat * 1.33)); p.addLine(to: CGPoint(x: -20, y: 0)); p.closeSubpath()
        })
        dry.translateBy(x: 0, y: b.dip); dry.rotate(by: .degrees(b.lean))
        dry.draw(d.image, in: Floats.frame)
        // A little white water along the near side, only in a sea that would make it, and most as the buoy digs in.
        let white = min(max((feet - 1.5) / 3, 0), 1) * min(max(0.45 + b.dip * 0.5, 0), 1); guard white > 0.03 else { return }
        c.stroke(Path { p in p.move(to: CGPoint(x: r * 0.9, y: flat * 0.5)); p.addCurve(to: CGPoint(x: -r * 0.9, y: flat * 0.5), control1: CGPoint(x: r * 0.5, y: flat * 1.28), control2: CGPoint(x: -r * 0.5, y: flat * 1.28)) },
                 with: .color(Color(red: 0.97, green: 0.98, blue: 0.97).opacity(white * (night ? 0.4 : 0.75))), style: StrokeStyle(lineWidth: 1, lineCap: .round))
    }
    /// A buoy's light is far weaker than a lighthouse's.
    private func glow(_ c: inout GraphicsContext, _ q: CGPoint, _ color: Color, _ bright: Double) {
        guard bright > 0.01 else { return }
        for (r, a, ink) in [(CGFloat(night ? 20 : 11), night ? 0.5 : 0.4, color), (CGFloat(4.5), 0.95, color), (CGFloat(1.6), 1.0, Color(red: 1, green: 1, blue: 0.96))] {
            let fade = Gradient(colors: [ink.opacity(a * bright), ink.opacity(a * bright * 0.3), ink.opacity(0)])
            c.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .radialGradient(fade, center: q, startRadius: 0, endRadius: r))
        }
    }
}
