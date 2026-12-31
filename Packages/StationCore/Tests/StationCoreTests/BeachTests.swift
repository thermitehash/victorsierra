import XCTest
@testable import StationCore

/// Heather's notes from the build 18 playtest: the ambulances on the chart, late answers, the best estimate, the ice team and the aircraft, and thank yous.
final class BeachTests: XCTestCase {
    private func ice(_ seed: UInt64) -> Game { Game(seed: seed, edition: .phone, kind: .ice) }
    private func said(_ g: Game, _ l: String) -> Message? { g.state.messages.first { $0.line == l } }
    private func end(_ m: Message) -> Double { m.time + Double(m.silentLength) / RadioSound.sampleRate }
    private func run(_ g: Game, _ minutes: Double, until done: () -> Bool) { let stop = g.clock + minutes * 60; while !g.isClosed, g.clock < stop, !done() { g.advance(10) } }

    // MARK: Ambulances

    func testAmbulancesStagedAtTheBeachDriveThereOnTheChart() throws {
        for seed in 1...6 as ClosedRange<UInt64> {
            let g = ice(seed); XCTAssertTrue(g.landVehicles.isEmpty); g.perform(.ambulances); XCTAssertTrue(g.landVehicles.isEmpty, "not before County says so")
            run(g, 1) { said(g, "staged") != nil }; let v = try XCTUnwrap(g.landVehicles.first), home = v.position
            XCTAssertEqual(v.kind, .ambulance); XCTAssertTrue(v.title.hasPrefix("2 AMBULANCES DUE")); XCTAssertEqual(v.second, "At the beach")
            XCTAssertLessThan(v.road.last!.distance(to: g.state.story!.known[0].position), 3500, "\(seed)")
            run(g, 9) { false }; guard !g.isClosed else { continue }; let mid = try XCTUnwrap(g.landVehicles.first); XCTAssertGreaterThan(mid.position.distance(to: home), 300)
            run(g, 9) { false }; guard !g.isClosed else { continue }; let last = try XCTUnwrap(g.landVehicles.first); XCTAssertEqual(last.title, "2 AMBULANCES WAITING"); XCTAssertEqual(last.position.distance(to: v.road.last!), 0, accuracy: 0.1)
        }
    }
    /// Every ambulance County or Sector has said is coming is drawn, in every case.
    func testEveryAmbulanceThatIsComingIsOnTheChart() {
        var seen: Set<String> = []
        for kind in CaseKind.allCases { for seed in 1...2 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: kind); var r = SeededRandom(seed: seed)
            while !g.isClosed, g.clock < g.state.opened + 4 * 3600 {
                if let p = g.state.prompt { g.reply(Int(r.uniform(0, Double(p.replies.count) - 0.01))) }
                for o in [Order.helicopter, .launch, .ambulances, .medic, .airboat] where g.orders.contains(o) && g.available(o).allowed { g.perform(o) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, let s = g.suggestion() { g.order(s.plan) }
                g.advance(30); let n = g.state.messages.count
                guard !g.isClosed, let m = g.state.messages.last(where: { ["medicYes", "staged", "liftCountyYes", "liftSectorYes"].contains($0.line) }), m.id >= n - 2, !(m.id..<n).contains(where: { ["skDocked", "skThen", "handover", "liftDone", "tgDivert"].contains(g.state.messages[$0].line) }) else { continue }
                seen.insert(m.line); XCTAssertTrue(g.landVehicles.contains { $0.kind == .ambulance }, "\(kind) \(seed) after \(m.line)")
            }
        } }
        for l in ["medicYes", "staged", "liftCountyYes"] { XCTAssertTrue(seen.contains(l), l) }
    }

    // MARK: Answers

    /// From the end of the station's words to the first answer. A call to everyone at once has no one to answer it, and is left out.
    func testSomebodyAnswersEveryOrderRightAway() {
        var slow: [String: Double] = [:]
        for kind in CaseKind.allCases { for seed in 1...2 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: kind); var r = SeededRandom(seed: seed &* 77)
            func check(_ what: String, _ n: Int) {
                guard !g.isClosed, let asked = g.state.messages.dropFirst(n).last(where: { $0.speaker == .station }), asked.id == g.state.messages.count - 1 else { return }
                let from = end(asked); while !g.isClosed, g.clock < from + 40, g.state.messages.count == asked.id + 1 { g.advance(1) }
                let late = g.state.messages.dropFirst(asked.id + 1).first.map(\.time) ?? from + 40
                if !g.isClosed { slow["\(what) \(asked.line)"] = max(slow["\(what) \(asked.line)"] ?? 0, late - from) }
            }
            while !g.isClosed, g.clock < g.state.opened + 2.5 * 3600 {
                if let p = g.question { let i = Int(r.uniform(0, Double(p.replies.count) - 0.01)), n = g.state.messages.count, e = p.replies[i].effect; g.reply(i); if e != .none, e != .hangUp { check("reply", n) } }
                else if let o = g.orders.filter({ ![.suspend, .broadcast, .assist].contains($0) && g.available($0).allowed }).randomElement(using: &r) { let n = g.state.messages.count; g.perform(o); check("order", n) }
                g.advance(20)
            }
        } }
        let bad = slow.filter { $0.value > 8 }.sorted { $0.value > $1.value }.map { "\($0.key): \(Int($0.value)) s" }
        XCTAssertEqual(bad, []); XCTAssertGreaterThan(slow.count, 60)
    }
    func testThePhonesPlaceIsAnsweredWithTheAircraftOverhead() throws {
        let g = ice(3); g.perform(.helicopter); run(g, 240) { g.state.story!.assets.contains { $0.kind == .helicopter && $0.phase == .working } }; try XCTSkipIf(g.isClosed)
        let n = g.state.messages.count; g.storyReply(Reply(label: "", line: "askIcePhone", effect: .story, tag: "icePhone")); run(g, 0.5) { false }
        XCTAssertTrue(g.state.messages.dropFirst(n).contains { $0.line == "icePhone" })
    }

    // MARK: In sight

    func testNoBestEstimateOnceSomeoneIsLookingAtThem() {
        for seed in 1...6 as ClosedRange<UInt64> {
            let g = ice(seed); XCTAssertFalse(g.isReached); XCTAssertNotNil(g.probabilityMap); g.perform(.iceTeam)
            run(g, 40) { g.isInSight }; guard !g.isClosed, g.isInSight else { continue }
            XCTAssertTrue(g.isReached); XCTAssertNil(g.probabilityMap); XCTAssertTrue(g.sceneLabel.second.hasSuffix("in sight")); XCTAssertLessThan(g.kayak.position.distance(to: g.truthForTesting.position), 100)
            let n = g.state.story!.known.count; run(g, 6) { false }; if !g.isClosed, g.isInSight { XCTAssertEqual(g.state.story!.known.count, n); XCTAssertLessThan(g.kayak.position.distance(to: g.truthForTesting.position), 100) }
        }
    }
    func testNoBestEstimateWhileTheAircraftHoistsThem() {
        for kind in [CaseKind.ice, .breakwater, .kayak, .overboard] { for seed in 1...5 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: kind); if g.available(.helicopter).allowed { g.perform(.helicopter) }
            run(g, 200) { g.assets.contains { $0.kind == .helicopter && $0.phase == .working } }
            if !g.isClosed, let a = g.assets.last, a.phase == .working, a.sighted == g.state.sought { XCTAssertTrue(g.isReached, "\(kind) \(seed)"); XCTAssertNil(g.probabilityMap) }
        } }
    }

    // MARK: The ice team and the aircraft

    /// A case where the ice team is on the beach with them in sight while the aircraft is still on its way.
    private func bothComing(_ from: Int = 1) throws -> Game {
        for seed in UInt64(from)...200 as ClosedRange<UInt64> {
            let g = ice(seed); g.perform(.iceTeam); g.perform(.helicopter)
            run(g, 90) { g.available(.updateHelo).allowed && g.title(of: .updateHelo).contains("ice team") }
            if !g.isClosed, g.available(.updateHelo).allowed, g.assets.contains(where: { $0.kind == .helicopter && $0.phase == .coming }) { return g }
        }
        throw XCTSkip("no such case")
    }
    func testTheIceTeamGuidesTheAircraftStraightToThem() throws {
        // Until a case where the skiff hasn't brought everybody off first.
        var g = try bothComing(), n = 0
        repeat { n += 1; g = try bothComing(n * 5); XCTAssertEqual(g.title(of: .updateHelo), "Have the ice team guide Rescue 6033"); g.perform(.updateHelo); XCTAssertFalse(g.available(.updateHelo).allowed); run(g, 60) { said(g, "heloSeesFloe") != nil } } while said(g, "heloSeesFloe") == nil && n < 20
        for l in ["askGuide", "guideRoger", "iceTeamGuides", "heloGuided", "heloSeesFloe"] { XCTAssertNotNil(said(g, l), l) }
        XCTAssertNil(said(g, "heloThere"), "nothing left to search for"); XCTAssertFalse(g.available(.updateHelo).allowed)
    }
    func testWithoutTheOrderTheIceTeamCallsTheAircraftItself() throws {
        let g = try bothComing(); run(g, 60) { said(g, "heloThere") != nil }; try XCTSkipIf(g.isClosed)
        let there = try XCTUnwrap(said(g, "heloThere")); run(g, 5) { said(g, "heloSeesFloe") != nil }
        XCTAssertNil(said(g, "askGuide")); XCTAssertNotNil(said(g, "heloSeesFloe")); XCTAssertLessThan(try XCTUnwrap(said(g, "heloSeesFloe")).time - there.time, 240)
    }

    // MARK: The sick crewman

    /// Heather: "On sick person on boat sector won't send helicopter even after learning about his condition."
    func testSectorAsksTheFlightSurgeonItselfAndThenSendsTheAircraft() throws {
        var grave = 0
        for seed in 1...30 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .tug); g.perform(.helicopter); run(g, 1) { said(g, "heloConfirm@tug") != nil }
            XCTAssertTrue(try XCTUnwrap(said(g, "heloConfirm@tug")).text.contains("call us back"), "it says what would change the answer")
            g.storyReply(Reply(label: "", line: "askTgPatient", effect: .story, tag: "tgPatient")); run(g, 1) { g.patientIsKnown }
            XCTAssertTrue(g.available(.helicopter).allowed); g.perform(.helicopter); run(g, 1) { said(g, "surgeonWait") != nil }; XCTAssertNotNil(said(g, "surgeonWait")); XCTAssertFalse(g.available(.helicopter).allowed)
            run(g, 7) { false }
            if g.more.grave { grave += 1; XCTAssertNotNil(said(g, "surgeonYes")); XCTAssertTrue(g.assets.contains { $0.kind == .helicopter }, "\(seed)") } else { XCTAssertNotNil(said(g, "surgeonNo")); XCTAssertTrue(g.assets.isEmpty) }
        }
        XCTAssertTrue((1...29).contains(grave))
    }

    // MARK: Thank you

    func testAThankYouThatIsAllThatIsLeftSaysItself() {
        var by: Set<String> = []
        for kind in CaseKind.allCases { for seed in 1...2 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: kind); var r = SeededRandom(seed: seed &* 13)
            while !g.isClosed, g.clock < g.state.opened + 2 * 3600 {
                if let p = g.question { XCTAssertFalse(g.isClosing(p)); g.reply(Int(r.uniform(0, Double(p.replies.count) - 0.01))) }
                else if r.chance(0.3), let o = g.orders.filter({ ![.suspend, .recall].contains($0) && g.available($0).allowed }).randomElement(using: &r) { g.perform(o) }
                let p = g.state.prompt, was = g.state.messages.count
                g.advance(5)
                if let p, g.isClosing(p), g.state.prompt != p, g.state.messages.count > was, let m = g.state.messages.dropFirst(was).first(where: { $0.speaker == .station }), m.line.hasPrefix(p.replies[0].line) {
                    by.insert(m.line); XCTAssertGreaterThanOrEqual(m.time, end(g.state.messages[p.messageID]), "\(kind): not over the caller's words")
                }
            }
            if !g.isClosed { run(g, 1) { g.question != nil || g.state.prompt == nil }; XCTAssertTrue(g.state.prompt == nil || g.question != nil, "\(kind) \(seed): still waiting for a thank you") }
        } }
        XCTAssertGreaterThan(by.count, 6, "\(by)")
    }
}
