import SwiftUI
import StationCore

/// Everything on the chart, in layers. It moves as one piece, so nothing slides against anything else while it zooms.
struct ChartSheet: View, Animatable {
    var view: Viewport
    let size: CGSize, full: CGSize, model: GameModel, night: Bool, still: Bool

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(view.center.x, AnimatablePair(view.center.y, view.zoom)) }
        set { view.center = Vec(newValue.first, newValue.second.first); view.zoom = newValue.second.second }
    }
    var body: some View {
        ZStack {
            if Coast.now.id == .ludington { WideChart(view: view, size: size, full: full).equatable() }
            Paper(view: view, size: size, full: full).opacity(WideChart.printed(view.zoom))
            if Coast.now.id == .ludington, !WideChart.isCovered(view, size, full) { WideChart(view: view, size: size, full: full).equatable().mask { SheetEdge(view: view, size: size, full: full).equatable() } }
            if Coast.now.id == .ludington { CloseChart(view: view, size: size, full: full).equatable() }
            SeaLayer(model: model, view: view, size: size, full: full, still: still)
            WeatherLayer(model: model, view: view, size: size, full: full)
            Print(view: view, size: size, full: full, compass: model.showsCompass, wind: model.chartWind, day: model.game.map { $0.state.weather.month * 100 + $0.state.weather.day } ?? 0, foot: model.radioIsAway && model.isPlanning ? Planner.bottomBar : 0)
            Canvas { c, _ in Plot(model: model, view: view, night: night, still: still).drawInk(&c, size) }
            lamp
            Canvas { c, _ in Plot(model: model, view: view, night: night, still: still).drawPieces(&c, size) }
        }
        .frame(width: full.width, height: full.height)
    }
    private var isLit: Bool { _ = model.beat; return Plot.isLit(model.game) }
    /// Daylight from the window, or the desk lamp at night.
    @ViewBuilder private var lamp: some View {
        if night {
            RadialGradient(stops: [.init(color: Color(red: 0.86, green: 0.70, blue: 0.56), location: 0), .init(color: Color(red: 0.66, green: 0.56, blue: 0.50), location: 0.42), .init(color: Color(red: 0.33, green: 0.34, blue: 0.40), location: 1)],
                           center: UnitPoint(x: 0.36 * size.width / full.width, y: 0.30), startRadius: 0, endRadius: size.width * 0.72)
                // The dark is taken away where the aircraft's searchlight falls.
                .mask { if isLit { Canvas { c, _ in
                    c.fill(Path(CGRect(origin: .zero, size: full)), with: .color(.white)); c.blendMode = .destinationOut
                    Plot(model: model, view: view, night: night, still: still).lit(&c, size)
                } } else { Rectangle() } }
                .blendMode(.multiply).allowsHitTesting(false)
        } else {
            LinearGradient(colors: [.white, Color(red: 0.95, green: 0.94, blue: 0.93), Color(red: 0.87, green: 0.87, blue: 0.88)], startPoint: .topLeading, endPoint: .bottomTrailing).blendMode(.multiply).allowsHitTesting(false)
        }
    }
}

/// The printed ground. The whole chart lies underneath in one soft picture, and sharp tiles for what is on the screen go on top.
struct Paper: View {
    let view: Viewport, size: CGSize, full: CGSize
    @State private var tiles = Tiles()

    var body: some View {
        let need = Tile.needed(view, size, full), level = need.map(\.level).max() ?? 0
        let o = view.point(SeaChart.now.corner, size), z = view.zoom, window = CGRect(origin: .zero, size: full)
        func place(_ r: CGRect) -> CGRect { CGRect(x: o.x + r.minX * z, y: o.y + r.minY * z, width: r.width * z, height: r.height * z) }
        let shown = tiles.ready.filter { $0.key.coast == Coast.now.id && $0.key.level <= level && place($0.key.rect).intersects(window) }.sorted { $0.key.level < $1.key.level }
        // Pictures that only move, not a canvas: following a boat slides the chart many times a second, and a canvas repaints it all.
        return ZStack(alignment: .topLeading) {
            lay(Art.chart, place(Art.sheet))
            ForEach(shown, id: \.key) { t, i in lay(i, place(t.rect)) }
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading).clipped()
        .transaction { $0.animation = nil }        // the sheet already works out every step of a slide
        .onChange(of: need, initial: true) { tiles.load(need) }
        .allowsHitTesting(false)
    }
    private func lay(_ i: Image, _ r: CGRect) -> some View { i.resizable().frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY).transition(.identity) }
}

/// One square of the printed chart. Those with a shoreline are pictures in the app, cut by `tools/chart/make_chart.py`. The others are drawn on the phone, see `ChartBuilder`.
struct Tile: Hashable, Sendable {
    let coast: Coast.ID
    let level: Int, column: Int, row: Int
    /// Points across, at zoom 1. Every tile is 1,152 pixels, and 2 more all round so no seam shows.
    /// Level 3 is for looking closely. Level 2 lies under it while it loads.
    static let across = ChartSquare.across
    var square: ChartSquare { ChartSquare(level: level, column: column, row: row) }
    init(coast: Coast.ID = Coast.now.id, level: Int, column: Int, row: Int) { self.coast = coast; self.level = level; self.column = column; self.row = row }
    init(coast: Coast.ID, square s: ChartSquare) { self.init(coast: coast, level: s.level, column: s.column, row: s.row) }
    var name: String { "\(Ground.prefix(coast))chart-\(level)-\(column)-\(row)" }
    @MainActor var rect: CGRect { let a = Self.across[level]!, m = a / 1152 * 2, o = Self.area(level); return CGRect(x: o.minX + Double(column) * a - m, y: o.minY + Double(row) * a - m, width: a + 2 * m, height: a + 2 * m) }
    /// What the tiles of a level cover. The closest ones are only for the waters where cases happen, which is the rules' own chart.
    @MainActor static func area(_ level: Int) -> CGRect { level == 3 ? CGRect(x: 0, y: 0, width: SeaChart.now.width * Viewport.base, height: SeaChart.now.height * Viewport.base) : Art.sheet }
    /// Every picture square in the app.
    static let pictures = Set(((try? FileManager.default.contentsOfDirectory(atPath: Bundle.main.resourcePath ?? "")) ?? []).filter { $0.contains("chart-") && $0.hasSuffix(".heic") }.map { String($0.dropLast(5)) })
    var isDrawn: Bool { Ground.sheets[coast]?.drawn[square] != nil }
    /// Deep inland there are none of the sharp ones.
    var isThere: Bool { isDrawn || Self.pictures.contains(name) }

    @MainActor static func needed(_ v: Viewport, _ size: CGSize, _ full: CGSize) -> [Tile] {
        let level = v.zoom > 0.6 ? 2 : v.zoom > 0.26 ? 1 : 0
        let near = v.zoom > 2.1 ? tiles(3, v, size, full) : []
        // Where there is no sharp tile, the next softer one shows.
        return near.filter(\.isThere) + tiles(level, v, size, full).reduce(into: []) { all, t in
            let u = t.isThere || t.level != 2 ? t : Tile(coast: t.coast, level: 1, column: t.column / 2, row: t.row / 2)
            if u.isThere, !all.contains(u) { all.append(u) }
        }
    }
    @MainActor private static func tiles(_ level: Int, _ v: Viewport, _ size: CGSize, _ full: CGSize) -> [Tile] {
        guard let a = across[level], v.zoom > 0.14 else { return [] }
        let area = area(level), c = v.point(SeaChart.now.corner, size), o = CGPoint(x: c.x + area.minX * v.zoom, y: c.y + area.minY * v.zoom), k = a * v.zoom
        let last = (Int((area.width / a).rounded(.up)) - 1, Int((area.height / a).rounded(.up)) - 1)
        func span(_ from: Double, _ to: Double, _ last: Int) -> [Int] { let i = max(Int((from / k).rounded(.down)), 0), j = min(Int((to / k).rounded(.down)), last); return i <= j ? Array(i...j) : [] }
        let rows = span(-o.y, full.height - o.y, last.1)
        return span(-o.x, full.width - o.x, last.0).flatMap { x in rows.map { Tile(level: level, column: x, row: $0) } }
    }
}

/// Tiles are read or drawn away from the main thread, and only the last few dozen are kept.
@Observable @MainActor
final class Tiles {
    private(set) var ready: [Tile: Image] = [:]
    @ObservationIgnored private var order: [Tile] = []
    @ObservationIgnored private var reading: Set<Tile> = []

    func load(_ need: [Tile]) {
        order.removeAll { need.contains($0) }; order += need
        while order.count > max(need.count + 12, 30) { ready[order.removeFirst()] = nil }
        for t in need where ready[t] == nil && !reading.contains(t) {
            reading.insert(t)
            Task {
                let i = await Self.read(t); reading.remove(t)
                if let i, order.contains(t) { ready[t] = i }
            }
        }
    }
    private static func read(_ t: Tile) async -> Image? {
        if t.isDrawn { return await ChartBuilder.shared.picture(t).map { Image(decorative: $0.image, scale: 1) } }
        guard let u = Bundle.main.url(forResource: t.name, withExtension: "heic") else { assertionFailure("Missing \(t.name)"); return nil }
        return await ChartBuilder.shared.picture(at: u).map { Image(decorative: $0.image, scale: 1) }
    }
}

/// Where the wide chart shows over the printed one: all of it past the sheet, and less and less over the last of the paper, so no edge shows.
struct SheetEdge: View, Equatable {
    let view: Viewport, size: CGSize, full: CGSize
    var body: some View {
        Canvas { c, _ in
            let r = WideChart.sheet(view, size), soft = min(max(60 * view.zoom, 6), 28)
            c.fill(Path(CGRect(origin: .zero, size: full)), with: .color(.white))
            c.blendMode = .destinationOut; c.addFilter(.blur(radius: soft)); c.fill(Path(r.insetBy(dx: soft * 2, dy: soft * 2)), with: .color(.white))
        }
    }
}
