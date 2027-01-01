import SwiftUI
import StationCore

/// Small signs at the edge of the chart for everyone who is calling or helping from outside the part in view. Each points the way, and says how far
/// from the scene they are. A tap slides the chart there. Heather: "Why is lake voyager calling but not on map?"
struct EdgeMarks: View {
    struct Sign: Equatable { let ship: Ship, name: String, far: String, at: Vec, isAircraft: Bool, isCalling: Bool }
    let view: Viewport, size: CGSize, night: Bool, go: (Vec) -> Void
    @Environment(GameModel.self) private var model
    static let height: CGFloat = 34

    var body: some View {
        let signs: [Sign] = model.edgeSigns.filter { !CGRect(origin: .zero, size: size).contains(view.point($0.at, size)) }
        let boxes: [CGRect] = Self.place(signs.map { (view.point($0.at, size), Self.width($0)) }, in: size, clear: model.countdownSpots.map(\.box))
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(Array(signs.enumerated()), id: \.element.ship) { (i: Int, s: Sign) in
                let box: CGRect = boxes[i], q: CGPoint = view.point(s.at, size)
                Button { go(s.at) } label: { label(s, way: atan2(Double(q.y - box.midY), Double(q.x - box.midX))) }
                    .buttonStyle(.plain).frame(width: box.width, height: box.height).offset(x: box.minX, y: box.minY)
                    .accessibilityLabel("\(s.name), \(s.far) from the scene, off the chart. Show on the chart.").accessibilityIdentifier("edge-\(s.name)")
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
    private func label(_ s: Sign, way: Double) -> some View {
        let light: Color = s.isAircraft ? Ink.air : s.ship == .ours ? Ink.orange : Ink.gray
        return HStack(spacing: 6) {
            Image(systemName: "arrow.right").font(.system(size: 13, weight: .heavy)).foregroundStyle(light).rotationEffect(.radians(way)).frame(width: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(s.name).font(.plot(11.5, bold: true)).foregroundStyle(Ink.paper)
                Text(s.isCalling ? "Calling, \(s.far)" : s.far).font(.plot(10.5)).foregroundStyle(Ink.paper.opacity(0.8))
            }.lineLimit(1).fixedSize()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color(red: 0.09, green: 0.10, blue: 0.11).opacity(0.9)))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(s.isCalling ? light : light.opacity(0.45), lineWidth: s.isCalling ? 1.5 : 0.75))
        .colorMultiply(night ? Ink.dusk : .white)
        .contentShape(Rectangle())
    }
    /// Wide enough for its two lines.
    private static func width(_ s: Sign) -> CGFloat { max(CGFloat(s.name.count) * 7.4, CGFloat(s.far.count + (s.isCalling ? 9 : 0)) * 6) + 42 }

    /// Each one where the line from the middle of the window to its boat meets the edge, clear of the camera, the keys, the countdowns and each other.
    static func place(_ all: [(to: CGPoint, width: CGFloat)], in s: CGSize, clear: [CGRect]) -> [CGRect] {
        var taken = clear, out: [CGRect] = []
        for (q, w) in all {
            let room = CGRect(x: 58, y: 10, width: max(s.width - 58 - 78 - w, 1), height: max(s.height - 24 - height - 10, 1))      // where its corner may be
            let middle = CGPoint(x: s.width / 2, y: s.height / 2), dx = q.x - middle.x, dy = q.y - middle.y
            let k = min(dx == 0 ? 1e9 : s.width / 2 / abs(dx), dy == 0 ? 1e9 : s.height / 2 / abs(dy), 1)
            func corner(_ x: CGFloat, _ y: CGFloat) -> CGRect { CGRect(x: min(max(x, room.minX), room.maxX), y: min(max(y, room.minY), room.maxY), width: w, height: height) }
            let first = corner(middle.x + dx * k - w / 2, middle.y + dy * k - height / 2), isSide = s.width / 2 / max(abs(dx), 1) < s.height / 2 / max(abs(dy), 1)
            // Along its own edge if something is there already, the nearest free place first.
            var box = first
            if taken.contains(where: { $0.insetBy(dx: -4, dy: -4).intersects(first) }) {
                let steps = stride(from: 6.0, through: Double(max(s.width, s.height)), by: 6).flatMap { [$0, -$0] }
                let tries = steps.map { d in isSide ? corner(first.minX, first.minY + d) : corner(first.minX + d, first.minY) } + steps.map { d in isSide ? corner(first.minX + d, first.minY) : corner(first.minX, first.minY + d) }
                box = tries.first { r in !taken.contains { $0.insetBy(dx: -4, dy: -4).intersects(r) } } ?? first
            }
            taken.append(box); out.append(box)
        }
        return out
    }
}

extension GameModel {
    /// Everyone calling or helping, with how far they are from the scene.
    var edgeSigns: [EdgeMarks.Sign] {
        guard let g = game, review == nil, !isPlanning else { return [] }
        var ships = g.helping; if let c = caller, !ships.contains(c) { ships.append(c) }
        return ships.compactMap { s in
            guard let c = g.card(s) else { return nil }
            let p = drawn(c), miles = p.distance(to: g.focus) / Unit.nm
            return EdgeMarks.Sign(ship: s, name: c.name, far: String(format: miles < 10 ? "%.1f nm" : "%.0f nm", miles), at: p, isAircraft: s == .helicopter, isCalling: s == caller)
        }
    }
}
