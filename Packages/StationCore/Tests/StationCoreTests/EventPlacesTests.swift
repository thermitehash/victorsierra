import XCTest
@testable import StationCore

/// The places that only weekly events use, each with a chart, a rescue service and words of its own.
final class EventPlacesTests: XCTestCase {
    override func tearDown() { Coast.goHome() }
    private var stops: [WeeklyEvent.Stop] { WeeklyEvent.stops.filter { EventCoast.of($0.coast) != nil } }
    /// Names and words that belong to the lake, and the ones the app never says anywhere.
    private let elsewhere = ["Ludington", "Pentwater", "Manistee", "Stearns", "Big Sable", "Lake Michigan", "Mason", "Oceana", "Harbor One", "Wolverine", "Marquette", "Traverse", "Muskegon", "29500", "ive zero zero", "County", "heriff", "eput", "reakwater", " lake", "Lake ", "Kestrel", "Coast Guard", "coastguard", "Coastguard", "USCG"]

    /// And what is never said outside the United States.
    private func elsewhere(_ c: Coast.ID) -> [String] { elsewhere + (c == .sanjuan ? [] : ["911", "Sector", "yards", "harbor", "notice to mariners", "flashlight"]) + (c == .auckland ? [" north, ", " west. "] : []) }

    func testEachPlaceIsWhereItShouldBe() {
        for s in stops {
            let c = Coast.byID(s.coast), e = EventCoast.of(s.coast)!, chart = c.chart; Coast.now = c
            for p in e.way.dropLast() + c.waypoints { XCTAssertGreaterThan(chart.depth(p), 1.5, "\(s.name) \(chart.coordinate(p))") }
            for p in c.landings { XCTAssertTrue(chart.isWater(p), "\(s.name) \(chart.coordinate(p))"); XCTAssertNotNil(Router.route(from: c.entrance, to: p), "\(s.name) \(chart.coordinate(p))") }
            for t in c.towers + [c.hill] { XCTAssertFalse(chart.isWater(t), "\(s.name) \(chart.coordinate(t))") }
            for l in Landing.allCases { XCTAssertLessThan(Roads.ambulance[l.rawValue].last!.distance(to: l.position), 1700, "\(s.name) \(l.name)") }
            XCTAssertEqual(Script.list("airport").count, Airfield.here.count); XCTAssertEqual(Script.list("landing").count, c.landings.count); XCTAssertEqual(Script.list("hospital").count, 1)
            for f in Airfield.here { XCTAssertTrue(Script.list("airport").contains(f.spoken), "\(f)"); XCTAssertGreaterThan(f.ambulanceMinutes, 3); XCTAssertLessThan(f.position.distance(to: Place.dock) / Unit.nm, 75); XCTAssertFalse(Roads.airfield(f).isEmpty) }
            XCTAssertEqual(c.climate.count, 12); XCTAssertEqual(c.fetch.count, 12); XCTAssertEqual(e.airC.count, 12); XCTAssertFalse(c.waters.isEmpty)
            for l in e.seaway.lanes { for p in l.way where chart.contains(p) { XCTAssertGreaterThan(chart.depth(p), 6, "\(s.name) ships at \(chart.coordinate(p))") } }
            XCTAssertNotNil(StationSheet.at(s.coast).asset(.boat1)); XCTAssertEqual(CaseSheet.all.filter { $0.station == s.coast && $0.kind == s.kind }.count, 1)
        }
    }
    /// In every line that can be heard there, and on the sheet of what the station has.
    func testNothingSaidThereNamesAnotherPlace() {
        for s in stops {
            for l in Script.all where Script.isHeard(l, on: s.coast) && !(l.id.contains("@") && !l.id.hasSuffix("@\(s.kind.rawValue)")) {
                let t = Script.local(l.template, s.coast); for w in elsewhere(s.coast) where t.contains(w) { strays.insert("\(s.name) | \(l.id) | \(w)") }
            }
            for n in Script.lists.keys where n != "airport" { XCTAssertGreaterThanOrEqual(Script.list(n, s.coast).count, Script.list(n, .ludington).count, "\(s.name) \(n)") }
            XCTAssertNil("\(StationSheet.at(s.coast).assets.map { $0.name + $0.what + $0.home })".range(of: "coast ?guard|uscg|rnli", options: [.regularExpression, .caseInsensitive]))
        }
        XCTAssertEqual(strays.sorted(), [])
    }
    private var strays = Set<String>()

    /// Sixty turns of each place, played by following the station's advice.
    func testTheCasesPlayOut() {
        for s in stops {
            var ends: [String: Int] = [:], scores: [Int] = [], unheard = Set<String>(), wrong = Set<String>(), hours: [Double] = []
            let lock = NSLock(), n = 60; _ = lock
            for i in 0..<n {
                let e = WeeklyEvent.sample(s.coast, s.kind, i)!, g = e.game(), t = g.state.truth; XCTAssertEqual(g.state.coast, s.coast); XCTAssertEqual(g.state.kind ?? .kayak, s.kind)
                XCTAssertTrue(SeaChart.now.isWater(t.position), "\(s.name) \(i)"); XCTAssertNotNil(Router.route(from: Coast.now.entrance, to: s.kind == .breakwater ? Coast.now.entrance : t.position), "\(s.name) \(i)"); XCTAssertNotNil(g.scene)
                XCTAssertFalse(g.orders.contains(.harborOne)); XCTAssertNil(g.ferry)
                if s.kind == .disabled { XCTAssertGreaterThan(g.state.story!.stormAt, g.clock + 3600) }
                for p in g.passing { for w in elsewhere(s.coast) where p.name.uppercased().contains(w.uppercased()) { wrong.insert(p.name) } }
                let opened = g.clock, r = AutoPlay.run(g, aircraft: true); XCTAssertTrue(g.isClosed, "\(s.name) \(i)"); hours.append((g.clock - opened) / 3600)
                ends[r.outcome.rawValue, default: 0] += 1; scores.append(r.score)
                for m in g.state.messages {
                    for w in elsewhere(s.coast) where m.text.contains(w) { wrong.insert("\(w) | \(m.line) | \(m.text)") }
                    if let l = Script.all.first(where: { $0.id == m.line }), !l.speaker.isSilent, !Script.isHeard(l, on: s.coast) { unheard.insert(m.line) }
                }
                for item in g.review()?.items ?? [] { for w in elsewhere(s.coast) where "\(item)".contains(w) { wrong.insert("\(w) | \(item)") } }
                let again = Game(state: g.state); XCTAssertEqual(again.state.messages, g.state.messages)
            }
            XCTAssertEqual(unheard, [], "\(s.name): lines nobody would record for it"); XCTAssertEqual(wrong, [], s.name)
            print("ENDS", s.name, ends, "score", scores.reduce(0, +) / n, "hours", hours.min()!, hours.max()!)
            XCTAssertGreaterThan(ends.count, 1, "not every case ends alike"); XCTAssertGreaterThan(scores.reduce(0, +) / n, 60, s.name)
        }
    }
    /// The same numbers as a real day there: believable wind, and the local clock.
    func testTheDaysAreWhole() {
        for s in stops {
            let all = WeeklyEvent.days[s.coast]?[s.kind.rawValue] ?? []; XCTAssertGreaterThan(all.count, 40, s.name)
            for d in all { XCTAssertEqual(d.speed.count, 49); XCTAssertEqual(d.angle.count, 49); XCTAssertTrue(d.speed.allSatisfy { (0...300).contains($0) }); XCTAssertTrue(d.angle.allSatisfy { (0...360).contains($0) }); XCTAssertTrue((1...10).contains(d.sight)) }
        }
    }
}
