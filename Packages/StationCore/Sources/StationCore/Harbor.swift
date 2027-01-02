import Foundation

/// The way in from the lake to the docks. The depth grid's squares are 50 metres wide, too coarse for a channel 40 metres across, so
/// the way is a line down its middle, drawn over the 1 metre survey the close-up chart comes from (`tools/chart/make_harbor.py`).
///
/// SOURCE, who ties up where: the station is on the north side of the entrance channel and the municipal marina on the north side just
/// inside it (Coast Pilot 6, chapter 11, Ludington Harbor). The sheriff's boat moved to the station's dock in 2026 (Mason County Press,
/// May 11, 2026). GUESSES: the exact spots along the wall, and Harbor One's slip in the municipal marina.
/// SOURCE, speed: 8 miles an hour, 7 knots, entering or leaving Ludington Harbor (Coast Pilot 6, chapter 11). GUESS: a rescue boat on
/// its way out to someone in trouble goes faster, 12 knots, and slows for no one but the Wolverine.
enum Harbor {
    private static var isLudington: Bool { Coast.now.id == .ludington }
    private static func at(_ lat: Double, _ lon: Double) -> Vec { Place.c.position(latitude: lat, longitude: lon) }
    /// From open water to the innermost slip. Every dock is a point on it.
    static var way: [Vec] { switch Coast.now.id { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; default: Coast.now.event!.way } }
    /// The station's own dock on the coast being played.
    static var dock: Vec { switch Coast.now.id { case .ludington: stationDock; case .marquette: marquetteDock; case .littlecreek: littlecreek.last!; default: Coast.now.event!.way.last! } }
    private static let ludington = [Coast.ludington.entrance, Place.basin, at(43.95245, -86.4632), stationDock, patrolDock, at(43.9524, -86.4568), at(43.9529, -86.45585), at(43.9537, -86.4558), marina]
    static let stationDock = at(43.95253, -86.4594), patrolDock = at(43.95251, -86.4587), marina = at(43.9540, -86.4550)
    /// Marquette's lower harbor: round the end of its breakwater, then north behind it to the station.
    /// SOURCE: the station stands on Lighthouse Point, at the shore end of the breakwater (Coast Pilot 6, chapter 13). GUESS: the exact spot of its dock,
    /// put in 10 feet of water beside it.
    private static let marquette: [Vec] = { let c = SeaChart.marquette; return [Coast.marquette.entrance, c.position(latitude: 46.5325, longitude: -87.3765), marquetteDock] }()
    static let marquetteDock = SeaChart.marquette.position(latitude: 46.5428, longitude: -87.3800)
    /// Little Creek: in between the jetties, then south to the basin. SOURCE: entered between jetties, with the basin 1.2 miles south of them (Coast Pilot 3,
    /// chapter 9). GUESS: the bends and the dock, which follow the deepest water in the survey.
    private static let littlecreek = [(36.9345, -76.1785), (36.9290, -76.1778), (36.9230, -76.1778), (36.9190, -76.1780), (36.9168, -76.1778)].map { SeaChart.littlecreek.position(latitude: $0.0, longitude: $0.1) }
    /// Where a tug with a barge can tie up: a long wharf on the east side of Pere Marquette Lake, and the way to it down the middle of the channel.
    /// SOURCE: a west wharf with a face of 1,367 feet and 23 to 27 feet of water beside it (Coast Pilot 6, chapter 11), where tugs and barges
    /// have waited their turn (Mason County Press, May 17, 2026). It is private, so the game names no owner. GUESS: the exact spot along it, and the bends.
    static let wharfWay = [Coast.ludington.entrance, at(43.9527, -86.4694), at(43.9524, -86.4590), at(43.95195, -86.4560), at(43.9503, -86.4533), at(43.9485, -86.4526), at(43.9465, -86.4512), at(43.9440, -86.4470), at(43.94298, -86.44298), at(43.94257, -86.44193), at(43.94209, -86.44174), wharf]
    /// Close beside the wall and lying along it, which runs south by west there.
    static let wharf = at(43.94078, -86.44207)
    static let slowKnots = 7.0, outKnots = 12.0

    /// Inside the breakwaters, where boats keep their speed down.
    static func contains(_ p: Vec) -> Bool {
        let c = SeaChart.now.coordinate(p)
        if let e = Coast.now.event { return e.inside.contains(c) }
        // GUESS: boats keep to the same speed behind Marquette's breakwater.
        if Coast.now.id == .littlecreek { return c.longitude < -76.172 && c.longitude > -76.183 && c.latitude > 36.912 && c.latitude < 36.9315 }
        guard isLudington else { return c.longitude < -87.3752 && c.longitude > -87.396 && c.latitude > 46.5322 && c.latitude < 46.5456 }
        // The lower box is the north end of Pere Marquette Lake, down to the wharf.
        return c.longitude > -86.4694 && c.longitude < -86.445 && c.latitude > 43.946 && c.latitude < 43.9567 || c.longitude > -86.4525 && c.longitude < -86.435 && c.latitude > 43.937 && c.latitude <= 43.946
    }
    /// Out past the lights at the end of the breakwaters or jetties, where a crew calls itself clear.
    static func isClear(_ p: Vec) -> Bool {
        guard !contains(p) else { return false }
        let c = SeaChart.now.coordinate(p)
        switch Coast.now.id {
        case .ludington: return !(c.longitude > -86.4701 && c.longitude < -86.4690 && c.latitude > 43.9512 && c.latitude < 43.9542)
        case .marquette: return !(c.longitude > -87.3758 && c.longitude < -87.3742 && c.latitude > 46.5320 && c.latitude < 46.5345)
        case .littlecreek: return !(c.longitude > -76.1835 && c.longitude < -76.1715 && c.latitude > 36.9300 && c.latitude < 36.9335)
        default: return !Coast.now.event!.gate.contains(c)
        }
    }
    /// Home, for a boat on its way in. A case saved before build 11 ends its run at the entrance.
    static func isHome(_ p: Vec) -> Bool { contains(p) || p.distance(to: Place.harborEntrance) < 300 }
    /// How fast a boat goes here, which would do `speed` in open water. In metres a second.
    static func speed(_ speed: Double, at p: Vec, goingIn: Bool) -> Double { contains(p) ? min(speed, (goingIn ? slowKnots : outKnots) * Unit.knot) : speed }

    /// Where along the way a place is: the piece of the line it is on, or nil when it is off it.
    private static func piece(_ p: Vec) -> Int? {
        let way = way; var best = 60.0, at: Int?
        for i in 0..<(way.count - 1) {
            let a = way[i], ab = way[i + 1] - a, d = p - a, k = min(max((d.x * ab.x + d.y * ab.y) / (ab.length * ab.length), 0), 1), off = (a + ab * k).distance(to: p)
            if off < best { best = off; at = i }
        }
        return at
    }
    /// Nil when neither end is in the channel.
    static func route(from a: Vec, to b: Vec) -> [Vec]? {
        let way = way, i = piece(a), j = piece(b)
        // Between the entrance and the basin the open-water rules serve as well.
        guard max(i ?? 0, j ?? 0) > 0 else { return nil }
        var r: [Vec]
        if let i, let j { r = i == j ? [] : i < j ? Array(way[(i + 1)...j]) : way[(j + 1)...i].reversed() }
        else if let i {
            let out = Array(way[1...i].reversed()), c = SeaChart.now      // to the basin, and on
            if c.isClear(from: way[1], to: b) { r = out } else { guard let rest = Router.route(from: way[0], to: b) else { return nil }; return tidy(a, out + [way[0]] + rest) }
        } else {
            let j = j!, last = Array(way[1...j]), c = SeaChart.now
            if c.isClear(from: a, to: way[1]) { r = last } else { guard let first = Router.route(from: a, to: way[0]) else { return nil }; r = first + last }
        }
        return tidy(a, r + [b])
    }
    /// Without the points a boat is already at.
    private static func tidy(_ a: Vec, _ r: [Vec]) -> [Vec] {
        var out: [Vec] = [], last = a
        for p in r where p.distance(to: last) > 1 { out.append(p); last = p }
        return out.isEmpty ? [r.last ?? a] : out
    }
}
