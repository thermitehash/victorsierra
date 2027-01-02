import SwiftUI
import StationCore

/// Small signs at the edge of the chart for everyone who is calling or helping from outside the part in view. Each points the way, and says how far
/// they are from the middle of the part in view. A tap slides the chart there. Heather: "Why is lake voyager calling but not on map?"
struct EdgeMarks: View {
    struct Sign: Equatable { let ship: Ship, name: String, far: String, at: Vec, isAircraft: Bool, isCalling: Bool }
    let view: Viewport, size: CGSize, night: Bool, go: (Vec) -> Void
    @Environment(GameModel.self) private var model
    static let height: CGFloat = 34

    var body: some View {
        let shown: [(sign: Sign, box: CGRect)] = Self.shown(model, view, size)
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(shown, id: \.sign.ship) { (s: Sign, box: CGRect) in
                let q: CGPoint = view.point(s.at, size)
                Button { go(s.at) } label: { label(s, way: atan2(Double(q.y - box.midY), Double(q.x - box.midX))) }
                    .buttonStyle(.plain).frame(width: box.width, height: box.height).offset(x: box.minX, y: box.minY)
                    .accessibilityLabel("\(s.name), \(s.far) from the middle of the chart in view. Show on the chart.").accessibilityIdentifier("edge-\(s.name)")
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
    private func label(_ s: Sign, way: Double) -> some View {
        // An aircraft's whole sign is violet with black letters, like its countdown. The others are dark with a colored arrow and edge.
        let isAir = s.isAircraft, light: Color = isAir ? Ink.air : s.ship == .ours ? Ink.orange : Ink.gray, letters: Color = isAir ? Ink.black : Ink.paper
        let back: Color = isAir ? Ink.air : Color(red: 0.09, green: 0.10, blue: 0.11).opacity(0.9), edge: Color = isAir ? (s.isCalling ? .white : Ink.black.opacity(0.7)) : s.isCalling ? light : light.opacity(0.45)
        return HStack(spacing: 6) {
            Image(systemName: "arrow.right").font(.system(size: 13, weight: .heavy)).foregroundStyle(isAir ? Ink.black : light).rotationEffect(.radians(way)).frame(width: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(s.name).font(.plot(11.5, bold: true)).foregroundStyle(letters)
                Text(s.isCalling ? "Calling, \(s.far)" : s.far).font(.plot(10.5)).foregroundStyle(letters.opacity(isAir ? 1 : 0.8))
            }.lineLimit(1).fixedSize()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 7).fill(back))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(edge, lineWidth: s.isCalling ? 1.5 : 0.75))
        .colorMultiply(night ? Ink.dusk : .white)
        .contentShape(Rectangle())
    }
    /// Wide enough for its two lines.
    private static func width(_ s: Sign) -> CGFloat { max(CGFloat(s.name.count) * 7.4, CGFloat(s.far.count + (s.isCalling ? 9 : 0)) * 6) + 42 }

    /// The signs for this view and where each one stands. The lettering on the chart keeps clear of them too.
    /// A boat just past the edge still has its name on the chart, so it needs no sign.
    @MainActor static func shown(_ model: GameModel, _ view: Viewport, _ size: CGSize) -> [(sign: Sign, box: CGRect)] {
        _ = model.countdownsMoved
        let window = CGRect(origin: .zero, size: size).insetBy(dx: -14, dy: -14), middle = view.position(CGPoint(x: size.width / 2, y: size.height / 2), size), signs = model.edgeSigns(from: middle).filter { !window.contains(view.point($0.at, size)) }
        guard !signs.isEmpty, let g = model.game else { return [] }
        func around(_ p: Vec, _ w: CGFloat) -> CGRect { let q = view.point(p, size); return CGRect(x: q.x - w / 2, y: q.y - w / 2, width: w, height: w) }
        var pieces = [around(g.focus, 40)] + ([.ours] + g.helping).compactMap { g.card($0) }.map { around(model.drawn($0), 40) }
        if let k = model.card { pieces.append(around(model.drawn(k), 62)) }        // the ring around the boat on the radio's screen
        let boxes = place(signs.map { (view.point($0.at, size), width($0)) }, in: size, clear: model.glass(size) + model.countdownSpots.map(\.box), pieces: pieces)
        return zip(signs, boxes).compactMap { s, b in b.map { (s, $0) } }
    }

    /// Each one where the line from the middle of the window to its boat meets the edge, or the nearest place to that which is clear of the camera, of
    /// each other and of everything in `clear`: the keys, the legend and the countdowns. It keeps off the boats in view as well when there is room.
    /// A sign with no clear place at all is left out, because one under a key can't be read or tapped.
    static func place(_ all: [(to: CGPoint, width: CGFloat)], in s: CGSize, clear: [CGRect], pieces: [CGRect] = []) -> [CGRect?] {
        var taken = clear, out: [CGRect?] = []
        for (q, w) in all {
            let left: CGFloat = 58, top: CGFloat = 10, right = s.width - 78 - w, low = s.height - 24 - height - 10        // where its corner may be
            guard right >= left, low >= top else { out.append(nil); continue }
            let middle = CGPoint(x: s.width / 2, y: s.height / 2), dx = q.x - middle.x, dy = q.y - middle.y
            let k = min(dx == 0 ? 1e9 : s.width / 2 / abs(dx), dy == 0 ? 1e9 : s.height / 2 / abs(dy), 1)
            let first = CGRect(x: min(max(middle.x + dx * k - w / 2, left), right), y: min(max(middle.y + dy * k - height / 2, top), low), width: w, height: height)
            func isFree(_ r: CGRect, _ things: [CGRect]) -> Bool { !things.contains { $0.insetBy(dx: -4, dy: -4).intersects(r) } }
            var box: CGRect? = isFree(first, taken + pieces) ? first : nil
            if box == nil {
                let x = Array(stride(from: left, through: right, by: 6)) + [first.minX, right], y = Array(stride(from: top, through: low, by: 6)) + [first.minY, low]
                let tries = y.flatMap { b in x.map { a in CGRect(x: a, y: b, width: w, height: height) } }.filter { isFree($0, taken) }
                // Along an edge before the middle of the chart, where the case is.
                func far(_ r: CGRect) -> CGFloat { hypot(r.minX - first.minX, r.minY - first.minY) + 2 * min(r.minX - left, right - r.minX, r.minY - top, low - r.minY) }
                box = tries.filter { isFree($0, pieces) }.min { far($0) < far($1) } ?? tries.min { far($0) < far($1) }
            }
            if let box { taken.append(box) }
            out.append(box)
        }
        return out
    }
}

extension GameModel {
    /// Everyone calling or helping, with how far they are from `middle`, the middle of the chart in view.
    func edgeSigns(from middle: Vec) -> [EdgeMarks.Sign] {
        guard let g = game, review == nil, !isPlanning else { return [] }
        var ships = g.helping; if let c = caller, !ships.contains(c) { ships.append(c) }
        return ships.compactMap { s in
            guard let c = g.card(s) else { return nil }
            let p = drawn(c), miles = p.distance(to: middle) / Unit.nm
            return EdgeMarks.Sign(ship: s, name: c.name, far: String(format: miles < 10 ? "%.1f nm" : "%.0f nm", miles), at: p, isAircraft: [.helicopter, .secondAircraft, .searchPlane].contains(s), isCalling: s == caller)
        }
    }
    /// Where the ring for the aircraft's part of the draft goes: on one of its lanes, over water, and clear of the keys, the signs and the boat's own plan.
    func aircraftRing(_ view: Viewport, _ s: CGSize) -> CGPoint? {
        if let p = aircraftHeld { return view.point(p, s) }        // under the finger that drags it
        let lanes = aircraftDraft; guard let g = game, let d = draft, let first = lanes.first else { return nil }
        let bar = radioIsAway, window = CGRect(x: 0, y: bar ? Planner.topBar : 0, width: s.width, height: s.height - (bar ? Planner.topBar + Planner.bottomBar : 0)).insetBy(dx: 30, dy: 30)
        let inWay = (glass(s) + countdownSpots.map(\.box)).map { $0.insetBy(dx: -22, dy: -22) }, track = g.groundTrack(g.flown(d)).points
        let boat = ([d.center] + d.corners.filter(track.indices.contains).map { track[$0] }).map { view.point($0, s) }
        // Let go of, it stays by the finger: the nearest place on a lane, unless something lies on it there.
        if let left = aircraftLeft {
            let l = view.point(left, s); var near: (at: CGPoint, far: CGFloat)?
            for (a, b) in zip(lanes, lanes.dropFirst()) {
                let w = b - a, k = min(max(((left.x - a.x) * w.x + (left.y - a.y) * w.y) / max(w.x * w.x + w.y * w.y, 1), 0), 1), q = view.point(a + w * k, s), far = hypot(q.x - l.x, q.y - l.y)
                if far < near?.far ?? 60 { near = (q, far) }
            }
            if let q = near?.at, window.contains(q), !inWay.contains(where: { $0.contains(q) }), (boat.map { hypot($0.x - q.x, $0.y - q.y) }.min() ?? 100) > 30 { return q }
        }
        var best: (at: CGPoint, room: CGFloat)?
        for (a, b) in zip(lanes, lanes.dropFirst()) { for k in [0.0, 0.25, 0.5, 0.75] {
            let p = a + (b - a) * k, q = view.point(p, s)
            guard window.contains(q), SeaChart.now.isWater(p), !inWay.contains(where: { $0.contains(q) }) else { continue }
            let room = boat.map { hypot($0.x - q.x, $0.y - q.y) }.min() ?? 0; if room > 70 { return q }; if room > best?.room ?? 0 { best = (q, room) }
        } }
        return best?.at ?? view.point(first, s)
    }
    /// Everything that lies on the glass over a chart this size, apart from the plan's own keys: the keys on the right with what opens beside them,
    /// the legend of the weather layers, and the weather's times along the bottom.
    func glass(_ s: CGSize) -> [CGRect] {
        var all = [CGRect(x: s.width - 62, y: 0, width: 62, height: 217)]
        if weatherKeysOpen { all.append(CGRect(x: s.width - 194, y: 114, width: 194, height: showsWeather ? 156 : 104)) }
        if showsWeather {
            let h = WeatherLegend.height(radar: showsRadar, clouds: showsClouds), x = WeatherLegend.left(s.width, keys: weatherKeysOpen)
            let spot = CGRect(x: x, y: 14, width: WeatherLegend.width, height: h), isLow = countdownSpots.contains { $0.box.intersects(spot) }
            all.append(CGRect(x: x - 4, y: isLow ? s.height - h - 12 - WeatherTime.height - WeatherTime.foot : 10, width: WeatherLegend.width + 8, height: h + 8))
            all.append(CGRect(x: 60, y: s.height - WeatherTime.foot - WeatherTime.height, width: 460, height: WeatherTime.height))
        }
        if radioIsAway, missedCall != nil { all.append(CGRect(x: s.width - 210, y: 0, width: 210, height: 62)) }        // the CALL sign
        return all
    }
}
