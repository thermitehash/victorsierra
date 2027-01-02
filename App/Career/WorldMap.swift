import SwiftUI
import StationCore

/// The window on the world that `tools/world/make_world.py` draws. The numbers must match the script.
struct WorldView: Equatable {
    static let art = CGSize(width: 4412, height: 2800), west = 131.0, east = 379.0, north = 71.0
    /// How close the map opens: from Asia's coast to the middle of the Atlantic, so the stations have room. Everything that depends on the zoom is counted from there.
    static let open = 1.32
    /// 1 fits the whole map to the window. The middle is in pixels of the picture.
    var zoom = open, middle = CGPoint(x: 2100, y: 956)        // from Alaska down to Guam, with America in the middle
    /// How much of the window's right side a page covers, in points. The map can be moved further, so what is behind the page can be brought out.
    var aside = 0.0
    /// About 300 km across on a phone: one station and its coast.
    static let closest = 52.8

    private static func rise(_ lat: Double) -> Double { log(tan(.pi / 4 + lat * .pi / 360)) * 180 / .pi }
    static func pixel(latitude: Double, longitude: Double) -> CGPoint {
        let k = art.width / (east - west), lon = longitude < 100 ? longitude + 360 : longitude
        return CGPoint(x: (lon - west) * k, y: (rise(north) - rise(latitude)) * k)
    }
    /// All the way out there are only symbols. A step closer, each has its name. The rest is on the page that a tap opens.
    var hasNames: Bool { zoom >= 1.5 * Self.open }
    func scale(_ s: CGSize) -> Double { max(s.width / Self.art.width, s.height / Self.art.height) * zoom }
    func point(_ p: CGPoint, _ s: CGSize) -> CGPoint { let k = scale(s); return CGPoint(x: s.width / 2 + (p.x - middle.x) * k, y: s.height / 2 + (p.y - middle.y) * k) }
    /// Zooms while the place under a point of the window, such as the middle of two fingers, stays where it is.
    mutating func zoom(by m: Double, about p: CGPoint, _ s: CGSize) {
        let a = scale(s), x = p.x - s.width / 2, y = p.y - s.height / 2; zoom = min(max(zoom * m, 1), Self.closest); let b = scale(s)
        middle.x += x / a - x / b; middle.y += y / a - y / b; settle(s)
    }
    /// The part of the picture that shows in a window this wide and high, the space behind the radio included. `more` adds to each side.
    func part(_ s: CGSize, full: CGSize, more: Double = 0) -> CGRect {
        let k = scale(s), w = full.width / k, h = full.height / k
        return CGRect(x: middle.x - s.width / 2 / k, y: middle.y - s.height / 2 / k, width: w, height: h).insetBy(dx: -w * more, dy: -h * more).intersection(CGRect(origin: .zero, size: Self.art))
    }
    /// Moves a place out from under the page beside the map, or back in from an edge. `room` is what its name needs on its right.
    mutating func show(_ p: CGPoint, _ s: CGSize, room: Double = 40) {
        let q = point(p, s), left = 110.0, right = max(s.width - aside - room, left + 1), top = 50.0, bottom = s.height - 50, k = scale(s)
        middle.x += (q.x - min(max(q.x, left), right)) / k; middle.y += (q.y - min(max(q.y, top), bottom)) / k; settle(s)
    }
    /// Keeps the picture covering the whole window.
    mutating func settle(_ s: CGSize) {
        zoom = min(max(zoom, 1), Self.closest)
        let k = scale(s), w = s.width / 2 / k, h = s.height / 2 / k
        middle.x = min(max(middle.x, w), Self.art.width - w + aside / k); middle.y = min(max(middle.y, h), Self.art.height - h)
    }
}

/// Where each label sits beside its marker, in points, so none cover each other when they first appear.
struct Spot: Equatable {
    let x: CGFloat, y: CGFloat, isLeft: Bool, nudge: CGSize, stays: Bool
    /// `nudge` moves a marker clear of its neighbors at the widest view. It goes back to its true place as you come closer. One that `stays` does so much later.
    init(_ x: CGFloat, _ y: CGFloat, left: Bool = false, nudge: CGSize = .zero, stays: Bool = false) { self.x = x; self.y = y; isLeft = left; self.nudge = nudge; self.stays = stays }
    static func of(_ id: Posting.ID) -> Spot {
        switch id {
        case .ludington: Spot(-34, 18, left: true)
        case .chesapeake: Spot(12, -5)
        case .newEngland: Spot(12, -9)
        case .florida: Spot(14, 3)
        case .pugetSound: Spot(-12, -7, left: true, nudge: CGSize(width: 3, height: -5))
        case .iceTug: Spot(20, -40, nudge: CGSize(width: 4, height: 2))
        case .guam: Spot(12, 0)
        case .columbiaBar: Spot(-12, 14, left: true, nudge: CGSize(width: -3, height: 5))
        case .alaskaTender: Spot(-12, 6, left: true)
        case .mackinaw: Spot(-24, -56, left: true, nudge: CGSize(width: 5, height: -8))        // three lines, clear of the event at Marquette
        case .oceanCutter: Spot(12, 8, nudge: CGSize(width: 0, height: 15), stays: true)         // its home port is beside the bay's station
        case .alaska: Spot(12, -14)
        case .alabama: Spot(-12, 2, left: true)
        case .largeCutter: Spot(-12, 9, left: true)
        }
    }
    static func of(_ id: SpecialEvent.ID) -> Spot {
        switch id { case .novemberStorm: Spot(14, -10, nudge: CGSize(width: 12, height: -23), stays: true) }
    }
    /// Close in, neighbors are far apart, so the name stands right beside its marker without a line.
    var near: Spot { Spot(isLeft ? -13 : 13, 0, left: isLeft) }
    static func of(event c: Coast.ID) -> Spot {
        switch c {
        case .marquette: Spot(-13, -6, left: true, nudge: CGSize(width: -12, height: -4))      // clear of the Great Lakes' other markers
        case .falmouth: Spot(-13, 0, left: true)           // near the picture's right edge
        default: Spot(13, 0)
        }
    }
    func place(_ p: CGPoint, zoom: Double) -> CGPoint { let z = zoom / WorldView.open, k = stays ? min(max(2 - z / 10, 0), 1) : min(max(2 - z, 0), 1); return CGPoint(x: p.x + nudge.width * k, y: p.y + nudge.height * k) }
}

/// The marks on the world map. The shape says what it is, and the color repeats it.
enum WorldMark: CaseIterable {
    case station, ship, final, event, special
    static let radius: CGFloat = 6.5
    static let here = Color(red: 0.91, green: 0.38, blue: 0.165), paper = Color(red: 0.945, green: 0.915, blue: 0.845)
    /// Softer at night, but still easy to read.
    static func shade(_ isNight: Bool) -> Color { Color(white: isNight ? 0.72 : 1) }
    init(_ p: Posting) { self = p.isFinal ? .final : p.isShip ? .ship : .station }
    var ink: Color {
        switch self {
        case .station: Ink.blue
        case .ship: Color(red: 0.0, green: 0.40, blue: 0.38)
        case .final: Color(red: 0.55, green: 0.36, blue: 0.0)
        case .event: Color(red: 0.70, green: 0.14, blue: 0.435)
        case .special: Color(red: 0.36, green: 0.20, blue: 0.62)
        }
    }
    /// Drawn round zero.
    var path: Path {
        let r = Self.radius
        func shape(_ corners: [(CGFloat, CGFloat)]) -> Path { Path { $0.addLines(corners.map { CGPoint(x: $0.0 * r, y: $0.1 * r) }); $0.closeSubpath() } }
        switch self {
        case .station: return Path(ellipseIn: CGRect(x: -r * 0.85, y: -r * 0.85, width: r * 1.7, height: r * 1.7))
        case .ship: return shape([(0, -1), (0.95, 0.75), (-0.95, 0.75)])
        case .final: return shape((0..<10).map { (i: Int) -> (CGFloat, CGFloat) in let a = CGFloat(i) * .pi / 5, d: CGFloat = i % 2 == 0 ? 1.2 : 0.55; return (sin(a) * d, -cos(a) * d) })
        case .event: return shape([(0, -1.15), (1.15, 0), (0, 1.15), (-1.15, 0)])
        case .special: return shape([(-0.8, 1.2), (-0.8, -1.2), (1.2, -0.5), (-0.35, 0.2), (-0.35, 1.2)])       // a storm pennant on its staff
        }
    }
}

/// One marker of the world map, with all that decides how it looks.
struct MapPlace: Equatable, Identifiable {
    let id: String, page: CareerPage, mark: WorldMark, spot: Spot, pixel: CGPoint, name: String, spoken: String
    var isHere = false, isPale = false, isLocked = false, isChosen = false
    /// The share of its cases that are passed. Nil before the first is finished.
    var share: Double?
    var isMastered: Bool { share == 1 }
}

/// The world, with every posting and the week's event. It fills the screen, and a page about a place opens over its right side.
/// What is on the map is worked out here, and only again when the career changes. Moving the map is `WorldStage`'s.
struct WorldMap: View {
    /// `aside` is what the page covers.
    let size: CGSize, aside: CGFloat
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .topLeading) {
            WorldStage(size: size, full: size, aside: aside, places: places, isNight: model.isNight(system: scheme == .dark)) { model.openCareer($0) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .contain).accessibilityIdentifier("world")       // contain, or every key and label is called "world" too
    }
    private var places: [MapPlace] {
        let e = model.event, service = model.service, page = model.careerPage
        var all = [MapPlace(id: "event", page: .event, mark: .event, spot: .of(event: e.coast), pixel: WorldView.pixel(latitude: e.latitude, longitude: e.longitude), name: e.name, spoken: "This week's event, \(e.name), \(e.place)", isChosen: page == .event)]
        for x in SpecialEvent.onMap(isTestCopy: AppInfo.isForTesting) {
            let isOpen = x.isOpen(model.today, isTestCopy: AppInfo.isForTesting), note = !x.isBuilt ? "Still being made" : isOpen ? "Open now" : "Closed"
            all.append(MapPlace(id: "special-\(x.id.rawValue)", page: .special(x.id), mark: .special, spot: .of(x.id), pixel: WorldView.pixel(latitude: x.latitude, longitude: x.longitude), name: x.name,
                                spoken: "Special event, \(x.name), \(x.place). \(note)", isPale: !isOpen, isChosen: page == .special(x.id)))
        }
        for p in Posting.all {
            let passed = model.career.passed(p), s = service.status(of: p), note = switch s { case .here: "You are here"; case .open: "Open to you"; case .later: "Coming later"; case .locked: "Locked, needs \(p.rank.name)" }
            all.append(MapPlace(id: "posting-\(p.id.rawValue)", page: .posting(p.id), mark: WorldMark(p), spot: .of(p.id), pixel: WorldView.pixel(latitude: p.latitude, longitude: p.longitude), name: p.mapName,
                                spoken: "\(p.name), \(p.place). \(note)\(passed.map { $0 == p.cases.count ? ". Every case passed" : ". \($0) of \(p.cases.count) cases passed" } ?? "")", isHere: s == .here, isPale: s == .locked, isLocked: s == .locked, isChosen: page == .posting(p.id), share: passed.map { Double($0) / Double(p.cases.count) }))
        }
        return all
    }
}

/// The part of the world map that moves under the fingers. It runs again for every step of a pinch, so all in it is only moved or scaled:
/// nothing is laid out, blurred or drawn anew. A sharper piece of the coast is drawn on another thread and put in when it is ready.
private struct WorldStage: View {
    let size: CGSize, full: CGSize, aside: CGFloat, places: [MapPlace], isNight: Bool, open: (CareerPage) -> Void
    @Environment(\.displayScale) private var pixels
    @Environment(\.accessibilityReduceMotion) private var lessMotion
    @State private var picture: Image?
    @State private var view = WorldView()
    @State private var sharp: Sharp?
    @State private var isDrawing = false
    /// Where a drag or a pinch began: the view then, and how far the finger had gone or where the fingers were.
    @State private var dragFrom: (view: WorldView, moved: CGSize)?
    @State private var pinchFrom: WorldView?
    private struct Sharp { let image: Image, part: CGRect, k: Double, pixels: Double }
    #if DEBUG
    @State private var bench: ZoomBench?
    #endif

    var body: some View {
        let k = view.scale(size), o = view.point(.zero, size)
        ZStack(alignment: .topLeading) {
            WorldMark.paper
            if let picture { picture.resizable().frame(width: WorldView.art.width, height: WorldView.art.height).scaleEffect(k, anchor: .topLeading).offset(x: o.x, y: o.y) }
            if let sharp, view.zoom > Self.sharpFrom {
                let at = view.point(sharp.part.origin, size)
                sharp.image.resizable().frame(width: sharp.part.width * sharp.k, height: sharp.part.height * sharp.k).scaleEffect(k / sharp.k, anchor: .topLeading).offset(x: at.x, y: at.y)
            }
            // The lamp dims the map but not what stands on it, so markers, names and the key can be read at night.
            if isNight { Lamp(size: size, full: full) }
            ForEach(places) { p in
                let at = marker(p)
                MapMarker(place: p, hasName: view.hasNames || p.isChosen, isNear: view.zoom >= 8 * WorldView.open, isNight: isNight) { open(p.page) }.equatable()
                    .frame(width: 0, height: 0, alignment: .topLeading).offset(x: at.x, y: at.y).zIndex(p.isChosen ? 1 : 0)
            }
            MapKey(hasSpecial: places.contains { $0.mark == .special }).colorMultiply(WorldMark.shade(isNight)).frame(width: size.width, height: size.height, alignment: .bottomLeading).zIndex(2)
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading).clipped().contentShape(Rectangle())
        .gesture(drag.simultaneously(with: pinch))
        .onTapGesture { tap($0) }
        .accessibilityElement(children: .contain)
        .accessibilityZoomAction { a in view.zoom(by: a.direction == .zoomIn ? 1.7 : 1 / 1.7, about: CGPoint(x: size.width / 2, y: size.height / 2), size) }
        .onChange(of: view) { sharpen() }.onChange(of: full) { sharp = nil; view.settle(size); sharpen() }
        .onChange(of: aside) { showChosen() }.onChange(of: places.first(where: \.isChosen)?.id) { showChosen() }
        .onAppear {
            showChosen(slowly: false)
            if picture == nil { picture = Image(uiImage: Art.load("world", "jpg")); Task.detached { _ = WorldCoast.shared } }
            #if DEBUG
            // For the automatic pictures: `mapclose`, `mapnear` over Lake Michigan, `mapcoast` over Puget Sound. `mapbench` times a long zoom.
            let words = ProcessInfo.processInfo.arguments
            if words.contains("mapclose") { view.zoom(by: 3, about: CGPoint(x: size.width * 0.74, y: size.height * 0.4), size) }
            for (word, id, z) in [("mapnear", Posting.ID.ludington, 18.5), ("mapcoast", .pugetSound, WorldView.closest)] where words.contains(word) {
                let p = Posting.byID(id); view.zoom = z; view.middle = WorldView.pixel(latitude: p.latitude, longitude: p.longitude); view.settle(size)
            }
            if words.contains("mapbench") {
                let q = WorldView.pixel(latitude: Posting.byID(.ludington).latitude, longitude: Posting.byID(.ludington).longitude)
                bench = ZoomBench(closest: WorldView.closest) { z, way, isMoving in
                    var v = WorldView(); let p = v.point(q, size); v.zoom(by: z, about: p, size); v.middle.x -= way; v.settle(size); pinchFrom = isMoving ? v : nil; view = v; if !isMoving { sharpen() }
                }
            }
            #endif
        }
    }

    /// The page beside the map never covers the place it is about.
    private func showChosen(slowly: Bool = true) {
        var v = view; v.aside = aside; v.settle(size); if let p = places.first(where: \.isChosen) {
            let name = MapName.picture(p.name, p.mark).size.width
            v.show(p.pixel, size, room: p.spot.isLeft ? 40 : max(40, p.spot.x + name))
        }
        guard v != view else { return }
        withAnimation(slowly && !lessMotion ? .easeInOut(duration: 0.3) : nil) { view = v }
    }

    // MARK: The sharp coast

    /// Further out than this, the picture is sharp enough.
    private static let sharpFrom = 1.15 * WorldView.open
    /// Draws the coast again when the piece in hand no longer covers the window or has been stretched. While the fingers move, a rougher one does.
    private func sharpen() {
        guard !isDrawing, view.zoom > Self.sharpFrom else { return }
        let k = view.scale(size), isStill = pinchFrom == nil && dragFrom == nil, dots = isStill ? min(pixels, 3) : min(pixels, 2)
        if let s = sharp, s.part.insetBy(dx: -0.01, dy: -0.01).contains(view.part(size, full: full)) {
            let stretch = k / s.k; if isStill ? abs(stretch - 1) < 0.001 && s.pixels >= dots : (0.7...1.4).contains(stretch) { return }
        }
        let part = view.part(size, full: full, more: 0.2), zoom = view.zoom; isDrawing = true
        Task {
            let drawn = await Task.detached(priority: .userInitiated) { WorldCoast.shared.draw(part, k: k, zoom: zoom, pixels: dots) }.value
            isDrawing = false
            guard let drawn else { return }
            sharp = Sharp(image: Image(decorative: drawn, scale: dots), part: part, k: k, pixels: dots); sharpen()       // the fingers may have gone on
        }
    }

    // MARK: Fingers

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6).onChanged { g in
            // Two fingers zoom. When one lifts, the drag goes on from there without a jump.
            guard pinchFrom == nil else { dragFrom = nil; return }
            let start = dragFrom ?? (view: view, moved: g.translation); dragFrom = start
            let k = view.scale(size); var v = view; v.middle = CGPoint(x: start.view.middle.x - (g.translation.width - start.moved.width) / k, y: start.view.middle.y - (g.translation.height - start.moved.height) / k); v.settle(size); view = v
        }.onEnded { _ in dragFrom = nil; sharpen() }
    }
    private var pinch: some Gesture {
        MagnifyGesture().onChanged { g in let start = pinchFrom ?? view; pinchFrom = start; var v = start; v.zoom(by: g.magnification, about: g.startLocation, size); view = v }.onEnded { _ in pinchFrom = nil; sharpen() }
    }
    private func marker(_ p: MapPlace) -> CGPoint { p.spot.place(view.point(p.pixel, size), zoom: view.zoom) }
    /// A tap counts for the nearest marker.
    private func tap(_ q: CGPoint) {
        guard let near = places.map({ p in let m = marker(p); return (p.page, hypot(m.x - q.x, m.y - q.y)) }).min(by: { $0.1 < $1.1 }), near.1 < 24 else { return }
        open(near.0)
    }
}

/// A marker and its name. A pinch moves it many times a second, so it is only drawn again when something about it changes, not when the map moves.
private struct MapMarker: View, Equatable {
    let place: MapPlace, hasName: Bool, isNear: Bool, isNight: Bool, act: () -> Void
    /// What a tap does follows from the place.
    nonisolated static func == (a: MapMarker, b: MapMarker) -> Bool { a.place == b.place && a.hasName == b.hasName && a.isNear == b.isNear && a.isNight == b.isNight }
    var body: some View {
        let s = isNear ? place.spot.near : place.spot, ink = place.mark.ink
        ZStack(alignment: .topLeading) {
            Group {
                if hasName, abs(s.x) > 14 || abs(s.y) > 14 { Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: s.x + (s.isLeft ? 2 : -2), y: s.y)) }.stroke(ink, lineWidth: 1) }
                if place.isChosen { let d: CGFloat = place.share != nil ? 31 : 26; Circle().stroke(ink, lineWidth: 2).frame(width: d, height: d).offset(x: -d / 2, y: -d / 2) }
                MapSymbol(mark: place.mark, isHere: place.isHere, isPale: place.isPale, isLocked: place.isLocked, share: place.share)
            }.allowsHitTesting(false).accessibilityHidden(true)
            if hasName {
                // A frame of no size at the anchor, so the name grows away from its marker.
                Button(action: act) { Image(uiImage: MapName.picture(place.name, place.mark)).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityHidden(true)
                    .fixedSize().frame(width: 0, height: 0, alignment: s.isLeft ? .topTrailing : .topLeading)
                    .offset(x: s.x + (s.isLeft ? 4 : -4), y: s.y - 14)
            }
            // For VoiceOver, whether or not the name is showing. Fingers reach the marker through the map's own tap.
            Color.clear.frame(width: 28, height: 28).offset(x: -14, y: -14).allowsHitTesting(false)
                .accessibilityElement().accessibilityLabel(place.spoken).accessibilityIdentifier(place.id).accessibilityAddTraits(.isButton).accessibilityAction { act() }
        }.colorMultiply(WorldMark.shade(isNight))
    }
}
/// The names, each drawn once with its pale edge. The edge is three blurs, too much work for every step of a pinch.
@MainActor private enum MapName {
    private static var drawn: [String: UIImage] = [:]
    static func picture(_ name: String, _ mark: WorldMark) -> UIImage {
        let key = "\(mark) \(name)"; if let p = drawn[key] { return p }
        let text = NSAttributedString(string: name, attributes: [.font: UIFont(name: "DINishVS-SemiBold", size: 10.5) ?? .boldSystemFont(ofSize: 10.5), .foregroundColor: UIColor(mark.ink)])
        let s = text.size(), f = UIGraphicsImageRendererFormat(); f.scale = 3; f.opaque = false; f.preferredRange = .standard
        let p = UIGraphicsImageRenderer(size: CGSize(width: ceil(s.width) + 8, height: ceil(s.height) + 8), format: f).image { r in
            for blur in [2.4, 1.4, 1.4] { r.cgContext.setShadow(offset: .zero, blur: blur, color: UIColor(WorldMark.paper).cgColor); text.draw(at: CGPoint(x: 4, y: 4)) }
            r.cgContext.setShadow(offset: .zero, blur: 0, color: nil); text.draw(at: CGPoint(x: 4, y: 4))
        }
        drawn[key] = p; return p
    }
}
private struct MapSymbol: View {
    let mark: WorldMark; var isHere = false, isPale = false, isLocked = false, share: Double?
    /// Heather: "Change map symbol when all cases mastered", in gold, and "maybe another ring color for in progress". The blue one fills clockwise.
    /// Blue and gold stay apart for color-blind players too.
    static let gold = Color(red: 0.85, green: 0.635, blue: 0.105), goldEdge = Color(red: 0.43, green: 0.29, blue: 0)
    static let sky = Color(red: 0.13, green: 0.56, blue: 0.87), skyEdge = Color(red: 0.06, green: 0.30, blue: 0.47), empty = Color(red: 0.875, green: 0.90, blue: 0.918)
    var body: some View {
        // A real frame round the anchor. In a frame of no size, SwiftUI draws none of it.
        let side: CGFloat = 24, small = share != nil ? 0.82 : 1, path = mark.path.applying(CGAffineTransform(translationX: side / 2, y: side / 2).scaledBy(x: small, y: small))
        ZStack(alignment: .topLeading) {
            if let share {
                let edge = share < 1 ? Self.skyEdge : Self.goldEdge
                let ring = { (r: CGFloat) in Path(ellipseIn: CGRect(x: side / 2 - r, y: side / 2 - r, width: 2 * r, height: 2 * r)) }
                ring(10.6).fill(share < 1 ? Self.empty : Self.gold)
                if share > 0, share < 1 { Path { $0.addArc(center: CGPoint(x: side / 2, y: side / 2), radius: 9.35, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * share), clockwise: false) }.stroke(Self.sky, lineWidth: 2.5) }
                ring(10.6).stroke(edge, lineWidth: 0.9); ring(8.1).fill(WorldMark.paper); ring(8.1).stroke(edge, lineWidth: 0.7)
            }
            path.fill(WorldMark.paper)
            path.fill(isHere ? WorldMark.here : mark.ink.opacity(isPale ? 0.32 : 1))
            path.stroke(mark.ink, style: StrokeStyle(lineWidth: 1.5 * small, lineJoin: .round))
            if isLocked {
                Image(systemName: "lock.fill").font(.system(size: 7.5, weight: .bold)).foregroundStyle(mark.ink)
                    .frame(width: 10, height: 10).background(Circle().fill(WorldMark.paper)).offset(x: 13.5, y: 11.5)
            }
        }.frame(width: side, height: side, alignment: .topLeading).offset(x: -side / 2, y: -side / 2)
    }
}
/// What the symbols mean. It always shows.
private struct MapKey: View {
    let hasSpecial: Bool
    var body: some View {
        // Two columns, so that it hides as little of the west coast as it can when the map is close in.
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                row(MapSymbol(mark: .station, isHere: true), "You are here"); row(MapSymbol(mark: .station), "Station"); row(MapSymbol(mark: .ship), "Ship"); row(MapSymbol(mark: .final), "Final posting")
                row(MapSymbol(mark: .station, isPale: true, isLocked: true), "Locked")
            }
            VStack(alignment: .leading, spacing: 3) {
                row(MapSymbol(mark: .station, share: 0.6).scaleEffect(0.72, anchor: .topLeading), "Cases in progress")
                row(MapSymbol(mark: .station, share: 1).scaleEffect(0.72, anchor: .topLeading), "Every case passed")
                row(MapSymbol(mark: .event), "This week's event"); if hasSpecial { row(MapSymbol(mark: .special), "Special event") }
            }
        }
        .padding(.horizontal, 7).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 4).fill(WorldMark.paper.opacity(0.88)))
        .padding(.leading, 92).padding(.bottom, 22).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func row(_ s: some View, _ text: String) -> some View {
        HStack(spacing: 5) { s.offset(x: 8, y: 7).frame(width: 18, height: 14, alignment: .topLeading); Text(text).font(.plot(9.5, bold: true)).foregroundStyle(Color(red: 0.2, green: 0.18, blue: 0.15)) }
    }
}
#if DEBUG
/// Zooms all the way in and out again in eight seconds, twice, then drags the map from side to side for eight more, and writes down how long each frame took.
@MainActor final class ZoomBench: NSObject {
    private let closest: Double, step: (Double, Double, Bool) -> Void
    private var link: CADisplayLink?, began: CFTimeInterval?, last: CFTimeInterval?, gaps: [Double] = [], zoomed: [Double] = []
    init(closest: Double, step: @escaping (Double, Double, Bool) -> Void) {
        self.closest = closest; self.step = step; super.init()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l }
    }
    @objc private func tick() {
        let now = CACurrentMediaTime(), start = began ?? now, t = now - start; began = start
        if let last { gaps.append((now - last) * 1000) }; last = now
        if t >= 16, zoomed.isEmpty { zoomed = gaps; gaps = [] }
        guard t < 24 else {
            link?.invalidate(); step(1, 0, false)
            let line = report("zoom", zoomed) + "\n" + report("drag", gaps); print(line); try? line.write(to: .documentsDirectory.appending(path: "mapbench.txt"), atomically: true, encoding: .utf8); return
        }
        if t < 16 { step(pow(closest, (1 - cos(t / 8 * 2 * .pi)) / 2), 0, true) } else { step(4, 700 * (1 - cos((t - 16) / 4 * 2 * .pi)) / 2, true) }
    }
    private func report(_ name: String, _ all: [Double]) -> String {
        let g = all.sorted(), n = g.count; guard n > 0 else { return "mapbench \(name): no frames" }
        return String(format: "mapbench \(name): frames %d, median %.1f ms, 95%% %.1f ms, 99%% %.1f ms, longest %.1f ms, over 25 ms: %d, over 50 ms: %d", n, g[n / 2], g[n * 95 / 100], g[n * 99 / 100], g[n - 1], g.filter { $0 > 25 }.count, g.filter { $0 > 50 }.count)
    }
}
#endif

/// The desk lamp over the map at night, the same as over the chart.
struct Lamp: View {
    let size: CGSize, full: CGSize
    var body: some View {
        RadialGradient(stops: [.init(color: Color(red: 0.86, green: 0.70, blue: 0.56), location: 0), .init(color: Color(red: 0.66, green: 0.56, blue: 0.50), location: 0.42), .init(color: Color(red: 0.33, green: 0.34, blue: 0.40), location: 1)],
                       center: UnitPoint(x: 0.5 * size.width / full.width, y: 0.40), startRadius: 0, endRadius: size.width * 0.78).blendMode(.multiply).allowsHitTesting(false)
    }
}
extension Posting { var mapName: String { id == .columbiaBar ? "Cape Disappointment" : name } }

/// The same key as on the case chart.
struct InstructorKey: View {
    @Environment(GameModel.self) private var model
    var body: some View {
        Button { model.openLessons() } label: { Image(systemName: "graduationcap.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white.opacity(0.85)).frame(width: 40, height: 40) }
            .buttonStyle(Pressed(corner: 8))
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.085, green: 0.09, blue: 0.095)).shadow(color: .black.opacity(0.35), radius: 3, x: 1, y: 2))
            .frame(width: 44, height: 44).accessibilityLabel("Ask your instructor").accessibilityIdentifier("world-instructor")
    }
}
