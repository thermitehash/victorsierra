import Foundation

// The places of `EventCoast` bring their own lanes and names, see `EventCoast.Seaway`.
//
// What passes Marquette and Little Creek on an ordinary day. Through build 19 only Ludington had any.
//
// MARQUETTE. SOURCE: Coast Pilot 6, chapter 13: iron ore is shipped from the dock at Presque Isle Harbor, and coal comes in there and to the
// lower harbor, which is also a base for commercial fishermen. Ships come and go by way of the St. Marys River, to the east.
// LITTLE CREEK. SOURCE: Coast Pilot 3, chapter 9: Thimble Shoal Channel is the deep approach to Hampton Roads, 56 feet, with a 32-foot
// auxiliary channel on each side, and a vessel drawing less than 25 feet may not use the main channel except to cross it. So tugs keep to the side.
// Chesapeake Channel leads through the bridge-tunnel and up the bay. SOURCE: 50 CFR 224.105: 10 knots or less off the bay entrance from
// November 1 to April 30, for vessels of 65 feet or more, to protect right whales.
// The turning points were laid along the deep water of the NOAA depth grid, not taken from a chart. GUESSES: how many pass and when,
// speeds, and everything about the small boats. All names are invented.

extension Traffic {
    private static func line(_ p: [(Double, Double)]) -> [Vec] { p.map { SeaChart.now.position(latitude: $0.0, longitude: $0.1) } }
    private static var ore: [Vec] { line([(46.735, -86.545), (46.585, -87.34), (46.5755, -87.3735)]) }
    private static var thimble: [Vec] { line([(36.80, -75.46), (36.8727, -75.5766), (36.8727, -75.8578), (36.9546, -75.9635), (36.9564, -76.0614), (37.0059, -76.238), (37.0041, -76.2942), (36.9900, -76.3200), (36.9700, -76.3350), (36.9580, -76.3370), (36.9250, -76.3385)]) }
    private static var chesapeake: [Vec] { line([(36.8997, -75.46), (36.8997, -75.58), (36.8799, -75.6047), (36.8763, -75.878), (37.0392, -76.0738), (37.0617, -76.0783), (37.1103, -76.1131), (37.1382, -76.1446), (37.1751, -76.1525), (37.3551, -76.1131), (37.4271, -76.112), (37.4451, -76.0996)]) }
    private static var beside: [Vec] { line([(36.7998, -75.9005), (36.8493, -75.9005), (36.8952, -75.9579), (36.9168, -75.9579), (36.9501, -75.9995), (36.9501, -76.0828), (36.9717, -76.1097), (36.9717, -76.1705), (37.0032, -76.2368), (37.0032, -76.2953), (36.9900, -76.3200), (36.9700, -76.3350), (36.9580, -76.3370), (36.9250, -76.3385)]) }

    static func elsewhere(seed: UInt64, weather w: Weather, opened: Double) -> [Vessel] {
        // Dice of its own, so a case is the same whatever passes.
        var r = SeededRandom(seed: seed ^ 0x5452_4146_4649_4322), list: [Vessel] = []
        let c = SeaChart.now, bay = Coast.now.id == .littlecreek, month = w.month, harbor = Coast.now.entrance
        let own = Coast.now.event?.seaway, ships = own != nil ? own!.ships : bay ? ["ATLANTIC HARRIER", "CAPE TALISMAN", "OCEAN SABRE", "NORDVIND STAR", "PACIFIC JUNIPER", "MERIDIAN TRADER", "GULF ORIOLE", "CORAL MONARCH"] : ["HURON RANGER", "SUPERIOR CREST", "NORTHERN GRAIN", "IRON MERIDIAN", "KEWEENAW STAR"]
        func add(_ k: Passing.Kind, _ n: String, _ p: [Vec], _ t: Double, _ v: Double, _ f: (a: Vec, b: Vec, until: Double)? = nil) { if list.count < heron { list.append(Vessel(id: list.count, kind: k, name: n, path: p, start: t, knots: v, fish: f)) } }
        let slow = bay && (month >= 11 || month <= 4), iced = !bay && own == nil && [1, 2, 3].contains(month)
        var named = 0
        for (n, path) in (own != nil ? own!.lanes.flatMap { [$0.way, $0.way.reversed()] } : bay ? [thimble, thimble.reversed(), chesapeake, chesapeake.reversed()] : [ore, ore.reversed()]).enumerated() {
            let whole = zip(path, path.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }, knots = own?.lanes[n / 2].knots ?? (slow ? 10.0 : 12.0), gap = own?.lanes[n / 2].gap ?? (bay ? 4.0...11.0 : 14.0...40.0)
            var t = opened - r.uniform(0.1, 0.9) * whole / (knots * Unit.knot) + (bay ? r.uniform(-1, 2) : r.uniform(-1, 8)) * 3600
            while t < opened + 34 * 3600 {
                // Inbound and outbound keep to their own side.
                if !iced || r.chance(0.2) { let side = path[0].bearing(to: path[path.count - 1]) + 90; add(.freighter, ships[named % ships.count], path.map { $0 + Vec.polar(side, 90) }, t, knots); named += 1 }
                t += r.uniform(gap.lowerBound, gap.upperBound) * 3600
            }
        }
        if bay { for (i, n) in ["TUG MARGARET VANCE", "TUG COLLIN REED"].enumerated() where r.chance(0.7) { add(.barge, n, i == 0 ? beside : beside.reversed(), opened + r.uniform(-4, 12) * 3600, 7) } }
        func calm(_ t: Double) -> Bool { w.seasFeet(t) < 3.6 && w.windKnots(t) < 21 }
        func out(_ a: Double, _ b: Double) -> Double? { guard calm(a), a < b else { return nil }; return stride(from: a, to: b, by: 600).first { !calm($0) }.map { $0 - 2700 } ?? b }
        func open(_ a: Vec, _ b: Vec) -> Bool { c.contains(b) && c.isClear(from: a, to: b, minDepth: 4) && Coast.now.trestle(from: a, to: b) == nil }
        /// A place within reach by a straight run over deep enough water.
        func spot(_ from: Vec, _ near: Double, _ far: Double) -> Vec? { for _ in 0..<30 { let q = from + Vec.polar(r.uniform(0, 360), r.uniform(near, far)); if open(from, q) { return q } }; return nil }
        // A little outside the entrance, where the water is deep enough.
        let gate = [0.0, 400, 800, 1200, 1800].map { harbor + Coast.now.out * $0 }.first { c.depth($0) > 4 } ?? harbor
        let summer = own?.months.contains(month) ?? (bay ? (4...11).contains(month) : (6...9).contains(month)), warm = summer
        let charters = own != nil ? own!.charters : bay ? ["BAY RUNNER", "LINE DANCER", "DRUM MAJOR"] : ["BIG BAY BELLE", "LAKER TAKER"], yachts = own != nil ? own!.yachts : bay ? ["SALT MARSH", "WINDWARD LADY", "HALF HITCH"] : ["SLOW WALTZ", "NORTH STAR"]
        for day in 0...1 {
            let midnight = Double(day) * 86400
            for n in charters where summer && r.chance(0.7) {
                let start = midnight + r.uniform(5.5, 9) * 3600
                guard let a = spot(gate, 2500, 9000), let b = spot(a, 1500, 3000), let until = out(start, midnight + r.uniform(12, 18) * 3600), until > start + 1800 else { continue }
                add(.charter, n, [gate, a], start, 16, (a, b, until))
            }
            for n in yachts where warm && r.chance(0.7) {
                let start = midnight + r.uniform(8, 14) * 3600; var way = [gate]
                for _ in 0..<3 { if let q = spot(way.last!, 3000, 9000) { way.append(q) } }
                guard way.count > 1, out(start, midnight + 20 * 3600) != nil else { continue }
                add(.sail, n, way + way.dropLast().reversed(), start, r.uniform(4.6, 6.2))
            }
        }
        return distinct(list)
    }
}
