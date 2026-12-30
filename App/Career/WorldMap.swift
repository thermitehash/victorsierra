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
    func scale(_ s: CGSize) -> Double { max(s.width / Self.art.width, s.height / Self.art.height) * zoom }
    func point(_ p: CGPoint, _ s: CGSize) -> CGPoint { let k = scale(s); return CGPoint(x: s.width / 2 + (p.x - middle.x) * k, y: s.height / 2 + (p.y - middle.y) * k) }
    /// Keeps the picture covering the whole window.
    mutating func settle(_ s: CGSize) {
        zoom = min(max(zoom, 1), Self.closest)
        let k = scale(s), w = s.width / 2 / k, h = s.height / 2 / k
        middle.x = min(max(middle.x, w), Self.art.width - w); middle.y = min(max(middle.y, h), Self.art.height - h)
    }
}

/// Where each label sits beside its marker, in points, so none cover each other at the widest view.
private struct Spot {
    let x: CGFloat, y: CGFloat, isLeft: Bool, lift: CGFloat
    init(_ x: CGFloat, _ y: CGFloat, left: Bool = false, drop: CGFloat = 0) { self.x = x; self.y = y; isLeft = left; lift = drop }
    static func of(_ id: Posting.ID) -> Spot {
        switch id {
        case .ludington: Spot(-34, 18, left: true)
        case .chesapeake: Spot(11, -5)
        case .newEngland: Spot(10, -9)
        case .florida: Spot(13, 3)
        case .pugetSound: Spot(-10, -7, left: true)
        case .iceTug: Spot(18, -40)
        case .guam: Spot(10, 0)
        case .columbiaBar: Spot(-11, 14, left: true)
        case .alaskaTender: Spot(-10, 6, left: true)
        case .mackinaw: Spot(-24, -38, left: true)
        case .oceanCutter: Spot(10, 8, drop: 11)         // its home port is beside the bay's station
        case .alaska: Spot(10, -14)
        case .alabama: Spot(-10, 2, left: true)
        case .largeCutter: Spot(-10, 9, left: true)
        }
    }
    static let event = Spot(-50, -6, left: true)
}

/// The world, with every posting and the week's event. It takes the chart's place while a career page is on the radio's screen.
struct WorldMap: View {
    /// The part beside the radio, and the whole screen.
    let size: CGSize, full: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @State private var picture: Image?
    @State private var view = WorldView()
    @State private var from: WorldView?

    private static let event = Color(red: 0.70, green: 0.14, blue: 0.435), locked = Color(red: 0.40, green: 0.385, blue: 0.345), paper = Color(red: 0.945, green: 0.915, blue: 0.845)

    var body: some View {
        let k = view.scale(size), o = view.point(.zero, size), night = model.isNight(system: scheme == .dark)
        ZStack(alignment: .topLeading) {
            Self.paper
            if let picture { picture.resizable().frame(width: WorldView.art.width * k, height: WorldView.art.height * k).offset(x: o.x, y: o.y).accessibilityHidden(true) }
            Canvas { c, _ in draw(&c) }.allowsHitTesting(false).accessibilityHidden(true)
            ForEach(Posting.all) { label($0) }
            eventLabel
            if night { Lamp(size: size, full: full) }
            keys
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading).clipped().contentShape(Rectangle())
        .gesture(drag.simultaneously(with: pinch))
        .onTapGesture { tap($0) }
        .onAppear { if picture == nil { picture = Image(uiImage: Art.load("world", "jpg")) } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("world")       // contain, or every key and label is called "world" too
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6).onChanged { g in
            let start = from ?? view; from = start
            let k = view.scale(size); view.middle = CGPoint(x: start.middle.x - g.translation.width / k, y: start.middle.y - g.translation.height / k); view.settle(size)
        }.onEnded { _ in from = nil }
    }
    @State private var pinchFrom: Double?
    private var pinch: some Gesture {
        MagnifyGesture().onChanged { g in let z = pinchFrom ?? view.zoom; pinchFrom = z; view.zoom = z * g.magnification; view.settle(size) }.onEnded { _ in pinchFrom = nil }
    }
    private var keys: some View {
        VStack(spacing: 8) {
            key("plus", "Closer", view.zoom < WorldView.closest) { step(1.7) }
            key("minus", "Farther", view.zoom > 1) { step(1 / 1.7) }
        }.padding(.top, 14).frame(width: size.width - 16, alignment: .trailing)
    }
    private func key(_ symbol: String, _ name: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white.opacity(on ? 0.85 : 0.3)).frame(width: 40, height: 40) }
            .buttonStyle(Pressed(corner: 8)).disabled(!on)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.085, green: 0.09, blue: 0.095)).shadow(color: .black.opacity(0.35), radius: 3, x: 1, y: 2))
            .frame(width: 44, height: 44).accessibilityLabel(name).accessibilityIdentifier("world-\(symbol)")
    }
    private func step(_ by: Double) {
        withAnimation(.easeInOut(duration: 0.3)) {
            // Closes in on the marker being looked at, or on home.
            if by > 1 { view.middle = pixel(chosen ?? model.service.posting) }
            view.zoom *= by; view.settle(size)
        }
    }

    // MARK: Markers

    private var chosen: Posting.ID? { if case .career(.posting(let id)) = model.screen { id } else { nil } }
    private var onEvent: Bool { model.screen == .career(.event) }
    private func pixel(_ id: Posting.ID) -> CGPoint { let p = Posting.byID(id); return WorldView.pixel(latitude: p.latitude, longitude: p.longitude) }
    private func marker(_ id: Posting.ID) -> CGPoint { let q = view.point(pixel(id), size); return CGPoint(x: q.x, y: q.y + Spot.of(id).lift) }
    private var eventMarker: CGPoint { marker(model.event.posting.id) }

    private func color(_ s: Posting.Status) -> Color { s == .locked ? Self.locked : Ink.blue }
    private func draw(_ c: inout GraphicsContext) {
        func lead(_ a: CGPoint, _ s: Spot, _ color: Color) {
            guard abs(s.x) > 13 || abs(s.y) > 13 else { return }
            c.stroke(Path { $0.move(to: a); $0.addLine(to: CGPoint(x: a.x + s.x + (s.isLeft ? 2 : -2), y: a.y + s.y)) }, with: .color(color), lineWidth: 1)
        }
        let e = eventMarker
        lead(e, .event, Self.event)
        c.stroke(Path(ellipseIn: CGRect(x: e.x - 10, y: e.y - 10, width: 20, height: 20)), with: .color(Self.event), style: StrokeStyle(lineWidth: onEvent ? 3 : 1.8, dash: [3, 2.4]))
        for p in Posting.all {
            let q = marker(p.id), s = model.service.status(of: p), ink = color(s), spot = Spot.of(p.id)
            lead(q, spot, ink)
            if chosen == p.id { c.stroke(Path(ellipseIn: CGRect(x: q.x - 11, y: q.y - 11, width: 22, height: 22)), with: .color(ink), lineWidth: 2) }
            let shape = p.isShip ? Path { $0.move(to: CGPoint(x: q.x, y: q.y - 5.5)); $0.addLine(to: CGPoint(x: q.x + 5, y: q.y + 4)); $0.addLine(to: CGPoint(x: q.x - 5, y: q.y + 4)); $0.closeSubpath() } : Path(ellipseIn: CGRect(x: q.x - 4.5, y: q.y - 4.5, width: 9, height: 9))
            c.fill(shape, with: .color(s == .here ? Color(red: 0.91, green: 0.38, blue: 0.165) : s == .locked ? Self.paper : ink))
            c.stroke(shape, with: .color(ink), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
        }
    }
    private func label(_ p: Posting) -> some View {
        let s = model.service.status(of: p), note = switch s { case .here: "You are here"; case .open: "Open to you"; case .later: "Coming later"; case .locked: p.rank.short }
        return words(p.mapName, note, color(s), Spot.of(p.id), marker(p.id), id: "posting-\(p.id.rawValue)", spoken: "\(p.name), \(p.place). \(s == .locked ? "Locked, needs \(p.rank.name)" : note)") { model.screen = .career(.posting(p.id)) }
    }
    private var eventLabel: some View {
        words("This week", "Day \(model.today - model.event.days.lowerBound + 1) of 7", Self.event, .event, eventMarker, id: "event", spoken: "This week's event") { model.screen = .career(.event) }
    }
    private func words(_ name: String, _ note: String, _ ink: Color, _ s: Spot, _ at: CGPoint, id: String, spoken: String, _ act: @escaping () -> Void) -> some View {
        // A frame of no size at the anchor, so the label grows away from its marker.
        Button(action: act) {
            VStack(alignment: s.isLeft ? .trailing : .leading, spacing: -2.5) { Text(name).font(.plot(10.5, bold: true)); Text(note).font(.plot(9, bold: true)) }
                .foregroundStyle(ink).shadow(color: Self.paper, radius: 0.7).shadow(color: Self.paper, radius: 0.7).shadow(color: Self.paper, radius: 1.2)
                .fixedSize().padding(4).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(spoken).accessibilityIdentifier(id)
        .fixedSize().frame(width: 0, height: 0, alignment: s.isLeft ? .topTrailing : .topLeading)
        .offset(x: at.x + s.x + (s.isLeft ? 4 : -4), y: at.y + s.y - 14)
    }
    /// A tap near a marker counts for the nearest one.
    private func tap(_ q: CGPoint) {
        guard let near = Posting.all.map({ ($0.id, hypot(marker($0.id).x - q.x, marker($0.id).y - q.y)) }).min(by: { $0.1 < $1.1 }), near.1 < 24 else { return }
        model.screen = .career(.posting(near.0))
    }
}

/// The desk lamp over the map at night, the same as over the chart.
private struct Lamp: View {
    let size: CGSize, full: CGSize
    var body: some View {
        RadialGradient(stops: [.init(color: Color(red: 0.86, green: 0.70, blue: 0.56), location: 0), .init(color: Color(red: 0.66, green: 0.56, blue: 0.50), location: 0.42), .init(color: Color(red: 0.33, green: 0.34, blue: 0.40), location: 1)],
                       center: UnitPoint(x: 0.5 * size.width / full.width, y: 0.40), startRadius: 0, endRadius: size.width * 0.78).blendMode(.multiply).allowsHitTesting(false)
    }
}
extension Posting { var mapName: String { id == .columbiaBar ? "Cape Disappointment" : name } }
