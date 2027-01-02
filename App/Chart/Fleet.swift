import SwiftUI
import StationCore

/// Every boat, ship and landmark on the chart, drawn by the phone from a small model in meters (Heather: "all boat types should have their own sprite with in game
/// programmatic color application", "Should be vector art when possible", "All map/chart markers should be vector graphics"). `tools/art/fleet.py` and `markers.py` make the models and the color sets, and
/// `tools/art/fleet_preview.py` draws them the same way without a Mac. Keep the two alike.
@MainActor enum Fleet {
    /// A model and the number of one of its color sets.
    struct Look: Hashable, Sendable { let model: String; var paint = 0 }

    // MARK: Which boat looks like what

    /// A boat with a name of its own in the art keeps those colors. Any other takes one of the model's sets, the same one every time.
    static func look(_ name: String, _ model: String) -> Look {
        if let n = book.named[name] { return Look(model: n.model, paint: n.paint) }
        let sets = UInt64(max(book.paint[model]?.count ?? 1, 1))
        return Look(model: model, paint: Int(name.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) } % sets))
    }
    static func look(_ p: Passing) -> Look {
        if p.id == -4 { return Look(model: "liner") }
        return switch p.kind {
        case .freighter: look(p.name, Coast.now.isLake ? "laker" : "bulker")
        case .barge: look(p.name, "tugbarge")
        case .charter: look(p.name, "charter")
        case .sail: look(p.name, "sailboat")
        }
    }
    static func look(_ a: Asset) -> Look? {
        switch a.kind {
        case .towboat: Look(model: "towboat")
        case .tug: Coast.now.id == .marquette ? Look(model: "fishtug") : look(a.name, "tug")
        case .sheriff: police
        case .airboat: Look(model: "airboat")
        case .goodBoat: look(a.name, "cruiser")
        case .fireBoat: fire
        case .searchShip: look(a.name, Coast.now.isLake ? "laker" : "bulker")
        case .cutter: Look(model: "cutter")
        case .lifeboat47: Look(model: "lifeboat47")
        case .response45: Look(model: "response45", paint: 1)        // orange is for the station's own
        case .secondBoat: Look(model: StationSheet.at(Coast.now.id).asset(.boat2)?.model ?? "response29")
        case .helicopter, .secondAircraft, .iceTeam: nil
        }
    }
    static func look(_ p: Patrol) -> Look { p.owner == .sheriff ? police : fire }
    /// The sheriff's boat, or the city's police at Little Creek.
    static var police: Look { Look(model: "patrol25", paint: Coast.now.id == .ludington ? 0 : Coast.now.id == .marquette ? 1 : 2) }
    /// The city's boat: Harbor One, the jet ski at Marquette, Fire Boat 12 at Virginia Beach.
    static var fire: Look { Look(model: Coast.now.id == .ludington ? "fireboat26" : Coast.now.id == .marquette ? "jetski" : "fireboat38") }
    /// The fishing boat that found the kayak.
    static var finder: Look { look(Script.shown("SECOND WIND"), "charter") }
    /// The station's own boat: 29500, or what the sheet of another station says.
    static var ours: Look {
        // At Falmouth a blue hull under an orange cabin, and at Auckland the police launch in blue.
        let paint = switch Coast.now.id { case .falmouth: 1; case .auckland: 2; default: 0 }
        return Look(model: StationSheet.at(Coast.now.id).asset(.boat1)?.model ?? "response45", paint: paint)
    }

    // MARK: Drawing

    /// The boats up to about 50 feet keep one scale, the one 29500 is drawn at. Bigger ones would cover the harbor at that scale. In points from bow to stern.
    static func long(_ l: Look) -> Double {
        let m = book.models[l.model]?.length ?? 10
        return switch l.model { case "tug": 40; case "cutter": 60; default: max(m * 24 / 8.5, 15) }
    }
    private struct Key: Hashable { let look: Look, night: Bool, heading: Int, roll: Int, pixels: Int; var tilt = 20 }
    private static var kept: [Key: Image] = [:], weight = 0, making: Set<Key> = [], turn = 0, used: [Key: Int] = [:]
    /// How much of the picture's side the boat takes up. The rest is for what stands tall or reaches out.
    nonisolated private static let share = 0.74

    /// A boat `long` points from bow to stern with its middle at `q`. The picture is made for the nearest heading and the leftover angle is turned in place, like
    /// `floating`. A big ship has more headings, and a new picture as it grows.
    static func draw(_ c: inout GraphicsContext, _ l: Look, at q: CGPoint, long: Double, heading: Double, roll: Double = 0, night: Bool) {
        let isBig = long > 70, n = isBig ? 72 : 24, step = 360 / Double(n), i = Int((heading / step).rounded()), h = ((i % n) + n) % n, side = long / share
        let pixels = isBig ? Int(pow(1.2, (log(side * 3) / log(1.2)).rounded(.up))) : Int((side * 3).rounded(.up))
        let r = min(max(roll, -6), 6) / 3 + 2, a = min(Int(r), 3), f = r - Double(a)
        func frame(_ k: Int) -> Image? { image(Key(look: l, night: night, heading: h * (360 / n), roll: (k - 2) * 3, pixels: pixels)) }
        if isBig { big(&c, l, at: q, side: side, heading: heading, step: step, pixels: pixels, night: night); return }
        c.drawLayer { c in
            c.translateBy(x: q.x, y: q.y); c.rotate(by: .degrees(heading - Double(i) * step))
            let b = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
            guard roll != 0 else { if let level = frame(2) { c.draw(level, in: b) }; return }
            if let one = frame(a) { c.draw(one, in: b) }
            if f > 0.02, let two = frame(a + 1) { c.opacity *= f; c.draw(two, in: b) }
        }
    }
    /// A big ship turns slowly in plain sight, so its light goes smoothly from one heading's picture to the next. They are made ahead of time in the background:
    /// one takes longer than a frame, and making it while the ship turned made it stutter (Heather: "Not smooth").
    private static func big(_ c: inout GraphicsContext, _ l: Look, at q: CGPoint, side: Double, heading: Double, step: Double, pixels: Int, night: Bool) {
        let n = Int(360 / step), x = heading / step, i = Int(x.rounded(.down)), f = x - Double(i), b = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
        func key(_ i: Int) -> Key { Key(look: l, night: night, heading: ((i % n) + n) % n * Int(step), roll: 0, pixels: pixels) }
        func lay(_ i: Image, _ h: Double, _ opacity: Double) { var k = c; k.opacity *= opacity; k.translateBy(x: q.x, y: q.y); k.rotate(by: .degrees(heading - h)); k.draw(i, in: b) }
        let turns = f > 0.01
        if let one = kept[key(i)] { use(key(i)); lay(one, Double(i) * step, 1) }
        else if let (k, near) = nearest(key(i)) { make(key(i)); lay(near, Double(k.heading), 1) }
        else if let one = image(key(i)) { lay(one, Double(i) * step, 1) }
        guard turns else { return }
        if let two = kept[key(i + 1)] { use(key(i + 1)); lay(two, Double(i + 1) * step, f) } else { make(key(i + 1)) }
        for k in [key(i + 2), key(i - 1)] where kept[k] == nil { make(k) }
    }
    /// The closest picture there is of the same ship, a little turned or of another size, to stand in for one that is being made.
    private static func nearest(_ k: Key) -> (Key, Image)? {
        func off(_ o: Key) -> Int { let d = abs(o.heading - k.heading) % 360; return min(d, 360 - d) * 1000 + abs(o.pixels - k.pixels) }
        return kept.filter { $0.key.look == k.look && $0.key.night == k.night && $0.key.roll == 0 && $0.key.tilt == k.tilt && off($0.key) < 21_000 }.min { off($0.key) < off($1.key) }.map { ($0.key, $0.value) }
    }
    private static func use(_ k: Key) { turn += 1; used[k] = turn }
    private static func make(_ k: Key) {
        guard making.insert(k).inserted else { return }
        let book = book
        Task.detached(priority: .userInitiated) { let p = Picture(book.render(k.look, k.pixels, heading: k.heading, roll: k.roll, night: k.night)); await MainActor.run { making.remove(k); keep(p.image, k) } }
    }
    /// For the page of a boat that was tapped, by day.
    static func card(_ l: Look) -> Image? { image(Key(look: l, night: false, heading: 60, roll: 0, pixels: 300)) }

    /// For a station's list: seen from low over the water, a little ahead of its side, by day.
    static func portrait(_ l: Look) -> Image? { image(Key(look: l, night: false, heading: 78, roll: 0, pixels: 480, tilt: 62)) }

    /// A level picture is made at once, so nothing is ever missing. The rolled ones are made in the background, with the level one in their place until then.
    private static func image(_ k: Key) -> Image? {
        if let i = kept[k] { use(k); return i }
        if k.roll != 0 {
            make(k)
            return image(Key(look: k.look, night: k.night, heading: k.heading, roll: 0, pixels: k.pixels))
        }
        keep(book.render(k.look, k.pixels, heading: k.heading, roll: 0, night: k.night, tilt: k.tilt), k)
        return kept[k]
    }
    private static func keep(_ i: CGImage?, _ k: Key) {
        guard let i else { return }
        if weight > 48_000_000 {        // about 48 MB. The half that was drawn longest ago goes.
            for old in kept.keys.sorted(by: { used[$0, default: 0] < used[$1, default: 0] }).prefix(kept.count / 2) { kept[old] = nil; used[old] = nil; weight -= 4 * old.pixels * old.pixels }
        }
        use(k); kept[k] = Image(decorative: i, scale: 3); weight += 4 * k.pixels * k.pixels
    }
    /// What stands on land, or flies: a picture `side` points across with the piece's own middle at `q`. Its models are in points, or the aircraft's in meters.
    static func draw(_ c: inout GraphicsContext, mark: String, at q: CGPoint, side: Double = 80, heading: Double = 0, night: Bool) {
        draw(&c, Look(model: mark), at: q, long: side * share, heading: heading, night: night)
    }
    private struct Picture: @unchecked Sendable { let image: CGImage?; init(_ i: CGImage?) { image = i } }

    // MARK: The models

    static let book: Book = {
        guard let u = Bundle.main.url(forResource: "fleet", withExtension: "json"), let d = try? Data(contentsOf: u), let b = try? JSONDecoder().decode(Book.self, from: d) else { assertionFailure("Missing fleet.json"); return Book(base: [:], paint: [:], named: [:], models: [:]) }
        return b
    }()
    struct Book: Decodable, Sendable {
        struct Named: Decodable, Sendable { let model: String, paint: Int }
        struct Model: Decodable, Sendable {
            let length: Double, beam: Double, parts: [Part]
            /// It stands on land, so it has one shadow, on the ground.
            var ground: Bool?
            /// How much of each color is left after dark, for the pieces that matter most. Other boats are darker.
            var night: [Double]?
        }
        let base: [String: String], paint: [String: [[String: String]]], named: [String: Named], models: [String: Model]
    }
    /// Meters: x to starboard, y to the bow, z up from the water.
    struct Part: Decodable, Sendable {
        /// `loft`: rings from the bottom up, with a lid. `sheet`: a flat piece seen from both sides. `line`: a pipe or a rope. `ball`. `deck`: a second hull begins.
        enum Kind: String, Decodable, Sendable { case loft, sheet, line, ball, deck }
        let kind: Kind, color: String, lid: String, rings: [[SIMD3<Double>]], width: Double, glow: Double?
        /// The height its shadow falls on, and the side it is a window in: -1 port, 1 starboard, 0 neither.
        let shade: Double?, side: Double
        private enum CodingKeys: String, CodingKey { case k, r, t, g, s, w, glow, o }
        init(from d: Decoder) throws {
            let c = try d.container(keyedBy: CodingKeys.self); kind = try c.decode(Kind.self, forKey: .k)
            color = try c.decodeIfPresent(String.self, forKey: .r) ?? ""; lid = try c.decodeIfPresent(String.self, forKey: .t) ?? color; width = try c.decodeIfPresent(Double.self, forKey: .w) ?? 0
            glow = try c.decodeIfPresent(Double.self, forKey: .glow); shade = try c.decodeIfPresent(Double.self, forKey: .s); side = try c.decodeIfPresent(Double.self, forKey: .o) ?? 0
            func point(_ p: [Double]) -> SIMD3<Double> { SIMD3(p[0], p[1], p[2]) }
            switch kind {
            case .loft: rings = try c.decode([[[Double]]].self, forKey: .g).map { $0.map(point) }
            case .sheet, .line: rings = [try c.decode([[Double]].self, forKey: .g).map(point)]
            case .ball: rings = [[point(try c.decode([Double].self, forKey: .g))]]
            case .deck: rings = []
            }
        }
    }
}

private func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }
private func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> { SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }

extension Fleet.Book {
    /// The sun of the chart's other pieces, from the northwest, and the eye leaning 20 degrees to the south unless a picture asks for more.
    private static let sun = SIMD3(-0.50, 0.52, 0.69) / 0.99925
    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    /// A color written out, like #c24a17.
    private static func plain(_ hex: String) -> SIMD3<Double> { let v = Int(hex.dropFirst(), radix: 16) ?? 0x808080; return SIMD3(Double(v >> 16 & 255), Double(v >> 8 & 255), Double(v & 255)) / 255 }

    /// One picture, `pixels` on a side, with the boat's middle at its center.
    func render(_ look: Fleet.Look, _ pixels: Int, heading: Int, roll: Int, night: Bool, tilt: Int = 20) -> CGImage? {
        guard let model = models[look.model], pixels > 0, let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: Self.space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let sets = paint[look.model] ?? [], own = sets.isEmpty ? [:] : sets[min(look.paint, sets.count - 1)]
        var inks: [String: SIMD3<Double>] = [:]
        for (role, hex) in base.merging(own, uniquingKeysWith: { $1 }) { inks[role] = Self.plain(hex) }
        let px = Double(pixels) * 0.74 / model.length, mid = Double(pixels) / 2, h = Double(heading) * .pi / 180, r = Double(roll) * .pi / 180
        let ch = cos(h), sh = sin(h), cr = cos(r), sr = sin(r), lean = Double(tilt) * .pi / 180, ct = cos(lean), st = sin(lean), sun = Self.sun
        func world(_ p: SIMD3<Double>) -> SIMD3<Double> { let x = p.x * cr + p.z * sr, z = p.z * cr - p.x * sr; return SIMD3(x * ch + p.y * sh, p.y * ch - x * sh, z) }
        // A bitmap context counts up from the bottom, like the chart's north.
        func seen(_ w: SIMD3<Double>) -> CGPoint { CGPoint(x: mid + w.x * px, y: mid + (w.y * ct + w.z * st) * px) }
        // On land the walls toward the eye get more light from the ground, and shadows are kept short.
        let land = model.ground == true, low = land ? 0.84 : 0.50, more = land ? 0.32 : 0.62, dusk = model.night.map { SIMD3($0[0], $0[1], $0[2]) } ?? SIMD3(0.46, 0.46, 0.534)
        func fallen(_ w: SIMD3<Double>, _ z: Double) -> CGPoint { let k = (w.z - z) / sun.z * (land ? 0.45 : 1); return seen(SIMD3(w.x - sun.x * k, w.y - sun.y * k, z)) }
        func ink(_ role: String, _ lit: Double) -> CGColor {
            var k = (inks[role] ?? Self.plain(role)) * lit; if night, role != "lamp" { k *= dusk }
            return CGColor(colorSpace: Self.space, components: [min(k.x, 1), min(k.y, 1), min(k.z, 1), 1])!
        }
        func dark(_ a: Double) -> CGColor { CGColor(colorSpace: Self.space, components: [0.02, 0.04, 0.07, a])! }
        func shape(_ p: [CGPoint], closed: Bool = true) -> CGPath { let q = CGMutablePath(); q.addLines(between: p); if closed { q.closeSubpath() }; return q }
        /// Turned one way round, so that pieces of a shadow add up where they overlap.
        func turned(_ p: [CGPoint]) -> [CGPoint] { var area = 0.0; for i in p.indices { let a = p[i], b = p[(i + 1) % p.count]; area += a.x * b.y - b.x * a.y }; return area < 0 ? p.reversed() : p }
        func fade(_ colors: [CGColor], _ at: [CGFloat]? = nil) -> CGGradient { CGGradient(colorsSpace: Self.space, colors: colors as CFArray, locations: at)! }
        let past: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        var deck: CGPath?
        func onDeck(_ body: () -> Void) { guard let deck, !land else { return }; c.saveGState(); c.addPath(deck); c.clip(); body(); c.restoreGState() }
        c.setLineCap(.round); c.setLineJoin(.round)
        /// What a loft throws on the height `z`: its two ends and everything between them.
        func shadow(_ a: [SIMD3<Double>], _ b: [SIMD3<Double>], _ z: Double) -> CGPath {
            let q = CGMutablePath(); for ring in [a, b] { q.addPath(shape(turned(ring.map { fallen($0, z) }))) }
            for i in a.indices { let j = (i + 1) % a.count; q.addPath(shape(turned([a[i], a[j], b[j], b[i]].map { fallen($0, z) }))) }
            return q
        }
        if land {        // everything's shadow in one piece, softer toward its edge
            let q = CGMutablePath(); for p in model.parts where p.kind == .loft { if let a = p.rings.first, let b = p.rings.last { q.addPath(shadow(a.map(world), b.map(world), 0)) } }
            for (wide, a) in [(2.6, 0.15), (1.3, 0.11), (0, 0.20)] {
                c.saveGState(); c.setAlpha(a); c.beginTransparencyLayer(auxiliaryInfo: nil); c.setFillColor(dark(1)); c.setStrokeColor(dark(1)); c.setLineWidth(wide * px)
                c.addPath(q); c.drawPath(using: wide > 0 ? .fillStroke : .fill); c.endTransparencyLayer(); c.restoreGState()
            }
        }
        for p in model.parts {
            switch p.kind {
            case .deck: deck = nil
            case .loft:
                let rings = p.rings.map { $0.map(world) }; guard let base = rings.first, let top = rings.last, base.count > 2 else { continue }
                if let z = p.shade {
                    onDeck {
                        c.addPath(shadow(base, top, z))
                        c.setFillColor(dark(0.42)); c.fillPath()
                    }
                }
                c.setLineWidth(0.35)        // closes the hair between two faces
                for (a, b) in zip(rings, rings.dropFirst()) {
                    let middle = a.reduce(SIMD3<Double>.zero, +) / Double(a.count)
                    for i in a.indices {
                        let j = (i + 1) % a.count; var n = cross(b[j] - a[i], b[i] - a[j]); let size = dot(n, n).squareRoot(); guard size > 1e-9 else { continue }
                        n /= size; let out = (a[i] + a[j]) / 2 - middle; if n.x * out.x + n.y * out.y < 0 { n = -n }
                        guard n.z * ct - n.y * st > 0 else { continue }        // turned away from the eye
                        let k = ink(p.color, low + more * max(0, dot(n, sun))); c.setFillColor(k); c.setStrokeColor(k)
                        c.addPath(shape([a[i], a[j], b[j], b[i]].map(seen))); c.drawPath(using: .fillStroke)
                    }
                }
                let lid = shape(top.map(seen)), box = lid.boundingBoxOfPath, d = max(box.width, box.height) * 0.28, from = CGPoint(x: box.midX - d, y: box.midY + d), to = CGPoint(x: box.midX + d, y: box.midY - d)
                let lit = low + more * max(0, dot(world(SIMD3(0, 0, 1)), sun))
                c.saveGState(); c.addPath(lid); c.clip(); c.drawLinearGradient(fade([ink(p.lid, lit * 1.10), ink(p.lid, lit * 0.92)]), start: from, end: to, options: past); c.restoreGState()
                if rings.count > 1 || top.count > 20 {        // a worn bright edge toward the light
                    c.saveGState(); c.addPath(lid); c.setLineWidth(max(px * 0.018, 0.2)); c.replacePathWithStrokedPath(); c.clip()
                    c.drawLinearGradient(fade([CGColor(colorSpace: Self.space, components: [1, 1, 1, night ? 0.16 : 0.42])!, CGColor(colorSpace: Self.space, components: [0, 0, 0, 0.25])!]), start: from, end: to, options: past); c.restoreGState()
                }
                if deck == nil, p.color != "bottom" { deck = lid }
            case .sheet:
                if p.side != 0, p.side * (sh * cr * st - sr * ct) <= 0 { continue }        // a window on the far side
                let w = p.rings[0].map(world); guard w.count > 2 else { continue }
                let n = cross(w[1] - w[0], w[w.count - 1] - w[0]), k = ink(p.color, 0.66 + 0.42 * abs(dot(n, sun)) / max(dot(n, n).squareRoot(), 1e-9))
                c.setFillColor(k); c.setStrokeColor(k); c.setLineWidth(0.5); c.addPath(shape(w.map(seen))); c.drawPath(using: .fillStroke)
            case .line:
                let w = p.rings[0].map(world), wide = p.width * px
                if let z = p.shade { onDeck { c.setStrokeColor(dark(0.34)); c.setLineWidth(wide); c.addPath(shape(w.map { fallen($0, z) }, closed: false)); c.strokePath() } }
                let s = shape(w.map(seen), closed: false)
                c.setStrokeColor(ink(p.color, 0.82)); c.setLineWidth(wide); c.addPath(s); c.strokePath()
                if p.width > 0.06 { c.saveGState(); c.translateBy(x: -wide * 0.16, y: wide * 0.16); c.setStrokeColor(ink(p.color, 1.12)); c.setLineWidth(wide * 0.4); c.addPath(s); c.strokePath(); c.restoreGState() }
            case .ball:
                let w = world(p.rings[0][0]), q = seen(w), wide = p.width * px
                func round(_ m: CGPoint, _ r: Double) -> CGRect { CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r) }
                if let z = p.shade { onDeck { c.setFillColor(dark(0.40)); c.fillEllipse(in: round(fallen(w, z), wide)) } }
                let lit = CGPoint(x: q.x - wide * 0.35, y: q.y + wide * 0.35)
                c.saveGState(); c.addEllipse(in: round(q, wide)); c.clip(); c.drawRadialGradient(fade([ink(p.color, 1.18), ink(p.color, 0.62)]), startCenter: lit, startRadius: 0, endCenter: lit, endRadius: wide * 1.5, options: past); c.restoreGState()
                if night, let glow = p.glow {
                    let k: [CGFloat] = switch p.color { case "red", "redlamp": [1, 0.2, 0.12]; case "green": [0.15, 0.9, 0.4]; case "blue": [0.25, 0.45, 1]; default: [1, 0.9, 0.65] }
                    c.saveGState(); c.setBlendMode(.plusLighter)
                    c.drawRadialGradient(fade([0.9, 0.25, 0].map { CGColor(colorSpace: Self.space, components: k + [$0])! }, [0, 0.25, 1]), startCenter: q, startRadius: 0, endCenter: q, endRadius: glow * px, options: []); c.restoreGState()
                }
            }
        }
        return c.makeImage()
    }
}
