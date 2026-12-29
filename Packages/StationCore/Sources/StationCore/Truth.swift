import Foundation

/// What really happened. Nothing outside this package can read it until the case is closed.
struct Truth: Codable, Equatable {
    enum Fate: String, Codable { case inWater, neverLaunched }
    var fate: Fate
    var launchSite: Int, launchTime: Double
    var separated: Double, separation: Vec
    var kayakFound: Double, kayakPosition: Vec
    var seenPoint: Vec, seenTime: Double
    var person: Drifter
    var lifeJacket: Bool, clothing: Clothing, hasRadio: Bool
    /// Times in seconds after midnight.
    var exhaustion: Double, death: Double
    var position: Vec
    var ashoreAt: Double?
    var kayak: Drifter
    /// When their cell phone dies, if they have one that works.
    var phoneUntil: Double?

    func alive(_ t: Double) -> Bool { t < death }
    /// Without a life jacket, a person slips under once exhausted, and a surface search can no longer find them.
    func onSurface(_ t: Double) -> Bool { fate == .inWater && ashoreAt == nil && (lifeJacket || t < death) }

    static let sites = [
        SeaChart.ludington.position(latitude: 44.0322, longitude: -86.5085),
        SeaChart.ludington.position(latitude: 43.9600, longitude: -86.4640),
        SeaChart.ludington.position(latitude: 43.9380, longitude: -86.4590),
    ]

    /// Work forward from the launch until a believable case appears.
    static func generate(_ r: inout SeededRandom, weather w: Weather, edition: Edition, first: Bool) -> Truth? {
        let chart = SeaChart.ludington
        for attempt in 0..<4000 {
            let site = r.pick([0, 0, 1, 1, 2]), launch = first ? 11.4 * 3600 : r.uniform(8, 15) * 3600
            let neverLaunched = !first && edition != .kayak && r.chance(0.08)
            let shoreHeading = r.pick([335.0, 180, 200, 270, 300, 240]), speed = r.uniform(2.2, 3.2) * Unit.knot
            let paddled = r.uniform(0.4, 1.4) * 3600, sep = launch + paddled
            // Nobody paddles out in a gale, and the first call comes while the boat can still go.
            guard w.windKnots(launch) < 17, w.windKnots(sep) < 20, w.windKnots(sep + 2 * 3600) < 24, w.seasFeet(sep + 2 * 3600) < 4.8 else { continue }
            var start = sites[site]
            for _ in 0..<20 where !chart.isWater(start) { start.x -= 100 }     // step off the beach
            let turn = r.uniform(-30, 30)
            let mid = start + Vec.polar(shoreHeading, speed * paddled / 2), sepAt = mid + Vec.polar(shoreHeading + turn, speed * paddled / 2)
            guard chart.startsCases(sepAt), chart.depth(sepAt) > 3, chart.isClear(from: start, to: mid, minDepth: 0.1), chart.isClear(from: mid, to: sepAt, minDepth: 0.1) else { continue }
            let current = Vec(r.gaussian(0, Tuning.currentResidual), r.gaussian(0, Tuning.currentResidual)) * (first ? 0.6 : 1)
            let kayak = Drifter(.emptyKayak, current: current, &r)
            let delay = first ? r.uniform(65, 85) * 60 : r.uniform(40, 270) * 60, found = sep + delay
            var ok = true
            for k in 1...20 { let p = sepAt + kayak.displacement(w, sep, sep + delay * Double(k) / 20); if chart.depth(p) < 4 || !chart.startsCases(p) { ok = false } }
            let k = sepAt + kayak.displacement(w, sep, found)
            guard ok, k.x > 4000, k.y > 3000, k.y < SeaChart.caseHeight - 3000, k.distance(to: Place.harborEntrance) > (first ? 5000 : 2500), k.distance(to: Place.harborEntrance) < 24000 else { continue }
            let clothing: Clothing = first ? .wetsuit : (r.chance(w.waterC < 15 ? 0.55 : 0.12) ? .wetsuit : .street)
            let jacket = first || r.chance(0.65)
            let person = Drifter(jacket ? .personInJacket : .person, current: current, &r)
            // How long until they reach shore, if they do.
            var p = sepAt, reach: Double? = nil, t = sep
            while t < sep + 14 * 3600 { let n = p + person.displacement(w, t, t + 300); if !chart.isWater(n) { reach = t; break }; p = n; t += 300 }
            if edition == .kayak || first, let s = reach, s < found + 9 * 3600 { continue }
            if first, abs(p.x - sepAt.x) > 14000 { continue }
            let h = Survival.hours(waterC: w.waterC, clothing), u = first ? 0.75 : r.unit()
            let ex = sep + Survival.sample(h.exhaustion, u) * 3600
            // A life jacket keeps an exhausted person's face up; without one, exhaustion ends it.
            let death = jacket ? sep + Survival.sample(h.survival, u) * 3600 : ex
            if attempt < 3000, death < found + 1800 { continue }      // no case is hopeless before the first call
            // What they can call with. The first case stays quiet, so it teaches the search itself.
            let device = edition == .phone && !first ? r.unit() : 1, lasts = device < 1 ? r.uniform(30, 200) * 60 : 0
            return Truth(fate: neverLaunched ? .neverLaunched : .inWater, launchSite: site, launchTime: (launch / 60).rounded() * 60,
                         separated: sep, separation: sepAt, kayakFound: found, kayakPosition: k,
                         seenPoint: start + (mid - start) * 0.9, seenTime: launch + paddled * 0.45,
                         person: person, lifeJacket: jacket, clothing: clothing, hasRadio: edition == .radio && !first && r.chance(0.55) || device < Tuning.carriesRadio,
                         exhaustion: ex, death: death, position: sepAt + person.displacement(w, sep, found), ashoreAt: nil, kayak: kayak,
                         phoneUntil: device >= Tuning.carriesRadio && device < Tuning.carriesRadio + Tuning.phoneWorks ? found + lasts : nil)
        }
        return nil      // this wind blows everything ashore; the caller draws new weather
    }
}

/// Which build's rules a case uses. A saved case keeps its own.
public enum Edition: String, Codable, Sendable { case kayak, radio, phone }
