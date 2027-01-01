import XCTest
@testable import StationCore

/// Closer airports for fuel and for ambulances (Heather, January 1, 2027).
final class AirFuelTests: XCTestCase {
    override func tearDown() { Coast.goHome() }
    private func day(_ month: Int, _ day: Int) -> Weather { Weather(month: month, day: day, speedKnots: Array(repeating: 8, count: 49), fromDegrees: Array(repeating: 240, count: 49), waterC: 15, visibilityNM: 10) }
    private func lines(_ g: Game) -> [String] { g.state.messages.map(\.line) }

    /// The published hours. Days of the week are those of 2026: July 11 was a Saturday, January 10 too, and January 12 a Monday.
    func testHoursAreThePublishedOnes() {
        let h = 3600.0, summer = day(7, 11), winter = day(1, 10), monday = day(1, 12)
        XCTAssertEqual(Game.dayOfWeek(summer, 0), 6); XCTAssertEqual(Game.dayOfWeek(monday, 0), 1)
        XCTAssertTrue(Airfield.mason.isStaffed(summer, 10 * h)); XCTAssertFalse(Airfield.mason.isStaffed(summer, 17.1 * h)); XCTAssertFalse(Airfield.mason.isStaffed(summer, 8.9 * h))
        XCTAssertFalse(Airfield.mason.isStaffed(winter, 12 * h), "nobody on a winter weekend"); XCTAssertTrue(Airfield.mason.isStaffed(monday, 12 * h))
        XCTAssertFalse(Airfield.mason.isStaffed(winter, 36 * h), "Sunday"); XCTAssertTrue(Airfield.mason.isStaffed(winter, 60 * h), "the Monday after")
        XCTAssertTrue(Airfield.mason.isStaffed(day(4, 18), 12 * h)); XCTAssertFalse(Airfield.mason.isStaffed(day(4, 11), 12 * h), "both Saturdays, on either side of April 16")
        XCTAssertTrue(Airfield.manistee.isStaffed(summer, 19 * h)); XCTAssertFalse(Airfield.manistee.isStaffed(monday, 17.5 * h))
        XCTAssertTrue(Airfield.manitowoc.isStaffed(summer, 13.5 * h), "half past twelve there"); XCTAssertFalse(Airfield.manitowoc.isStaffed(summer, 14.1 * h)); XCTAssertFalse(Airfield.manitowoc.isStaffed(summer, 36 * h))
    }

    /// Searches that find nobody until the aircraft runs low. `answer` picks the reply by its tag, and nil leaves it open.
    private func play(_ k: CaseKind, _ seed: UInt64, at coast: Coast.ID = .ludington, answer: String?, prefer: String = "", each: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: k, coast: coast)
        for _ in 0..<6000 where !g.isClosed {
            if let p = g.state.prompt {
                let isFuel = p.replies.contains { $0.tag?.hasPrefix("fuel") == true }
                if !isFuel { g.reply(p.replies.firstIndex { $0.tag == prefer } ?? g.soundReply) } else if let a = answer { g.reply(p.replies.firstIndex { $0.tag?.hasPrefix(a) == true } ?? 0) }
            }
            if g.available(.helicopter).allowed, !lines(g).contains("heloAirborne") { g.perform(.helicopter) }
            if k == .overdue { for o in [Order.harborOffice, .county, .phoneCompany] where g.state.prompt == nil && g.available(o).allowed { g.perform(o) } }
            _ = g.advance(30); each(g)
            // Nothing here happens after the aircraft has gone home.
            if g.clock > g.state.opened + 11 * 3600 || g.assets.contains(where: { $0.kind == .helicopter && $0.phase == .gone }) { break }
        }
        return g
    }
    func testItAsksRefuelsAndComesBack() {
        var back = 0, shut = 0, home = 0
        for k in [CaseKind.kayak, .sinking, .overdue] { for seed in 0..<20 as Range<UInt64> {
            var landed = false
            let g = play(k, seed, answer: "fuelGo") { g in
                guard let a = g.assets.last(where: { $0.kind == .helicopter }), g.isRefueling, !g.isClosed else { return }
                landed = true; XCTAssertEqual(a.phase, .waiting); XCTAssertEqual(g.note(a), "Refueling"); XCTAssertFalse(g.isLooking && g.canRelease); XCTAssertEqual(g.assetCountdowns.count { $0.kind == .helicopter }, 1)
                XCTAssertTrue(Airfield.here.contains { $0.hasJetFuel && $0.position.distance(to: a.position) < 1 && $0.isStaffed(g.state.weather, g.clock) }, "\(k) \(seed)")
            }
            let m = g.state.messages, all = lines(g)
            if all.contains("fuelNone") { shut += 1; XCTAssertFalse(landed && g.state.flight?.fuel?.stops == 0) }
            guard let down = m.first(where: { $0.line == "fuelDown" }) else { continue }
            XCTAssertTrue(all.contains("fuelRoger"))
            if let up = m.first(where: { $0.line == "liftBack" && $0.time > down.time }) {
                back += 1; XCTAssertEqual(up.time - down.time, Tuning.fuelMinutes * 60, accuracy: 35)
                // Eight hours of flying at most, with the way home.
                if let end = m.last(where: { ["fuelCrew", "heloFuel"].contains($0.line) }), let out = m.first(where: { $0.line == "heloAirborne" }) { home += 1; XCTAssertLessThan(end.time - out.time - Tuning.fuelMinutes * 60, 8 * 3600); XCTAssertGreaterThan(end.time - up.time, 2700) }
            }
        } }
        print("back", back, "shut", shut, "home", home); XCTAssertGreaterThan(back, 3); XCTAssertGreaterThan(shut, 3)
    }
    /// With no answer, or told to go home, it does what it always did.
    func testOtherwiseItGoesHome() {
        for answer in [nil, "fuelHome"] as [String?] {
            var asked = 0
            for k in [CaseKind.kayak, .overdue] { for seed in 0..<20 as Range<UInt64> {
                let g = play(k, seed, answer: answer), all = lines(g); guard all.contains("fuelAsk") else { continue }
                asked += 1; XCTAssertFalse(all.contains("fuelDown")); XCTAssertFalse(g.state.isAskedAnywhere("fuelHome") && g.assets.contains { $0.kind == .helicopter && $0.phase == .gone }, "a question nobody can answer any more")
                if let a = g.state.messages.first(where: { $0.line == "fuelAsk" }), let b = g.state.messages.first(where: { $0.line == "heloFuel" }) { XCTAssertEqual(b.time - a.time, Tuning.fuelNotice, accuracy: 65) }
            } }
            print("asked", asked); XCTAssertGreaterThan(asked, 3)
        }
    }
    /// The nearest airport is offered first at every station, and every one of them has its words, its place and an ambulance.
    func testEveryStationHasItsAirports() {
        for id in [Coast.ID.ludington, .marquette, .littlecreek] {
            Coast.now = Coast.byID(id)
            XCTAssertEqual(Script.list("airport").count, Airfield.here.count, "\(id)")
            for f in Airfield.here {
                XCTAssertTrue(Script.list("airport").contains(f.spoken), "\(f)"); XCTAssertGreaterThan(f.ambulanceMinutes, 5)
                XCTAssertLessThan(f.position.distance(to: Place.dock) / Unit.nm, 75, "\(id) \(f)"); XCTAssertFalse(Roads.airfield(f).isEmpty)
            }
        }
    }
    func testFarAirportsGetTheirOwnCalls() {
        var far = 0
        for seed in 0..<30 as Range<UInt64> {
            let g = play(.overdue, seed, answer: "fuelGo", prefer: "wrHoist"), all = lines(g)
            guard all.contains("farTo") else { continue }
            far += 1; XCTAssertTrue(all.contains("farRoger")); XCTAssertTrue(all.contains("farSector") && all.contains("farSectorYes")); if let a = g.state.flight?.air, a.handed > 0 { XCTAssertTrue(a.field!.isFar); XCTAssertTrue(all.contains("farDone")) }
        }
        print("far", far); XCTAssertGreaterThan(far, 1)
    }
    func testACaseInTheMiddleOfRefuelingCanBeSaved() throws {
        for seed in 0..<20 as Range<UInt64> {
            var kept: GameState?
            _ = play(.kayak, seed, answer: "fuelGo") { if $0.isRefueling, kept == nil { kept = $0.state } }
            guard let k = kept else { continue }
            XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(k)), k); return
        }
        XCTFail("no case refueled")
    }
}
