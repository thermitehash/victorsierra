import SwiftUI

/// Where the countdown boxes go. A crew leaving the harbor has its box above the station. The box moves only as far as the chart does,
/// and waits at the nearest edge when the station is off the chart. An aircraft doesn't come from the harbor, so its box keeps to
/// the top right corner, wherever the chart is.
enum Countdowns {
    static let height: CGFloat = 40, step: CGFloat = 44
    static func place(station q: CGPoint, lift: CGFloat, in s: CGSize, top: CGFloat, bottom: CGFloat, harbor: [CGFloat], away: [CGFloat], clear: CGRect? = nil, beside: CGFloat = 76) -> (harbor: [CGRect], away: [CGRect]) {
        let right = s.width - 76        // clear of the keys
        let corner = away.enumerated().map { CGRect(x: s.width - beside - $1, y: top + CGFloat($0) * step, width: $1, height: height) }
        let ceiling = top + CGFloat(away.count + harbor.count) * step - (step - height)
        let foot = max(min(q.y - lift, s.height - bottom), ceiling)
        let boxes = harbor.enumerated().map { (i: Int, w: CGFloat) -> CGRect in
            let x = min(max(q.x, w / 2 + 64), right - w / 2)        // clear of the camera
            return CGRect(x: x - w / 2, y: foot - height - CGFloat(i) * step, width: w, height: height)
        }
        return (aside(boxes, from: clear, in: CGRect(x: 8, y: top, width: right - 8, height: s.height - top - bottom), not: corner), corner)
    }
    /// The boxes moved together the shortest way off `clear`, a search that was just sent. Where there is no room for that, they stay.
    private static func aside(_ boxes: [CGRect], from clear: CGRect?, in window: CGRect, not taken: [CGRect]) -> [CGRect] {
        guard let clear, let first = boxes.first, boxes.contains(where: { $0.intersects(clear) }) else { return boxes }
        let all = boxes.dropFirst().reduce(first) { $0.union($1) }
        let ways: [CGSize] = [CGSize(width: clear.maxX + 6 - all.minX, height: 0), CGSize(width: clear.minX - 6 - all.maxX, height: 0), CGSize(width: 0, height: clear.minY - 6 - all.maxY), CGSize(width: 0, height: clear.maxY + 6 - all.minY)]
        let free = ways.filter { d in let r = all.offsetBy(dx: d.width, dy: d.height); return window.contains(r) && !taken.contains { $0.intersects(r) } }
        guard let d = free.min(by: { abs($0.width) + abs($0.height) < abs($1.width) + abs($1.height) }) else { return boxes }
        return boxes.map { $0.offsetBy(dx: d.width, dy: d.height) }
    }
}
