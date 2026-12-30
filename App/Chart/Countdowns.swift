import SwiftUI

/// Where the countdown boxes go. A crew leaving the harbor has its box above the station. The box moves only as far as the chart does,
/// and waits at the nearest edge when the station is off the chart. An aircraft doesn't come from the harbor, so its box keeps to
/// the top right corner, wherever the chart is.
enum Countdowns {
    static let height: CGFloat = 40, step: CGFloat = 44
    static func place(station q: CGPoint, lift: CGFloat, in s: CGSize, top: CGFloat, bottom: CGFloat, harbor: [CGFloat], away: [CGFloat]) -> (harbor: [CGRect], away: [CGRect]) {
        let right = s.width - 76        // clear of the keys
        let corner = away.enumerated().map { CGRect(x: right - $1, y: top + CGFloat($0) * step, width: $1, height: height) }
        let ceiling = top + CGFloat(away.count + harbor.count) * step - (step - height)
        let foot = max(min(q.y - lift, s.height - bottom), ceiling)
        return (harbor.enumerated().map { i, w in
            let x = min(max(q.x, w / 2 + 64), right - w / 2)        // clear of the camera
            return CGRect(x: x - w / 2, y: foot - height - CGFloat(i) * step, width: w, height: height)
        }, corner)
    }
}
