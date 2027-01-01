import XCTest
@testable import StationCore

/// The real buoys: what the list says, when they are out, what the chart prints, and how they ride the waves.
final class BuoyTests: XCTestCase {
    private func buoy(_ c: Coast.ID, _ id: String) -> Buoy { Buoy.all(c).first { $0.id == id }! }

    func testEveryBuoyIsCompleteAndOnItsChart() {
        for c in [Coast.ID.ludington, .marquette, .littlecreek] {
            let all = Buoy.all(c), chart = Coast.byID(c).chart; XCTAssertEqual(Set(all.map(\.id)).count, all.count); XCTAssertTrue(Buoy.source(c).contains("Light List"))
            for b in all {
                XCTAssertEqual(b.fetch.count, 12, b.id); XCTAssertGreaterThan(b.zoom, 0.3, b.id); XCTAssertGreaterThanOrEqual(b.letters ?? 99, b.zoom, b.id); XCTAssertEqual(b.away == nil, b.instead == nil, b.id)
                for d in [b.out, b.away] { if let d { XCTAssertEqual(d.count, 4, b.id); XCTAssertTrue((1...12).contains(d[0]) && (1...12).contains(d[2]) && (1...31).contains(d[1]) && (1...31).contains(d[3]), b.id) } }
                for w in ["Coast Guard", "USCG"] { XCTAssertFalse((b.name + (b.tag ?? "")).contains(w), b.id) }
                if let l = b.lamp, let p = l.period, let lit = l.lit { var end = -1.0; for s in lit { XCTAssertGreaterThan(s[0], end, b.id); end = s[0] + s[1] }; XCTAssertLessThan(end, p, b.id) } else { XCTAssertNil(b.lamp, b.id) }
                if c != .ludington { XCTAssertTrue(chart.contains(chart.position(latitude: b.latitude, longitude: b.longitude)), b.id); XCTAssertLessThan(b.zoom, 5, b.id) }
            }
        }
        XCTAssertEqual([Coast.ID.ludington, .marquette, .littlecreek].map { Buoy.all($0).count }, [291, 20, 286])
    }
    func testTheyGoInForTheWinter() {
        let lake = buoy(.ludington, "18565")        // Pere Marquette Lake Lighted Buoy 1: May 14 to October 14
        XCTAssertEqual([(5, 13), (5, 14), (7, 1), (10, 14), (10, 15), (1, 20)].map { lake.seen(month: $0.0, day: $0.1) != nil }, [false, true, true, true, false, false]); XCTAssertNotNil(lake.seen(month: 0, day: 0))
        let bell = buoy(.marquette, "14585")        // Trout Point: a nun from October 14 to May 7
        XCTAssertEqual(bell.seen(month: 8, day: 1).flatMap(bell.lettering), "R “2”\nFl R 4s BELL"); XCTAssertEqual(bell.seen(month: 12, day: 31)?.looks, .nun); XCTAssertEqual(bell.seen(month: 2, day: 1).flatMap(bell.lettering), "N “2”")
    }
    func testTheChartPrintsThemLikeARealOne() {
        func says(_ c: Coast.ID, _ id: String) -> String? { let b = buoy(c, id); return b.seen(month: 7, day: 1).flatMap(b.lettering) }
        XCTAssertEqual(says(.littlecreek, "10470"), "R “2”\nFl R 2.5s"); XCTAssertEqual(says(.littlecreek, "10468"), "G “1LC”\nQ G"); XCTAssertEqual(says(.littlecreek, "405"), "RW “CH”\nMo(A)")
        XCTAssertEqual(says(.ludington, "18570"), "C “3”"); XCTAssertEqual(says(.ludington, "18648"), "Fl Y 4s"); XCTAssertNil(says(.ludington, "18617"))
    }
    func testEachIsDrawnInItsOwnColorsWithItsOwnLantern() {
        for b in [Coast.ID.ludington, .marquette, .littlecreek].flatMap(Buoy.all) { for month in [1, 7] { guard let s = b.seen(month: month, day: 20) else { continue }
            let day = BuoyArt(b, s, night: false), dark = BuoyArt(b, s, night: true); XCTAssertEqual(day.parts.count, dark.parts.count, b.id)
            for p in day.parts { XCTAssertGreaterThan(p.points.count, 1, b.id); XCTAssertFalse(p.colors.isEmpty, b.id); XCTAssertTrue(p.points.allSatisfy { abs($0.x) < 9 && $0.y > -17 && $0.y < 10 }, b.id) }
            if s.lamp != nil { XCTAssertGreaterThan(day.lantern, 4, b.id) }
        } }
        func main(_ id: String) -> BuoyArt.RGB { BuoyArt(buoy(.littlecreek, id), buoy(.littlecreek, id).seen(month: 7, day: 1)!, night: false).parts[0].colors[4] }
        XCTAssertGreaterThan(main("10470").r, main("10470").g * 2); XCTAssertGreaterThan(main("10468").g, main("10468").r * 2)
    }
    /// What stands between the quotes on the chart is what is painted on the steel, for every buoy, in summer and in winter.
    func testThePaintedNumberIsTheOneOnTheChart() throws {
        func printed(_ b: Buoy, _ s: Buoy.Seen) -> String? { b.lettering(s).flatMap { $0.contains("“") ? $0.components(separatedBy: "“")[1].components(separatedBy: "”")[0] : nil } }
        var painted = 0
        for c in [Coast.ID.ludington, .marquette, .littlecreek] { for b in Buoy.all(c) { for month in [1, 7] { guard let s = b.seen(month: month, day: 20) else { continue }
            let p = BuoyArt(b, s, night: false).plate; XCTAssertEqual(p?.text, printed(b, s), "\(c) \(b.id) \(b.name)"); XCTAssertEqual(p?.text, b.tag, b.id); if p != nil { painted += 1 }
        } } }
        XCTAssertGreaterThan(painted, 570)
        // A new number in the list changes both.
        for n in ["7", "12A"] {
            let b = try JSONDecoder().decode(Buoy.self, from: Data(#"{"id":"1","name":"Test Buoy","latitude":44,"longitude":-86,"looks":"can-green","tag":"\#(n)","fetch":[1,1,1,1,1,1,1,1,1,1,1,1],"zoom":1,"letters":1}"#.utf8)), s = b.seen(month: 7, day: 1)!
            XCTAssertEqual(b.lettering(s), "C “\(n)”"); XCTAssertEqual(BuoyArt(b, s, night: false).plate?.text, n)
        }
    }
    func testShelteredWaterIsFlatter() {
        let sea = buoy(.littlecreek, "405"), harbor = buoy(.littlecreek, "10524"), west = Vec(20, 0), east = Vec(-20, 0)
        XCTAssertEqual(sea.waves(feet: 4, wind: east), 4, accuracy: 0.01); XCTAssertLessThan(harbor.waves(feet: 4, wind: east), 0.6); XCTAssertGreaterThan(sea.waves(feet: 4, wind: west), 1.9)
        XCTAssertLessThan(buoy(.ludington, "18565").waves(feet: 8, wind: Vec(30, 0)), 1)
    }
    func testBiggerWavesMoveThemMoreAndNothingJumps() {
        func range(_ feet: Double) -> (rise: Double, lean: Double) {
            let all = (0..<2000).map { Bob(at: Double($0) * 0.05, feet: feet, wind: Vec(15, 0), phase: 2) }; return (all.map(\.rise).max()! - all.map(\.rise).min()!, all.map(\.lean).max()! - all.map(\.lean).min()!)
        }
        let calm = range(0.3), some = range(2), rough = range(6); XCTAssertLessThan(calm.rise, 0.5); XCTAssertLessThan(calm.rise, some.rise); XCTAssertLessThan(some.rise, rough.rise); XCTAssertLessThan(calm.lean, some.lean); XCTAssertLessThan(some.lean, rough.lean); XCTAssertLessThan(rough.lean, 36)
        // Hours into a case, a little more sea still moves it only a little.
        for f in stride(from: 0.3, to: 8, by: 0.1) { let a = Bob(at: 9000, feet: f, wind: Vec(15, 5), phase: 1), b = Bob(at: 9000, feet: f + 0.02, wind: Vec(15, 5), phase: 1); XCTAssertEqual(a.rise, b.rise, accuracy: 0.1); XCTAssertEqual(a.lean, b.lean, accuracy: 0.6) }
    }
}
