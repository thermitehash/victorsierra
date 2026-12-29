import UIKit

/// Calls back in step with the screen, so moving things land on a refresh.
@MainActor
final class Metronome: NSObject {
    private let go: () -> Void
    private var link: CADisplayLink?, pace: Float = 0
    init(_ go: @escaping () -> Void) {
        self.go = go; super.init()
        let l = CADisplayLink(target: self, selector: #selector(refresh)); link = l
        setPace(20); l.add(to: .main, forMode: .common)
    }
    func setPace(_ p: Float) {
        guard p != pace else { return }
        pace = p; link?.preferredFrameRateRange = CAFrameRateRange(minimum: min(p, 30), maximum: p, preferred: p)
    }
    @objc private func refresh() { go() }
}
