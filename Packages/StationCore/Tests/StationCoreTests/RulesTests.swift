import XCTest
@testable import StationCore

final class RulesTests: XCTestCase {
    let chart = SeaChart.ludington

    func testTheChartReachesWisconsin() {
        XCTAssertTrue(chart.isWater(chart.position(latitude: 44.0, longitude: -87.2)), "middle of the lake")
        XCTAssertFalse(chart.isWater(chart.position(latitude: 44.09, longitude: -87.70)), "Manitowoc")
        XCTAssertFalse(chart.isWater(chart.position(latitude: 44.24, longitude: -86.29)), "Manistee")
        XCTAssertTrue(chart.contains(chart.position(latitude: 43.5, longitude: -87.6))); XCTAssertTrue(chart.contains(chart.position(latitude: 44.5, longitude: -86.2)))
        XCTAssertFalse(chart.contains(chart.position(latitude: 44.6, longitude: -86.2)))
        for y in stride(from: 0.0, to: 41000, by: 1000) { XCTAssertGreaterThan(chart.shoreX(y), 25000); XCTAssertLessThan(chart.shoreX(y), 45000) }
    }
    func testChartKnowsLandFromWater() {
        XCTAssertFalse(chart.isWater(chart.position(latitude: 43.9553, longitude: -86.4326)), "downtown Ludington")
        XCTAssertTrue(chart.isWater(Place.harborEntrance))
        XCTAssertGreaterThan(chart.depth(chart.position(latitude: 44.0, longitude: -86.8)), 100, "deep water offshore")
        XCTAssertFalse(chart.isClear(from: Place.harborEntrance, to: chart.position(latitude: 44.12, longitude: -86.47)), "Big Sable Point is in the way")
        XCTAssertNotNil(Router.route(from: Place.harborEntrance, to: chart.position(latitude: 44.12, longitude: -86.50)))
        XCTAssertTrue(chart.isWater(Router.route(from: Place.harborEntrance, to: chart.position(latitude: 44.12, longitude: -86.50))!.first!))
    }
    func testPositionsRoundTrip() {
        let c = chart.coordinate(chart.position(latitude: 44.01, longitude: -86.6))
        XCTAssertEqual(c.latitude, 44.01, accuracy: 1e-9); XCTAssertEqual(c.longitude, -86.6, accuracy: 1e-9)
        XCTAssertEqual(Clock.coordinate(chart.position(latitude: 43 + 58.25 / 60, longitude: -(86 + 31.4 / 60))).1, "86 31.4")
        XCTAssertEqual(Vec(0, 0).bearing(to: Vec(1, 0)), 90, accuracy: 1e-9)
    }
    private func steady(_ knots: Double, from: Double, water: Double = 18, visibility: Double = 10) -> Weather {
        Weather(month: 7, day: 10, speedKnots: Array(repeating: knots, count: 49), fromDegrees: Array(repeating: from, count: 49), waterC: water, visibilityNM: visibility)
    }
    func testKayakOutrunsPerson() {
        var r = SeededRandom(seed: 1); let w = steady(15, from: 270)
        var k = Drifter(.emptyKayak, current: .zero, &r), p = Drifter(.person, current: .zero, &r)
        k.downError = 0; k.crossError = 0; p.downError = 0; p.crossError = 0
        let a = k.displacement(w, 36000, 39600, from: .zero), b = p.displacement(w, 36000, 39600, from: .zero)
        XCTAssertGreaterThan(a.x, b.x * 1.5)
        // One hour of 15 knots: 2.9% leeway plus 0.06 m/s, plus the eastward part of a 1.23% current.
        let air = 15 * Unit.knot * 3600
        XCTAssertEqual(a.x, air * (0.029 + 0.0123 * cos(16 * .pi / 180)) + 0.06 * 3600, accuracy: air * 0.001)
    }
    func testCurrentRunsRightOfTheWind() {
        let c = Drifter.windCurrent(Vec(0, 10))       // wind blowing north
        XCTAssertEqual(Vec.zero.bearing(to: c), 16, accuracy: 0.01); XCTAssertEqual(c.length, 0.123, accuracy: 1e-6)
    }
    func testWavesGrowWithWindAndOpenWater() {
        let t = 12 * 3600.0
        XCTAssertLessThan(steady(8, from: 270).seasFeet(t), steady(18, from: 270).seasFeet(t))
        XCTAssertLessThan(steady(18, from: 90).seasFeet(t), steady(18, from: 200).seasFeet(t), "an offshore wind has little room to build waves")
        XCTAssertTrue((3.0...7.5).contains(steady(20, from: 210).seasFeet(t)), "\(steady(20, from: 210).seasFeet(t)) ft")
    }
    func testDaylightForLudington() {
        // July 10 at Ludington: sunrise about 0607, sunset about 2128, Eastern Daylight Time.
        let d = steady(5, from: 0).daylight
        XCTAssertEqual(d.lowerBound / 60, 6 * 60 + 7, accuracy: 6); XCTAssertEqual(d.upperBound / 60, 21 * 60 + 28, accuracy: 6)
    }
    func testSurvivalFollowsTheTable() {
        let cold = Survival.hours(waterC: 7.2, .street), warm = Survival.hours(waterC: 18.3, .street)
        XCTAssertEqual(cold.survival.upperBound, 3, accuracy: 0.01); XCTAssertEqual(warm.survival.upperBound, 40, accuracy: 0.01)
        XCTAssertGreaterThan(Survival.hours(waterC: 7.2, .wetsuit).survival.lowerBound, cold.survival.lowerBound)
        XCTAssertLessThan(Survival.hours(waterC: 12, .street).survival.upperBound, Survival.hours(waterC: 14, .street).survival.upperBound)
    }
    func testSpottingCurveAddsUpToTheSweepWidth() {
        // Drive past at many ranges and add up the chances: that area is the sweep width by definition.
        let sweep = 400.0; var area = 0.0
        for x in stride(from: -1500.0, through: 1500, by: 10) {
            var h = 0.0
            for y in stride(from: -2500.0, through: 2500, by: 60) { h += Spotting.hazard(distanceSquared: x * x + y * y, run: 60, sweep: sweep) }
            area += (1 - exp(-h)) * 10
        }
        XCTAssertEqual(area, sweep, accuracy: 6)
        let day = Spotting.sweepWidth(steady(5, from: 90), 12 * 3600, lifeJacket: 0)
        XCTAssertEqual(day, 0.3 * Unit.nm, accuracy: 1)
        XCTAssertEqual(Tuning.sweepPerson(visibilityNM: 3), 0.2 * Unit.nm, accuracy: 1)
        XCTAssertLessThan(Spotting.sweepWidth(steady(20, from: 90), 12 * 3600, lifeJacket: 0), day * 0.55)
        XCTAssertLessThan(Spotting.sweepWidth(steady(5, from: 90), 2 * 3600, lifeJacket: 0), day * 0.35, "night")
        XCTAssertGreaterThan(Spotting.sweepWidth(steady(5, from: 90), 12 * 3600, lifeJacket: 1), day)
    }
    func testVictorSierraShape() {
        let p = SearchPlan(kind: .victorSierra, center: .zero, reference: 0, heading: 30, spacing: 1000).path
        XCTAssertEqual(p.count, 10)
        for (a, b) in zip(p, p.dropFirst()) { XCTAssertEqual(a.distance(to: b), 1000, accuracy: 0.01) }
        XCTAssertEqual(p.filter { $0.length < 0.01 }.count, 4, "starts, crosses twice and ends at the center")
        // Every turn on the outside is 120 degrees to the right.
        let turn = { (i: Int) in angleDifference(p[i + 1].bearing(to: p[i + 2]), p[i].bearing(to: p[i + 1])) }
        for i in [0, 1, 3, 4, 6, 7] { XCTAssertEqual(turn(i), 120, accuracy: 0.01) }
        for i in [2, 5] { XCTAssertEqual(turn(i), 0, accuracy: 0.01) }
    }
    func testExpandingSquareAndLanes() {
        let s = SearchPlan(kind: .expandingSquare, center: .zero, reference: 0, heading: 0, spacing: 100, width: 300).path
        let legs = zip(s, s.dropFirst()).map { $0.distance(to: $1) }
        for (a, b) in zip(legs, [100.0, 100, 200, 200, 300, 300]) { XCTAssertEqual(a, b, accuracy: 0.01) }
        let l = SearchPlan(kind: .parallelTrack, center: .zero, reference: 0, heading: 0, spacing: 200, length: 1000, width: 800)
        XCTAssertEqual(l.path.count, 8); XCTAssertEqual(l.totalLength, 4 * 1000 + 3 * 200, accuracy: 0.01)
    }
    func testContourFindsAClosedRing() {
        var v = [Float](repeating: 0, count: 400)
        for j in 0..<20 { for i in 0..<20 { v[j * 20 + i] = max(0, 8 - Float(Vec(Double(i) - 10, Double(j) - 10).length)) } }
        let c = Contour.lines(v, 20, 20, 3)
        XCTAssertEqual(c.count, 1)
        for p in c[0] { XCTAssertEqual(p.distance(to: Vec(10, 10)), 5, accuracy: 0.3) }
    }
}
