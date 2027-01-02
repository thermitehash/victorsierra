import XCTest
@testable import StationCore

final class StationAssetsTests: XCTestCase {
    /// Heather: "Why do Ludington and little creek both have rescue 6033?" What a station's page shows, what the orders say and what is spoken are one number.
    func testEachStationsAircraftHasOneNumber() {
        defer { Coast.now = .ludington }
        for (c, shown, said, other) in [(Coast.ID.ludington, "6059", "six zero five niner", "six zero three three"), (.marquette, "6059", "six zero five niner", "six zero three three"), (.littlecreek, "6033", "six zero three three", "six zero five niner")] {
            Coast.now = Coast.byID(c); XCTAssertEqual(StationSheet.at(c).asset(.aircraft1)?.name, "Rescue " + shown); XCTAssertEqual(Speaker.helo.name, "RESCUE " + shown); XCTAssertEqual(Script.shown(Searcher.aircraft.name), "Rescue " + shown)
            let words = Script.recordings(at: c).map(\.words); XCTAssertTrue(words.contains { $0.contains(said) }); XCTAssertEqual(words.filter { $0.contains(other) && (c == .littlecreek || !$0.contains("Little Creek")) }, [])        // one of Little Creek's calls is on every list, and heard only there
        }
    }
    /// Heather: "Show boats and aircraft only with count."
    func testEveryBuiltStationListsItsBoatsAndAircraft() {
        for p in Posting.all where p.isBuilt {
            XCTAssertEqual(p.fleet.first?.isOurs, true, "its own boat first"); XCTAssertEqual(p.boats.filter(\.isOurs).count, 1)
            XCTAssertEqual(p.boats + p.aircraft + p.teams, p.fleet, "boats, then aircraft, then crews on foot"); XCTAssertFalse(p.aircraft.isEmpty)
            XCTAssertEqual(Set(p.fleet.map(\.id)).count, p.fleet.count)
            for a in p.fleet {
                XCTAssertEqual(a.facts.count, a.id == "searchPlane" ? 3 : 4, a.name); if a.kind == .boat { XCTAssertEqual(a.facts.map(\.name), ["Top speed", "Range", "Rated for", "Crew"], a.name) }; XCTAssertFalse(a.spoken.contains("~"), a.name)
                XCTAssertFalse(a.spoken.contains("Ask"), "information only: \(a.name)")
                for banned in ["Coast Guard", "USCG"] { XCTAssertFalse(a.spoken.contains(banned), a.name) }
            }
        }
        XCTAssertTrue(Posting.byID(.guam).fleet.isEmpty, "not built yet")
        let home = Posting.byID(.ludington); XCTAssertEqual(home.boats.count, 6); XCTAssertEqual(home.aircraft.map(\.name), ["Rescue 6059", "Rescue 2017"]); XCTAssertEqual(home.teams.map(\.id), ["iceTeam"])
        XCTAssertTrue(Posting.byID(.chesapeake).teams.isEmpty)
    }
    /// One list of names: what the orders say is what the page shows.
    func testTheListAgreesWithTheStationSheets() {
        for p in Posting.all where p.isBuilt {
            let sheet = StationSheet.at(p.coast!)
            for a in p.fleet { guard let r = StationSheet.Role(rawValue: a.id) else { XCTAssertTrue(["manistee", "muskegon"].contains(a.id), a.id); continue }; XCTAssertEqual(sheet.asset(r)?.name, a.name); XCTAssertEqual(sheet.asset(r)?.control == .commands, a.isOurs, a.name) }
            XCTAssertEqual(p.boats.filter(\.isOurs).count, sheet.boats.count, "a second boat would be missing from the page")
            XCTAssertEqual(p.aircraft.count, sheet.aircraft.count); XCTAssertEqual(!p.teams.isEmpty, sheet.has(.iceTeam)); XCTAssertEqual(p.fleet.contains { $0.id == "airboat" }, sheet.has(.airboat))
        }
    }
    /// The list says what the game itself goes by, wherever both have a figure.
    func testTheListAgreesWithTheRules() throws {
        defer { Coast.goHome() }; Coast.goHome()
        func fact(_ a: StationAsset, _ n: String) -> String? { a.facts.first { $0.name == n }?.value }
        let home = Posting.byID(.ludington), ours = home.fleet[0]
        XCTAssertEqual(fact(ours, "Rated for"), "\(Int(Tuning.boatSeaLimitFeet)) ft seas")
        // An estimate for a boat that isn't the station's says no more than the rules allow it.
        func seas(_ id: String) -> String? { home.fleet.first { $0.id == id }.flatMap { fact($0, "Rated for") } }
        XCTAssertEqual(seas("policeBoat"), "~\(Int(Tuning.patrolSeaLimitFeet)) ft seas"); XCTAssertEqual(seas("fireBoat"), "~\(Int(Tuning.harborSeaLimitFeet)) ft seas")
        let team = try XCTUnwrap(home.teams.first); XCTAssertEqual(fact(team, "Brings back"), "\(Tuning.iceTeamSeats) a trip")
        XCTAssertEqual(fact(team, "Goes out"), "~\(Int((Tuning.iceTeamReach / 0.9144 / 50).rounded()) * 50) yd")
        for h in Neighbor.Home.away { XCTAssertTrue(home.fleet.contains { $0.name.uppercased() == h.name && $0.owner == h.station }, h.name) }
        XCTAssertEqual(fact(try XCTUnwrap(home.aircraft.first), "Cruises at"), "\(Int(Tuning.heloKnots)) kn")
        let plane = try XCTUnwrap(home.aircraft.last); XCTAssertEqual(fact(plane, "Cruises at"), "\(Int(Tuning.planeKnots)) kn"); XCTAssertEqual(fact(plane, "Range"), "4,900 nm"); XCTAssertEqual(plane.owner, Neighbor.Home.plane.station); XCTAssertEqual(plane.model, "hercules")
        XCTAssertEqual(Posting.byID(.chesapeake).fleet[0].name, Script.local("29500", .littlecreek))
    }
}
