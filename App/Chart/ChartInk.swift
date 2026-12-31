import CoreGraphics
import ImageIO
import StationCore
import UniformTypeIdentifiers

/// Draws the squares of the printed chart that have no shoreline: open water with its depth lines, and the country behind the shore. It follows
/// `sheet()` in `tools/chart/make_chart.py` line by line, colors and widths included, so these squares can't be told from the picture squares beside them.
final class ChartInk: Sendable {
    /// Counts up whenever this file or `OldPaper` draws differently, so phones draw their saved squares again.
    static let version = 1
    private struct Piece: @unchecked Sendable { let kind: DrawnChart.Kind, box: CGRect, path: CGPath, start: CGFloat }
    private let sheet: DrawnChart.Sheet, fills: [Piece], lines: [Piece], hills: Hills?
    private struct Hills: @unchecked Sendable { let image: CGImage }

    init?(_ sheet: DrawnChart.Sheet, sea: URL, hills url: URL) {
        guard let d = try? Data(contentsOf: sea), let curves = DrawnChart.curves(d) else { return nil }
        var fills: [Piece] = [], lines: [Piece] = []
        for c in curves {
            let p = c.points.map { CGPoint(x: $0.x, y: $0.y) }
            if [.middle, .deep, .lake].contains(c.kind) { let m = CGMutablePath(); m.addLines(between: p); m.closeSubpath(); fills.append(Piece(kind: c.kind, box: m.boundingBox, path: m, start: 0)) }
            // In short pieces, so that a square strokes only what lies on it. Each remembers how far along its line it starts, which keeps the dots even.
            var i = 0, run: CGFloat = 0
            while i < p.count - 1 {
                let e = min(i + 48, p.count - 1), q = Array(p[i...e]), m = CGMutablePath(); m.addLines(between: q); lines.append(Piece(kind: c.kind, box: m.boundingBox, path: m, start: run))
                for j in 1..<q.count { run += hypot(q[j].x - q[j - 1].x, q[j].y - q[j - 1].y) }; i = e
            }
        }
        self.sheet = sheet; self.fills = fills; self.lines = lines
        hills = sheet.hills.isEmpty ? nil : Self.gray(url).map(Hills.init); if !sheet.hills.isEmpty, hills == nil { return nil }
    }
    /// The light on the hills. The file holds how much light is missing. The numbers are taken as they are, because changing them to another kind of gray would
    /// bend them. One byte a pixel, a strip at a time: the whole picture unpacked to four would take a lot of memory.
    private static func gray(_ u: URL) -> CGImage? {
        guard let i = picture(u) else { return nil }
        let w = i.width, h = i.height, isGray = i.colorSpace?.model == .monochrome, own = i.colorSpace ?? CGColorSpaceCreateDeviceRGB(), n = isGray ? 1 : 4, strip = 200
        guard let c = CGContext(data: nil, width: w, height: strip, bitsPerComponent: 8, bytesPerRow: w * n, space: own, bitmapInfo: isGray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue), let d = c.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var light = Data(count: w * h); c.setBlendMode(.copy)
        light.withUnsafeMutableBytes { (o: UnsafeMutableRawBufferPointer) in
            for y in stride(from: 0, to: h, by: strip) {
                c.draw(i, in: CGRect(x: 0, y: y + strip - h, width: w, height: h))
                for k in 0..<(w * min(strip, h - y)) { o[y * w + k] = 255 - d[k * n] }
            }
        }
        guard let from = CGDataProvider(data: light as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: from, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor { CGColor(colorSpace: space, components: [CGFloat(hex >> 16) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, alpha])! }
    private static let ink = 0x231d18

    /// One finished square, 1,156 pixels wide. Nil only when the phone has no memory left for it.
    func draw(_ s: ChartSquare) -> CGImage? {
        let n = ChartSquare.pixels, at = sheet.place(s), k = Double(n - 4) / at.side, lap = 2 / k, x = at.x - lap, y = at.y - lap, side = Double(n) / k
        guard let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: Self.space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue), let data = c.data else { return nil }
        // From here on everything is in chart points, with y down.
        c.translateBy(x: 0, y: CGFloat(n)); c.scaleBy(x: k, y: -k); c.translateBy(x: -x, y: -y)
        let f: CGFloat = s.level == 3 ? 0.5 : 1, whole = CGRect(x: x, y: y, width: side, height: side), near = whole.insetBy(dx: -3, dy: -3), isLand = sheet.drawn[s] ?? false
        func fill(_ kind: DrawnChart.Kind, _ color: CGColor) { c.setFillColor(color); var any = false; for p in fills where p.kind == kind && p.box.intersects(near) { c.addPath(p.path); any = true }; if any { c.fillPath(using: .evenOdd) } }
        func stroke(_ kinds: [DrawnChart.Kind], _ color: CGColor, _ width: CGFloat, dots: [CGFloat] = []) {
            c.setStrokeColor(color); c.setLineWidth(width)
            for p in lines where kinds.contains(p.kind) && p.box.insetBy(dx: -1, dy: -1).intersects(near) { c.setLineDash(phase: p.start, lengths: dots); c.addPath(p.path); c.strokePath() }
            c.setLineDash(phase: 0, lengths: [])
        }
        if isLand {
            c.setFillColor(Self.color(0xeadcb8)); c.fill(whole); shade(c, whole)
            fill(.lake, Self.color(0xc3d3c6)); stroke([.lake], Self.color(Self.ink), 0.5 * f)
        } else {
            c.setFillColor(Self.color(0xd1d9c4)); c.fill(whole); fill(.middle, Self.color(0xe4e1c8)); fill(.deep, Self.color(0xece1c4))
            // Depth lines end just inside the sheet, where the survey was cut off.
            c.saveGState(); c.clip(to: CGRect(x: sheet.x + 4, y: sheet.y + 4, width: sheet.width - 8, height: sheet.height - 8)); c.setLineCap(.round)
            stroke([.depth, .middle, .deep], Self.color(Self.ink), 0.55 * f, dots: [0.5 * f, 2.4 * f]); c.restoreGState()
        }
        stroke([.bridge], Self.color(Self.ink), 1.6 * f); stroke([.grid], Self.color(Self.ink, 0.6), 0.4 * f); stroke([.fold], Self.color(0x3a2a14, 0.1), 1.6)
        c.flush()
        OldPaper.shared.finish(data.assumingMemoryBound(to: UInt8.self), side: n, x: x, y: y, scale: k)
        return c.makeImage()
    }
    /// The light on the hills, laid over the land like thin white paint and not multiplied into it: the tool asks for multiply, but its clip keeps the browser from mixing the two. The picture holds squares of 192 points, a pixel a point, with 4 more all round to blend with.
    private func shade(_ c: CGContext, _ r: CGRect) {
        guard let hills else { return }
        let a = 192.0, pad = 4.0, cut = Int(a + 2 * pad); c.interpolationQuality = .high
        for v in Int((r.minY / a).rounded(.down))...Int((r.maxY / a).rounded(.down)) { for u in Int((r.minX / a).rounded(.down))...Int((r.maxX / a).rounded(.down)) {
            // The two pixels that lap over can reach into a square that isn't there. The edge of its neighbor serves for those.
            let own = CGRect(x: Double(u) * a, y: Double(v) * a, width: a, height: a), part = own.intersection(r)
            guard let q = sheet.hills[[u, v]], let i = hills.image.cropping(to: CGRect(x: q % sheet.hillsAcross * cut, y: q / sheet.hillsAcross * cut, width: cut, height: cut)) else { continue }
            var open = part
            for (du, dv, e) in [(-1, 0, CGRectEdge.minXEdge), (1, 0, .maxXEdge), (0, -1, .minYEdge), (0, 1, .maxYEdge)] where sheet.hills[[u + du, v + dv]] == nil {
                switch e { case .minXEdge: open = open.union(open.offsetBy(dx: -pad / 2, dy: 0)); case .maxXEdge: open = open.union(open.offsetBy(dx: pad / 2, dy: 0)); case .minYEdge: open = open.union(open.offsetBy(dx: 0, dy: -pad / 2)); case .maxYEdge: open = open.union(open.offsetBy(dx: 0, dy: pad / 2)) }
            }
            // The land keeps 0.22 of its color, and the light adds up to 0.78 of white.
            c.saveGState(); c.clip(to: open); c.setFillColor(Self.color(0, 0.78)); c.fill(open)
            let spot = own.insetBy(dx: -pad, dy: -pad); c.translateBy(x: spot.minX, y: spot.maxY); c.scaleBy(x: 1, y: -1); let z = CGRect(origin: .zero, size: spot.size)
            c.clip(to: z, mask: i); c.setBlendMode(.plusLighter); c.setFillColor(Self.color(0xffffff, 0.78)); c.fill(z); c.restoreGState()
        } }
    }

    // MARK: Files

    /// Reads a picture and unpacks it now, not when it is first shown.
    static func picture(_ u: URL) -> CGImage? {
        CGImageSourceCreateWithURL(u as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) }
    }
    /// The same kind of file as the picture squares in the app.
    static func packed(_ i: CGImage) -> Data? {
        let d = NSMutableData(); guard let to = CGImageDestinationCreateWithData(d, UTType.heic.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(to, i, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
        return CGImageDestinationFinalize(to) ? d as Data : nil
    }
}
