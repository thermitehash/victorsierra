import XCTest
@testable import StationCore

final class StationAssetsTests: XCTestCase {
    /// Heather: "Show boats and aircraft only with count."
    func testEveryBuiltStationListsItsBoatsAndAircraft() {
        for p in Posting.all where p.isBuilt {
            XCTAssertEqual(p.fleet.first?.reach, .ours, "its own boat first"); XCTAssertEqual(p.fleet.filter { $0.reach == .ours }.count, 1)
            XCTAssertEqual(p.boats + p.aircraft, p.fleet, "boats before aircraft"); XCTAssertFalse(p.aircraft.isEmpty)
            XCTAssertEqual(Set(p.fleet.map(\.id)).count, p.fleet.count)
            for a in p.fleet {
                XCTAssertTrue((1...4).contains(a.facts.count), a.name); XCTAssertEqual(Set(a.facts.map(\.name)).count, a.facts.count, a.name)
                for banned in ["Coast Guard", "USCG"] { XCTAssertFalse(a.spoken.contains(banned), a.name) }
            }
        }
        XCTAssertTrue(Posting.byID(.guam).fleet.isEmpty, "not built yet")
        let home = Posting.byID(.ludington); XCTAssertEqual(home.boats.count, 5); XCTAssertEqual(home.aircraft.count, 1)
    }
    /// The list says what the game itself goes by, wherever both have a figure.
    func testTheListAgreesWithTheRules() throws {
        defer { Coast.goHome() }; Coast.goHome()
        func fact(_ a: StationAsset, _ n: String) -> String? { a.facts.first { $0.name == n }?.value }
        let home = Posting.byID(.ludington), ours = home.fleet[0]
        XCTAssertEqual(fact(ours, "Rated for"), "\(Int(Tuning.boatSeaLimitFeet)) ft seas")
        for h in Neighbor.Home.allCases { XCTAssertTrue(home.fleet.contains { $0.name.uppercased() == h.name && $0.owner == h.station && $0.reach == .sector }, h.name) }
        XCTAssertEqual(fact(try XCTUnwrap(home.aircraft.first), "Cruises at"), "\(Int(Tuning.heloKnots)) kn")
        XCTAssertEqual(Posting.byID(.chesapeake).fleet[0].name, Script.local("29500", .littlecreek))
    }
}
