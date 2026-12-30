import SwiftUI
import StationCore

/// The window on the world that `tools/world/make_world.py` draws. The numbers must match the script.
struct WorldView: Equatable {
    static let art = CGSize(width: 3344, height: 2354), west = 131.0, east = 319.0, north = 71.0
    /// 1 fits the whole map to the window. The middle is in pixels of the picture.
    var zoom = 1.0, middle = CGPoint(x: art.width / 2, y: art.height / 2)
    static let closest = 5.0

    private static func rise(_ lat: Double) -> Double { log(tan(.pi / 4 + lat * .pi / 360)) * 180 / .pi }
    static func pixel(latitude: Double, longitude: Double) -> CGPoint {
        let k = art.width / (east - west), lon = longitude < 100 ? longitude + 360 : longitude
        return CGPoint(x: (lon - west) * k, y: (rise(north) - rise(latitude)) * k)
    }
    /// What is written beside the markers. All the way out there are only symbols. Each step closer adds a line.
    enum Detail: Int { case none, name, rank, work }
    var detail: Detail { zoom < 1.5 ? .none : zoom < 2.4 ? .name : zoom < 4 ? .rank : .work }
    func scale(_ s: CGSize) -> Double { max(s.width / Self.art.width, s.height / Self.art.height) * zoom }
    func point(_ p: CGPoint, _ s: CGSize) -> CGPoint { let k = scale(s); return CGPoint(x: s.width / 2 + (p.x - middle.x) * k, y: s.height / 2 + (p.y - middle.y) * k) }
    /// Zooms while the place under a point of the window, such as the middle of two fingers, stays where it is.
    mutating func zoom(by m: Double, about p: CGPoint, _ s: CGSize) {
        let a = scale(s), x = p.x - s.width / 2, y = p.y - s.height / 2; zoom = min(max(zoom * m, 1), Self.closest); let b = scale(s)
        middle.x += x / a - x / b; middle.y += y / a - y / b; settle(s)
    }
    /// Keeps the picture covering the whole window.
    mutating func settle(_ s: CGSize) {
        zoom = min(max(zoom, 1), Self.closest)
        let k = scale(s), w = s.width / 2 / k, h = s.height / 2 / k
        middle.x = min(max(middle.x, w), Self.art.width - w); middle.y = min(max(middle.y, h), Self.art.height - h)
    }
}

/// Where each label sits beside its marker, in points, so none cover each other when they first appear.
struct Spot {
    let x: CGFloat, y: CGFloat, isLeft: Bool, nudge: CGSize, stays: Bool
    /// `nudge` moves a marker clear of its neighbors at the widest view. It goes back to its true place as you come closer, unless it `stays`.
    init(_ x: CGFloat, _ y: CGFloat, left: Bool = false, nudge: CGSize = .zero, stays: Bool = false) { self.x = x; self.y = y; isLeft = left; self.nudge = nudge; self.stays = stays }
    static func of(_ id: Posting.ID) -> Spot {
        switch id {
        case .ludington: Spot(-34, 18, left: true)
        case .chesapeake: Spot(12, -5)
        case .newEngland: Spot(12, -9)
        case .florida: Spot(14, 3)
        case .pugetSound: Spot(-12, -7, left: true, nudge: CGSize(width: 3, height: -5))
        case .iceTug: Spot(20, -40, nudge: CGSize(width: 5, height: 5))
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
    static let event = Spot(-13, -6, left: true, nudge: CGSize(width: -12, height: -4))
    func place(_ p: CGPoint, zoom: Double) -> CGPoint { let k = stays ? 1 : min(max(2 - zoom, 0), 1); return CGPoint(x: p.x + nudge.width * k, y: p.y + nudge.height * k) }
}

/// The marks on the world map. The shape says what it is, and the color repeats it.
enum WorldMark: CaseIterable {
    case station, ship, final, event, special
    static let radius: CGFloat = 6.5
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

/// The world, with every posting and the week's event. It takes the chart's place while a career page is on the radio's screen.
struct WorldMap: View {
    /// The part beside the radio, and the whole screen.
    let size: CGSize, full: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @State private var picture: Image?
    @State private var view = WorldView()
    /// Where a drag or a pinch began: the view then, and how far the finger had gone or where the fingers were.
    @State private var dragFrom: (view: WorldView, moved: CGSize)?
    @State private var pinchFrom: WorldView?

    private static let here = Color(red: 0.91, green: 0.38, blue: 0.165), paper = Color(red: 0.945, green: 0.915, blue: 0.845)

    var body: some View {
        let k = view.scale(size), o = view.point(.zero, size), night = model.isNight(system: scheme == .dark)
        ZStack(alignment: .topLeading) {
            Self.paper
            if let picture { picture.resizable().frame(width: WorldView.art.width * k, height: WorldView.art.height * k).offset(x: o.x, y: o.y).accessibilityHidden(true) }
            event
            ForEach(specials, content: special)
            ForEach(Posting.all) { posting($0) }
            if view.detail == .none { legend.transition(.opacity) }
            if night { Lamp(size: size, full: full) }
            if model.careerPage != nil, ![.lesson, .lessons].contains(model.screen) { InstructorKey(width: size.width) }
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading).clipped().contentShape(Rectangle())
        .gesture(drag.simultaneously(with: pinch))
        .onTapGesture { tap($0) }
        .accessibilityZoomAction { a in withAnimation(.easeInOut(duration: 0.3)) { view.zoom(by: a.direction == .zoomIn ? 1.7 : 1 / 1.7, about: CGPoint(x: size.width / 2, y: size.height / 2), size) } }
        .onAppear { if picture == nil { picture = Image(uiImage: Art.load("world", "jpg")) }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("mapclose") { view.zoom(by: 3, about: CGPoint(x: size.width * 0.74, y: size.height * 0.4), size) }      // for the automatic pictures
            #endif
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("world")       // contain, or every key and label is called "world" too
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6).onChanged { g in
            // Two fingers zoom. When one lifts, the drag goes on from there without a jump.
            guard pinchFrom == nil else { dragFrom = nil; return }
            let start = dragFrom ?? (view: view, moved: g.translation); dragFrom = start
            let k = view.scale(size); view.middle = CGPoint(x: start.view.middle.x - (g.translation.width - start.moved.width) / k, y: start.view.middle.y - (g.translation.height - start.moved.height) / k); view.settle(size)
        }.onEnded { _ in dragFrom = nil }
    }
    private var pinch: some Gesture {
        MagnifyGesture().onChanged { g in let start = pinchFrom ?? view; pinchFrom = start; var v = start; v.zoom(by: g.magnification, about: g.startLocation, size); view = v }.onEnded { _ in pinchFrom = nil }
    }
    // MARK: Markers

    private var specials: [SpecialEvent] { SpecialEvent.onMap(isTestCopy: AppInfo.isForTesting) }
    private func marker(_ e: SpecialEvent) -> CGPoint { Spot.of(e.id).place(view.point(WorldView.pixel(latitude: e.latitude, longitude: e.longitude), size), zoom: view.zoom) }
    private func special(_ e: SpecialEvent) -> some View {
        let isOpen = e.isOpen(model.today, isTestCopy: AppInfo.isForTesting), note = !e.isBuilt ? "Still being made" : isOpen ? "Open now" : "Closed"
        return mark(.special, isPale: !isOpen, isChosen: model.careerPage == .special(e.id), lines: [e.name, note, e.season], Spot.of(e.id), marker(e), id: "special-\(e.id.rawValue)", spoken: "Special event, \(e.name), \(e.place). \(note)") { model.openCareer(.special(e.id)) }
    }

    private var chosen: Posting.ID? { if case .posting(let id) = model.careerPage { id } else { nil } }
    private var onEvent: Bool { model.careerPage == .event }
    private func pixel(_ id: Posting.ID) -> CGPoint { let p = Posting.byID(id); return WorldView.pixel(latitude: p.latitude, longitude: p.longitude) }
    private func marker(_ id: Posting.ID) -> CGPoint { Spot.of(id).place(view.point(pixel(id), size), zoom: view.zoom) }
    private var eventPixel: CGPoint { WorldView.pixel(latitude: model.event.latitude, longitude: model.event.longitude) }
    private var eventMarker: CGPoint { Spot.event.place(view.point(eventPixel, size), zoom: view.zoom) }

    private func posting(_ p: Posting) -> some View {
        let s = model.service.status(of: p), note = switch s { case .here: "You are here"; case .open: "Open to you"; case .later: "Coming later"; case .locked: p.rank.short }
        return mark(WorldMark(p), isHere: s == .here, isPale: s == .locked, isChosen: chosen == p.id, lines: [p.mapName, note, p.work], Spot.of(p.id), marker(p.id),
                    id: "posting-\(p.id.rawValue)", spoken: "\(p.name), \(p.place). \(s == .locked ? "Locked, needs \(p.rank.name)" : note)") { model.openCareer(.posting(p.id)) }
    }
    private var event: some View {
        mark(.event, isChosen: onEvent, lines: [model.event.name, "This week's event", model.weekLeft], .event, eventMarker, id: "event", spoken: "This week's event, \(model.event.name), \(model.event.place)") { model.openCareer(.event) }
    }
    /// One marker, with as many of its lines as the zoom allows. The chosen one always says its name and rank.
    private func mark(_ m: WorldMark, isHere: Bool = false, isPale: Bool = false, isChosen: Bool, lines: [String], _ s: Spot, _ at: CGPoint, id: String, spoken: String, _ act: @escaping () -> Void) -> some View {
        let shown = Array(lines.prefix(max(view.detail.rawValue, isChosen ? 2 : 0)))
        return ZStack(alignment: .topLeading) {
            Group {
                if !shown.isEmpty, abs(s.x) > 14 || abs(s.y) > 14 { Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: s.x + (s.isLeft ? 2 : -2), y: s.y)) }.stroke(m.ink, lineWidth: 1) }
                if isChosen { Circle().stroke(m.ink, lineWidth: 2).frame(width: 26, height: 26).offset(x: -13, y: -13) }
                symbol(m, isHere: isHere, isPale: isPale)
            }.allowsHitTesting(false).accessibilityHidden(true)
            if !shown.isEmpty { words(shown, m.ink, s, act) }
            // For VoiceOver, whether or not the name is showing. Fingers reach the marker through the map's own tap.
            Color.clear.frame(width: 28, height: 28).offset(x: -14, y: -14).allowsHitTesting(false)
                .accessibilityElement().accessibilityLabel(spoken).accessibilityIdentifier(id).accessibilityAddTraits(.isButton).accessibilityAction { act() }
        }.frame(width: 0, height: 0, alignment: .topLeading).offset(x: at.x, y: at.y).zIndex(isChosen ? 1 : 0)
    }
    private func symbol(_ m: WorldMark, isHere: Bool = false, isPale: Bool = false) -> some View {
        // A real frame round the anchor. In a frame of no size, SwiftUI draws none of it.
        let side: CGFloat = 20, path = m.path.offsetBy(dx: side / 2, dy: side / 2)
        return ZStack(alignment: .topLeading) {
            path.fill(Self.paper)
            path.fill(isHere ? Self.here : m.ink.opacity(isPale ? 0.32 : 1))
            path.stroke(m.ink, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }.frame(width: side, height: side).offset(x: -side / 2, y: -side / 2)
    }
    private func words(_ lines: [String], _ ink: Color, _ s: Spot, _ act: @escaping () -> Void) -> some View {
        // A frame of no size at the anchor, so the label grows away from its marker.
        Button(action: act) {
            VStack(alignment: s.isLeft ? .trailing : .leading, spacing: -2.5) { ForEach(lines.indices, id: \.self) { i in Text(lines[i]).font(.plot(i == 0 ? 10.5 : 9, bold: true)) } }
                .foregroundStyle(ink).shadow(color: Self.paper, radius: 0.7).shadow(color: Self.paper, radius: 0.7).shadow(color: Self.paper, radius: 1.2)
                .fixedSize().padding(4).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityHidden(true)
        .fixedSize().frame(width: 0, height: 0, alignment: s.isLeft ? .topTrailing : .topLeading)
        .offset(x: s.x + (s.isLeft ? 4 : -4), y: s.y - 14)
    }
    /// What the symbols mean, while they have no names beside them.
    private var legend: some View {
        VStack(alignment: .leading, spacing: 3) {
            row(.station, "You are here", isHere: true); row(.station, "Station"); row(.ship, "Ship"); row(.final, "Final posting"); row(.event, "This week's event"); if !specials.isEmpty { row(.special, "Special event") }; row(.station, "Pale: locked", isPale: true)
        }
        .padding(.horizontal, 7).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 4).fill(Self.paper.opacity(0.88)))
        .padding(.leading, 62).padding(.bottom, 22).frame(width: size.width, height: size.height, alignment: .bottomLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    private func row(_ m: WorldMark, _ text: String, isHere: Bool = false, isPale: Bool = false) -> some View {
        HStack(spacing: 5) { symbol(m, isHere: isHere, isPale: isPale).offset(x: 8, y: 7).frame(width: 16, height: 14, alignment: .topLeading); Text(text).font(.plot(9.5, bold: true)).foregroundStyle(Color(red: 0.2, green: 0.18, blue: 0.15)) }
    }
    /// A tap counts for the nearest marker.
    private func tap(_ q: CGPoint) {
        let all = Posting.all.map { (CareerPage.posting($0.id), marker($0.id)) } + [(.event, eventMarker)] + specials.map { (.special($0.id), marker($0)) }
        guard let near = all.map({ ($0.0, hypot($0.1.x - q.x, $0.1.y - q.y)) }).min(by: { $0.1 < $1.1 }), near.1 < 24 else { return }
        model.openCareer(near.0)
    }
}

/// The desk lamp over the map at night, the same as over the chart.
struct Lamp: View {
    let size: CGSize, full: CGSize
    var body: some View {
        RadialGradient(stops: [.init(color: Color(red: 0.86, green: 0.70, blue: 0.56), location: 0), .init(color: Color(red: 0.66, green: 0.56, blue: 0.50), location: 0.42), .init(color: Color(red: 0.33, green: 0.34, blue: 0.40), location: 1)],
                       center: UnitPoint(x: 0.5 * size.width / full.width, y: 0.40), startRadius: 0, endRadius: size.width * 0.78).blendMode(.multiply).allowsHitTesting(false)
    }
}
extension Posting { var mapName: String { id == .columbiaBar ? "Cape Disappointment" : name } }

/// The same key as on the case chart, in the same corner.
struct InstructorKey: View {
    let width: CGFloat
    @Environment(GameModel.self) private var model
    var body: some View {
        Button { model.openLessons() } label: { Image(systemName: "graduationcap.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white.opacity(0.85)).frame(width: 40, height: 40) }
            .buttonStyle(Pressed(corner: 8))
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.085, green: 0.09, blue: 0.095)).shadow(color: .black.opacity(0.35), radius: 3, x: 1, y: 2))
            .frame(width: 44, height: 44).accessibilityLabel("Ask your instructor").accessibilityIdentifier("world-instructor")
            .padding(.top, 14).frame(width: width - 10, alignment: .trailing)
    }
}
