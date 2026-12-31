import UIKit

/// The sharp coastline drawn over the world's picture once the player comes closer. `tools/world/make_coast.py` packs it and describes the file.
final class WorldCoast: Sendable {
    static let shared = WorldCoast()
    private static let columns = 32, rows = 23, pad = 8.0, step = 19.0
    /// Under this zoom the coarse outlines do, and are quicker.
    private static let fineFrom = 6.0
    private let data: [UInt16]
    /// Where each group begins: by level, then square, then land, lakes, coast and lake shores.
    private let starts: [Int]
    private let paper: CGImage?

    init() {
        let file = Bundle.main.url(forResource: "world-coast", withExtension: "bin").flatMap { try? Data(contentsOf: $0) } ?? Data()
        let d = file.withUnsafeBytes { raw in raw.bindMemory(to: UInt16.self).map { UInt16(littleEndian: $0) } }
        var at = 0, s: [Int] = []
        for _ in 0..<(2 * Self.columns * Self.rows * 4) where at < d.count {
            s.append(at); let n = Int(d[at]); at += 1
            for _ in 0..<n where at < d.count { at += 1 + 2 * Int(d[at]) }
        }
        let isWhole = at == d.count && s.count == 2 * Self.columns * Self.rows * 4
        assert(isWhole, "The coastline is missing or damaged")
        data = isWhole ? d : []; starts = isWhole ? s : []; paper = Art.load("world-paper", "jpg").cgImage
    }
    var isLoaded: Bool { !data.isEmpty && paper != nil }

    /// Part of the world, for any thread. `part` is in pixels of the picture, `k` is points for each of them.
    func draw(_ part: CGRect, k: CGFloat, zoom: CGFloat, pixels: CGFloat) -> CGImage? {
        guard isLoaded, let paper else { return nil }
        let f = UIGraphicsImageRendererFormat(); f.scale = pixels; f.opaque = true; f.preferredRange = .standard
        let art = WorldView.art, size = CGSize(width: part.width * k, height: part.height * k)
        return UIGraphicsImageRenderer(size: size, format: f).image { r in
            let c = r.cgContext
            UIImage(cgImage: paper).draw(in: CGRect(x: -part.minX * k, y: -part.minY * k, width: art.width * k, height: art.height * k))
            grid(c, part, k, zoom)
            if zoom < Self.fineFrom {
                NSAttributedString(string: "Pacific Ocean", attributes: [.font: UIFont(name: "IM_FELL_English_Roman", size: 104 * k) ?? .systemFont(ofSize: 104 * k), .obliqueness: 0.25, .kern: 12 * k,
                    .foregroundColor: UIColor(red: 0.294, green: 0.275, blue: 0.212, alpha: 0.85)]).draw(with: CGRect(x: (760 - part.minX) * k, y: (1390 - part.minY) * k, width: 0, height: 0), options: [], context: nil)
            }
            let level = zoom < Self.fineFrom ? 0 : 1, w = art.width / CGFloat(Self.columns), h = art.height / CGFloat(Self.rows), edge = 14 / k
            func span(_ a: CGFloat, _ b: CGFloat, _ side: CGFloat, _ n: Int) -> ClosedRange<Int> { let i = min(max(Int((a - edge) / side), 0), n - 1); return i...max(i, min(Int((b + edge) / side), n - 1)) }
            let squares = span(part.minY, part.maxY, h, Self.rows).flatMap { y in span(part.minX, part.maxX, w, Self.columns).map { y * Self.columns + $0 } }
            func outlines(_ square: Int, _ group: Int, closer: CGFloat) -> CGPath { path(starts[(level * Self.columns * Self.rows + square) * 4 + group], part.origin, k, closer) }
            func stroke(_ group: Int, _ color: UIColor, _ width: CGFloat, closer: CGFloat) {
                c.setStrokeColor(color.cgColor); c.setLineWidth(width); c.setLineJoin(.round); c.setLineCap(.round)
                for s in squares { c.addPath(outlines(s, group, closer: closer)); c.strokePath() }
            }
            // As wide as in the picture it takes over from, and then no wider.
            for (color, width, alpha) in [(UIColor(red: 0.663, green: 0.753, blue: 0.741, alpha: 1), min(5 * zoom, 14), 0.5), (UIColor(red: 0.435, green: 0.498, blue: 0.482, alpha: 1), min(1.9 * zoom, 5), 0.35)] {
                c.saveGState(); c.setAlpha(alpha); c.beginTransparencyLayer(auxiliaryInfo: nil); stroke(2, color, width, closer: 1.5); c.endTransparencyLayer(); c.restoreGState()
            }
            for (group, color) in [(0, UIColor(red: 0.953, green: 0.925, blue: 0.863, alpha: 1)), (1, UIColor(red: 0.788, green: 0.839, blue: 0.816, alpha: 1))] {
                c.setFillColor(color.cgColor); for s in squares { c.addPath(outlines(s, group, closer: 0.3)); c.fillPath(using: .evenOdd) }
            }
            let ink = UIColor(red: 0.231, green: 0.227, blue: 0.2, alpha: 1)
            stroke(2, ink, min(0.53 * zoom, 1.2), closer: 0.3); stroke(3, ink, min(0.31 * zoom, 0.9), closer: 0.3)
        }.cgImage
    }
    /// One group of a square. Points nearer to the last one than `closer` would not show, so they are left out.
    private func path(_ start: Int, _ origin: CGPoint, _ k: CGFloat, _ closer: CGFloat) -> CGPath {
        let p = CGMutablePath(); var at = start + 1
        for _ in 0..<Int(data[start]) {
            let n = Int(data[at]); at += 1; var last = CGPoint.zero
            for i in 0..<n {
                let q = CGPoint(x: (CGFloat(data[at]) / Self.step - Self.pad - origin.x) * k, y: (CGFloat(data[at + 1]) / Self.step - Self.pad - origin.y) * k); at += 2
                if i == 0 { p.move(to: q); last = q } else if i == n - 1 || abs(q.x - last.x) + abs(q.y - last.y) > closer { p.addLine(to: q); last = q }
            }
        }
        return p
    }
    /// Every 20 degrees as in the picture, then closer together as the player comes in.
    private func grid(_ c: CGContext, _ part: CGRect, _ k: CGFloat, _ zoom: CGFloat) {
        let every = zoom < 5 ? 20 : zoom < 14 ? 5 : 1
        c.setStrokeColor(UIColor(red: 0.663, green: 0.608, blue: 0.471, alpha: 0.7).cgColor); c.setLineWidth(min(0.31 * zoom, 0.7))
        for a in stride(from: 140, to: 320, by: every) { let x = (WorldView.pixel(latitude: 0, longitude: Double(a)).x - part.minX) * k; if x > 0, x < part.width * k { c.move(to: CGPoint(x: x, y: 0)); c.addLine(to: CGPoint(x: x, y: part.height * k)) } }
        for a in stride(from: -60, to: 72, by: every) { let y = (WorldView.pixel(latitude: Double(a), longitude: 180).y - part.minY) * k; if y > 0, y < part.height * k { c.move(to: CGPoint(x: 0, y: y)); c.addLine(to: CGPoint(x: part.width * k, y: y)) } }
        c.strokePath()
    }
}
