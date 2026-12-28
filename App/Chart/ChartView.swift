import SwiftUI
import StationCore

/// Art cut from the approved chart table renders.
@MainActor
enum Art {
    static func load(_ name: String, _ ext: String) -> UIImage {
        guard let p = Bundle.main.path(forResource: name, ofType: ext), let i = UIImage(contentsOfFile: p) else { assertionFailure("Missing art \(name)"); return UIImage() }
        return i
    }
    static func frames(_ name: String, _ columns: Int, _ rows: Int) -> [Image] {
        guard let sheet = load(name, "png").cgImage else { return [] }
        let w = sheet.width / columns, h = sheet.height / rows
        return (0..<(columns * rows)).compactMap { sheet.cropping(to: CGRect(x: $0 % columns * w, y: $0 / columns * h, width: w, height: h)).map { Image(decorative: $0, scale: 3) } }
    }
    static let chart = Image(uiImage: load("chart", "jpg"))
    static let boat = [false: frames("boat-day", 6, 4), true: frames("boat-night", 6, 4)]
    static let kayak = [false: frames("kayak-day", 4, 2), true: frames("kayak-night", 4, 2)]
    static let station = [false: Image(uiImage: load("station-day", "png")), true: Image(uiImage: load("station-night", "png"))]
    static let light = [false: Image(uiImage: load("light-day", "png")), true: Image(uiImage: load("light-night", "png"))]
    static let panel = [false: Image(uiImage: load("panel-day", "jpg")), true: Image(uiImage: load("panel-night", "jpg"))]
}

/// Where the chart sits under the glass.
struct Viewport: Equatable {
    /// Points per metre at zoom 1, from the approved picture: 48.5 points to a nautical mile.
    static let base = 48.5 / Unit.nm
    var center = Place.harborEntrance + Vec(-7000, 5200)
    var zoom = 1.0
    var scale: Double { Self.base * zoom }
    func point(_ p: Vec, _ s: CGSize) -> CGPoint { CGPoint(x: s.width / 2 + (p.x - center.x) * scale, y: s.height / 2 - (p.y - center.y) * scale) }
    func position(_ q: CGPoint, _ s: CGSize) -> Vec { Vec(center.x + (q.x - s.width / 2) / scale, center.y - (q.y - s.height / 2) / scale) }
    /// Keep paper under the whole window.
    mutating func settle(_ s: CGSize) {
        let c = SeaChart.ludington
        zoom = min(max(zoom, max(s.width / (c.width * Self.base), s.height / (c.height * Self.base)) * 1.002), 3.2)
        let w = s.width / 2 / scale, h = s.height / 2 / scale
        center.x = min(max(center.x, w), c.width - w - 60); center.y = min(max(center.y, h), c.height - h)
    }
}

enum Ink {
    static let red = Color(red: 0.525, green: 0.125, blue: 0.06), blue = Color(red: 0.063, green: 0.16, blue: 0.415), black = Color(red: 0.09, green: 0.094, blue: 0.106)
    static let paper = Color(red: 0.93, green: 0.88, blue: 0.78)
}
extension Font {
    static func plot(_ size: CGFloat, bold: Bool = false) -> Font { .custom(bold ? "DINishVS-SemiBold" : "DINishVS-Medium", fixedSize: size) }
    static func radio(_ size: CGFloat, bold: Bool = false) -> Font { .custom(bold ? "BarlowSemiCondensed-SemiBold" : "BarlowSemiCondensed-Medium", fixedSize: size) }
}

struct ChartView: View {
    let size: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @State private var view = Viewport()
    @State private var dragStart: Viewport?
    @State private var pinchStart: Viewport?
    @State private var movingPlan = false
    @State private var framed: UInt64?

    var body: some View {
        let night = model.isNight(system: scheme == .dark)
        ZStack {
            paper
            Canvas { c, s in Plot(model: model, view: view, night: night).drawInk(&c, s) }
            lamp(night)
            Canvas { c, s in Plot(model: model, view: view, night: night).drawPieces(&c, s) }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(drag.simultaneously(with: pinch))
        .onTapGesture(count: 2) { withAnimation(.easeOut(duration: 0.25)) { frameCase() } }
        .onTapGesture { q in if model.screen == .plan { moveDraft(to: view.position(q, size)) } }
        .onAppear { frameCase() }
        .onChange(of: model.game?.state.seed) { frameCase() }
        .onChange(of: model.review) { withAnimation(.easeInOut(duration: 0.6)) { frameCase() } }
        .onChange(of: size) { view.settle(size) }
        .accessibilityElement()
        .accessibilityLabel("Chart of Lake Michigan off Ludington")
        .accessibilityValue(spokenSummary)
        .accessibilityIdentifier("chart")
    }

    private var paper: some View {
        let o = view.point(Vec(0, SeaChart.ludington.height), size), w = 44750 * view.scale, h = 41100 * view.scale
        return Art.chart.resizable().interpolation(.high).frame(width: w, height: h).position(x: o.x + w / 2, y: o.y + h / 2)
    }
    /// Daylight from the window, or the desk lamp at night.
    @ViewBuilder private func lamp(_ night: Bool) -> some View {
        if night {
            RadialGradient(stops: [.init(color: Color(red: 0.86, green: 0.70, blue: 0.56), location: 0), .init(color: Color(red: 0.66, green: 0.56, blue: 0.50), location: 0.42), .init(color: Color(red: 0.33, green: 0.34, blue: 0.40), location: 1)],
                           center: UnitPoint(x: 0.36, y: 0.30), startRadius: 0, endRadius: size.width * 0.72).blendMode(.multiply).allowsHitTesting(false)
        } else {
            LinearGradient(colors: [.white, Color(red: 0.95, green: 0.94, blue: 0.93), Color(red: 0.87, green: 0.87, blue: 0.88)], startPoint: .topLeading, endPoint: .bottomTrailing).blendMode(.multiply).allowsHitTesting(false)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { g in
                if dragStart == nil {
                    dragStart = view
                    if model.screen == .plan, let c = Plot(model: model, view: view, night: false).draftCenter {
                        let q = view.point(c, size); movingPlan = hypot(q.x - g.startLocation.x, q.y - g.startLocation.y) < 40
                    }
                }
                guard let d = dragStart, pinchStart == nil else { return }
                if movingPlan { moveDraft(to: view.position(g.location, size)); return }
                view.center = d.center + Vec(-g.translation.width / d.scale, g.translation.height / d.scale); view.settle(size)
            }
            .onEnded { _ in dragStart = nil; movingPlan = false }
    }
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { g in
                if pinchStart == nil { pinchStart = view }
                guard let p = pinchStart else { return }
                let fixed = p.position(g.startLocation, size)
                view.zoom = p.zoom * g.magnification; view.settle(size)
                let now = view.position(g.startLocation, size); view.center += fixed - now; view.settle(size)
            }
            .onEnded { _ in pinchStart = nil; dragStart = nil }
    }
    private func moveDraft(to p: Vec) {
        guard var d = model.draft, let g = model.game else { return }
        d.center = p; d.reference = g.clock; model.draft = d
    }
    /// Show the whole search: station, kayak and likely area.
    private func frameCase() {
        guard let g = model.game else { view = Viewport(); view.settle(size); return }
        var pts = [g.kayak.position]
        if let a = g.probabilityMap?.area90.joined() { pts += a }
        if let r = g.revealed { pts += r.track + r.kayakTrack }
        pts.append(g.state.boat.position)
        let x = pts.map(\.x), y = pts.map(\.y)
        let w = max(x.max()! - x.min()!, 3000), h = max(y.max()! - y.min()!, 3000)
        view.center = Vec((x.max()! + x.min()!) / 2, (y.max()! + y.min()!) / 2)
        view.zoom = min(size.width / (w * 1.35), size.height / (h * 1.4)) / Viewport.base
        view.zoom = min(max(view.zoom, 0.5), 1.9); view.settle(size)
    }
    private var spokenSummary: String {
        guard let g = model.game else { return "No case open" }
        let k = Clock.coordinate(g.kayak.position)
        var s = "Kayak found at \(k.0) north, \(k.1) west. "
        if let d = g.datum { let c = Clock.coordinate(d); s += "Best estimate of the paddler, \(c.0) north, \(c.1) west. " }
        s += "Rescue 29 is \(g.state.boat.isOut ? "out, heading \(Int(g.state.boat.heading))" : "at the station")."
        return s
    }
}
