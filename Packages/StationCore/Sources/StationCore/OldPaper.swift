import Foundation

/// The stain and the grain of the old paper, and the pale look of the printed chart. `tools/chart/make_chart.py` drew the picture squares with a
/// browser's `feTurbulence` noise. This is the same noise, worked out from its published recipe, so a square drawn here meets a picture without a seam
/// and needs no file of its own. It runs on for as far as a chart can go.
/// SOURCE: the reference code in the W3C's Filter Effects Module Level 1, section 9.21, "feTurbulence".
public final class OldPaper: Sendable {
    public static let shared = OldPaper()
    private let stain = Noise(seed: 4), grain: [Float], shoulder: [UInt8]
    /// The grain repeats by itself after this many pixels, because the noise repeats every 256 steps and a step is 3.75 pixels.
    private static let grainSide = 960

    private init() {
        let n = Noise(seed: 9), side = Self.grainSide, step = Float(0.8 / 3)
        // How strongly the grain covers. Less than in the recipe (0.5), because the pictures lost some of theirs when they were packed. The even part makes up
        // for what is missing, so that both are equally dark. Measured on six squares of water against their pictures.
        grain = (0..<(side * side)).map { k in min(max(0.5 * n.value(Float(k % side + 1) * step, Float(k / side + 1) * step, octaves: 2) - 0.2, 0), 1) * 0.33 + 0.016 }
        // Above 225 the light is held back softly, so the paper never turns white. Eight steps for each level.
        shoulder = (0..<2400).map { i in let v = Double(i) / 8; return UInt8(min(max((v > 225 ? 225 + 28 * (1 - exp(-(v - 225) / 28)) : v).rounded(), 0), 255)) }
    }

    /// How strongly the brown stain covers at one place, in chart points.
    public func stain(_ x: Double, _ y: Double) -> Float { min(max(1.5 * stain.value(Float(x * 0.012), Float(y * 0.012), octaves: 5) - 0.62, 0), 1) * 0.42 }

    /// Finishes a drawn square in place. `pixels` holds `side` rows of `side` pixels, red, green, blue and one spare byte. (x, y) is the outer corner of its
    /// first pixel in chart points, and `scale` the pixels to a point.
    public func finish(_ pixels: UnsafeMutablePointer<UInt8>, side: Int, x: Double, y: Double, scale: Double) {
        // The stain is soft, so it is worked out at every whole point and blended between.
        let lap = 0.5 / scale, n = Int((Double(side) / scale).rounded(.up)) + 3, x0 = x.rounded(.down) - 1, y0 = y.rounded(.down) - 1
        let coarse = (0..<(n * n)).map { stain(x0 + Double($0 % n) + lap, y0 + Double($0 / n) + lap) }
        func start(_ v: Double) -> Int { let g = Int((v * scale).rounded()) % Self.grainSide; return g < 0 ? g + Self.grainSide : g }
        let gx = start(x), gy = start(y), brown = SIMD4<Float>(0.7015, 0.5665, 0.3492, 0) * 255, dark = SIMD4<Float>(0.4845, 0.4109, 0.3135, 0) * 255
        let across = (0..<side).map { i -> (Int, Float) in let p = x + (Double(i) + 0.5) / scale - x0; return (Int(p), Float(p - p.rounded(.down))) }
        coarse.withUnsafeBufferPointer { coarse in grain.withUnsafeBufferPointer { grain in shoulder.withUnsafeBufferPointer { shoulder in across.withUnsafeBufferPointer { across in
            for j in 0..<side {
                let p = y + (Double(j) + 0.5) / scale - y0, r = Int(p) * n, v = Float(p - p.rounded(.down)), g = (gy + j) % Self.grainSide * Self.grainSide
                var o = pixels + j * side * 4, k = gx
                for i in 0..<side {
                    let (c, u) = across[i], a = coarse[r + c], b = coarse[r + c + 1], d = coarse[r + n + c], e = coarse[r + n + c + 1]
                    let top = a + (b - a) * u, s = top + (d + (e - d) * u - top) * v, q = grain[g + k]
                    var w = SIMD4<Float>(Float(o[0]), Float(o[1]), Float(o[2]), 0)
                    w = w * (1 - s) + brown * s; w = w * (1 - q) + dark * q
                    let l = (w.x + w.y + w.z) * (0.2 / 3); w = (w * 0.8 + l) * (1.07 * 8)
                    o[0] = shoulder[min(Int(w.x), 2399)]; o[1] = shoulder[min(Int(w.y), 2399)]; o[2] = shoulder[min(Int(w.z), 2399)]
                    o += 4; k += 1; if k == Self.grainSide { k = 0 }
                }
            }
        } } } }
    }

    /// The fourth channel of `feTurbulence`, as fractal noise from 0 to 1.
    struct Noise: Sendable {
        private let lattice: [Int], x: [Float], y: [Float]
        init(seed: Int) {
            var s = seed
            func next() -> Int { s = 16807 * (s % 127773) - 2836 * (s / 127773); if s <= 0 { s += 2147483647 }; return s }
            var x = [Float](repeating: 0, count: 256), y = x, l = Array(0..<256)
            // Every channel draws its own directions, and only the last one is used.
            for _ in 0..<4 { for i in 0..<256 { let a = Double(next() % 512 - 256) / 256, b = Double(next() % 512 - 256) / 256, h = (a * a + b * b).squareRoot(); x[i] = Float(a / h); y[i] = Float(b / h) } }
            for i in stride(from: 255, to: 0, by: -1) { l.swapAt(i, next() % 256) }
            lattice = l + l; self.x = x; self.y = y
        }
        func value(_ px: Float, _ py: Float, octaves: Int) -> Float {
            var sum: Float = 0, part: Float = 1, u = px, v = py
            lattice.withUnsafeBufferPointer { l in x.withUnsafeBufferPointer { gx in y.withUnsafeBufferPointer { gy in
                for _ in 0..<octaves {
                    let fu = u.rounded(.down), fv = v.rounded(.down), i = Int(fu) & 255, j = Int(fv) & 255, a = u - fu, b = v - fv
                    let p = l[i], q = l[(i + 1) & 255], n = (j + 1) & 255, s = a * a * (3 - 2 * a), t = b * b * (3 - 2 * b)
                    let k00 = l[p + j], k10 = l[q + j], k01 = l[p + n], k11 = l[q + n]
                    let c = a * gx[k00] + b * gy[k00], d = (a - 1) * gx[k10] + b * gy[k10], e = a * gx[k01] + (b - 1) * gy[k01], f = (a - 1) * gx[k11] + (b - 1) * gy[k11]
                    let top = c + s * (d - c); sum += (top + t * (e + s * (f - e) - top)) * part
                    part /= 2; u *= 2; v *= 2
                }
            } } }
            return min(max((sum + 1) / 2, 0), 1)
        }
    }
}
