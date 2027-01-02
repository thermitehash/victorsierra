import SwiftUI
import StationCore

/// Everything drawn on top of the printed chart: thin ruled lines and drafting letters, then the pieces standing on it.
@MainActor
struct Plot {
    let model: GameModel, view: Viewport, night: Bool, still: Bool
    /// Drawing only what the searchlight falls on, see `searchlight`.
    var isInLight = false

    private func path(_ pts: [Vec], _ s: CGSize, closed: Bool = false) -> Path {
        var p = Path(); p.addLines(pts.map { view.point($0, s) }); if closed { p.closeSubpath() }; return p
    }

    // MARK: Ink on paper

    func drawInk(_ c: inout GraphicsContext, _ s: CGSize) {
        guard let g = model.game else { return }
        _ = model.beat
        tide(&c, s, g)
        expectedRoute(&c, s, g)
        if !g.isClosed, let m = g.probabilityMap { likelyArea(&c, s, g, m) }
        bearings(&c, s, g)
        phones(&c, s, g)
        // The aircraft's own, in its color: water it has looked over, where it has been, what it has left and where it is going.
        if let a = g.aircraftChart {
            let ink = Ink.aircraft(night)
            c.stroke(path(a.trail, s), with: .color(ink.opacity(night ? 0.65 : 0.45)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            c.stroke(path(a.searched, s), with: .color(ink.opacity(g.lead == nil ? 0.9 : 0.35)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            if a.plan.count > 1, !model.isPlanning || model.draft?.around == nil && model.planFor != .aircraft { c.stroke(path(a.plan, s), with: .color(ink), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round, dash: [5, 3.5])) }
            if a.course.count > 1 {
                c.stroke(path(a.course, s), with: .color(Ink.paper.opacity(0.7)), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                c.stroke(path(a.course, s), with: .color(ink), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round, dash: [11, 4]))
            }
        }
        // Where each boat has been, fainter than the water it searched.
        for t in g.pastTracks { c.stroke(path(t.line, s), with: .color((t.isOurs ? Ink.blue : Ink.black).opacity(0.38)), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)) }
        // Water already searched
        for (i, t) in g.state.track.enumerated() {
            var pts = t
            var line = path(pts, s)
            if i == g.state.track.count - 1, g.state.boat.phase == .searching { pts.append(g.shownBoat.position); line = shortened(pts.map { view.point($0, s) }, by: 26 * (1 - SeaLook.symbols(view.zoom))) }
            c.stroke(line, with: .color(Ink.blue), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
        // A boat coming to tow shows its course the same way, in the ink of boats that aren't yours.
        if !model.isPlanning { for a in g.shownAssets { let way = g.courseAhead(a); if way.count > 1 { course(&c, s, [model.position(of: a)] + way.dropFirst(), Ink.black.opacity(0.75)) } } }
        if !model.isPlanning {
            // While the aircraft guides 29500 in, its line stands for the way there unless the boat has to go around something.
            if g.lead == nil || g.courseAhead.count > 2 { course(&c, s, g.courseAhead, Ink.blue) }
            if let l = g.lead { guided(&c, s, l) }
            planned(&c, s, g); if g.tow == nil { kayakMark(&c, view.point(g.kayak.position, s)) }
        }
        // While a search is planned, what the others are doing stays on the chart, fainter.
        if model.isPlanning {
            for a in g.shownAssets where !a.kind.isAircraft && Searcher(Ship(a.kind)) != model.planFor { let way = g.courseAhead(a); if way.count > 1 { course(&c, s, [model.position(of: a)] + way.dropFirst(), Ink.black.opacity(0.4)) } }
            if model.planFor != .boat { course(&c, s, g.courseAhead, Ink.blue.opacity(0.5)); planned(&c, s, g) }
        }
        if model.isPlanning, let d = model.draft { draft(&c, s, g, d) }
        if let r = g.revealed { trueStory(&c, s, r) }
        if !g.isClosed, let d = g.datum, model.isPlanning, model.draft?.center != d { datumMark(&c, view.point(d, s)) }
        if !g.isClosed, !g.isReached, let d = g.datum, !model.isPlanning {
            let k = view.point(g.kayak.position, s), q = view.point(d, s)
            if g.expectedRoute.isEmpty { c.stroke(Path { $0.move(to: k); $0.addLine(to: q) }, with: .color(Ink.red), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2.2])) }
            datumMark(&c, q)
        }
        if !model.isPlanning { for v in g.landVehicles { vehicle(&c, s, v) } }
        for k in g.contacts where !(g.isClosed && k.what == nil) { sighting(&c, view.point(k.position, s), k) }
        for w in waits(g) { waited(&c, view.point(w.at, s)) }
        if let seen = g.lastSeen {
            let q = view.point(seen.position, s)
            c.stroke(Path { $0.move(to: CGPoint(x: q.x - 5, y: q.y - 5)); $0.addLine(to: CGPoint(x: q.x + 5, y: q.y + 5)); $0.move(to: CGPoint(x: q.x + 5, y: q.y - 5)); $0.addLine(to: CGPoint(x: q.x - 5, y: q.y + 5)) }, with: .color(Ink.red), lineWidth: 1.5)
        }
        if model.showsWeather { for m in model.chartMetars { airport(&c, view.point(m.station.position, s), m) } }
        labels(&c, s, g)
    }
    /// The way an overdue boat said it would go.
    private func expectedRoute(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game) {
        let r = g.expectedRoute; guard r.count > 1, let a = r.first, let b = r.last else { return }
        c.stroke(path(r, s), with: .color(Ink.black.opacity(0.7)), style: StrokeStyle(lineWidth: 1.1, dash: [8, 5]))
        // Its name goes where there is room: in view, above the line, and clear of the Wolverine and the datum.
        var busy: [CGPoint] = []
        if let f = g.ferry?.position { busy.append(view.point(f, s)) }
        if let d = g.datum { busy.append(view.point(d, s)) }
        // and of the draft's corners and the signs at the edge.
        var boxes = EdgeMarks.shown(model, view, s).map(\.box)
        if model.isPlanning, let d = model.draft {
            let track = g.groundTrack(g.flown(d)).points
            boxes += d.corners.filter(track.indices.contains).map { let q = view.point(track[$0], s); return CGRect(x: q.x - 9, y: q.y - 9, width: 18, height: 18) }
        }
        let room = CGRect(x: 110, y: 24, width: max(s.width - 230, 0), height: max(s.height - 48, 0))
        var best: CGPoint?
        for i in 2...48 {
            let q: CGPoint = view.point(b + (a - b) * (Double(i) / 50), s)
            guard room.contains(q), q.x > (best?.x ?? 0) else { continue }
            let isCrowded = busy.contains { (o: CGPoint) -> Bool in abs(o.x - q.x) < 130 && abs(o.y - q.y) < 60 } || boxes.contains { $0.intersects(CGRect(x: q.x - 46, y: q.y - 20, width: 92, height: 18)) }
            if !isCrowded { best = q }
        }
        if let q = best { letters(&c, "Expected route", CGPoint(x: q.x, y: q.y - 11), Ink.black, 10) }
    }
    /// The line without its last few points, so it doesn't run through the wake.
    private func shortened(_ q: [CGPoint], by gap: CGFloat) -> Path {
        var q = q, left = gap
        while left > 0, q.count > 1 {
            let e = q.removeLast(), p = q[q.count - 1], l = hypot(e.x - p.x, e.y - p.y)
            if l > left { q.append(CGPoint(x: e.x + (p.x - e.x) * left / l, y: e.y + (p.y - e.y) * left / l)); left = 0 } else { left -= l }
        }
        return Path { $0.addLines(q) }
    }
    /// The place the kayak was found: a red ring on clean paper, so no search line or hatching hides it.
    private func kayakMark(_ c: inout GraphicsContext, _ q: CGPoint) {
        let r = CGRect(x: q.x - 13, y: q.y - 13, width: 26, height: 26)
        c.fill(Path(ellipseIn: r.insetBy(dx: -2, dy: -2)), with: .color(Ink.paper.opacity(0.92))); c.stroke(Path(ellipseIn: r), with: .color(Ink.red), lineWidth: 2.4)
    }
    /// Something a crew called in, where they said it was: a question until they have looked, then a plain ring, or red for the paddler.
    private func sighting(_ c: inout GraphicsContext, _ q: CGPoint, _ k: Contact) {
        let ink = k.what == nil || k.isPaddler ? Ink.red : Ink.black.opacity(0.6), r = CGRect(x: q.x - 8, y: q.y - 8, width: 16, height: 16)
        c.fill(Path(ellipseIn: r.insetBy(dx: -1.5, dy: -1.5)), with: .color(Ink.paper.opacity(0.9)))
        c.stroke(Path(ellipseIn: r), with: .color(ink), lineWidth: k.what == nil ? 1.8 : 1.3)
        if k.what == nil { c.draw(Text("?").font(.plot(13, bold: true)).foregroundColor(ink), at: q) } else { c.fill(Path(ellipseIn: CGRect(x: q.x - 2.2, y: q.y - 2.2, width: 4.4, height: 4.4)), with: .color(ink)) }
    }
    /// Where 29500 was left without orders, once the case is over. Waits in one place share a mark.
    private func waits(_ g: Game) -> [(at: Vec, times: String)] {
        var all: [(at: Vec, times: String)] = []
        for w in g.boatWaits {
            let t = "\(Clock.text(w.from)) to \(Clock.text(w.to))"
            if let i = all.firstIndex(where: { $0.at.distance(to: w.at) < 300 }) { all[i].times += ", " + t } else { all.append((w.at, t)) }
        }
        return all
    }
    /// A small clock face.
    private func waited(_ c: inout GraphicsContext, _ q: CGPoint) {
        let r = CGRect(x: q.x - 8, y: q.y - 8, width: 16, height: 16)
        c.fill(Path(ellipseIn: r.insetBy(dx: -1.5, dy: -1.5)), with: .color(Ink.paper.opacity(0.9))); c.stroke(Path(ellipseIn: r), with: .color(Ink.black), lineWidth: 1.5)
        c.stroke(Path { $0.move(to: CGPoint(x: q.x, y: q.y - 5)); $0.addLine(to: q); $0.addLine(to: CGPoint(x: q.x + 4, y: q.y + 2)) }, with: .color(Ink.black), lineWidth: 1.5)
    }
    /// A land vehicle where it should be by now, on the road it takes. A plain letter in a box: medical emblems are protected.
    private func vehicle(_ c: inout GraphicsContext, _ s: CGSize, _ v: LandVehicle) {
        let ink = [.ambulance, .medevac].contains(v.kind) ? Ink.red : Ink.black
        // Dashes along the road, and dots for the part on foot.
        for (way, dash) in [(v.road, [5, 3]), (v.foot, [0.1, 4])] as [([Vec], [CGFloat])] where way.count > 1 {
            c.stroke(path(way, s), with: .color(Ink.paper.opacity(0.8)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
            c.stroke(path(way, s), with: .color(ink.opacity(0.75)), style: StrokeStyle(lineWidth: dash[0] < 1 ? 2 : 1.4, lineCap: .round, lineJoin: .round, dash: dash))
        }
        let q = view.point(v.position, s), b = Path(roundedRect: CGRect(x: q.x - 8, y: q.y - 8, width: 16, height: 16), cornerRadius: 3)
        c.fill(b, with: .color(ink)); c.stroke(b, with: .color(Ink.paper), lineWidth: 1.2)
        c.draw(Text(v.letter).font(.plot(12, bold: true)).foregroundColor(Ink.paper), at: q)
    }
    private func datumMark(_ c: inout GraphicsContext, _ q: CGPoint) {
        let b = CGRect(x: q.x - 4.5, y: q.y - 4.5, width: 9, height: 9)
        c.fill(Path(b), with: .color(Ink.paper.opacity(0.85))); c.stroke(Path(b), with: .color(Ink.black), lineWidth: 1.2)
        c.fill(Path(ellipseIn: CGRect(x: q.x - 1.4, y: q.y - 1.4, width: 2.8, height: 2.8)), with: .color(Ink.black))
    }
    /// The lake beside Ludington, where the shore runs north and south.
    private func west(_ s: CGSize) -> Path {
        var lake = Path(), y: CGFloat = 0; lake.move(to: CGPoint(x: -10, y: -10))
        while y <= s.height + 6 {
            let north: Double = view.position(CGPoint(x: 0, y: y), s).y, edge: Double = SeaChart.now.shore(beside: north)
            lake.addLine(to: CGPoint(x: view.point(Vec(edge, north), s).x, y: y)); y += 3
        }
        lake.addLine(to: CGPoint(x: -10, y: s.height + 10)); lake.closeSubpath()
        return lake
    }
    /// The water in the window, in strips, for a shore that bends.
    private func water(_ s: CGSize) -> Path {
        var p = Path(); let step: CGFloat = 3, c = SeaChart.now
        for y in stride(from: CGFloat(0), to: s.height + step, by: step) {
            var from: CGFloat?
            for x in stride(from: CGFloat(0), through: s.width + step, by: step) {
                let wet = x <= s.width && c.isWater(view.position(CGPoint(x: x, y: y + step / 2), s))
                if wet { from = from ?? x } else if let f = from { p.addRect(CGRect(x: f, y: y, width: x - f, height: step)); from = nil }
            }
        }
        return p
    }
    private func likelyArea(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game, _ m: ProbabilityMap) {
        var outer = Path(), inner = Path()
        for l in m.area90 { outer.addPath(path(l, s, closed: true)) }
        for l in m.area50 { inner.addPath(path(l, s, closed: true)) }
        let even = FillStyle(eoFill: true)
        // Nobody adrift is on land, so the shading stops at the shore.
        let lake = Coast.now.id == .ludington ? west(s) : water(s)
        c.drawLayer { w in
        w.clip(to: lake)
        w.drawLayer { h in
            h.fill(outer, with: .color(Ink.red.opacity(0.07)), style: even); h.fill(inner, with: .color(Ink.red.opacity(0.09)), style: even)
            func hatch(_ area: Path, _ shift: CGFloat) {
                h.drawLayer { k in
                    k.clip(to: area, style: even)
                    let b = area.boundingRect.intersection(CGRect(origin: .zero, size: s)); guard !b.isNull else { return }
                    var lines = Path(); let slope: CGFloat = 0.4
                    var x = (b.minX / 6).rounded(.down) * 6 + shift
                    while x < b.maxX + b.height * slope { lines.move(to: CGPoint(x: x, y: b.minY)); lines.addLine(to: CGPoint(x: x - b.height * slope, y: b.maxY)); x += 6 }
                    k.stroke(lines, with: .color(Ink.red.opacity(0.55)), lineWidth: 0.5)
                }
            }
            hatch(outer, 0); hatch(inner, 3)
            // The hatching thins where the boat has looked.
            h.blendMode = .destinationOut
            // That water has drifted since, so the thin places move with it.
            let looked = g.searchedWater, widest = looked.map(\.width).max() ?? 1
            for t in looked { h.stroke(path(t.line, s), with: .color(.black.opacity(0.5)), style: StrokeStyle(lineWidth: max(6, 420 * view.scale) * t.width / widest, lineCap: .round, lineJoin: .round)) }
        }
        w.stroke(outer, with: .color(Ink.red), lineWidth: 1.25)
        w.stroke(inner, with: .color(Ink.red), style: StrokeStyle(lineWidth: 0.8, dash: [4, 2.5]))
        }
    }
    private func bearings(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game) {
        for (i, b) in g.bearings.enumerated() {
            let a = b.from, e = a + Vec.polar(b.degrees, 45000)
            c.stroke(path([a, e], s), with: .color(Ink.black.opacity(0.75)), style: StrokeStyle(lineWidth: 0.9, dash: [9, 2.5, 2, 2.5]))
            let q = view.point(a + Vec.polar(b.degrees, 7000 + Double(i / 2 % 3) * 3500), s)
            letters(&c, "\(String(format: "%03d", Int(b.degrees))) at \(Clock.text(b.time))", q, Ink.black, 10)
        }
    }
    /// Where the phone was: a circle, or the side of a tower. Never a point.
    private func phones(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game) {
        for (i, a) in g.phoneAreas.enumerated() {
            let last = i == g.phoneAreas.count - 1, ink = Ink.black.opacity(last ? 0.85 : 0.4), q = view.point(a.center, s)
            if let d = a.toward {
                let edge = stride(from: d - Tuning.cellHalfWidth, through: d + Tuning.cellHalfWidth, by: 5).map { a.center + Vec.polar($0, a.radius) }
                c.stroke(path([a.center] + edge, s, closed: true), with: .color(ink), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                if last { letters(&c, "Phone tower at \(Clock.text(a.time))", view.point(a.center + Vec.polar(d, 8000), s), Ink.black, 10) }
            } else {
                let r = max(CGFloat(a.radius) * view.scale, 11)        // wide enough to show around the datum mark
                c.stroke(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .color(ink), style: StrokeStyle(lineWidth: 1.4, dash: [3, 2.5]))
            }
        }
    }
    /// The way out to the search and the way home, in longer dashes than the search itself.
    private func course(_ c: inout GraphicsContext, _ s: CGSize, _ way: [Vec], _ ink: Color) {
        guard way.count > 1 else { return }
        c.stroke(path(way, s), with: .color(Ink.paper.opacity(0.7)), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
        c.stroke(path(way, s), with: .color(ink), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round, dash: [11, 4]))
    }
    private func planned(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game) {
        let (rest, leg) = g.planAhead; guard rest.count > 1, let plan = g.state.plan else { return }
        let now = legsNow(plan, leg, rest.count)
        if now < rest.count - 1 { c.stroke(path(Array(rest[now...]), s), with: .color(Ink.blue.opacity(0.75)), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round, dash: [3, 2.5])) }
        c.stroke(path(Array(rest[...now]), s), with: .color(Ink.blue), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round, dash: [5, 3.5]))
        // On plotters a monitored route has a circle at each turn.
        let sym = SeaLook.symbols(view.zoom)
        if sym > 0 { for q in rest.dropFirst().map({ view.point($0, s) }) { c.stroke(Path(ellipseIn: CGRect(x: q.x - 1.5, y: q.y - 1.5, width: 3, height: 3)), with: .color(Ink.blue.opacity(sym)), lineWidth: 1) } }
        legNumbers(&c, s, rest, from: plan.kind == .victorSierra ? (leg - 1) % SearchPlan.sectorLegs + 1 : leg, count: plan.kind == .victorSierra ? now : 6)
    }
    /// How many of the legs ahead belong to the pass under way. A second pass is drawn lighter.
    private func legsNow(_ p: SearchPlan, _ leg: Int, _ points: Int) -> Int {
        p.kind == .victorSierra ? min(SearchPlan.sectorLegs - (leg - 1) % SearchPlan.sectorLegs, points - 1) : points - 1
    }
    private func legNumbers(_ c: inout GraphicsContext, _ s: CGSize, _ p: [Vec], from first: Int = 1, count: Int, ink: Color = Ink.blue) {
        for i in 0..<min(count, p.count - 1) {
            let a = view.point(p[i], s), b = view.point(p[i + 1], s), l = hypot(b.x - a.x, b.y - a.y); guard l > 34 else { continue }
            let q = CGPoint(x: (a.x + b.x) / 2 + (b.y - a.y) / l * 8, y: (a.y + b.y) / 2 - (b.x - a.x) / l * 8)
            c.fill(Path(ellipseIn: CGRect(x: q.x - 6, y: q.y - 6, width: 12, height: 12)), with: .color(Ink.paper.opacity(0.75)))
            c.draw(Text("\(i + first)").font(.plot(9, bold: true)).foregroundColor(ink), at: q)
        }
    }
    /// The aircraft leading 29500 to someone, in its color, with the bearing and the distance from the boat as they are now.
    private func guided(_ c: inout GraphicsContext, _ s: CGSize, _ l: (from: Vec, to: Vec, bearing: Double, miles: Double)) {
        let way = path([l.from, l.to], s), a = view.point(l.from, s), b = view.point(l.to, s), d = hypot(b.x - a.x, b.y - a.y)
        c.stroke(way, with: .color(Ink.paper.opacity(0.8)), style: StrokeStyle(lineWidth: 5)); c.stroke(way, with: .color(Ink.aircraft(night)), style: StrokeStyle(lineWidth: 2, dash: [7, 4]))
        guard d > 90 else { return }        // the ends carry names of their own
        let far = l.miles >= 0.55 ? String(format: "%.1f nm", l.miles) : "\(Int((l.miles * Unit.nm / 0.9144 / 100).rounded()) * 100) yards"
        letters(&c, "\(String(format: "%03d°", Int(l.bearing.rounded()) % 360))  \(far)", CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), Ink.aircraft(night), 12)
    }
    /// The aircraft's water around the draft, with a ring to move it by.
    private func aircraftDraft(_ c: inout GraphicsContext, _ s: CGSize) {
        let p = model.aircraftDraft; guard p.count > 1, let q = model.aircraftRing(view, s) else { return }
        let ink = Ink.aircraft(night), ring = CGRect(x: q.x - 11, y: q.y - 11, width: 22, height: 22)
        c.stroke(path(p, s), with: .color(Ink.paper.opacity(0.7)), style: StrokeStyle(lineWidth: 4.5, lineJoin: .round))
        c.stroke(path(p, s), with: .color(ink), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round, dash: [6, 3]))
        c.fill(Path(ellipseIn: ring), with: .color(Ink.paper.opacity(0.85))); c.stroke(Path(ellipseIn: ring), with: .color(ink), lineWidth: 1.8)
        for k in [0.0, 90, 180, 270] { let r = k * .pi / 180; c.stroke(Path { $0.move(to: CGPoint(x: q.x + 4 * cos(r), y: q.y + 4 * sin(r))); $0.addLine(to: CGPoint(x: q.x + 17 * cos(r), y: q.y + 17 * sin(r))) }, with: .color(ink), lineWidth: 1.4) }
    }
    private func draft(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game, _ d: SearchPlan) {
        aircraftDraft(&c, s)
        // The real path over the ground. Each pass starts farther down the drift.
        let ink = model.planFor == .boat ? Ink.blue : model.planFor.isAircraft ? Ink.aircraft(night) : Ink.black
        let plan = model.flown(d), all = model.track(plan).points, p = Array(all[...legsNow(plan, 1, all.count)])
        if p.count < all.count {
            let again = path(Array(all[(p.count - 1)...]), s)
            c.stroke(again, with: .color(Ink.paper.opacity(0.8)), style: StrokeStyle(lineWidth: 4.5, lineJoin: .round))
            c.stroke(again, with: .color(ink.opacity(0.85)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round, dash: [3, 2.5]))
        }
        c.stroke(path([d.center, p[0]], s), with: .color(ink), style: StrokeStyle(lineWidth: 1, dash: [1.5, 2.5]))
        c.stroke(path(p, s), with: .color(Ink.paper.opacity(0.8)), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
        c.stroke(path(p, s), with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round, dash: [6, 3]))
        legNumbers(&c, s, p, count: d.kind == .victorSierra ? 9 : 4, ink: ink)
        kayakMark(&c, view.point(g.kayak.position, s))
        // Round grips to turn it by. They look small, but a finger catches one from 32 points away.
        for k in d.corners {
            let a = view.point(p[k], s), r = CGRect(x: a.x - 3.5, y: a.y - 3.5, width: 7, height: 7)
            c.fill(Path(ellipseIn: r), with: .color(Ink.paper)); c.stroke(Path(ellipseIn: r), with: .color(ink), lineWidth: 1.6)
        }
        let q = view.point(d.center, s)
        c.stroke(Path(ellipseIn: CGRect(x: q.x - 15, y: q.y - 15, width: 30, height: 30)), with: .color(ink), lineWidth: 1.4)
        for a in [0.0, 90, 180, 270] {
            let r = a * .pi / 180
            c.stroke(Path { $0.move(to: CGPoint(x: q.x + 15 * cos(r), y: q.y + 15 * sin(r))); $0.addLine(to: CGPoint(x: q.x + 21 * cos(r), y: q.y + 21 * sin(r))) }, with: .color(ink), lineWidth: 1.4)
        }
        if d.center == g.datum { datumMark(&c, q) } else if d.center != g.kayak.position { c.fill(Path(ellipseIn: CGRect(x: q.x - 2.5, y: q.y - 2.5, width: 5, height: 5)), with: .color(ink)) }
    }
    private func trueStory(_ c: inout GraphicsContext, _ s: CGSize, _ r: (separation: Vec, separated: Double, track: [Vec], final: Vec, kayakTrack: [Vec])) {
        c.stroke(path(r.kayakTrack, s), with: .color(Color(red: 0.62, green: 0.42, blue: 0.02)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        c.stroke(path(r.track, s), with: .color(Ink.red), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        let a = view.point(r.separation, s), b = view.point(r.final, s)
        c.fill(Path(ellipseIn: CGRect(x: a.x - 4, y: a.y - 4, width: 8, height: 8)), with: .color(Ink.black))
        c.fill(Path(ellipseIn: CGRect(x: b.x - 5, y: b.y - 5, width: 10, height: 10)), with: .color(Ink.red))
    }

    /// The dot of an airport's report: green, blue, red or pink for how good the weather is to fly in.
    private func airport(_ c: inout GraphicsContext, _ q: CGPoint, _ m: Metar) {
        let r = CGRect(x: q.x - 5.5, y: q.y - 5.5, width: 11, height: 11)
        c.fill(Path(ellipseIn: r.insetBy(dx: -2, dy: -2)), with: .color(Ink.paper)); c.fill(Path(ellipseIn: r), with: .color(m.category.color)); c.stroke(Path(ellipseIn: r), with: .color(Ink.black), lineWidth: 1)
    }

    // MARK: Lettering

    private struct Label { let at: CGPoint, gap: CGFloat, title: String, second: String, color: Color }
    private func labels(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game) {
        var list: [Label] = []
        if let r = g.revealed {
            list.append(Label(at: view.point(r.separation, s), gap: 10, title: g.endLabels.start, second: g.endLabels.startNote, color: Ink.black))
            list.append(Label(at: view.point(r.final, s), gap: 12, title: g.endLabels.end, second: g.state.outcome == .suspended ? "Where they were" : "At the end", color: Ink.red))
        } else if !g.isReached, let d = g.datum {
            list.append(Label(at: view.point(d, s), gap: 14, title: "DATUM \(Clock.text(g.clock))", second: "Best estimate", color: Ink.black))
        }
        let scene = g.sceneLabel
        if let t = g.tow { list.append(Label(at: towed(t, s).at, gap: 17, title: t.name, second: "In tow", color: Ink.red)) }
        else if let w = g.burnedBoat { list.append(Label(at: view.point(w.position, s), gap: 17, title: "STARDUST", second: w.isBurning ? "On fire, nobody aboard" : "Burned, adrift", color: Ink.red)) }
        else { list.append(Label(at: view.point(g.kayak.position, s), gap: 15, title: scene.title, second: scene.second, color: Ink.red)) }
        let b = g.shownBoat
        if b.isOut { list.append(Label(at: view.point(b.position, s), gap: 21, title: Script.shown("29500"), second: String(format: "C %03d  S %d", Int(b.heading), Int(b.speedKnots.rounded())), color: Ink.blue)) }
        for p in g.shownHelpers { list.append(Label(at: view.point(p.position, s), gap: 16, title: p.owner.name, second: String(format: "C %03d  S %d", Int(p.heading), Int(p.speedKnots.rounded())), color: Ink.black)) }
        if let f = g.ferry { list.append(Label(at: view.point(f.position, s), gap: max(24, ferryReach(f)), title: "WOLVERINE", second: f.note, color: Ink.black)) }
        for p in g.passing where view.zoom > 0.5 || p.note == "Coming to help" { list.append(Label(at: view.point(p.position, s), gap: 16, title: p.name, second: p.speedKnots > 0 ? String(format: "%@  S %d", p.note, Int(p.speedKnots.rounded())) : p.note, color: Ink.black.opacity(0.75))) }
        for a in g.shownAssets { list.append(Label(at: view.point(model.position(of: a), s), gap: 16, title: a.name, second: a.speedKnots > 1 ? String(format: "%@  S %d", g.note(a), Int(a.speedKnots.rounded())) : g.note(a), color: a.kind == .helicopter ? Ink.aircraft(night) : Ink.black)) }
        if let f = g.finder, g.revealed == nil { list.append(Label(at: beside(g, s), gap: 16, title: Script.shown("SECOND WIND") + (f.isHere ? "" : " \(Clock.text(f.heard))"), second: f.isHere ? "With the kayak" : "Last reported here", color: Ink.black.opacity(f.strength))) }
        if let a = g.phoneAreas.last, a.toward == nil { list.append(Label(at: view.point(a.center, s), gap: max(15, min(CGFloat(a.radius) * view.scale, 60)), title: "PHONE \(Clock.text(a.time))", second: "Somewhere in the circle", color: Ink.black)) }
        // Once the case is closed, "At the end" marks the same place as where they were found.
        for k in g.contacts where !(g.lead != nil && k.what == nil) && !(k.isPaddler && (g.revealed != nil || g.isNamed)) && !(g.isClosed && k.what == nil) { list.append(Label(at: view.point(k.position, s), gap: 11, title: k.what == nil ? "IN THE WATER \(Clock.text(k.time))" : "\(k.name) \(Clock.text(k.time))", second: k.isHearsay ? "Reported by \(k.by)" : k.isPaddler ? "Found by \(k.by)" : k.what == nil ? "\(k.by) is checking" : "Checked by \(k.by)", color: k.what == nil || k.isPaddler ? Ink.red : Ink.black.opacity(0.75))) }
        for w in waits(g) { list.append(Label(at: view.point(w.at, s), gap: 11, title: Script.shown("29500") + " WAITED", second: w.times, color: Ink.black)) }
        for v in g.landVehicles { list.append(Label(at: view.point(v.position, s), gap: 12, title: v.title, second: v.second, color: [.ambulance, .medevac].contains(v.kind) ? Ink.red : Ink.black)) }
        if let l = g.lastSeen { list.append(Label(at: view.point(l.position, s), gap: 9, title: "SEEN \(Clock.text(l.time))", second: g.state.kind == .overdue ? "By a ship passing it" : "Paddling", color: Ink.red)) }

        if model.showsWeather { for m in model.chartMetars { list.append(Label(at: view.point(m.station.position, s), gap: 13, title: "\(m.station.code) \(Clock.text(m.time))", second: m.short, color: Ink.black)) } }

        var taken = list.map { CGRect(x: $0.at.x - $0.gap * 0.55, y: $0.at.y - $0.gap * 0.55, width: $0.gap * 1.1, height: $0.gap * 1.1) }
        // Lettering keeps clear of the pieces standing on the chart.
        func block(at q: CGPoint, _ w: CGFloat, _ h: CGFloat) { taken.append(CGRect(x: q.x - w / 2, y: q.y - h / 2, width: w, height: h)) }
        func block(_ p: Vec, _ w: CGFloat, _ h: CGFloat) { block(at: view.point(p, s), w, h) }
        taken += model.glass(s) + EdgeMarks.shown(model, view, s).map(\.box)        // the keys on the glass, and the signs at the edge
        // and of the note along the edge, and the plan's keys above and below while the radio is away,
        let isBarred = model.radioIsAway && model.isPlanning, foot = isBarred ? Planner.bottomBar : 0
        taken.append(CGRect(x: s.width - 196, y: s.height - 20 - foot, width: 196, height: 20))
        if isBarred { taken.append(CGRect(x: 0, y: s.height - foot, width: s.width, height: foot)); taken.append(CGRect(x: 0, y: 0, width: s.width, height: Planner.topBar)) }
        // and of the camera, when the phone is turned so that it lies on the chart,
        taken.append(CGRect(x: 0, y: s.height / 2 - 70, width: 54, height: 140))
        // and of the printed names.
        let names = printedNames(s); taken += names
        if SeaLook.landmarks(view.zoom) < 1 { for l in Art.ground.lights where l.mark.isAway != true { let q = view.point(l.at, s); block(at: CGPoint(x: q.x, y: q.y - 7), l.mark.isSmall ? 12 : 22, l.mark.isSmall ? 24 : 30) } }
        for o in Floats.all where o.buoy.zoom <= view.zoom && o.buoy.seen(month: g.state.weather.month, day: g.state.weather.day) != nil { let q = view.point(o.at, s); if CGRect(origin: .zero, size: s).contains(q), !Floats.isCovered(q, by: names, view.zoom) { let k = Floats.size(view.zoom); block(at: CGPoint(x: q.x, y: q.y - 4 * k), 11 * k, 15 * k) } }
        let isMark = SeaLook.landmarks(view.zoom) > 0.5; block(at: stationSpot(s), isMark ? 20 : 56, isMark ? 20 : 44); block(g.kayak.position, 30, 30)
        if b.isOut {
            block(b.position, 28, 28)
            if SeaLook.symbols(view.zoom) < 1, b.speedKnots > 2 { block(b.position - Vec.polar(b.heading, 22 / view.scale), 18, 18) }        // the wake
        }
        for p in [g.shipOnChart, g.tugOnChart] { if let p { for d in stride(from: -36.0, through: 36, by: 18) { block(p.position + Vec.polar(p.heading, d / view.scale), 20, 20) } } }
        // The smoke would hide whatever is written under it.
        if let w = g.smoke { let q = view.point(g.kayak.position, s), a = w * .pi / 180; for d in stride(from: 14.0, through: 66, by: 13) { block(at: CGPoint(x: q.x + d * sin(a), y: q.y - d * cos(a)), 30, 30) } }
        for a in g.shownAssets { let w: CGFloat = a.kind.isAircraft ? 42 : 18; block(model.position(of: a), w, w) }
        for p in g.passing { block(p.position, 18, 18) }
        if let k = model.card { block(model.drawn(k), 58, 58) }        // the ring around the boat on the radio's screen
        taken += countdowns(&c, s, g, draws: false)
        // and of the dashed lines to where the boats are going.
        if !model.isPlanning {
            for way in [g.courseAhead] + g.shownAssets.map({ g.courseAhead($0) }) {
                let q = way.map { view.point($0, s) }
                for (a, b) in zip(q, q.dropFirst()) { if let (a, b) = Self.inside(a, b, CGRect(origin: .zero, size: s)) { taken += Self.along(a, b).map { CGRect(x: $0.x - 2.5, y: $0.y - 2.5, width: 5, height: 5) } } }
            }
        }
        // A small plan stays in the clear: the lettering goes round it, with a line to its mark.
        // A place farther off only wins when nothing nearer is clear, because the reach itself counts against it.
        var reaches: [CGFloat] = [0, 16, 34, 56, 80, 110, 140]
        if model.isPlanning, let d = model.draft {
            let q = model.track(model.flown(d)).points.map { view.point($0, s) }, x = q.map(\.x), y = q.map(\.y)
            if let l = x.min(), let r = x.max(), let t = y.min(), let b = y.max(), r - l < s.width * 0.45 {
                taken.append(CGRect(x: l, y: t, width: r - l, height: b - t).insetBy(dx: -8, dy: -8)); reaches += [170]
            }
        }
        let window = CGRect(origin: .zero, size: s).insetBy(dx: 6, dy: 6); var written: [CGRect] = []
        for l in list {
            guard window.insetBy(dx: -20, dy: -20).contains(l.at) else { continue }
            let one = c.resolve(Text(l.title).font(.plot(12, bold: true)).kerning(0.3).foregroundColor(l.color)), two = c.resolve(Text(l.second).font(.plot(10.5)).kerning(0.3).foregroundColor(l.color))
            let a = one.measure(in: s), b = two.measure(in: s), w = max(a.width, b.width), h: CGFloat = 25
            var best: (CGRect, CGFloat)?
            for reach in reaches.map({ l.gap + $0 }) {
                for (dx, dy) in [(1.0, 0.0), (-1, 0), (0.8, -0.8), (0.8, 0.8), (-0.8, -0.8), (-0.8, 0.8), (0, -1), (0, 1)] as [(CGFloat, CGFloat)] {
                    let x = l.at.x + dx * reach + (dx > 0 ? 0 : dx < 0 ? -w : -w / 2), y = l.at.y + dy * reach + (dy > 0 ? 0 : dy < 0 ? -h : -h / 2)
                    let r = CGRect(x: x, y: y, width: w, height: h)
                    // A line to its mark may not cross other lettering.
                    let (e, d): (CGPoint, CGFloat) = Self.reach(l.at, r)
                    let crossed: Bool = d > l.gap + 12 && Self.along(l.at, e).contains { (p: CGPoint) -> Bool in written.contains { $0.contains(p) } }
                    let hidden: CGFloat = taken.reduce(0) { let i = $1.intersection(r); return $0 + (i.isNull ? 0 : i.width * i.height) }
                    let clash: CGFloat = hidden + (window.contains(r) ? 0 : 5000) + (crossed ? 600 : 0) + (written.contains { $0.intersects(r) } ? 300 : 0) + reach
                    if best == nil || clash < best!.1 { best = (r, clash) }
                }
            }
            guard let r = best?.0 else { continue }
            taken.append(r.insetBy(dx: -4, dy: -1)); written.append(r.insetBy(dx: -4, dy: -1))
            let (e, d) = Self.reach(l.at, r)
            if d > l.gap + 12 {
                let k = min(l.gap * 0.5, d) / max(d, 1)
                taken += Self.along(l.at, e).map { CGRect(x: $0.x - 3, y: $0.y - 3, width: 6, height: 6) }        // no later lettering on the line
                c.stroke(Path { $0.move(to: CGPoint(x: l.at.x + (e.x - l.at.x) * k, y: l.at.y + (e.y - l.at.y) * k)); $0.addLine(to: e) }, with: .color(Ink.black), lineWidth: 0.6)
            }
            c.fill(Path(roundedRect: r.insetBy(dx: -3, dy: -1), cornerRadius: 3), with: .color(Ink.paper.opacity(0.8)))        // a depth under it must not read as part of it
            c.draw(one, at: CGPoint(x: r.minX, y: r.minY), anchor: .topLeading); c.draw(two, at: CGPoint(x: r.minX, y: r.minY + 12.5), anchor: .topLeading)
        }
    }
    /// The point of a label nearest to its mark, and how far off it is.
    private static func reach(_ q: CGPoint, _ r: CGRect) -> (CGPoint, CGFloat) {
        let e = CGPoint(x: min(max(q.x, r.minX - 2), r.maxX + 2), y: min(max(q.y, r.minY), r.maxY)); return (e, hypot(e.x - q.x, e.y - q.y))
    }
    /// Points every 5 along the line between the two.
    private static func along(_ a: CGPoint, _ b: CGPoint) -> [CGPoint] {
        let n = max(Int(hypot(b.x - a.x, b.y - a.y) / 5), 1); return (0...n).map { let k = CGFloat($0) / CGFloat(n); return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k) }
    }
    /// The part of a line that lies in `r`.
    static func inside(_ a: CGPoint, _ b: CGPoint, _ r: CGRect) -> (CGPoint, CGPoint)? {
        var from: CGFloat = 0, to: CGFloat = 1; let d = CGPoint(x: b.x - a.x, y: b.y - a.y)
        for (p, q) in [(-d.x, a.x - r.minX), (d.x, r.maxX - a.x), (-d.y, a.y - r.minY), (d.y, r.maxY - a.y)] as [(CGFloat, CGFloat)] {
            if p == 0 { if q < 0 { return nil } } else if p < 0 { from = max(from, q / p) } else { to = min(to, q / p) }
        }
        return from < to ? (CGPoint(x: a.x + d.x * from, y: a.y + d.y * from), CGPoint(x: a.x + d.x * to, y: a.y + d.y * to)) : nil
    }
    func printedNames(_ s: CGSize) -> [CGRect] {
        let o = view.point(SeaChart.now.corner, s)
        return Art.names.filter { $0.zoom <= view.zoom }.map { n in CGRect(x: o.x + n.at.x * view.zoom - n.anchor.x, y: o.y + n.at.y * view.zoom - n.anchor.y, width: n.size.width, height: n.size.height) }
    }
    /// The countdown for each crew getting ready: the boats of the harbor above the station, and those from elsewhere in the corner.
    private func countdowns(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game, draws: Bool = true) -> [CGRect] {
        typealias Item = (name: String, left: Double, color: Color, ship: Ship?, at: Vec)
        var harbor: [Item] = [], away: [Item] = []
        if let left = g.launchCountdown { harbor.append((Script.shown("29500"), left, Ink.orange, .ours, Place.station)) }
        for p in g.helperCountdowns { harbor.append((p.owner.name, p.seconds, Ink.gray, p.owner == .sheriff ? .sheriff : .city, Place.harborEntrance)) }
        for a in g.assetCountdowns {
            if a.kind.isAircraft { away.insert((a.name, a.seconds, Ink.air, Ship(a.kind), a.position), at: a.kind == .helicopter ? 0 : away.count) }
            else if [.towboat, .tug, .lifeboat47, .response45].contains(a.kind) { away.append((a.name, a.seconds, Ink.gray, Ship(a.kind), a.position)) }
            else { harbor.append((a.name, a.seconds, a.kind == .secondBoat ? Ink.orange : Ink.gray, Ship(a.kind), a.position)) }
        }
        let all = harbor + away; guard !all.isEmpty else { if draws { model.placed([]) }; return [] }
        func title(_ i: Item) -> GraphicsContext.ResolvedText { c.resolve(Text("\(i.name) \(i.ship == .helicopter && g.isRefueling ? "REFUELING" : "GETTING READY")").font(.plot(10, bold: true)).kerning(0.3).foregroundColor(Ink.black)) }
        func width(_ i: Item) -> CGFloat { title(i).measure(in: s).width + 16 }
        let q = stationSpot(s), lift = 41 - 11 * SeaLook.landmarks(view.zoom), barred = model.radioIsAway && model.isPlanning
        let top: CGFloat = barred ? Planner.topBar : 8, bottom: CGFloat = barred ? Planner.bottomBar + 6 : model.showsWeather ? WeatherTime.height + WeatherTime.foot + 6 : 12
        let beside: CGFloat = model.radioIsAway && model.missedCall != nil ? 214 : 76
        func place(_ away: [Item]) -> (harbor: [CGRect], away: [CGRect]) { Countdowns.place(station: q, lift: lift, in: s, top: top, bottom: bottom, harbor: harbor.map(width), away: away.map(width), clear: searchBox(g, s), beside: beside) }
        // The aircraft stands first among those from elsewhere.
        var at = place(away), base: CGPoint?
        if let a = away.first, a.ship == .helicopter {
            let p = view.point(a.at, s), rest = place(Array(away.dropFirst()))
            if let r = Countdowns.over(base: p, width: width(a), in: s, top: top, bottom: bottom, not: rest.harbor + rest.away + model.glass(s)) { at = (rest.harbor, [r] + rest.away); base = p }
        }
        let rects = at.harbor + at.away
        guard draws else { return rects }
        let c = dusk(c)
        model.placed(zip(all, rects).map { ($1, $0.ship, $0.at) })
        if let r = at.harbor.first, r.maxY == q.y - lift, r.midX == q.x {
            c.fill(Path { $0.move(to: CGPoint(x: q.x - 6, y: r.maxY - 1)); $0.addLine(to: CGPoint(x: q.x + 6, y: r.maxY - 1)); $0.addLine(to: CGPoint(x: q.x, y: r.maxY + 19)) }, with: .color(harbor[0].color))
        } else if let r = at.harbor.first, CGRect(origin: .zero, size: s).contains(q), !r.insetBy(dx: -14, dy: -14).contains(q) {
            // Moved off a search, it keeps a line to the station.
            c.stroke(Path { $0.move(to: CGPoint(x: min(max(q.x, r.minX + 4), r.maxX - 4), y: min(max(q.y, r.minY + 4), r.maxY - 4))); $0.addLine(to: q) }, with: .color(harbor[0].color), lineWidth: 2)
        }
        if let base, let r = at.away.first {
            let edge = r.midY < base.y ? r.maxY - 1 : r.minY + 1, x = min(max(base.x, r.minX + 8), r.maxX - 8), tip = r.midY < base.y ? base.y - 12 : base.y + 12
            c.fill(Path { $0.move(to: CGPoint(x: x - 6, y: edge)); $0.addLine(to: CGPoint(x: x + 6, y: edge)); $0.addLine(to: CGPoint(x: base.x, y: tip)) }, with: .color(away[0].color))
        }
        for (item, r) in zip(all, rects) {
            let n = Int(item.left.rounded(.up)), time = c.resolve(Text(String(format: "%d:%02d", n / 60, n % 60)).font(.plot(19, bold: true)).monospacedDigit().foregroundColor(Ink.black))
            c.fill(Path(roundedRect: r, cornerRadius: 4), with: .color(item.color)); c.stroke(Path(roundedRect: r, cornerRadius: 4), with: .color(Ink.black.opacity(0.7)), lineWidth: 0.8)
            c.draw(title(item), at: CGPoint(x: r.midX, y: r.minY + 10)); c.draw(time, at: CGPoint(x: r.midX, y: r.minY + 26))
        }
        return rects
    }
    /// What the search that was ordered covers on the screen. No countdown lies on it.
    private func searchBox(_ g: Game, _ s: CGSize) -> CGRect? {
        let p = g.planPath.map { view.point($0, s) }; guard let a = p.first else { return nil }
        return p.reduce(CGRect(origin: a, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }.insetBy(dx: -8, dy: -8)
    }
    /// For the bright marks that stand on the chart above the lamp's light: at night their colors are a little duller, and by day as they are. Black letters stay black.
    private func dusk(_ c: GraphicsContext) -> GraphicsContext { var l = c; if night { l.addFilter(.colorMultiply(Ink.dusk)) }; return l }
    private func letters(_ c: inout GraphicsContext, _ t: String, _ q: CGPoint, _ color: Color, _ size: CGFloat) {
        let r = c.resolve(Text(t).font(.plot(size, bold: true)).foregroundColor(color)), m = r.measure(in: CGSize(width: 300, height: 40))
        c.fill(Path(roundedRect: CGRect(x: q.x - m.width / 2 - 3, y: q.y - m.height / 2, width: m.width + 6, height: m.height), cornerRadius: 3), with: .color(Ink.paper.opacity(0.7)))
        c.draw(r, at: q)
    }

    /// The way the tide is expected to run, as the tables give it, and never what the water really does where someone is adrift. As on a printed chart, a
    /// flood arrow carries feathers and an ebb arrow is plain. SOURCE: U.S. Chart No. 1, section H 40 and 41. The arrow is longer where the water runs faster.
    private func tide(_ c: inout GraphicsContext, _ s: CGSize, _ g: Game) {
        guard Coast.now.hasTide, !g.isClosed else { return }
        // They keep to a grid on the ground, so they stay with the water while the chart slides.
        let gap = 78 / view.scale, step = Unit.nm * pow(2, (log2(gap / Unit.nm)).rounded(.up)), a = view.position(CGPoint(x: 0, y: s.height), s), b = view.position(CGPoint(x: s.width, y: 0), s)
        var spots: [Vec] = []
        for i in Int((a.x / step).rounded(.down))...Int((b.x / step).rounded(.up)) { for j in Int((a.y / step).rounded(.down))...Int((b.y / step).rounded(.up)) {
            let p = Vec((Double(i) + (j % 2 == 0 ? 0.25 : 0.75)) * step, (Double(j) + 0.5) * step); if SeaChart.now.isWater(p) { spots.append(p) }
        } }
        // They step aside for the printed names, and for what the station has marked.
        let names = printedNames(s).map { $0.insetBy(dx: -9, dy: -7) }, flood = Vec.polar(Coast.now.floodToward, 1)
        for (p, v) in zip(spots, g.currents(at: spots)) {
            let knots = v.length / Unit.knot; guard knots > 0.15 else { continue }
            let u = CGVector(dx: v.x / v.length, dy: -v.y / v.length), long = CGFloat(9 + 11 * min(knots, 3)), m = view.point(p, s), n = CGVector(dx: -u.dy, dy: u.dx)
            if names.contains(where: { $0.contains(m) || $0.contains(CGPoint(x: m.x + u.dx * long / 2, y: m.y + u.dy * long / 2)) || $0.contains(CGPoint(x: m.x - u.dx * long / 2, y: m.y - u.dy * long / 2)) }) { continue }
            func at(_ along: CGFloat, _ off: CGFloat) -> CGPoint { CGPoint(x: m.x + u.dx * along + n.dx * off, y: m.y + u.dy * along + n.dy * off) }
            var line = Path(); line.move(to: at(-long / 2, 0)); line.addLine(to: at(long / 2, 0)); line.move(to: at(long / 2 - 4.5, -2.6)); line.addLine(to: at(long / 2, 0)); line.addLine(to: at(long / 2 - 4.5, 2.6))
            if v.x * flood.x + v.y * flood.y > 0 { for k in 0..<2 { line.move(to: at(-long / 2 + CGFloat(k) * 3.2, 0)); line.addLine(to: at(-long / 2 - 3 + CGFloat(k) * 3.2, 3)) } }
            c.stroke(line, with: .color(Ink.blue.opacity(0.5)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
        }
    }

    // MARK: Pieces standing on the chart

    /// Second Wind lies right by the kayak, too close to tell apart at this scale, so it is drawn just to one side.
    private func beside(_ g: Game, _ s: CGSize) -> CGPoint { let q = view.point(g.kayak.position, s); return CGPoint(x: q.x + 27, y: q.y - 9) }
    /// The station keeps to its real place at every zoom. Through build 19 it slid inland as the chart got smaller, to keep clear of the harbor.
    /// Now it turns into a small symbol there instead, as the boats do.
    static var stationHouse: Vec { Place.station + (Coast.now.id == .ludington ? Vec(257, 33) : Coast.now.id == .littlecreek ? Vec(240, 0) : .zero) }        // beside its dock at Ludington, and off the water of the basin at Little Creek
    func stationSpot(_ s: CGSize) -> CGPoint { view.point(Self.stationHouse, s) }
    private func stationMark(_ c: inout GraphicsContext, _ s: CGSize) {
        let q = stationSpot(s), small = SeaLook.landmarks(view.zoom)
        if small < 1 { c.drawLayer { l in l.opacity = 1 - small; Fleet.draw(&l, mark: "station", at: q, night: night) } }
        if small > 0 { c.drawLayer { l in l.opacity = small; l = dusk(l); l.stationSymbol(at: q) } }
    }
    func drawPieces(_ c: inout GraphicsContext, _ s: CGSize) {
        _ = model.pulse
        buoys(&c, s)
        lighthouses(&c, s)
        stationMark(&c, s)
        airStation(&c, s)
        guard let g = model.game else { return }
        // Nothing on the chart may cover a countdown, so they go on last.
        defer { if !isInLight { _ = countdowns(&c, s, g) } }
        // Close in, the pieces float. Farther out, they turn into the symbols a chart plotter uses. Every boat changes at the same zoom.
        let sym = SeaLook.symbols(view.zoom), sea = model.water, time = still ? nil : Optional(model.waterTime)
        let boat = g.shownBoat, faces = model.eased(0, boat.heading)
        let assets = g.shownAssets, onWater: [Asset.Kind] = [.towboat, .tug, .sheriff, .airboat, .goodBoat, .fireBoat, .cutter, .lifeboat47, .response45, .secondBoat], isKayak = (g.state.kind ?? .kayak) == .kayak
        typealias Piece = (position: Vec, speedKnots: Double, faces: Double, phase: Double, look: Fleet.Look)
        var helpers: [Piece] = g.shownHelpers.map { (position: $0.position, speedKnots: $0.speedKnots, faces: model.eased($0.owner == .sheriff ? 1 : 2, $0.heading), phase: $0.owner == .city ? 2.0 : 3.0, look: Fleet.look($0)) }
        for a in assets where onWater.contains(a.kind) { if let look = Fleet.look(a) { helpers.append((position: model.position(of: a), speedKnots: a.speedKnots, faces: model.eased(GameModel.turner(a), a.heading), phase: 5, look: look)) } }
        let q = view.point(boat.position, s), empty = view.point(g.kayak.position, s)
        for p in g.passing { passing(&c, s, p, sym) }
        if let f = g.ferry { ferryWash(&c, s, f, sym) }; ferryDock(&c, s); if let f = g.ferry { ferry(&c, s, f, sym) }
        for a in assets where a.kind == .searchShip { passing(&c, s, Passing(id: -2, kind: .freighter, name: a.name, position: model.position(of: a), heading: a.heading, speedKnots: a.speedKnots, note: ""), sym) }
        for t in [g.tugOnChart, g.shipOnChart] { if let t { passing(&c, s, t, sym, faces: t.id == -1 ? model.eased(GameModel.bargeNumber, t.heading) : t.heading) } }
        let burned = g.tow == nil ? g.burnedBoat.map { view.point($0.position, s) } : nil
        if let b = burned { burnedBoat(&c, at: b, sym, roll: SeaLook.roll(sea, g.kayak.position, heading: 200, at: time, phase: 1)) }
        if let w = g.smoke { smoke(&c, at: burned ?? empty, toward: w, time: time) }
        if let t = g.tow { tow(&c, s, t, sym, g, time) }        // under the boat that tows it
        if sym < 1 {
            c.drawLayer { l in
                l.opacity = 1 - sym
                let roll = SeaLook.roll(sea, g.kayak.position, heading: 315, at: time, phase: 1, gain: 1.2)
                // The other cases have only a ring there: what was reported may be gone by now.
                if isKayak { float(&l, at: empty, piece: { Fleet.draw(&$0, Fleet.Look(model: "kayak"), at: $1, long: 14.4, heading: 315, roll: roll, night: night) }) }
                // Every other boat has its own shape and colors. None of them is orange, so that is always the station's.
                for p in helpers {
                    let faces = p.faces, o = view.point(p.position, s), rock = SeaLook.roll(sea, p.position, heading: faces, at: time, phase: p.phase)
                    let long = Fleet.long(p.look)
                    float(&l, at: o, under: { wake(&$0, o, faces, p.speedKnots, time ?? 0, long) }, piece: { Fleet.draw(&$0, p.look, at: $1, long: long, heading: faces, roll: rock, night: night) })
                }
                if let f = g.finder, g.revealed == nil {
                    let rock = SeaLook.roll(sea, g.kayak.position, heading: 250, at: time, phase: 4)
                    l.drawLayer { k in
                        k.opacity = f.strength
                        float(&k, at: beside(g, s), piece: { Fleet.draw(&$0, Fleet.finder, at: $1, long: Fleet.long(Fleet.finder), heading: 250, roll: rock, night: night) })
                    }
                }
                guard boat.isOut else { return }
                let rock = SeaLook.roll(sea, boat.position, heading: faces, at: time)
                let ours = Fleet.ours, long = Fleet.long(ours)
                float(&l, at: q, under: { wake(&$0, q, faces, boat.speedKnots, time ?? 0, long) }, piece: { Fleet.draw(&$0, ours, at: $1, long: long, heading: faces, roll: rock, night: night) })
            }
        }
        if sym > 0 {
            c.drawLayer { l in
                l.opacity = sym
                if g.tow == nil, SeaChart.now.contains(g.kayak.position) { l.eventMark(at: empty) }
                if let f = g.finder, g.revealed == nil { l.drawLayer { $0.opacity = f.strength; $0.otherVessel(at: beside(g, s), heading: 250, vector: 0) } }
                for p in helpers { l.otherVessel(at: view.point(p.position, s), heading: p.faces, vector: SeaLook.vector(p.speedKnots, view.zoom)) }
                if boat.isOut { l.rescueVessel(at: q, heading: faces, vector: SeaLook.vector(boat.speedKnots, view.zoom)) }
            }
        }
        for a in assets where a.kind == .iceTeam { onFoot(&c, at: view.point(model.position(of: a), s)) }
        if isInLight { return }
        selection(&c, s)
        searchlight(&c, s)
        for a in assets where a.kind == .searchPlane { airplane(&c, at: view.point(model.position(of: a), s), heading: model.eased(GameModel.turner(a), a.heading)) }
        for a in assets where a.kind.isAircraft && a.kind != .searchPlane { helicopter(&c, at: view.point(model.position(of: a), s), heading: model.eased(GameModel.turner(a), a.heading), time: time) }
    }
    /// The aircraft's base, and rings around it every 50 nautical miles as far as it can go and still have time to help.
    private func airStation(_ c: inout GraphicsContext, _ s: CGSize) {
        guard Coast.now.id == .ludington else { return }
        let q = view.point(Place.airStation, s)
        if model.showsRange {
            for miles in stride(from: 50, through: Place.aircraftRadius, by: 50) {
                let r = Double(miles) * Unit.nm * view.scale
                c.stroke(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .color(Ink.range), style: StrokeStyle(lineWidth: 1.5, lineCap: .butt, dash: [9, 6]))
                // Read it wherever the ring crosses the window: toward the harbor first.
                for a in [Place.airStation.bearing(to: Place.harborEntrance), 180, 0, 270, 90] {
                    let e = CGPoint(x: q.x + r * sin(a * .pi / 180), y: q.y - r * cos(a * .pi / 180))
                    if r > 24, CGRect(origin: .zero, size: s).insetBy(dx: 36, dy: 16).contains(e) { letters(&c, "\(miles) NM", e, Ink.range, 11); break }
                }
            }
        }
        guard CGRect(origin: .zero, size: s).insetBy(dx: -120, dy: -30).contains(q) else { return }
        dusk(c).fill(Path(ellipseIn: CGRect(x: q.x - 12, y: q.y - 12, width: 24, height: 24)), with: .color(Ink.air)); c.stroke(Path(ellipseIn: CGRect(x: q.x - 12, y: q.y - 12, width: 24, height: 24)), with: .color(Ink.black), lineWidth: 1.2)
        c.drawLayer { l in l.translateBy(x: q.x, y: q.y); l.scaleBy(x: 0.62, y: 0.62); l.translateBy(x: -q.x, y: -q.y); helicopter(&l, at: q, heading: 45, time: nil) }
        letters(&c, "AIR STATION TRAVERSE CITY", CGPoint(x: q.x, y: q.y + 21), Ink.black, 10)
    }
    /// Around whatever was tapped, for as long as its page is open. Four ticks keep it from looking like an area on the chart.
    private func selection(_ c: inout GraphicsContext, _ s: CGSize) {
        guard let card = model.card else { return }
        var q = view.point(model.drawn(card), s)
        if card.ship == .finder, let g = model.game { q = beside(g, s) }
        let r: CGFloat = 23, ring = Path { p in
            p.addEllipse(in: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r))
            for (x, y) in [(0.0, -1.0), (1, 0), (0, 1), (-1, 0)] { p.move(to: CGPoint(x: q.x + x * r, y: q.y + y * r)); p.addLine(to: CGPoint(x: q.x + x * (r + 6), y: q.y + y * (r + 6))) }
        }
        c.stroke(ring, with: .color(Ink.black.opacity(0.75)), lineWidth: 4.2); dusk(c).stroke(ring, with: .color(Ink.chosen), lineWidth: 2.2)
    }
    /// The rescue helicopter from above, nose to its heading. The same size at every zoom, with its rotor still when motion is off.
    /// SOURCE for its sizes: `tools/art/jayhawk.py`. The blades are 53 feet 8 inches across.
    private func helicopter(_ c: inout GraphicsContext, at q: CGPoint, heading: Double, time: Double?) {
        let side = 58.0, m = side / 24       // 40 points from nose to tail, and points to a meter
        let blades = Path { p in for k in 0..<4 { let a = Double(k) * .pi / 2; p.move(to: CGPoint(x: 1.2 * m * cos(a), y: 1.2 * m * sin(a))); p.addLine(to: CGPoint(x: 8.18 * m * cos(a), y: 8.18 * m * sin(a))) } }
        let tips = Path { p in for k in 0..<4 { let a = Double(k) * .pi / 2; p.move(to: CGPoint(x: 7.5 * m * cos(a), y: 7.5 * m * sin(a))); p.addLine(to: CGPoint(x: 7.75 * m * cos(a), y: 7.75 * m * sin(a))) } }
        let turn = Angle.degrees(heading - (time ?? 0) * 200)        // it turns to the left, seen from above
        c.drawLayer { l in
            // Its shadow lies well away from it, because it flies.
            l.drawLayer { d in
                d.opacity = 0.35; d.addFilter(.blur(radius: 1)); d.addFilter(.colorMultiply(.black)); let o = CGPoint(x: q.x + side * 0.09, y: q.y + side * 0.09)
                Fleet.draw(&d, mark: "jayhawk", at: o, side: side, heading: heading, night: night); d.translateBy(x: o.x, y: o.y); d.rotate(by: turn); d.stroke(blades, with: .color(.black), lineWidth: 0.53 * m)
            }
            Fleet.draw(&l, mark: "jayhawk", at: q, side: side, heading: heading, night: night)
            l.translateBy(x: q.x, y: q.y); l.rotate(by: turn)
            l.stroke(blades, with: .color(Color(white: night ? 0.34 : 0.22).opacity(0.9)), lineWidth: 0.53 * m); l.stroke(tips, with: .color(Color(red: 0.78, green: 0.6, blue: 0.12)), lineWidth: 0.53 * m)
            l.fill(Path(ellipseIn: CGRect(x: -0.6 * m, y: -0.6 * m, width: 1.2 * m, height: 1.2 * m)), with: .color(Color(white: 0.3)))
        }
    }
    /// The search plane from above, the same size at every zoom, with its shadow well away from it like the helicopter's.
    private func airplane(_ c: inout GraphicsContext, at q: CGPoint, heading: Double) {
        let side = 74.0        // bigger than the helicopter, though not by as much as the real one
        c.drawLayer { d in
            d.opacity = 0.35; d.addFilter(.blur(radius: 1)); d.addFilter(.colorMultiply(.black))
            Fleet.draw(&d, mark: "hercules", at: CGPoint(x: q.x + side * 0.12, y: q.y + side * 0.12), side: side, heading: heading, night: night)
        }
        Fleet.draw(&c, mark: "hercules", at: q, side: side, heading: heading, night: night)
    }
    /// Where a towed boat is drawn: on its line behind the tower, swinging round after it. Both are drawn larger than life, so the
    /// line keeps the two apart until the chart is close enough for its own length. GUESS for that length, 60 meters.
    private func towed(_ t: Tow, _ s: CGSize) -> (tower: CGPoint, at: CGPoint, stern: CGPoint, bow: CGPoint, faces: Double) {
        let from = model.asset(t.by).map(model.position) ?? t.position
        let a = view.point(from, s), faces = model.eased(GameModel.towNumber, t.heading), lead = model.eased(GameModel.turner(t.by), t.heading)
        let long = max(48, 60 * view.scale), f = faces * .pi / 180, h = lead * .pi / 180, q = CGPoint(x: a.x - long * sin(f), y: a.y + long * cos(f)), nose = 32 * (t.isSail ? 0.43 : 0.29)
        return (a, q, CGPoint(x: a.x - 11 * sin(h), y: a.y + 11 * cos(h)), CGPoint(x: q.x + nose * sin(f), y: q.y - nose * cos(f)), faces)
    }
    /// The boat in tow and its line, at every zoom. Far out it becomes the plotter's symbol like the rest.
    private func tow(_ c: inout GraphicsContext, _ s: CGSize, _ t: Tow, _ sym: Double, _ g: Game, _ time: Double?) {
        let boat = Fleet.Look(model: t.isSail ? "windrose" : "lazydaze")
        let p = towed(t, s), rock = SeaLook.roll(model.water, g.shownBoat.position, heading: p.faces, at: time, phase: 1.5, gain: 1.2)
        let line = Path { $0.move(to: p.stern); $0.addLine(to: p.bow) }
        c.stroke(line, with: .color(Ink.black.opacity(0.55)), lineWidth: 2); c.stroke(line, with: .color(Color(red: 0.96, green: 0.9, blue: 0.7)), lineWidth: 1)
        if sym < 1 { c.drawLayer { l in l.opacity = 1 - sym; float(&l, at: p.at, piece: { Fleet.draw(&$0, boat, at: $1, long: Fleet.long(boat), heading: p.faces, roll: rock, night: night) }) } }
        if sym > 0 { c.drawLayer { l in l.opacity = sym; l.otherVessel(at: p.at, heading: p.faces, vector: 0) } }
    }
    /// A crew on foot: a plain letter in a box, like the vehicles.
    /// What the fire left of a motorboat, blackened, until it is towed in or goes down.
    private func burnedBoat(_ c: inout GraphicsContext, at q: CGPoint, _ sym: Double, roll: Double) {
        if sym < 1 { c.drawLayer { l in
            let look = Fleet.Look(model: "burned")
            l.opacity = 1 - sym; float(&l, at: q, piece: { Fleet.draw(&$0, look, at: $1, long: Fleet.long(look), heading: 200, roll: roll, night: night) })
        } }
        if sym > 0 { c.drawLayer { l in l.opacity = sym; l.otherVessel(at: q, heading: 200, vector: 0) } }
    }
    /// Smoke from a burning boat, blowing downwind. It is seen for miles, so it shows at every zoom.
    private func smoke(_ c: inout GraphicsContext, at q: CGPoint, toward: Double, time: Double?) {
        let a = toward * .pi / 180, drift = (time ?? 0).truncatingRemainder(dividingBy: 3) / 3
        // Soft puffs that run together, not rings.
        var c = c; c.addFilter(.blur(radius: 2.5))
        for i in 0..<7 {
            let k = Double(i) + drift, r = 4 + 3.4 * k, d = 6 + 9 * k, side = 3 * sin(k * 1.7)
            let p = CGPoint(x: q.x + d * sin(a) + side * cos(a), y: q.y - d * cos(a) + side * sin(a))
            c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(Color(white: 0.12).opacity(0.6 * (1 - k / 7))))
        }
    }
    private func onFoot(_ c: inout GraphicsContext, at q: CGPoint) {
        let b = Path(roundedRect: CGRect(x: q.x - 8, y: q.y - 8, width: 16, height: 16), cornerRadius: 3)
        c.fill(b, with: .color(Ink.blue)); c.stroke(b, with: .color(Ink.paper), lineWidth: 1.2); c.draw(Text("T").font(.plot(12, bold: true)).foregroundColor(Ink.paper), at: q)
    }
    /// A piece in the water: a soft dark edge below it, then whatever lies between, then the piece.
    private func float(_ c: inout GraphicsContext, at q: CGPoint, under: (inout GraphicsContext) -> Void = { _ in }, piece: (inout GraphicsContext, CGPoint) -> Void) {
        c.drawLayer { l in
            l.opacity = 0.5; l.addFilter(.blur(radius: 1.3)); l.addFilter(.colorMultiply(.black))
            piece(&l, CGPoint(x: q.x + 0.8, y: q.y + 0.8))
        }
        under(&c); piece(&c, q)
    }
    /// `long`: the boat from bow to stern, in points. A bigger one leaves a bigger wake.
    private func wake(_ c: inout GraphicsContext, _ q: CGPoint, _ heading: Double, _ knots: Double, _ time: Double, _ long: Double = 24) {
        let look = SeaLook.wake(knots); guard look.opacity > 0, !Art.wake.isEmpty else { return }
        c.drawLayer { l in
            l.opacity = look.opacity * (night ? 0.6 : 1)
            if night { l.addFilter(.colorMultiply(Color(red: 0.62, green: 0.68, blue: 0.75))) }
            l.translateBy(x: q.x, y: q.y); l.rotate(by: .degrees(heading)); l.scaleBy(x: min(long / 24, 2.5), y: look.length * min(long / 24, 2.5))
            l.draw(Art.wake[Int(time * 12) % Art.wake.count], in: CGRect(origin: CGPoint(x: -SeaLook.wakeCentre.x, y: -SeaLook.wakeCentre.y), size: SeaLook.wakeFrame))
        }
    }
}
