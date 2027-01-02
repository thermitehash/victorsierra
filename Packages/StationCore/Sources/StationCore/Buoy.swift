import Foundation

/// A real buoy from the Light List, in its real place. They come from `<coast>-buoys.json`, which `tools/chart/make_buoys.py` writes.
/// They are there to be seen. No rule, route or score looks at them.
public struct Buoy: Decodable, Sendable, Identifiable, Equatable {
    /// The shapes and colors there are (`BuoyArt` draws them). A pillar has a tower with a light, a nun is red and pointed, a can is green and flat.
    public enum Looks: String, Decodable, Sendable, CaseIterable {
        case redPillar = "pillar-red", greenPillar = "pillar-green", yellowPillar = "pillar-yellow", stripedPillar = "pillar-safe", redOverGreenPillar = "pillar-red-green", greenOverRedPillar = "pillar-green-red"
        case nun = "nun-red", yellowNun = "nun-yellow", redOverGreenNun = "nun-red-green", can = "can-green", notice, litNotice = "notice-lit", mooring, data
    }
    public enum Sound: String, Decodable, Sendable { case bell, gong, whistle, horn }
    enum Instead: String, Decodable, Sendable { case can, nun, dark }
    /// Its number in the Light List, and its whole name there.
    public let id: String, name: String
    public let latitude: Double, longitude: Double
    let looks: Looks
    /// The number or letters painted on it.
    public let tag: String?
    let lamp: Lamp?
    public let sound: Sound?
    /// The first and the last day it is in the water, as month, day, month, day. Nil when it stays all year.
    let out: [Int]?
    /// The days something else stands in for it, and what: an unlighted can or nun, or the same buoy without its light.
    let away: [Int]?, instead: Instead?
    /// Kilometres of open water every 30 degrees from north.
    let fetch: [Double]
    /// The zoom its mark shows from, and the zoom there is room for its lettering. Nil when it has none.
    public let zoom: Double, letters: Double?
    public let side: String?

    /// What is in the water there on one day.
    public struct Seen: Sendable, Equatable { public let looks: Looks, lamp: Lamp?, sound: Sound? }
    /// Nil when it has been taken in for the winter. With no day it is as in summer.
    public func seen(month: Int, day: Int) -> Seen? {
        if let out, month > 0, !Self.isWithin(out, month, day) { return nil }
        guard let away, let instead, month > 0, Self.isWithin(away, month, day) else { return Seen(looks: looks, lamp: lamp, sound: sound) }
        switch instead { case .can: return Seen(looks: .can, lamp: nil, sound: nil); case .nun: return Seen(looks: .nun, lamp: nil, sound: nil); case .dark: return Seen(looks: looks, lamp: nil, sound: sound) }
    }
    /// Both days count. The second can lie in the next year.
    static func isWithin(_ d: [Int], _ month: Int, _ day: Int) -> Bool {
        let a = d[0] * 100 + d[1], b = d[2] * 100 + d[3], n = month * 100 + day
        return a <= b ? (a...b).contains(n) : n >= a || n <= b
    }
    /// What the chart prints beside it: R “22” over Fl R 4s BELL for one with a light, and N “22” for one without.
    /// SOURCE: NOAA Nautical Chart Manual, volume 1, 5.4.2, which gives both as its examples.
    public func lettering(_ s: Seen) -> String? {
        let mark = tag.map { "“\($0)”" }, first = s.lamp != nil ? s.looks.color : s.looks.shape ?? s.looks.color
        let one = mark.map { [first, $0].compactMap { $0 }.joined(separator: " ") }, two = [s.lamp?.short, s.sound.map { $0 == .whistle ? "WHIS" : $0.rawValue.uppercased() }].compactMap { $0 }.joined(separator: " ")
        let all = [one, two.isEmpty ? nil : two].compactMap { $0 }; return all.isEmpty ? nil : all.joined(separator: "\n")
    }

    /// How high the waves are at the buoy, in feet, when they are `feet` high in the open water off it and the air moves with `wind` knots.
    /// Water close under the land stays flatter, since the wind had no room to build waves there.
    /// SOURCE for the height a wind builds over a distance: the fetch-limited formula of the Shore Protection Manual (1984), H = 0.0016 U √(F/g).
    /// GUESS: where the open water reaches 50 km some other way, up to half the waves roll in from there: all of that half with six of the twelve directions open, less through a narrow entrance.
    public func waves(feet: Double, wind: Vec) -> Double {
        let from = Vec.zero.bearing(to: Vec(-wind.x, -wind.y)) / 30, i = Int(from) % 12, k = from - from.rounded(.down), reach = fetch[i] * (1 - k) + fetch[(i + 1) % 12] * k
        let built = 0.0016 * wind.length * Unit.knot * (reach * 1000 / 9.81).squareRoot() / Unit.foot
        let open = Double(min(6, fetch.count { $0 >= 50 })) / 6
        return min(feet, max(built, feet / 2 * open))
    }

    private struct File: Decodable { let source: String, buoys: [Buoy] }
    private static let ludington = read(.ludington), marquette = read(.marquette), littlecreek = read(.littlecreek), sanjuan = read(.sanjuan), falmouth = read(.falmouth), auckland = read(.auckland)
    private static func read(_ c: Coast.ID) -> File {
        guard let u = Bundle.module.url(forResource: "\(c.rawValue)-buoys", withExtension: "json"), let d = try? Data(contentsOf: u) else { fatalError("The buoys of \(c.rawValue) are missing from the app") }
        do { return try JSONDecoder().decode(File.self, from: d) } catch { fatalError("The buoys of \(c.rawValue) can't be read: \(error)") }
    }
    private static func file(_ c: Coast.ID) -> File { switch c { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; case .sanjuan: sanjuan; case .falmouth: falmouth; case .auckland: auckland } }
    public static func all(_ c: Coast.ID) -> [Buoy] { file(c).buoys }
    /// Where they come from, with the date of the list.
    public static func source(_ c: Coast.ID) -> String { file(c).source }
}

extension Buoy.Looks {
    /// The color a chart names. Notices, moorings and the like are white with other marks.
    var color: String? {
        switch self {
        case .redPillar, .nun: "R"; case .greenPillar, .can: "G"; case .yellowPillar, .yellowNun, .data: "Y"; case .stripedPillar: "RW"; case .redOverGreenPillar, .redOverGreenNun: "RG"; case .greenOverRedPillar: "GR"
        case .notice, .litNotice: "W Or"; case .mooring: nil
        }
    }
    /// N for a nun and C for a can. SOURCE: U.S. Chart No. 1, section Q.
    var shape: String? { switch self { case .nun, .redOverGreenNun, .yellowNun: "N"; case .can: "C"; default: nil } }
}

/// How a buoy rides the waves. Each motion is a few steady swings that fade in and out as the sea changes, so nothing jumps when it does.
public struct Bob: Sendable, Equatable {
    /// How far the water lifts it, in points on the chart; how much deeper it sits than at rest; and how far it leans, in degrees to the right.
    public let rise: Double, dip: Double, lean: Double
    public static let still = Bob(rise: 0, dip: 0, lean: 0)
    static let swings = [1.7, 2.6, 3.9, 5.9]
    /// GUESS, seconds from one wave to the next: short and steep, as on the Great Lakes. Three-foot waves come every four seconds or so.
    static func period(_ feet: Double) -> Double { 2.5 * max(feet, 0.2).squareRoot() }
    /// `wind` is the way the air moves in knots and `current` the way the water runs, in metres a second. Tuned by eye (GUESS), larger than life like the buoys themselves.
    public init(at t: Double, feet: Double, wind: Vec, current: Vec = .zero, phase: Double) {
        let long = Self.period(feet), share = Self.swings.map { exp(-pow(log(long / $0), 2) / 0.245) }, all = share.reduce(0, +)
        func swing(_ shift: Double) -> Double { zip(Self.swings, share).enumerated().reduce(0) { $0 + $1.element.1 * sin(2 * .pi * t / $1.element.0 + phase * (1 + 0.7 * Double($1.offset)) + shift) } / all }
        // Waves that come from the side of the screen tip it most. Those from above or below tip it toward the eye, which hardly shows.
        let side = wind.length < 0.1 ? 0 : wind.x / wind.length, tip = min(4.2 * pow(max(feet, 0), 0.75), 17) * (0.45 + 0.55 * abs(side)) * (side < 0 ? -1 : 1)
        rise = min(0.6 * feet, 3.6) * swing(0); dip = min(0.28 * feet, 1.5) * swing(-1.1)
        lean = tip * swing(1.4) + min(max(wind.x * 0.12, -4), 4) + min(max(current.x / Unit.knot * 3.5, -10), 10)
    }
    init(rise: Double, dip: Double, lean: Double) { self.rise = rise; self.dip = dip; self.lean = lean }
}
