import Foundation

public enum PatternKind: String, Codable, CaseIterable, Sendable {
    case victorSierra, expandingSquare, parallelTrack
    public var name: String {
        switch self {
        case .victorSierra: "Victor Sierra"
        case .expandingSquare: "Expanding square"
        case .parallelTrack: "Parallel tracks"
        }
    }
    public var use: String {
        switch self {
        case .victorSierra: "Crosses the middle three times. Best for a small area and a position you trust."
        case .expandingSquare: "Works outward from one point. Good when they are probably close by."
        case .parallelTrack: "Even lanes over a wide area. Best when you are unsure where they are."
        }
    }
}

/// A search the player can order. Points ride with the expected drift, as crews do by following a datum marker buoy.
public struct SearchPlan: Codable, Equatable, Sendable {
    public var kind: PatternKind
    /// Center of the search at `reference` time.
    public var center: Vec
    public var reference: Double
    /// Heading of the first leg.
    public var heading: Double
    /// Distance between lanes, metres. For Victor Sierra this is the radius.
    public var spacing: Double
    /// Lane length and total width for parallel tracks; size for an expanding square.
    public var length: Double, width: Double
    /// How many times the crew runs it. Set when the plan is sent; a Victor Sierra is normally run twice. Missing means once.
    public var passes: Int?
    /// Set when the aircraft is to search the water around this one: how far the player has moved its area from where the station would put it. Added after build 22.
    public var around: Vec?
    /// The water the aircraft leaves out of its own lanes, because 29500 has it.
    var hole: Hole?

    public init(kind: PatternKind, center: Vec, reference: Double, heading: Double, spacing: Double, length: Double = 0, width: Double = 0) {
        self.kind = kind; self.center = center; self.reference = reference; self.heading = heading
        self.spacing = spacing; self.length = length; self.width = width
    }

    /// Corner points in order, relative to the moving center.
    public var path: [Vec] {
        switch kind {
        case .victorSierra:
            // The second pass turns thirty degrees right, so its legs fall between the first ones. SOURCE: SAR guide 070-11.
            return [.zero] + (0..<(passes ?? 1)).flatMap { n -> [Vec] in
                let p = { (a: Double) in Vec.polar(self.heading + Double(n) * 30 + a, self.spacing) }
                return [p(0), p(60), .zero, p(240), p(300), .zero, p(120), p(180), .zero]
            }
        case .expandingSquare:
            var pts = [Vec.zero], leg = 0
            let legs = max(4, Int((width / max(spacing, 1)).rounded()) * 2)
            while leg < legs {
                pts.append(pts[leg] + Vec.polar(heading + Double(leg) * 90, spacing * Double(leg / 2 + 1))); leg += 1
            }
            return pts
        case .parallelTrack:
            let lanes = max(1, Int((width / max(spacing, 1)).rounded())), half = length / 2
            var pts: [Vec] = []
            if let hole {
                pts = hole.lanes((0..<lanes).map { (Double($0) - Double(lanes - 1) / 2) * spacing }, half: half, spacing: spacing)
                if pts.count > 1 { return pts.map { $0.rotated(clockwise: heading) } }
                pts = []
            }
            for i in 0..<lanes {
                let side = (Double(i) - Double(lanes - 1) / 2) * spacing
                let a = Vec(side, -half), b = Vec(side, half)
                pts += i % 2 == 0 ? [a, b] : [b, a]
            }
            return pts.map { $0.rotated(clockwise: heading) }
        }
    }
    /// Which points of the path are outer corners. The player turns the plan by dragging one.
    public var corners: [Int] {
        let n = path.count
        switch kind {
        case .victorSierra: return [1, 2, 4, 5, 7, 8]
        case .expandingSquare: return Array(max(0, n - 4)..<n)
        case .parallelTrack: return n > 2 ? [0, 1, n - 2, n - 1] : Array(0..<n)
        }
    }
    /// Legs in one pass of a Victor Sierra.
    public static let sectorLegs = 9
    public var totalLength: Double { zip(path, path.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }
    public var legCount: Int { path.count - 1 }
}

/// How the boat gets somewhere without crossing land.
enum Router {
    /// The same way with its corners rounded off, for a boat with a tow: it turns a little at a time. SOURCE: "Never make sharp turns when
    /// towing! Turns should be made in slow and small increments" (Boat Crew Seamanship Manual M16114.5C, a warning on towing). How wide is a GUESS.
    static func rounded(from a: Vec, _ way: [Vec], radius: Double = 250) -> [Vec] {
        let p = [a] + way; guard p.count > 2 else { return way }
        var out: [Vec] = []
        for i in 1..<(p.count - 1) {
            let q = p[i], back = p[i - 1] - q, on = p[i + 1] - q, l = back.length, m = on.length, r = min(radius, l * 0.45, m * 0.45)
            guard r > 15 else { out.append(q); continue }
            let s = q + back * (r / l), e = q + on * (r / m)
            let arc = (0...6).map { k -> Vec in let t = Double(k) / 6; return s * ((1 - t) * (1 - t)) + q * (2 * t * (1 - t)) + e * (t * t) }
            if zip(arc, arc.dropFirst()).allSatisfy({ SeaChart.now.isClear(from: $0, to: $1) }) { out += arc } else { out.append(q) }
        }
        return out + [p.last!]
    }
    static func route(from a: Vec, to b: Vec) -> [Vec]? {
        let c = SeaChart.now
        if let r = Harbor.route(from: a, to: b) { return r }
        if c.isClear(from: a, to: b) { return [b] }
        let v = Coast.now.waypoints
        for p in v where c.isClear(from: a, to: p) && c.isClear(from: p, to: b) { return [p, b] }
        // In or out between Ludington's breakwaters.
        if Coast.now.id == .ludington {
            if c.isClear(from: a, to: v[0]), c.isClear(from: v[1], to: b) { return [v[0], v[1], b] }
            if c.isClear(from: a, to: v[1]), c.isClear(from: v[0], to: b) { return [v[1], v[0], b] }
            let inside = Place.basin
            if c.isClear(from: a, to: inside) {
                if c.isClear(from: inside, to: b) { return [inside, b] }
                if let rest = [[v[0]], [v[0], v[1]]].first(where: { c.isClear(from: $0.last!, to: b) }) { return [inside] + rest + [b] }
            }
            if c.isClear(from: inside, to: b) {
                if c.isClear(from: a, to: v[0]) { return [v[0], inside, b] }
                if c.isClear(from: a, to: v[1]) { return [v[1], v[0], inside, b] }
            }
            return nil
        }
        // Longer ways round, with the fewest turns first.
        let near = v.indices.filter { c.isClear(from: a, to: v[$0]) }, ends = Set(v.indices.filter { c.isClear(from: v[$0], to: b) })
        guard !ends.isEmpty else { return nil }
        var ways = near.map { [$0] }, seen = Set(near)
        while let w = ways.first {
            ways.removeFirst()
            for i in v.indices where !seen.contains(i) && Coast.now.joined[w.last!][i] {
                if ends.contains(i) { return (w + [i]).map { v[$0] } + [b] }
                seen.insert(i)
                ways.append(w + [i])
            }
        }
        return nil
    }
    /// Seconds for a run at this speed, slower inside the harbor.
    static func time(from a: Vec, _ r: [Vec], speed: Double) -> Double {
        let goingIn = r.last.map(Harbor.contains) ?? false
        return zip([a] + r, r).reduce(0) { $0 + $1.0.distance(to: $1.1) / Harbor.speed(speed, at: ($1.0 + $1.1) * 0.5, goingIn: goingIn) }
    }
    static func length(from a: Vec, _ r: [Vec]) -> Double { zip([a] + r, r).reduce(0) { $0 + $1.0.distance(to: $1.1) } }
}
