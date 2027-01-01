import XCTest
@testable import StationCore

/// Heather, January 1, 2027: the rescue aircraft can deliver a dewatering pump too.
final class AirPumpTests: XCTestCase {
    private func has(_ g: Game, _ tag: String) -> Int? { g.state.prompt?.replies.firstIndex { $0.tag == tag } }
    private func said(_ g: Game, _ line: String) -> Bool { g.state.messages.contains { $0.line == line || $0.line.hasPrefix(line + "@") } }
    private func asset(_ g: Game) -> Asset? { g.assets.last { $0.kind == .helicopter } }
    /// Plays a boat that floods slowly. The aircraft is asked for at once and 29500 after so many minutes. Answers by tag, in order of preference.
    private func play(_ seed: UInt64, boatAfter: Double, _ tags: [String], hours: Double = 9, each: (Game) -> Void = { _ in }, until: (Game) -> Bool = { _ in false }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: .sinking)
        while !g.isClosed, g.clock < g.state.opened + hours * 3600, !until(g) {
            if let i = tags.lazy.compactMap({ self.has(g, $0) }).first { g.reply(i) } else if g.state.prompt?.replies.contains(where: { $0.tag?.hasPrefix("airpump") == true || $0.tag == "pump" }) != true, g.state.prompt != nil { g.reply(g.soundReply) }
            g.perform(.helicopter)
            if g.clock > g.state.opened + boatAfter * 60, g.state.boat.phase == .moored { g.perform(.launch) }
            g.advance(10); each(g)
        }
        return g
    }
    private let slow: [UInt64] = (0..<40).filter { Game(seed: $0, edition: .phone, kind: .sinking).state.story?.isSlow == true }

    func testThePumpBuysTimeForTheBoat() {
        var asked = 0, works = 0, fails = 0
        for s in slow {
            var wasAfloat = true
            let g = play(s, boatAfter: 75, ["airpumpDown", "airpumpHold"], each: { g in
                if g.state.story!.pumped == true, g.state.story!.lostTouch != nil, !self.said(g, "skLost") { wasAfloat = false }
            })
            guard said(g, "heloAskPump") else { continue }
            asked += 1; XCTAssertTrue(wasAfloat)
            XCTAssertTrue(said(g, "askAirPump")); XCTAssertTrue(said(g, "airPumpSwimmer") || said(g, "airPumpAlone"))
            XCTAssertTrue(g.isClosed, "\(s) \(g.state.messages.suffix(8).map(\.line))")
            if said(g, "heloPumpWorks") {
                works += 1
                XCTAssertTrue(said(g, "pumpWorks"), "29500 gets there, \(s)"); XCTAssertEqual(g.state.outcome, .towedIn, "\(s)")
                XCTAssertFalse(said(g, "skAlongside"), "nothing to ask about its own pump"); XCTAssertEqual(g.endLabels.start, "STILL AFLOAT")
                XCTAssertTrue(said(g, "tellRelease") || said(g, "heloBingo"))
            } else { fails += 1; XCTAssertTrue(said(g, "heloPumpFails")); XCTAssertEqual(g.state.outcome, .takenOff, "\(s)") }
            XCTAssertEqual(g.review()!.items.map(\.outOf).reduce(0, +), 100)
        }
        print("asked", asked, "works", works, "fails", fails); XCTAssertGreaterThan(works, 2); XCTAssertGreaterThan(fails, 0)
    }
    func testHoistingThemInsteadAndNoAnswer() {
        var n = 0
        for s in slow.prefix(12) { for tags in [["airpumpOff"], []] {
            let g = play(s, boatAfter: 75, tags); guard said(g, "heloAskPump") else { continue }
            n += 1; XCTAssertFalse(said(g, "askAirPump")); XCTAssertEqual(said(g, "hoistAll"), !tags.isEmpty)
            XCTAssertTrue(said(g, "heloSeesBoat")); XCTAssertTrue(said(g, "heloHasAll")); XCTAssertEqual(g.state.outcome, .takenOff, "\(s) \(tags)")
            XCTAssertFalse(said(g, "skLost"), "nobody is left on it to go silent, \(s)"); XCTAssertFalse(g.review()!.accounts?.contains { $0.who == "THE LIFE RAFT" } == true)
        } }
        XCTAssertGreaterThan(n, 6)
    }
    /// Without 29500 the aircraft doesn't wait until it has no fuel left for the hoists.
    func testNobodyIsLeftOnTheBoat() {
        var n = 0
        for s in slow where n < 3 {
            let g = play(s, boatAfter: 1e6, ["airpumpDown"]); guard said(g, "heloPumpWorks") else { continue }
            n += 1; XCTAssertTrue(said(g, "heloHasAll")); XCTAssertEqual(g.state.outcome, .takenOff)
        }
        XCTAssertGreaterThan(n, 0)
    }
    /// 29500 is there first. In seas over four feet it can't pass its own pump, and the aircraft can still lower one.
    func testTheAircraftBringsItToTheBoatAlongside() {
        var offered = 0, done = 0, rough = 0
        for s in slow {
            let g = play(s, boatAfter: 0, ["airpumpWait"]); guard said(g, "waitAirPump") else { continue }
            offered += 1; XCTAssertTrue(g.isClosed, "\(s)"); XCTAssertFalse(said(g, "pumpNo")); XCTAssertFalse(said(g, "heloHasAll"))
            XCTAssertTrue(said(g, "heloRoger") || asset(g)?.phase == .gone || said(g, "airPumpSwimmer"))
            if said(g, "pumpWorks") || said(g, "pumpFails") {
                done += 1; XCTAssertTrue(said(g, "airPumpSwimmer") || said(g, "airPumpAlone")); XCTAssertFalse(said(g, "heloPumpWorks"))
                if g.state.messages.first(where: { $0.line == "skAlongside" }).map({ g.state.weather.seasFeet($0.time) > 4 }) == true { rough += 1 }
            } else { XCTAssertTrue(said(g, "offNow"), "\(s) \(g.state.messages.suffix(8).map(\.line))") }
            XCTAssertTrue([.towedIn, .takenOff].contains(g.state.outcome!), "\(s) \(g.state.outcome!)")
        }
        print("offered", offered, "done", done, "rough", rough); XCTAssertGreaterThan(done, 1)
    }
    func testASaveHalfwayAndNoOfferWithoutAnAircraft() throws {
        let s = slow.first { self.said(self.play($0, boatAfter: 75, ["airpumpDown"], hours: 3), "askAirPump") }!
        var a = play(s, boatAfter: 75, ["airpumpDown"], until: { $0.state.story?.pumpAt != nil })
        let b = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(a.state)))
        XCTAssertEqual(a.pumpNote, "Lowering a pump"); a.advance(1200); b.advance(1200); while b.clock < a.clock { b.advance(a.clock - b.clock) }; while a.clock < b.clock { a.advance(b.clock - a.clock) }
        XCTAssertEqual(a.state.truth.position, b.state.truth.position); XCTAssertEqual(a.state.story?.pumped, b.state.story?.pumped)
        a = Game(seed: s, edition: .phone, kind: .sinking); a.perform(.launch)
        while !a.isClosed, !said(a, "skAlongside") { a.advance(30) }
        XCTAssertNil(a.airPumpOffer)
    }
}
