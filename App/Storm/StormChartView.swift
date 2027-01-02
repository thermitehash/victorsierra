import SwiftUI
import StationCore

/// What part of the storm's chart is in the window.
struct StormView: Equatable {
    var center = Vec(0, 0), metres = 0.0
    static func widest(_ s: CGSize) -> Double { let c = StormChart.shared; return min(c.width / s.width, c.height / s.height) }
    static func start(_ s: CGSize) -> StormView {
        // From Grand Marais to the Sault, with the last known position in the upper middle, and Caribou Island above the window so that MENU doesn't lie on it.
        var v = StormView(center: StormChart.shared.position(latitude: 46.83, longitude: -85.12), metres: 150_000 / s.width); v.settle(s); return v
    }
    /// The paper always fills the window.
    mutating func settle(_ s: CGSize) {
        let c = StormChart.shared; metres = min(max(metres, 20_000 / s.width), Self.widest(s))
        let w = metres * s.width / 2, h = metres * s.height / 2
        center = Vec(min(max(center.x, w), max(c.width - w, w)), min(max(center.y, h), max(c.height - h, h)))
    }
    func point(_ p: Vec, _ s: CGSize) -> CGPoint { CGPoint(x: s.width / 2 + (p.x - center.x) / metres, y: s.height / 2 - (p.y - center.y) / metres) }
    func place(_ q: CGPoint, _ s: CGSize) -> Vec { Vec(center.x + (q.x - s.width / 2) * metres, center.y - (q.y - s.height / 2) * metres) }
}

/// The chart of eastern Lake Superior with what the desk knows on it. Everything here came by radio, was ordered, or was worked out from those.
struct StormChartView: View {
    let desk: StormDesk, size: CGSize, isNight: Bool
    @State private var view: StormView?
    @State private var from: StormView?
    @State private var pinch: StormView?
    /// Where the square was when a finger took hold of it.
    @State private var grabbed: Vec?

    var body: some View {
        let v = view ?? .start(size), _ = (desk.beat, desk.draft, desk.page)        // what the marks below depend on
        ZStack(alignment: .topTrailing) {
            StormPaper(view: v, isNight: isNight).equatable()
            Canvas { c, s in marks(&c, s, v) }
            Button { view = .start(size) } label: {
                Image(systemName: "scope").font(.system(size: 17, weight: .bold)).foregroundStyle(Tone(night: isNight).onChart).frame(width: 44, height: 44).background(RoundedRectangle(cornerRadius: 8).fill(Tone(night: isNight).back.opacity(0.9)))
            }.buttonStyle(MenuPress()).padding(10).accessibilityLabel("Show the whole search").accessibilityIdentifier("storm-recenter")
        }
        .frame(width: size.width, height: size.height).clipped().contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 3).onChanged { g in drag(g, v) }.onEnded { _ in from = nil; grabbed = nil })
        .simultaneousGesture(MagnifyGesture().onChanged { g in
            let was = pinch ?? v; if pinch == nil { pinch = v }
            let at = was.place(g.startLocation, size); var n = was; n.metres = was.metres / max(g.magnification, 0.05); n.settle(size)
            // What was between the fingers stays there.
            let now = n.place(g.startLocation, size); n.center = n.center + (at - now); n.settle(size); view = n; from = nil
        }.onEnded { _ in pinch = nil; from = nil })
        .onTapGesture(coordinateSpace: .local) { q in if desk.page == .area { desk.moveArea(to: v.place(q, size)) } }
        .accessibilityElement(children: .contain).accessibilityLabel("Chart of eastern Lake Superior").accessibilityValue(spoken).accessibilityIdentifier("storm-chart")
    }
    private func drag(_ g: DragGesture.Value, _ v: StormView) {
        guard pinch == nil else { return }
        if from == nil {
            from = v; grabbed = nil
            if desk.page == .area, let d = desk.draft { let p = v.place(g.startLocation, size), reach = max(d.side / 2, 26 * v.metres); if abs(p.x - d.center.x) <= reach, abs(p.y - d.center.y) <= reach { grabbed = d.center } }
        }
        let move = Vec(g.translation.width * v.metres, -g.translation.height * v.metres)
        if let grabbed { desk.moveArea(to: grabbed + move) } else if var n = from { n.center = n.center - move; n.settle(size); view = n }
    }

    private func marks(_ c: inout GraphicsContext, _ s: CGSize, _ v: StormView) {
        let _ = desk.beat
        let g = desk.game, k = s.height / MenuStage.height
        func box(_ q: CGPoint, _ r: Double) -> CGRect { CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r) }
        // No words go under the weather, the key in the corner or another mark.
        var taken = [CGRect(x: 0, y: 0, width: 172 * k, height: 158 * k), CGRect(x: s.width - 60, y: 0, width: 60, height: 60)]
        taken += ([g.reported.position] + g.state.finds.map(\.position) + StormUnit.allCases.compactMap(g.position)).map { box(v.point($0, s), 6) }
        taken += StormChart.shared.places.filter { $0.kind == .water }.map { p in let q = StormPaper.spot(p, v, s), w = Double(p.name.count) * (p.name == "Lake Superior" ? 11 : 6.5); return CGRect(x: q.x - w / 2, y: q.y - 7, width: w, height: 14) }
        func square(_ a: StormArea) -> CGRect { let q = v.point(a.center, s), w = a.side / v.metres; return CGRect(x: q.x - w / 2, y: q.y - w / 2, width: w, height: w) }
        /// Words beside a mark, on whichever side and line near it is free.
        func label(_ t: String, _ q: CGPoint, _ color: Color, bold: Bool = true) {
            let r = c.resolve(Text(t).font(.plot(12, bold: bold)).foregroundStyle(color)), z = r.measure(in: CGSize(width: 220, height: 40))
            let right = CGRect(x: q.x + 9, y: q.y - z.height / 2, width: z.width, height: z.height), left = right.offsetBy(dx: -18 - z.width, dy: 0), window = CGRect(origin: .zero, size: s).insetBy(dx: 4, dy: 2)
            let spots = [0.0, 1, -1, 2, -2, 3, -3, 4, 5, 6].flatMap { n in [right, left].map { $0.offsetBy(dx: 0, dy: n * (z.height + 1)) } }
            let box = spots.first { b in window.contains(b) && !taken.contains { $0.intersects(b) } } ?? (right.maxX > window.maxX ? left : right)
            taken.append(box)
            c.fill(Path(roundedRect: box.insetBy(dx: -3, dy: 0), cornerRadius: 3), with: .color(Ink.paper.opacity(isNight ? 0.62 : 0.72))); c.draw(r, in: box)
        }
        guard desk.page != .intro else { return }
        // Water already searched. The same square is drawn once, however often it was searched.
        var drawn: [CGRect] = []
        for a in g.state.searched.suffix(40).reversed() where !drawn.contains(square(a.area)) { drawn.append(square(a.area)); let r = Path(square(a.area)), ink = a.unit.isAircraft ? Ink.aircraft(isNight) : Ink.blue; c.fill(r, with: .color(ink.opacity(0.07))); c.stroke(r, with: .color(ink.opacity(0.4)), lineWidth: 0.8) }
        // Water given to a crew that isn't there yet.
        for u in g.searchers { if let crew = g.state.crews[u], crew.phase != .searching, let a = crew.area { c.stroke(Path(square(a)), with: .color((u.isAircraft ? Ink.aircraft(isNight) : Ink.blue).opacity(0.8)), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])) } }
        if desk.page == .area, let d = desk.draft {
            let r = square(d); c.fill(Path(r), with: .color(Ink.orange.opacity(0.16))); c.stroke(Path(r), with: .color(Ink.orange), lineWidth: 3)
            c.fill(Path(ellipseIn: CGRect(x: r.midX - 3, y: r.midY - 3, width: 6, height: 6)), with: .color(Ink.orange))
        }
        let at = g.reported, q = v.point(at.position, s); var cross = Path()
        for k in [-1.0, 1] { cross.move(to: CGPoint(x: q.x - 6, y: q.y - 6 * k)); cross.addLine(to: CGPoint(x: q.x + 6, y: q.y + 6 * k)) }
        c.stroke(cross, with: .color(Ink.red), style: StrokeStyle(lineWidth: 2.4, lineCap: .round)); label("Aiden Marsh, \(StormGame.words(at.time).time)", q, Ink.red)
        if let d = g.state.drift {
            let q = v.point(d.center, s), r = d.radius / v.metres
            c.stroke(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .color(Ink.red), style: StrokeStyle(lineWidth: 1.6, dash: [7, 4]))
            label("Drift, \(StormGame.words(d.time).time)", CGPoint(x: q.x - 9, y: q.y - r - 9), Ink.red)
        }
        for (i, f) in g.state.finds.enumerated() {
            let q = v.point(f.position, s), r = CGRect(x: q.x - 4, y: q.y - 4, width: 8, height: 8)
            c.fill(Path(r), with: .color(Ink.orange)); c.stroke(Path(r), with: .color(Ink.print), lineWidth: 1); label("\(i == 0 ? "Part of a lifeboat" : "Second lifeboat"), \(StormGame.words(f.time).time)", q, Ink.print)
        }
        for u in StormUnit.allCases {
            guard let p = g.position(u) else { continue }
            let q = v.point(p, s), ink = u.isAircraft ? Ink.aircraft(isNight) : u.isMerchant ? Ink.print : Ink.blue
            // Traverse City, Canada and Duluth are off this chart.
            guard CGRect(origin: .zero, size: s).insetBy(dx: -4, dy: -4).contains(q) else { continue }
            var m = Path()
            if u.isAircraft { m.move(to: CGPoint(x: q.x, y: q.y - 6)); m.addLine(to: CGPoint(x: q.x + 5.5, y: q.y + 4.5)); m.addLine(to: CGPoint(x: q.x - 5.5, y: q.y + 4.5)); m.closeSubpath() } else { m.addEllipse(in: CGRect(x: q.x - 4.5, y: q.y - 4.5, width: 9, height: 9)) }
            c.fill(m, with: .color(ink)); c.stroke(m, with: .color(Ink.paper), lineWidth: 1); label(g.name(u), q, ink)
        }
    }
    /// What the chart shows, for VoiceOver.
    private var spoken: String {
        let g = desk.game; _ = desk.beat
        return (["Aiden Marsh last reported at \(StormGame.words(g.reported.time).time)"] + StormUnit.allCases.compactMap { u in g.position(u).map { "\(g.name(u)), \(StormGame.from(StormGame.lastKnown, $0))" } }).joined(separator: ". ")
    }
}

/// The paper itself. It is apart from the marks on it, so that it is drawn again only when the chart moves.
private struct StormPaper: View, Equatable {
    let view: StormView, isNight: Bool
    private static let land = Path { p in for r in StormChart.shared.land where r.count > 2 { p.addLines(r.map { CGPoint(x: $0.x, y: -$0.y) }); p.closeSubpath() } }
    var body: some View {
        Canvas { c, s in paper(&c, s, view) }.overlay { if isNight { Color(red: 0.60, green: 0.58, blue: 0.60).blendMode(.multiply) } }
    }
    nonisolated static func == (a: StormPaper, b: StormPaper) -> Bool { a.view == b.view && a.isNight == b.isNight }
    /// Where a name of the water stands. Whitefish Bay's is clear of the ships at anchor.
    static func spot(_ p: StormChart.Place, _ v: StormView, _ s: CGSize) -> CGPoint { let q = v.point(p.position, s); return p.name == "Whitefish Bay" ? CGPoint(x: q.x - 10, y: q.y - 14) : q }
    private static func color(_ hex: Int) -> Color { Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    private func paper(_ c: inout GraphicsContext, _ s: CGSize, _ v: StormView) {
        c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Self.color(0xe4e1c8)))
        let chart = StormChart.shared, t = CGAffineTransform(a: 1 / v.metres, b: 0, c: 0, d: 1 / v.metres, tx: s.width / 2 - v.center.x / v.metres, ty: s.height / 2 + v.center.y / v.metres), land = Self.land.applying(t)
        c.stroke(land, with: .color(Self.color(0xc9d4c0)), style: StrokeStyle(lineWidth: 11, lineJoin: .round))
        // Every half degree, as on a printed chart.
        var grid = Path()
        for i in 0...6 { let y = v.point(chart.position(latitude: 46 + Double(i) / 2, longitude: -86), s).y; grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: s.width, y: y)) }
        for i in 0...8 { let x = v.point(chart.position(latitude: 47, longitude: -88 + Double(i) / 2), s).x; grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: s.height)) }
        c.stroke(grid, with: .color(Ink.print.opacity(0.28)), lineWidth: 0.5)
        c.fill(land, with: .color(Self.color(0xe2cf9f))); c.stroke(land, with: .color(Ink.print), lineWidth: 0.9)
        for p in chart.places {
            let q = v.point(p.position, s)
            switch p.kind {
            case .water: c.draw(Text(p.name).font(.printed(p.name == "Lake Superior" ? 24 : 15)).italic().foregroundStyle(Ink.print.opacity(0.75)), at: Self.spot(p, v, s))
            case .island: c.draw(Text(p.name).font(.printed(13)).foregroundStyle(Ink.print), at: CGPoint(x: q.x, y: q.y + 16))
            case .town, .light:
                c.fill(Path(ellipseIn: CGRect(x: q.x - 2.5, y: q.y - 2.5, width: 5, height: 5)), with: .color(p.kind == .light ? Ink.red : Ink.print))
                // Names of the shore stand on the land, south of their places. The land is narrow at Whitefish Point, so a line leads to its name.
                let by = p.name == "Crisp Point" ? CGPoint(x: 20, y: 16) : p.name == "Whitefish Point" ? CGPoint(x: -76, y: 43) : CGPoint(x: 0, y: 11)
                if by.x < 0 { var lead = Path(); lead.move(to: CGPoint(x: q.x - 3, y: q.y + 4)); lead.addLine(to: CGPoint(x: q.x - 29, y: q.y + 37)); c.stroke(lead, with: .color(Ink.print.opacity(0.6)), lineWidth: 0.7) }
                c.draw(Text(p.name).font(.printed(14)).foregroundStyle(Ink.print), at: CGPoint(x: q.x + by.x, y: q.y + by.y))
            }
        }
        // How far ten miles is.
        let ten = 10 * Unit.nm / v.metres, y = s.height - 18, x = 60.0
        var bar = Path(); bar.move(to: CGPoint(x: x, y: y - 4)); bar.addLine(to: CGPoint(x: x, y: y)); bar.addLine(to: CGPoint(x: x + ten, y: y)); bar.addLine(to: CGPoint(x: x + ten, y: y - 4))
        c.stroke(bar, with: .color(Ink.print), lineWidth: 1.2); c.draw(Text("10 nautical miles").font(.plot(10)).foregroundStyle(Ink.print), at: CGPoint(x: x + ten / 2, y: y - 9))
    }
}
