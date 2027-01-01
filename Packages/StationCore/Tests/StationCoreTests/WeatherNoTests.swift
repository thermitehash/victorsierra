import XCTest
@testable import StationCore

/// Heather: "Coast guard shouldn't often refused due to weather. It's kind of what they're known for."
final class WeatherNoTests: XCTestCase {
    func testTheStationHardlyEverSaysNoForWeather() {
        var no = 0, rough = 0, all = 0
        for k in [CaseKind.kayak, .disabled, .breakwater, .sinking, .overdue, .tug, .overboard] { for seed in 1...12 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k), w = g.state.weather; all += 1
            let times = (0..<6).map { g.state.opened + Double($0) * 1800 }
            if times.contains(where: { w.seasFeet($0) > Tuning.boatSeaMostFeet || w.windKnots($0) > Tuning.boatWindMostKnots }) { no += 1 }
            if times.contains(where: { w.seasFeet($0) > Tuning.boatSeaLimitFeet || w.windKnots($0) > Tuning.boatWindLimitKnots }) { rough += 1 }
        } }
        print("WX no \(no) rough \(rough) of \(all)")
        XCTAssertLessThan(Double(no) / Double(all), 0.03); XCTAssertGreaterThan(rough, 3, "or this proves nothing")
    }
    func testRoughWaterCostsTimeInstead() throws {
        for seed in 1...20 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .tug); guard g.isPastUsual else { continue }
            XCTAssertTrue(g.available(.launch).allowed, g.available(.launch).note); g.perform(.launch)
            XCTAssertEqual(g.state.boat.until - g.clock, (Tuning.launchMinutes + Tuning.roughLaunchMinutes) * 60, accuracy: 1)
            g.advance(10); XCTAssertTrue(g.state.messages.contains { $0.line == "roughGo" }); XCTAssertFalse(g.state.messages.contains { $0.line == "refuseWeather" })
            var near = false
            while !g.isClosed, g.clock < g.state.opened + 4 * 3600 { g.advance(10); if g.state.messages.contains(where: { $0.line == "tgBoat" }) { near = true; break } }
            XCTAssertTrue(near || g.isClosed, "seed \(seed): 29500 never reached the tug"); return
        }
        XCTFail("no rough case")
    }
}
