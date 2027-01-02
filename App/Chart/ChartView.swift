import SwiftUI
import StationCore

/// Art cut from the approved chart table renders.
@MainActor
enum Art {
    /// Unpacked once and kept that way. Otherwise the phone unpacks the file again for every frame it is drawn in, which runs it hot.
    nonisolated static func load(_ name: String, _ ext: String) -> UIImage {
        guard let p = Bundle.main.path(forResource: name, ofType: ext), let i = UIImage(contentsOfFile: p) else { assertionFailure("Missing art \(name)"); return UIImage() }
        return i.preparingForDisplay() ?? i
    }
    /// Cuts a sheet into frames. Each is copied into a small picture of its own: a piece that points into the sheet unpacks the
    /// whole sheet again whenever it is drawn, which kept the processor busy whenever a boat moved.
    static func frames(_ name: String, _ columns: Int, _ rows: Int) -> [Image] {
        guard let sheet = load(name, "png").cgImage else { return [] }
        let w = sheet.width / columns, h = sheet.height / rows
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = false; format.preferredRange = .standard
        let cut = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format)
        return (0..<(columns * rows)).compactMap { n in
            guard let piece = sheet.cropping(to: CGRect(x: n % columns * w, y: n / columns * h, width: w, height: h)) else { return nil }
            return cut.image { _ in UIImage(cgImage: piece).draw(at: .zero) }.cgImage.map { Image(decorative: $0, scale: 3) }
        }
    }
    static let sea = Image(uiImage: load("sea", "png"))
    /// The printed chart of the coast being played.
    static var ground: Ground { switch Coast.now.id { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek } }
    private static let ludington = Ground(.ludington), marquette = Ground(.marquette), littlecreek = Ground(.littlecreek)
    static var chart: Image { ground.chart }
    static var water: [(at: CGRect, image: Image)] { ground.water }
    static var names: [Name] { ground.names }
    /// Where the printed chart lies, in chart points from the corner of the rules' chart. Ludington's reaches well past it on every side.
    static var sheet: CGRect { ground.sheet }
    /// The pictures on a tapped boat's page. Loaded once: that page redraws twenty times a second.
    /// The aircraft's shows its number on its side, so it goes by its name: Little Creek's is still 6033.
    static func cardAircraft(_ name: String) -> Image { name.hasSuffix("6033") ? littlecreekAircraft : aircraft }
    private static let aircraft = Image(uiImage: load("card-aircraft", "png")), littlecreekAircraft = Image(uiImage: load("littlecreek-card-aircraft", "png"))
    static let cardBoat = Image(uiImage: load("card-boat", "png")), cardKayak = Image(uiImage: load("card-kayak", "png"))
    /// The ground of the harbor, as a soft shadow, and where it lies in chart points. `make_harbor.py` prints the numbers.
    static let harbor = Image(uiImage: load("harbor-ground", "webp")), harborAt = CGRect(x: 2746.048, y: 1678.771, width: 104.379, height: 104.797)
    static let grain = Image(uiImage: load("grain", "png"))
    static let rose = Image(uiImage: load("rose", "png"))
    /// Floating pieces: every heading has five frames, rolled from one side to the other. See `SeaLook`.
    static let wake = frames("wake", 16, 1)
    /// The lettering of a place name, which stays one size. It is set in type once, as a picture that sits with its anchor on `at`, in chart points.
    struct Name {
        let mark: ChartMark, image: Image, at: CGPoint, size: CGSize, anchor: CGPoint, zoom: Double
        /// Towns stand in small capitals beside their harbor, points in italics to the right of their light, and lakes and islands in the middle of themselves.
        @MainActor init?(_ m: ChartMark, on chart: SeaChart) {
            guard let label = m.lettering, let zoom = m.showsFrom else { return nil }
            let p = chart.position(latitude: m.latitude, longitude: m.longitude), lines = label.components(separatedBy: "\n"), n = CGFloat(lines.map(\.count).max() ?? 0), left = m.side == "left"
            let font: UIFont?, start: CGPoint
            switch m.kind {
            // Beside the tower, on its seaward side. A dwelling reaches farther to the left.
            case .light: font = UIFont(name: "IM_FELL_English_Italic", size: 12); start = CGPoint(x: left ? -20 : 13, y: -14); size = CGSize(width: 24 + 6.5 * n, height: 34); anchor = CGPoint(x: left ? size.width : 0, y: 26)
            case .town: font = UIFont(name: "IM_FELL_English_SC", size: 15); size = CGSize(width: 14 + 8.2 * n, height: 30); anchor = CGPoint(x: left ? size.width : 0, y: 28); start = CGPoint(x: left ? -10 : 10, y: -10)
            case .point: font = UIFont(name: "IM_FELL_English_Italic", size: 14); start = m.offset.map { CGPoint(x: $0[0], y: $0[1]) } ?? CGPoint(x: 12, y: -4); size = CGSize(width: start.x + 4 + 7 * n, height: 30); anchor = CGPoint(x: 2, y: 20)
            case .area: font = UIFont(name: "IM_FELL_English_Italic", size: 12); size = CGSize(width: 12 * n, height: 34); anchor = CGPoint(x: size.width / 2, y: 14); start = .zero
            case .airport: font = UIFont(name: "IM_FELL_English_Italic", size: 12); start = m.offset.map { CGPoint(x: $0[0], y: $0[1]) } ?? CGPoint(x: 10, y: 4); size = CGSize(width: start.x + 12 + 6.5 * n, height: 36); anchor = CGPoint(x: 8, y: 14)
            }
            guard let font else { assertionFailure("Missing type for \(m.id)"); return nil }
            mark = m; self.zoom = zoom; at = CGPoint(x: (p.x - chart.corner.x) * Viewport.base, y: (chart.corner.y - p.y) * Viewport.base)
            let format = UIGraphicsImageRendererFormat(), type: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(Ink.print)], middle = m.kind == .area; format.scale = 3; format.opaque = false; format.preferredRange = .standard
            let foot = anchor
            image = Image(uiImage: UIGraphicsImageRenderer(size: size, format: format).image { c in
                if m.kind == .airport { Self.runways(c.cgContext, at: foot) }
                for (i, l) in lines.enumerated() {
                    let w = (l as NSString).size(withAttributes: type).width, x = foot.x + start.x - (middle ? w / 2 : left ? w : 0)
                    (l as NSString).draw(at: CGPoint(x: x, y: foot.y + start.y + CGFloat(i) * (m.kind == .light ? 13.5 : 12) - font.ascender), withAttributes: type)
                }
            })
        }
        /// An airfield: a ring with its two runways across it.
        private static func runways(_ c: CGContext, at p: CGPoint) {
            c.setStrokeColor(UIColor(Ink.print).cgColor); c.setLineWidth(1); c.strokeEllipse(in: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
            c.setLineWidth(1.8); for d in [CGPoint(x: 7, y: 1.5), CGPoint(x: -3, y: 6)] { c.move(to: CGPoint(x: p.x - d.x, y: p.y - d.y)); c.addLine(to: CGPoint(x: p.x + d.x, y: p.y + d.y)) }; c.strokePath()
        }
    }
    static let panel = [false: Image(uiImage: load("panel-day", "jpg")), true: Image(uiImage: load("panel-night", "jpg"))]
}

/// One coast's printed chart. `tools/chart/make_chart.py` draws the files. Ludington's have plain names, and every other coast's start with its own.
struct Ground {
    let chart: Image, water: [(at: CGRect, image: Image)], names: [Art.Name], sheet: CGRect, soundings: [Sounding]
    /// The coast's lights and where they stand, from north to south, so that a nearer tower covers one behind it.
    let lights: [(mark: ChartMark, at: Vec)]

    static func prefix(_ c: Coast.ID) -> String { c == .ludington ? "" : "\(c.rawValue)-" }
    static func name(_ c: Coast.ID) -> String { c.rawValue }
    /// Which squares of each chart the phone draws by itself, and where the whole chart lies.
    static let sheets: [Coast.ID: DrawnChart.Sheet] = Dictionary(uniqueKeysWithValues: [.ludington, .marquette, .littlecreek].compactMap { c in read(prefix(c) + "sheet").map { (c, $0) } })
    @MainActor init(_ c: Coast.ID) {
        let p = Self.prefix(c), s = Self.sheets[c], squares: Squares? = c == .ludington ? Self.read(p + "water-squares") : nil
        lights = ChartMark.all(c).filter { $0.kind == .light }.map { ($0, Coast.byID(c).chart.position(latitude: $0.latitude, longitude: $0.longitude)) }.sorted { $0.1.y > $1.1.y }
        sheet = CGRect(x: s?.x ?? 0, y: s?.y ?? 0, width: s?.width ?? 1, height: s?.height ?? 1)
        chart = Image(uiImage: Art.load(c == .ludington ? "chart-whole" : p + "chart-0-0-0", "heic"))
        water = squares.map { Self.packed(p + "water-squares", $0.squares) } ?? Self.squares(p + "water-mask", sheet.size)
        names = ChartMark.all(c).compactMap { Art.Name($0, on: Coast.byID(c).chart) }
        let rows: [[Double]] = Self.read(p + "soundings") ?? []
        soundings = rows.map { Sounding(x: $0[0], y: $0[1], fathoms: Int($0[2]), feet: Int($0[3]), zoom: $0[4]) }
    }
    private struct Squares: Decodable { let squares: [[Double]] }
    private static func read<T: Decodable>(_ name: String) -> T? {
        guard let u = Bundle.main.url(forResource: name, withExtension: "json"), let d = try? Data(contentsOf: u), let v = try? JSONDecoder().decode(T.self, from: d) else { assertionFailure("Missing \(name)"); return nil }
        return v
    }
    /// The same squares when the tool has cut them already: only those with a shore are in the picture, and all the others are plain water.
    @MainActor private static func packed(_ file: String, _ rows: [[Double]]) -> [(at: CGRect, image: Image)] {
        guard let sheet = Art.load(file, "png").cgImage else { return [] }
        let side = 260, across = sheet.width / side
        func cut(_ draw: (CGContext) -> Void) -> Image? {
            guard let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
            draw(c); return c.makeImage().map { Image(decorative: $0, scale: 1) }
        }
        let all = CGRect(x: 0, y: 0, width: side, height: side), open = cut { $0.setFillColor(gray: 1, alpha: 1); $0.fill(all) }
        return rows.compactMap { r in
            let n = Int(r[2]), image = n < 0 ? open : sheet.cropping(to: all.offsetBy(dx: CGFloat(n % across * side), dy: CGFloat(n / across * side))).flatMap { p in cut { $0.draw(p, in: all) } }
            return image.map { (CGRect(x: r[0] - 2, y: r[1] - 2, width: 260, height: 260), $0) }
        }
    }
    /// The open water, white on black, in squares placed in chart points. The phone converts a picture this big again for every
    /// frame of the waves, so only the squares on the screen are drawn. Each overlaps the next a little, so no seam shows.
    @MainActor private static func squares(_ file: String, _ printed: CGSize) -> [(at: CGRect, image: Image)] {
        guard let whole = Art.load(file, "png").cgImage else { return [] }
        let side = 256, lap = 2, k = printed.width / CGFloat(whole.width), all = CGRect(x: 0, y: 0, width: whole.width, height: whole.height)
        return stride(from: 0, to: whole.height, by: side).flatMap { y in stride(from: 0, to: whole.width, by: side).compactMap { x in
            let r = CGRect(x: x - lap, y: y - lap, width: side + 2 * lap, height: side + 2 * lap).intersection(all)
            guard let piece = whole.cropping(to: r), let c = CGContext(data: nil, width: Int(r.width), height: Int(r.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
            c.draw(piece, in: CGRect(origin: .zero, size: r.size))
            return c.makeImage().map { (CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k), Image(decorative: $0, scale: 1)) }
        } }
    }
}

/// Where the chart sits under the glass.
struct Viewport: Equatable {
    /// Points per metre at zoom 1, from the approved picture: 48.5 points to a nautical mile.
    static let base = 48.5 / Unit.nm
    /// As near as the chart goes: a phone's width is then about 800 metres. Past 4 Ludington's chart is drawn from shapes, see `CloseChart`.
    /// Another coast has only its printed chart, whose shoreline is measured every 50 metres and would show corners any nearer than 5.
    static var closest: Double { Coast.now.id == .ludington ? 40 : 5 }
    var center = Place.harborEntrance + Vec(7000 * Coast.now.seaward, 5200)
    var zoom = 1.0
    var scale: Double { Self.base * zoom }
    func point(_ p: Vec, _ s: CGSize) -> CGPoint { CGPoint(x: s.width / 2 + (p.x - center.x) * scale, y: s.height / 2 - (p.y - center.y) * scale) }
    func position(_ q: CGPoint, _ s: CGSize) -> Vec { Vec(center.x + (q.x - s.width / 2) / scale, center.y - (q.y - s.height / 2) / scale) }
    /// Fit these places in the window with some room round them, and never less than `least` metres across.
    /// `top` and `bottom` are covered by bars, so the points go between them.
    mutating func show(_ p: [Vec], least: Double, in s: CGSize, top: CGFloat = 0, bottom: CGFloat = 0) {
        let x = p.map(\.x), y = p.map(\.y); guard let l = x.min(), let r = x.max(), let b = y.min(), let t = y.max() else { return }
        center = Vec((l + r) / 2, (b + t) / 2)
        zoom = min(max(min(s.width / (max(r - l, least) * 1.35), (s.height - top - bottom) / (max(t - b, least) * (top > 0 ? 1.2 : 1.4))) / Self.base, 0.3), 26)
        center.y += Double(top - bottom) / (2 * scale)
        settle(s)
    }
    /// True when all of these are on the screen already, clear of its edges and of a bar along the top.
    func holds(_ p: [Vec], in s: CGSize, top: CGFloat = 0) -> Bool {
        let window = CGRect(x: 24, y: 24 + top, width: max(s.width - 48, 1), height: max(s.height - 48 - top, 1))
        return p.allSatisfy { window.contains(point($0, s)) }
    }
    /// An event brings its places into view. It never pulls the player out of a closer view that already shows them.
    mutating func turn(to p: [Vec], least: Double, in s: CGSize, top: CGFloat = 0) {
        var v = self; v.show(p, least: least, in: s, top: top)
        if v.zoom > zoom || !holds(p, in: s, top: top) { self = v }
    }
    /// Keep paper under the whole window.
    mutating func settle(_ s: CGSize) {
        // Ludington's chart lies on a wide one of the lakes. Elsewhere the paper ends with the printed chart.
        let c = SeaChart.now, k = Self.base, r = Coast.now.id == .ludington ? WideChart.edge : CGRect(x: 0, y: 0, width: (c.width - 60) * k, height: c.height * k)
        let left = c.corner.x + r.minX / k, top = c.corner.y - r.minY / k, wide = r.width / k, high = r.height / k
        zoom = min(max(zoom, max(s.width / r.width, s.height / r.height) * 1.002), Self.closest)
        let w = s.width / 2 / scale, h = s.height / 2 / scale
        center.x = min(max(center.x, left + w), left + wide - w); center.y = min(max(center.y, top - high + h), top - h)
    }
}

enum Ink {
    static let red = Color(red: 0.525, green: 0.125, blue: 0.06), blue = Color(red: 0.063, green: 0.16, blue: 0.415), black = Color(red: 0.09, green: 0.094, blue: 0.106)
    static let print = Color(red: 0.137, green: 0.114, blue: 0.094)
    static let orange = Color(red: 0.93, green: 0.45, blue: 0.09)
    /// The boats that belong to someone else.
    static let gray = Color(red: 0.70, green: 0.72, blue: 0.74)
    /// Aircraft, and nothing else: violet, light for its launch timer and its orders on the radio, and dark enough to read on paper for its name,
    /// its tracks and the rings of its range. Through build 19 the dark one was a blue too near the ink of 29500.
    static let air = Color(red: 0.79, green: 0.65, blue: 0.98), range = Color(red: 0.46, green: 0.09, blue: 0.62)
    /// For the aircraft's name and tracks. Darker on the dimmed paper at night, where the daytime one is hard to read.
    static func aircraft(_ night: Bool) -> Color { night ? Color(red: 0.33, green: 0.03, blue: 0.48) : range }
    /// The ring around whatever was tapped.
    static let chosen = Color(red: 1, green: 0.82, blue: 0.25)
    static let paper = Color(red: 0.93, green: 0.88, blue: 0.78)
    /// What bright marks are multiplied by at night (Heather: "Orange count down should dull slightly at night"). Black on the orange keeps a contrast above 4.5 to 1.
    static let dusk = Color(red: 0.86, green: 0.85, blue: 0.83)
}
extension Font {
    static func plot(_ size: CGFloat, bold: Bool = false) -> Font { .custom(bold ? "DINishVS-SemiBold" : "DINishVS-Medium", fixedSize: size) }
    static func printed(_ size: CGFloat) -> Font { .custom("IM_FELL_English_Roman", fixedSize: size) }
    static func radio(_ size: CGFloat, bold: Bool = false) -> Font { .custom(bold ? "BarlowSemiCondensed-SemiBold" : "BarlowSemiCondensed-Medium", fixedSize: size) }
}

/// The chart under the glass. It is drawn as wide as `full`, behind the radio, but the window to look through is `size`.
struct ChartView: View {
    let size: CGSize, full: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var lessMotion
    @State private var view = Viewport()
    @State private var dragStart: Viewport?
    @State private var pinchStart: Viewport?
    private enum Grab { case chart, plan, aircraft(from: Vec, was: Vec), corner(about: Vec, from: Double, heading: Double) }
    @State private var grab = Grab.chart
    /// Where the finger is while it turns the plan.
    @State private var turningAt: CGPoint?
    /// The view before the chart opened up for a caller, and the one it opened to.
    @State private var beforeCall: (was: Viewport, now: Viewport)?
    /// Where the followed boat was when the chart last slid.
    @State private var slidFor: Vec?

    // In four parts: the compiler gives up on one chain this long.
    var body: some View {
        watchingTheCase
        .accessibilityElement()
        .accessibilityLabel(Coast.now.id == .ludington ? "Chart of Lake Michigan off Ludington" : Coast.now.id == .marquette ? "Chart of Lake Superior off Marquette" : "Chart of the mouth of Chesapeake Bay")
        .accessibilityValue(spokenSummary)
        .accessibilityIdentifier("chart")
        // The sheet is as wide as the phone and lies under the radio too, so the signs start from its left edge, not its middle.
        // They come after the chart's own description, so VoiceOver finds each of them too.
        .overlay(alignment: .topLeading) { EdgeMarks(view: view, size: size, night: model.isNight(system: scheme == .dark)) { p in move { $0.center = p; $0.settle(size) }; model.centered = false } }
    }
    private var touched: some View {
        ChartSheet(view: view, size: size, full: full, model: model, night: model.isNight(system: scheme == .dark), still: still)
        .overlay(alignment: .topLeading) { if let q = turningAt, let d = model.draft { angle(d, q) } }
        .contentShape(Rectangle())
        .gesture(drag.simultaneously(with: pinch))
        .onTapGesture(count: 2) { look(at: .search) }
        .onTapGesture { q in tap(q) }
    }
    private func tap(_ q: CGPoint) {
        if model.screen == .plan { moveDraft(to: view.position(q, size)) }
        else if let d = model.countdownSpots.first(where: { $0.box.insetBy(dx: -4, dy: -4).contains(q) }) { goTo(d.ship, d.at) }
        else if let s = model.ship(near: view.position(q, size), reach: 26 / view.scale, beside: Vec(27, 9) * (1 / view.scale)) { model.show(s) }
        else if WeatherStation.all(Coast.now.id).contains(where: { $0.position.distance(to: view.position(q, size)) < 26 / view.scale }) { model.showAirports() }
        else if Coast.now.id == .ludington, view.position(q, size).distance(to: Place.airStation) < 30 / view.scale { model.showsRange.toggle() }
    }
    private var watchingTheView: some View {
        touched
        .onChange(of: view.zoom, initial: true) { model.towLength = max(60, 48 / view.scale) }
        .onChange(of: model.followedPosition) { _, new in follow(new) }
        .onChange(of: hornsInSight, initial: true) { _, new in model.hornsInSight = new }
        .onAppear { look(at: model.focus, slowly: false); if model.isPlanning { showPlan() }; keepInSight(); zoomForPictures() }
    }
    private var watchingTheCase: some View {
        watchingTheView
        .onChange(of: model.game?.state.seed) { look(at: model.focus, slowly: false) }
        .onChange(of: model.review) { look(at: .search) }
        .onChange(of: model.recenterTaps) { look(at: model.centered ? .search : model.focus, tapped: true) }
        // An event moves the chart, but never out from under a finger or a plan being drawn. The key then glows instead.
        .onChange(of: model.events) { if model.isFollowing { model.centered = false } else if dragStart == nil, pinchStart == nil, !model.isPlanning { look(at: model.focus) } else { model.centered = false } }
        .onChange(of: model.caller) { _, who in if let who { open(to: who) } else { closeAfterCall() } }
        .onChange(of: model.isPlanning) { _, on in if on { showPlan() } }
        // The bars along the top and bottom need room, so the plan moves between them.
        .onChange(of: model.planFor) { if model.isPlanning { showPlan() } }
        .onChange(of: model.draft?.kind) { old, new in if old != nil, new != nil, model.radioIsAway { showPlan() } }
        .onChange(of: model.draft?.around == nil) { if model.draft?.around != nil { showPlan() } }
        // The chart stays put on the table while the radio slides over it.
        .onChange(of: size) { old, new in view.center.x += Double(new.width - old.width) / (2 * view.scale); view.settle(size); if model.radioIsAway, model.isPlanning { showPlan() }; keepInSight() }
        .onChange(of: model.isFollowing) { keepInSight() }
    }

    /// The chart slides under the boat, so it stays where it was on the screen. It moves a whole pixel at a time,
    /// because every slide draws the entire chart again.
    private func follow(_ p: Vec?) {
        guard let p, let from = slidFor, from.distance(to: p) < 3000, dragStart == nil, pinchStart == nil, !model.isPlanning else { slidFor = p; return }
        guard from.distance(to: p) * view.scale >= 1.0 / 3 else { return }
        view.center += p - from; view.settle(size); slidFor = p
    }
    /// The boat being followed comes back into sight when the radio slides over it.
    private func keepInSight() {
        guard let p = model.followedPosition, !CGRect(origin: .zero, size: size).insetBy(dx: 60, dy: 50).contains(view.point(p, size)) else { return }
        move { $0.center = p; $0.settle(size) }
    }
    /// The fog horns near enough on the screen to be heard, and how loud each is: louder the closer the chart is.
    private var hornsInSight: [String: Double] {
        guard let w = model.game?.state.weather, w.visibilityNM < Horn.fog, SeaLook.landmarks(view.zoom) < 1 else { return [:] }
        let window = CGRect(origin: .zero, size: size), loud = (SeaLook.smooth(1.5, 5, view.zoom) * 10).rounded() / 10
        return Dictionary(Art.ground.lights.filter { $0.mark.horn != nil && $0.mark.isAway != true && window.contains(view.point($0.at, size)) }.map { ($0.mark.id, loud) }, uniquingKeysWith: { a, _ in a })
    }
    private var still: Bool { lessMotion || ProcessInfo.processInfo.isLowPowerModeEnabled }
    private func move(slowly: Bool = true, _ change: (inout Viewport) -> Void) {
        var v = view; change(&v)
        if slowly, !lessMotion { withAnimation(.easeInOut(duration: 0.6)) { view = v } } else { view = v }
    }
    private func look(at f: Focus, slowly: Bool = true, tapped: Bool = false) {
        guard let (p, least) = model.places(f) else { if model.game == nil { move(slowly: slowly) { $0 = Viewport(); $0.settle(size) } }; return }
        let top: CGFloat = f == .assigned && model.game?.launchCountdown != nil ? 46 : 0        // a countdown stands above the station
        move(slowly: slowly) { if slowly, !tapped { $0.turn(to: p, least: least, in: size, top: top) } else { $0.show(p, least: least, in: size, top: top) } }
        model.centered = f == model.focus
    }
    /// Someone out of view is calling, so the chart shows them and the scene together.
    private func open(to who: Ship) {
        guard let p = model.sceneWith(who), !model.isFollowing, dragStart == nil, pinchStart == nil, !model.isPlanning, model.review == nil, !view.holds([p[0]], in: size) else { return }
        let was = beforeCall.flatMap { $0.now == view ? $0.was : nil } ?? view
        var now = view; now.show(p, least: 700, in: size); move { $0 = now }; beforeCall = (was, now)
    }
    /// Back to the view from before, unless the chart has moved since.
    private func closeAfterCall() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard model.caller == nil, let b = beforeCall else { return }
            beforeCall = nil; if view == b.now, dragStart == nil, pinchStart == nil, !model.isPlanning { move { $0 = b.was } }
        }
    }
    /// A tap on a countdown goes to the crew getting ready: to its boat and page if it has them, or else to where it will leave from.
    private func goTo(_ s: Ship?, _ p: Vec) {
        if let s, model.game?.card(s) != nil { model.show(s) }
        move { $0.center = p; $0.settle(size) }; model.centered = false
    }
    private func showPlan() {
        guard model.game != nil, let d = model.draft else { return }
        let p = model.track(model.flown(d)).points + model.aircraftDraft, away = model.radioIsAway
        move { $0.show(p, least: model.game?.state.kind?.isClose == true ? 800 : away ? 3000 : 6000, in: size, top: away ? Planner.topBar : 0, bottom: away ? Planner.bottomBar : 0) }; model.centered = false
    }
    /// "-zoom 1.25" for screenshots: the boat, that close. "-west" and "-south" look that many metres to one side of it.
    private func zoomForPictures() {
        #if DEBUG
        let z = UserDefaults.standard.double(forKey: "zoom")
        if z > 0, let g = model.game { view.zoom = z; view.center = g.state.boat.position + Vec(-UserDefaults.standard.double(forKey: "west"), -UserDefaults.standard.double(forKey: "south"))
            // "-place 43.2273,-86.3465" looks there instead.
            if let p = UserDefaults.standard.string(forKey: "place")?.split(separator: ",").compactMap({ Double($0) }), p.count == 2 { view.center = SeaChart.now.position(latitude: p[0], longitude: p[1]) }
            view.settle(size) }
        #endif
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { g in
                if dragStart == nil {
                    dragStart = view
                    grab = grabbed(g.startLocation)
                }
                guard let d = dragStart, pinchStart == nil else { return }
                switch grab {
                case .plan: moveDraft(to: view.position(g.location, size)); return
                case .aircraft(let from, let was): let p = view.position(g.location, size); model.aircraftHeld = p; model.moveAircraft(to: was + p - from); return
                case .corner(let c, let from, let heading):
                    let before = model.draft?.heading ?? 0
                    model.turn(to: heading + c.bearing(to: view.position(g.location, size)) - from); turningAt = g.location
                    if let now = model.draft?.heading, Int(now / 10) != Int(before / 10) { UISelectionFeedbackGenerator().selectionChanged() }
                    return
                case .chart: model.centered = false; model.isFollowing = false
                }
                view.center = d.center + Vec(-g.translation.width / d.scale, g.translation.height / d.scale); view.settle(size)
            }
            .onEnded { _ in dragStart = nil; grab = .chart; turningAt = nil; if let p = model.aircraftHeld { model.aircraftLeft = p; model.aircraftHeld = nil } }
    }
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { g in
                if pinchStart == nil { pinchStart = view; model.centered = false; turningAt = nil; model.aircraftHeld = nil }
                guard let p = pinchStart else { return }
                let fixed = p.position(g.startLocation, size)
                view.zoom = p.zoom * g.magnification; view.settle(size)
                let now = view.position(g.startLocation, size); view.center += fixed - now; view.settle(size)
            }
            .onEnded { _ in pinchStart = nil; dragStart = nil }
    }
    private func moveDraft(to p: Vec) {
        if model.movePlan(to: p, reach: 22 / Double(view.scale)) { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
    }
    /// What a finger landing here takes hold of: the nearest corner, the plan's ring, the aircraft's, or the chart.
    private func grabbed(_ q: CGPoint) -> Grab {
        guard model.screen == .plan, let d = model.draft, model.game != nil else { return .chart }
        let track = model.track(d)
        func far(_ p: Vec) -> CGFloat { let a = view.point(p, size); return hypot(a.x - q.x, a.y - q.y) }
        let ring = far(d.center), near = d.corners.min { far(track.points[$0]) < far(track.points[$1]) }
        let air = model.aircraftRing(view, size).map { hypot($0.x - q.x, $0.y - q.y) } ?? .infinity
        if let was = d.around, air < 40, air < ring, air < (near.map { far(track.points[$0]) } ?? .infinity) { return .aircraft(from: view.position(q, size), was: was) }
        // Turn about the middle as it will be when the boat reaches that corner.
        if let k = near, far(track.points[k]) < 32, far(track.points[k]) < ring { let c = track.centers[k]; return .corner(about: c, from: c.bearing(to: view.position(q, size)), heading: d.heading) }
        return ring < 40 ? .plan : .chart
    }
    /// The first leg's heading, just above the finger.
    private func angle(_ d: SearchPlan, _ q: CGPoint) -> some View {
        VStack(spacing: -2) { Text("FIRST LEG").font(.radio(11, bold: true)).opacity(0.8); Text(String(format: "%03d°", Int(d.heading.rounded()) % 360)).font(.radio(28, bold: true)).monospacedDigit() }
            .foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 5).background(Ink.blue, in: RoundedRectangle(cornerRadius: 8))
            .position(x: min(max(q.x, 56), size.width - 56), y: q.y > (model.radioIsAway ? Planner.topBar + 100 : 110) ? q.y - 66 : q.y + 72).allowsHitTesting(false)
    }
    private var spokenSummary: String {
        guard let g = model.game else { return "No case open" }
        let k = Clock.coordinate(g.kayak.position), isKayak = (g.state.kind ?? .kayak) == .kayak, l = g.sceneLabel
        var s = isKayak ? "Kayak found at \(k.0) north, \(k.1) west. " : "\(l.title.capitalized), \(l.second.lowercased())" + (SeaChart.now.contains(g.kayak.position) ? ", \(k.0) north, \(k.1) west. " : ". ")
        if !g.isReached, let d = g.datum { let c = Clock.coordinate(d); s += "Best estimate\(isKayak ? " of the paddler" : ""), \(c.0) north, \(c.1) west. " }
        s += "Boat \(Script.shown("29500")) is \(g.state.boat.isOut ? "out, heading \(Int(g.state.boat.heading))" : "at the station")."
        for p in g.helperCountdowns { s += " \(p.owner.name.capitalized) leaves the harbor in \(Int((p.seconds / 60).rounded(.up))) minutes." }
        if let f = g.finder { s += Script.shown(f.isHere ? " Second Wind is with the kayak." : " Second Wind last reported beside the kayak at \(Clock.text(f.heard)).") }
        if let k = g.contacts.last { let c = Clock.coordinate(k.position); s += k.what.map { " \(k.by) \(k.isHearsay ? "reported" : "found") \($0)." } ?? " \(k.by) sees something in the water at \(c.0) north, \(c.1) west." }
        for v in g.landVehicles where v.kind == .ambulance { s += " \(v.title.capitalized), \(v.second.prefix(1).lowercased() == "a" ? v.second.lowercased() : v.second)." }
        for v in g.landVehicles where v.kind != .ambulance { s += " \(v.title.capitalized): \(v.second.lowercased())." }
        if let l = g.lead { s += " The aircraft is guiding the boat in, bearing \(Int(l.bearing.rounded())), \(String(format: "%.1f", l.miles)) nautical miles." }
        if model.isPlanning, model.planFor != .boat { s += " Planning a search for \(model.planFor.name)." }
        if model.isPlanning, model.draft?.around != nil { s += " The aircraft searches the water around this plan." }
        for a in g.assetCountdowns { s += " \(a.name.capitalized) leaves in \(Int((a.seconds / 60).rounded(.up))) minutes." }
        for a in g.shownAssets { s += " \(a.name.capitalized): \(g.note(a).lowercased())." }
        if let h = Art.ground.lights.first(where: { model.hornsInSight[$0.mark.id] != nil }) { s += " Fog horn sounding at \(h.mark.name)." }
        for p in g.helpers { s += " \(p.owner.name.capitalized) is out, heading \(Int(p.heading))." }
        if model.showsRadar, let r = model.sky.ready[.radar] { s += " Radar at \(Clock.text(r.ask.time)) shows \(r.hasRain ? "rain" : "no rain") within 100 nautical miles." }
        if let w = model.chartWind, w.isSeas { if let n = w.sky.seas(at: Coast.now.entrance, taken: w.time) { s += " The sea map of \(Clock.text(w.time)) has waves of \(n) feet off the harbor." } }
        else if let w = model.chartWind { let b = w.sky.wind(at: Coast.now.entrance, taken: w.time); s += " The wind map of \(Clock.text(w.time)) has \(b.knots) knots from \(Int(b.from.rounded())) degrees off the harbor." }
        if model.showsWeather { for m in model.metars { s += " \(m.station.name) at \(Clock.text(m.time)): \(m.category.words)." } }
        return s
    }
}
