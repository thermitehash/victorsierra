import Foundation

/// How well a radio call gets through: distance, antenna height, power and dead spots.
enum RadioPath {
    /// 0 is nothing, 1 is perfectly clear.
    /// SOURCE: line of sight in nautical miles is about 1.23 times the root of each antenna height in feet. The fade past half range is a GUESS.
    static func quality(from p: Vec, to tower: Vec = Place.southTower, height: Double, watts: Double, seed: UInt64) -> Double {
        let towerFeet = 250.0
        let sight = 1.23 * (towerFeet.squareRoot() + (height / Unit.foot).squareRoot()) * Unit.nm
        let reach = sight * (watts >= 20 ? 1.15 : 0.5)
        let d = p.distance(to: tower) / reach
        let base = d < 0.35 ? 1 : max(0, 1 - (d - 0.35) / 0.75)
        return min(max(base - 0.75 * deadSpot(p, seed) * min(1, d / 0.12), 0), 1)
    }
    /// A fixed, seeded patchwork of poor reception. 0 is fine, 1 is dead.
    static func deadSpot(_ p: Vec, _ seed: UInt64) -> Double {
        func corner(_ i: Int, _ j: Int) -> Double {
            var r = SeededRandom(seed: seed &+ UInt64(bitPattern: Int64(i &* 73_856_093 ^ j &* 19_349_663))); return r.unit()
        }
        let s = 2600.0, x = p.x / s, y = p.y / s, i = Int(x.rounded(.down)), j = Int(y.rounded(.down))
        func ease(_ v: Double) -> Double { v * v * (3 - 2 * v) }
        let u = ease(x - Double(i)), v = ease(y - Double(j))
        let n = (corner(i, j) * (1 - u) + corner(i + 1, j) * u) * (1 - v) + (corner(i, j + 1) * (1 - u) + corner(i + 1, j + 1) * u) * v
        return min(max((n - 0.56) / 0.25, 0), 1)
    }
    /// Cell service at the surface of the lake, from the nearer of two masts. GUESS.
    static func cell(from p: Vec, seed: UInt64) -> Double {
        let d = min(p.distance(to: Place.southTower), p.distance(to: Place.northTower)) / Tuning.cellReach
        return min(max((d < 0.3 ? 1 : 1 - (d - 0.3) / 0.7) - 0.4 * deadSpot(p, seed &+ 91), 0), 1)
    }
    static func quality(_ s: GameState, _ speaker: Speaker) -> Double {
        switch speaker {
        case .station, .county, .console, .instructor, .family, .witness0, .witness1, .iceCaller, .harborOffice, .passenger, .parent, .bridgePolice: 1
        case .boater: max(cell(from: s.truth.position, seed: s.seed), 0.66)
        case .pilot, .cruiseShip, .coalShip, .cutter: 0.9
        case .sportFisher: 0.75
        // The radio is getting wet, but it is still readable.
        case .sinking, .burning: 0.7
        // One weak call, and both answers to where it came from sound the same.
        case .unknown: 0.75
        case .skipper: max(quality(from: s.truth.position, height: 3, watts: 25, seed: s.seed), 0.66)
        case .iceTeam, .harbormaster: 0.95
        case .helo, .ferry: 0.9
        case .towboat, .tug, .charter, .lady: 0.85
        case .freighter, .windrose, .tugMaster, .goodBoat, .mate: 0.85
        case .caller: cell(from: s.truth.position, seed: s.seed)
        case .sector: 0.95
        // Muskegon is out of reach of the station's own mast. Rescue 21 carries its calls.
        case .aircraft2, .searchPlane: 0.9
        case .manisteeBoat, .muskegonBoat, .boat2: max(s.neighbors?.first { $0.home.speaker == speaker }.map { quality(from: $0.position, height: 5, watts: 25, seed: s.seed) } ?? 0, 0.66)
        case .rescue29: quality(from: s.boat.position, height: 4, watts: 25, seed: s.seed)
        case .patrol: quality(from: s.patrol?.position ?? Place.harborEntrance, height: 3, watts: 25, seed: s.seed)
        case .harborOne: quality(from: s.harborOne?.position ?? Place.harborEntrance, height: 3, watts: 25, seed: s.seed)
        case .fishingBoat: quality(from: s.truth.kayakPosition, height: 5, watts: 25, seed: s.seed)
        case .sailboat: max(quality(from: s.sailer?.position ?? s.truth.seenPoint, height: 14, watts: 25, seed: s.seed), 0.6)        // she calls again until she is heard
        case .paddler: quality(from: s.truth.position, height: 0.5, watts: 5, seed: s.seed)
        }
    }
}
