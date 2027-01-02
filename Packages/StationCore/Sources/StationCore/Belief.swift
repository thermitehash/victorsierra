import Foundation

/// Something learned that changes where the person could be.
public enum Evidence: Codable, Equatable, Sendable {
    /// They left this spot at this time.
    case launched(at: Vec, time: Double)
    /// Seen aboard and paddling here, give or take `error` metres.
    case seen(at: Vec, time: Double, error: Double)
    /// How long the kayak seemed to have been empty, seconds before it was found.
    case emptyFor(ClosedRange<Double>)
    /// A direction-finding bearing on their radio.
    case bearing(from: Vec, degrees: Double, time: Double, error: Double)
    case wearsLifeJacket(Bool)
    /// A phone's position and the circle that holds it nine times in ten.
    case fix(at: Vec, radius: Double, time: Double)
    /// Someone on another vessel saw them in the water here.
    case spotted(at: Vec, radius: Double, time: Double)
    /// Only the cell tower is known, and which way that side of it faces.
    case cell(from: Vec, toward: Double, time: Double)
    /// They were alive and in the water at this time.
    case calledAt(Double)
    case sees(Landmarks.Sight, time: Double)
    /// By their own account, they went in during this stretch.
    case inWaterSince(ClosedRange<Double>)

    /// When it applies to where they are, for the kinds that do.
    var moment: Double? {
        switch self {
        case .bearing(_, _, let t, _), .fix(_, _, let t), .spotted(_, _, let t), .cell(_, _, let t), .calledAt(let t), .sees(_, let t): t
        default: nil
        }
    }
}

/// The planner's picture: a few thousand guesses at what happened, thinned by evidence and by water already searched.
/// It is built only from what the player's side knows. It never reads the true position.
struct Belief {
    struct Guess {
        var position: Vec, drifter: Drifter, weight: Double, ashore: Bool, separated: Double
    }
    private(set) var guesses: [Guess] = []
    private(set) var time = 0.0
    /// Weight left after searching, as a share of the start: the chance a person in the water would still be unseen.
    private(set) var unseen = 1.0

    /// `sweeps` is every ten seconds of searching so far.
    static func build(kayak: Vec, found: Double, now: Double, weather: Weather, evidence: [Evidence], sweeps: [Sweep], others: [[Sweep]] = [], seed: UInt64) -> Belief {
        var r = SeededRandom(seed: seed), b = Belief()
        let chart = SeaChart.now
        var early = found - 5 * 3600, late = found - 600, jacket: Bool? = nil
        for e in evidence {
            switch e {
            case .launched(_, let t): early = max(early, t + 600)
            case .seen(_, let t, _): early = max(early, t)
            case .emptyFor(let range): early = max(early, found - range.upperBound); late = min(late, found - range.lowerBound)
            case .wearsLifeJacket(let w): jacket = w
            case .inWaterSince(let range): early = max(early, range.lowerBound); late = min(late, range.upperBound)
            default: if let t = e.moment { late = min(late, t) }
            }
        }
        if late <= early { late = min(found - 60, early + 900) }
        var tries = 0
        while b.guesses.count < Tuning.particleCount, tries < Tuning.particleCount * 60 {
            tries += 1
            let sep = r.uniform(early, late)
            let current = Vec(r.gaussian(0, Tuning.currentResidual), r.gaussian(0, Tuning.currentResidual))
            let k = Drifter(.emptyKayak, current: current, &r)
            let start = k.origin(of: kayak, weather, sep, found)
            guard chart.isWater(start) else { continue }
            var keep = 1.0
            for e in evidence {
                switch e {
                case .launched(let p, let t):
                    let reach = 1.7 * (sep - t), d = start.distance(to: p)     // a steady 3.3 knots at most
                    if d > reach { keep *= exp(-pow((d - reach) / 500, 2)) }
                case .seen(let p, let t, let err):
                    let reach = 1.7 * (sep - t), d = start.distance(to: p)
                    if d > reach { keep *= exp(-pow((d - reach) / max(err, 200), 2)) }
                default: break
                }
            }
            guard keep > 0.02, r.chance(keep) else { continue }
            let vest = jacket ?? r.chance(0.5)
            b.guesses.append(Guess(position: start, drifter: Drifter(vest ? .personInJacket : .person, current: current, &r), weight: 1, ashore: false, separated: sep))
        }
        if b.guesses.isEmpty {     // evidence contradicts the drift: fall back to the kayak itself
            for _ in 0..<Tuning.particleCount {
                let p = kayak + Vec(r.gaussian(0, 1800), r.gaussian(0, 1800))
                b.guesses.append(Guess(position: chart.isWater(p) ? p : kayak, drifter: Drifter(.person, current: .zero, &r), weight: 1, ashore: false, separated: late))
            }
        }
        b.replay(from: early, to: now, weather: weather, evidence: evidence, logs: [sweeps] + others, &r)
        return b
    }
    /// A picture that starts from guesses made some other way.
    static func build(starts: [Guess], from early: Double, now: Double, weather: Weather, evidence: [Evidence], logs: [[Sweep]], seed: UInt64) -> Belief {
        var r = SeededRandom(seed: seed), b = Belief()
        b.guesses = starts; b.replay(from: early, to: now, weather: weather, evidence: evidence, logs: logs, &r)
        return b
    }
    private mutating func replay(from early: Double, to now: Double, weather: Weather, evidence: [Evidence], logs all: [[Sweep]], _ r: inout SeededRandom) {
        // Replay drift, bearings and searching up to now, a minute at a time.
        let heard = evidence.compactMap { e in e.moment.map { ($0, e) } }.sorted { $0.0 < $1.0 }
        var logs = all.map { $0[...] }
        var t = (early / 60).rounded(.down) * 60
        while t < now {
            let next = min(t + 60, now)
            var chunks = [[Sweep]](repeating: [], count: logs.count)
            for k in logs.indices { while let s = logs[k].first, s.time <= next { chunks[k].append(s); logs[k].removeFirst() } }
            step(from: t, to: next, weather: weather, sweeps: chunks)
            for (at, e) in heard where at > t && at <= next { apply(e, weather, &r) }
            t = next
        }
        time = now
        unseen = searchFactor
    }
    private var searchFactor = 1.0

    /// `sweeps` holds one list for each boat.
    mutating func step(from t: Double, to next: Double, weather: Weather, sweeps: [[Sweep]]) {
        let chart = SeaChart.now
        // The tide of this minute, once for all the guesses.
        let flow = Coast.now.tide?.moment((t + next) / 2, weather)
        var before = 0.0, after = 0.0
        let boats = sweeps.compactMap { s in s.first.map { (first: $0.position, far: 6 * (s.map(\.width).max()! / Spotting.shape) + 900, sweeps: s) } }
        for i in guesses.indices {
            var g = guesses[i]
            before += g.weight
            defer { guesses[i] = g; after += g.weight }
            guard !g.ashore, next > g.separated else { continue }
            let old = g.position, new = old + g.drifter.displacement(weather, max(t, g.separated), next, from: old, flow)
            if chart.crossesBreakwater(old, new) { } else if chart.isWater(new) { g.position = new } else { g.ashore = true }
            for b in boats where abs(b.first.x - old.x) < b.far && abs(b.first.y - old.y) < b.far {
                var h = 0.0
                for s in b.sweeps {
                    let p = old + (g.position - old) * ((s.time - t) / max(next - t, 1)), d = s.position - p
                    if chart.crossesBreakwater(s.position, p) { continue }        // nobody sees through it from a small boat
                    h += Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: s.run, sweep: s.width)
                }
                g.weight *= exp(-h)
            }
        }
        if before > 0 { searchFactor *= after / before; unseen = searchFactor }
        time = next
    }
    mutating func apply(_ e: Evidence, _ w: Weather, _ r: inout SeededRandom) {
        func weigh(_ f: (Guess) -> Double) { for i in guesses.indices { guesses[i].weight *= max(f(guesses[i]), 1e-4) } }
        switch e {
        case .bearing(let p, let d, _, let error): weigh { let off = angleDifference(p.bearing(to: $0.position), d) / error; return exp(-off * off / 2) }
        case .cell(let p, let d, _):
            weigh {
                let off = max(abs(angleDifference(p.bearing(to: $0.position), d)) - Tuning.cellHalfWidth, 0) / 12, far = max(p.distance(to: $0.position) - Tuning.cellReach, 0) / 1000
                return exp(-(off * off + far * far) / 2)
            }
        case .sees(let s, let t): weigh { $0.ashore ? 0 : max(Landmarks.odds($0.position, w, t)[s.rawValue], 0.02) }
        case .calledAt(let t): weigh { $0.ashore || $0.separated > t ? 0 : 1 }
        case .fix(let p, let radius, let t), .spotted(let p, let radius, let t): fix(p, radius / Tuning.ninetyPercent, t, &r)
        default: return
        }
        let total = guesses.reduce(0) { $0 + $1.weight }
        if total > 0 { let k = Double(guesses.count) / total; for i in guesses.indices { guesses[i].weight *= k } }
    }

    /// A phone's position is far tighter than the cloud of guesses, so the guesses move to it. Each keeps the drift that brought it close.
    private mutating func fix(_ p: Vec, _ sd: Double, _ t: Double, _ r: inout SeededRandom) {
        let spread = summary().map { $0.across } ?? 0
        if sd > spread / 2 {
            for i in guesses.indices { let d = guesses[i].position.distance(to: p) / sd; guesses[i].weight *= guesses[i].ashore ? 1e-4 : max(exp(-d * d / 2), 1e-4) }
            return
        }
        let wide = max(sd, 500), able = guesses.filter { !$0.ashore && $0.separated <= t }, from = able.isEmpty ? guesses : able
        var sums: [Double] = [], total = 0.0
        for g in from { let d = g.position.distance(to: p) / wide; total += g.weight * max(exp(-d * d / 2), 1e-6); sums.append(total) }
        guard total > 0 else { return }
        let chart = SeaChart.now
        guesses = (0..<guesses.count).map { _ in
            let u = r.unit() * total; var low = 0, high = sums.count - 1
            while low < high { let m = (low + high) / 2; if sums[m] < u { low = m + 1 } else { high = m } }
            var g = from[low], q = p + Vec(r.gaussian(0, sd), r.gaussian(0, sd))
            for _ in 0..<8 where !chart.isWater(q) { q = p + Vec(r.gaussian(0, sd), r.gaussian(0, sd)) }
            g.position = chart.isWater(q) ? q : g.position; g.weight = 1; g.ashore = false; g.separated = min(g.separated, t)
            return g
        }
        // They were just heard from, so earlier searching no longer counts against this place.
        searchFactor = 1; unseen = 1
    }

    var afloat: [Guess] { guesses.filter { !$0.ashore } }
    /// Whether `summary` has anything to say. It stops at the first guess, where working out the middle and the size takes all of them.
    var hasSummary: Bool { guesses.contains { !$0.ashore && $0.weight > 0 } }
    var shareAshore: Double { let t = guesses.reduce(0) { $0 + $1.weight }; return t > 0 ? guesses.reduce(0) { $0 + ($1.ashore ? $1.weight : 0) } / t : 0 }

    /// Weighted middle, the direction of greatest spread, and the spread along and across it.
    func summary() -> (center: Vec, axis: Double, along: Double, across: Double)? {
        let a = afloat; let w = a.reduce(0) { $0 + $1.weight }
        guard w > 0 else { return nil }
        let c = a.reduce(Vec.zero) { $0 + $1.position * $1.weight } * (1 / w)
        var xx = 0.0, yy = 0.0, xy = 0.0
        for g in a { let d = g.position - c; xx += d.x * d.x * g.weight; yy += d.y * d.y * g.weight; xy += d.x * d.y * g.weight }
        xx /= w; yy /= w; xy /= w
        let m = (xx + yy) / 2, q = (((xx - yy) / 2) * ((xx - yy) / 2) + xy * xy).squareRoot()
        let angle = 0.5 * atan2(2 * xy, xx - yy)         // from east, counter-clockwise
        return (c, normalizedDegrees(90 - angle * 180 / .pi), (m + q).squareRoot(), max(m - q, 1).squareRoot())
    }
}

/// Ten seconds of searching by one boat.
public struct Sweep: Codable, Equatable, Sendable {
    let time: Double, position: Vec, run: Double
    var width: Double
    /// What the width is for. Missing means a person.
    var target: Target?
}

/// The probability map drawn on the chart: smoothed cells with the levels that hold half and nine tenths of the chance.
public struct ProbabilityMap: Sendable {
    public let origin: Vec, cell: Double, columns: Int, rows: Int
    /// Row 0 is the southern edge. Values are relative to the highest cell.
    public let values: [Float]
    public let level50: Float, level90: Float
    public let area90: [[Vec]], area50: [[Vec]]

    init?(_ b: Belief) {
        let a = b.afloat, total = a.reduce(0) { $0 + $1.weight }
        guard total > 0, a.count > 20 else { return nil }
        // Ignore the last 1% of stragglers when choosing the frame.
        func bounds(_ v: [(Double, Double)]) -> (Double, Double) {
            let s = v.sorted { $0.0 < $1.0 }; var run = 0.0, lo = s[0].0, hi = s.last!.0, gotLow = false
            for (x, w) in s { run += w; if !gotLow, run > total * 0.005 { lo = x; gotLow = true }; if run > total * 0.995 { hi = x; break } }
            return (lo, hi)
        }
        let (x0, x1) = bounds(a.map { ($0.position.x, $0.weight) }), (y0, y1) = bounds(a.map { ($0.position.y, $0.weight) })
        let size = max(x1 - x0, y1 - y0, 1500), c = size / 44, pad = 6.0
        cell = c; origin = Vec(x0 - pad * c, y0 - pad * c)
        columns = Int((x1 - x0) / c + 2 * pad) + 1; rows = Int((y1 - y0) / c + 2 * pad) + 1
        var g = [Double](repeating: 0, count: columns * rows)
        for p in a {
            let fx = (p.position.x - origin.x) / c - 0.5, fy = (p.position.y - origin.y) / c - 0.5
            let i = Int(fx.rounded(.down)), j = Int(fy.rounded(.down)), u = fx - Double(i), v = fy - Double(j)
            guard i >= 0, j >= 0, i + 1 < columns, j + 1 < rows else { continue }
            g[j * columns + i] += p.weight * (1 - u) * (1 - v); g[j * columns + i + 1] += p.weight * u * (1 - v)
            g[(j + 1) * columns + i] += p.weight * (1 - u) * v; g[(j + 1) * columns + i + 1] += p.weight * u * v
        }
        let k = [0.06, 0.24, 0.4, 0.24, 0.06]
        for _ in 0..<2 {
            var h = g
            for j in 0..<rows { for i in 0..<columns { var s = 0.0; for q in -2...2 { let n = i + q; if n >= 0, n < columns { s += g[j * columns + n] * k[q + 2] } }; h[j * columns + i] = s } }
            for j in 0..<rows { for i in 0..<columns { var s = 0.0; for q in -2...2 { let n = j + q; if n >= 0, n < rows { s += h[n * columns + i] * k[q + 2] } }; g[j * columns + i] = s } }
        }
        let peak = g.max() ?? 1
        values = g.map { Float($0 / peak) }
        let sorted = values.sorted(by: >), sum = sorted.reduce(0, +)
        var run: Float = 0, l50: Float = 1, l90: Float = 0.05
        for v in sorted { run += v; if run < sum * 0.5 { l50 = v }; if run < sum * 0.9 { l90 = v } else { break } }
        level50 = l50; level90 = l90
        let corner = origin
        area50 = Contour.lines(values, columns, rows, l50).map { $0.map { corner + ($0 + Vec(0.5, 0.5)) * c } }
        area90 = Contour.lines(values, columns, rows, l90).map { $0.map { corner + ($0 + Vec(0.5, 0.5)) * c } }
    }
}

/// Marching squares, joined into closed loops.
enum Contour {
    static func lines(_ v: [Float], _ w: Int, _ h: Int, _ level: Float) -> [[Vec]] {
        // Edge ids: horizontal edge from (i,j) is 2*(j*w+i); vertical edge is that plus one.
        func at(_ i: Int, _ j: Int) -> Float { i == 0 || j == 0 || i == w - 1 || j == h - 1 ? 0 : v[j * w + i] }
        func point(_ e: Int) -> Vec {
            let c = e / 2, i = c % w, j = c / w, a = at(i, j), b = e % 2 == 0 ? at(i + 1, j) : at(i, j + 1)
            let t = Double(a == b ? 0.5 : (level - a) / (b - a))
            return e % 2 == 0 ? Vec(Double(i) + t, Double(j)) : Vec(Double(i), Double(j) + t)
        }
        var next: [Int: Int] = [:]
        for j in 0..<(h - 1) { for i in 0..<(w - 1) {
            let code = (at(i, j) > level ? 1 : 0) | (at(i + 1, j) > level ? 2 : 0) | (at(i + 1, j + 1) > level ? 4 : 0) | (at(i, j + 1) > level ? 8 : 0)
            if code == 0 || code == 15 { continue }
            let s = 2 * (j * w + i), r = 2 * (j * w + i + 1) + 1, n = 2 * ((j + 1) * w + i), l = s + 1
            // Each segment keeps the high ground on its left.
            let segs: [(Int, Int)]
            switch code {
            case 1: segs = [(s, l)]; case 2: segs = [(r, s)]; case 3: segs = [(r, l)]; case 4: segs = [(n, r)]
            case 5: segs = [(s, r), (n, l)]; case 6: segs = [(n, s)]; case 7: segs = [(n, l)]; case 8: segs = [(l, n)]
            case 9: segs = [(s, n)]; case 10: segs = [(l, s), (r, n)]; case 11: segs = [(r, n)]; case 12: segs = [(l, r)]
            case 13: segs = [(s, r)]; default: segs = [(l, s)]
            }
            for (a, b) in segs { next[a] = b }
        } }
        var loops: [[Vec]] = []
        while let start = next.keys.min() {
            var loop: [Vec] = [], e = start
            while let n = next.removeValue(forKey: e) { loop.append(point(e)); e = n; if e == start { break } }
            if loop.count > 5 { loops.append(loop) }
        }
        return loops
    }
}
