import XCTest
@testable import StationCore

/// Leaving the harbor: what the crew says and when, and how long a crew that is ready takes.
final class DepartureTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    private func said(_ g: Game, _ l: String) -> Message? { g.state.messages.last { $0.line.hasPrefix(l) } }

    func testTheBoatIsPastTheBreakwatersWhenItSaysSo() {
        for (e, k) in [(Edition.phone, CaseKind.kayak), (.phone, .hoax), (.phone, .overdue)] {
            let g = Game(seed: 3, edition: e, kind: k); g.perform(.launch)
            var left: Double?
            for _ in 0..<400 where said(g, "needPlan") == nil {
                g.advance(10); if left == nil, g.state.boat.isOut { left = g.clock; XCTAssertTrue(Harbor.contains(g.state.boat.position)) }
            }
            XCTAssertNotNil(said(g, "needPlan"), "\(k)"); XCTAssertTrue(Harbor.isClear(g.state.boat.position), "\(k)")
            let c = SeaChart.now.coordinate(g.state.boat.position); XCTAssertLessThan(c.longitude, -86.4696, "past the light, \(k)")
            print("departure", k, (g.clock - (left ?? 0)) / 60)
            XCTAssertLessThan(g.clock - (left ?? 0), 15 * 60)
            XCTAssertEqual(g.state.messages.filter { $0.line.hasPrefix("needPlan") || $0.line.hasPrefix("underway") }.count, 1)
        }
    }
    func testABoatCalledBackInsideNeverSaysItIsClear() {
        let g = Game(seed: 3, edition: .phone, kind: .kayak); g.perform(.launch)
        while !g.state.boat.isOut { g.advance(10) }
        g.perform(.recall); for _ in 0..<60 { g.advance(10) }
        XCTAssertNil(said(g, "needPlan")); XCTAssertNil(said(g, "underway"))
    }
    func testAFalseSightingIsNotTheSameThingAgain() {
        let g = Game(seed: 5, edition: .phone, kind: .kayak); var found: [String] = []
        for i in 0..<8 {
            let w = g.nextJunk(); found.append(w)
            g.state.contacts = (g.state.contacts ?? []) + [Contact(boat: 0, time: Double(i), position: g.state.boat.position, what: w)]
        }
        XCTAssertEqual(Set(found.prefix(4)).count, 4, "\(found)"); XCTAssertEqual(Set(found.suffix(4)).count, 4, "\(found)")
    }
    /// Heather, January 1, on three within 80 minutes: "Make sure it's doing the math right." The waits as they are drawn, over many hours.
    func testFalseSightingsComeAsOftenAsTheyShould() {
        var first: [Double] = [], later: [Double] = []
        for seed in 0..<4000 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .kayak); g.state.contacts = []
            first.append(g.nextFalse() - g.state.clock)
            g.state.contacts = [Contact(boat: 0, time: g.state.clock, position: .zero, what: "a drifting log")]
            later.append(g.nextFalse() - g.state.clock)
        }
        func mean(_ a: [Double]) -> Double { a.reduce(0, +) / Double(a.count) / 3600 }
        let want = 1 / Tuning.falseSightingsPerHour
        print("false sightings, hours to the first", mean(first), "between", mean(later), "least", later.min()! / 3600)
        XCTAssertEqual(mean(first), want, accuracy: want * 0.06); XCTAssertEqual(mean(later), want, accuracy: want * 0.06); XCTAssertGreaterThanOrEqual(later.min()!, 3600)
    }
    /// The same in whole searches, played with the plans the game suggests.
    func testFalseSightingsInWholeSearches() {
        var hours = 0.0, count = 0, least = Double.infinity, most = 0
        for seed in 0..<160 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .kayak), junk = Set(Script.list("junk")); g.perform(.launch)
            while !g.isClosed, g.clock < g.state.opened + 9 * 3600 {
                if g.state.prompt != nil { g.reply(0) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
                if g.state.boat.phase == .moored, g.available(.launch).allowed { g.perform(.launch) }
                if g.state.boat.phase == .searching { hours += 10 / 3600 }
                g.advance(10)
            }
            let all = g.contacts.filter { $0.boat == 0 && junk.contains($0.what ?? "") }.sorted { $0.time < $1.time }; count += all.count; most = max(most, all.count)
            for (a, b) in zip(all, all.dropFirst()) { least = min(least, b.time - a.time) }
            XCTAssertEqual(Set(all.prefix(4).map(\.what)).count, min(all.count, 4), "seed \(seed)")
        }
        print("whole searches: \(count) in \(hours) hours, one in \(hours / Double(max(count, 1))) h, least \(least / 60) min, most \(most)")
        XCTAssertGreaterThan(hours, 100); XCTAssertLessThan(Double(count) / hours, 0.32); XCTAssertGreaterThan(Double(count) / hours, 0.12); XCTAssertGreaterThan(least, 3400)
    }
    /// Heather, January 1: "Points off for not updating aircraft but no option. On man overboard case."
    func testTheAircraftIsOnlyOwedNewsWhileItCanBeTold() {
        for k in [CaseKind.overboard, .sinking, .floatie, .hoax, .breakwater, .disabled] { for seed in 0..<12 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); g.perform(.launch); g.perform(.helicopter)
            while !g.isClosed, g.clock < g.state.opened + 7 * 3600 {
                if g.state.prompt != nil { g.reply(0) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
                let could = g.orders.contains(.updateHelo) && g.available(.updateHelo).allowed, before = g.state.log.stale ?? 0
                g.advance(10)
                if (g.state.log.stale ?? 0) > before { XCTAssertTrue(could || g.orders.contains(.updateHelo) && g.available(.updateHelo).allowed, "\(k) \(seed) at \(Clock.text(g.clock))") }
            }
        } }
        // A log that 29500 has checked is nothing the aircraft needs to hear.
        let g = Game(seed: 3, edition: .phone, kind: .overboard); g.perform(.launch); g.perform(.helicopter)
        while !g.assets.contains(where: { $0.kind == .helicopter && $0.phase == .searching }), g.clock < g.state.opened + 4 * 3600 { if g.state.prompt != nil { g.reply(0) }; g.advance(10) }
        if g.available(.updateHelo).allowed { g.perform(.updateHelo); g.advance(60) }
        let was = g.available(.updateHelo)
        g.state.contacts = g.contacts + [Contact(boat: 0, time: g.clock, position: g.state.boat.position, what: "a raft of gulls")]
        XCTAssertFalse(was.allowed, was.note); XCTAssertEqual(g.available(.updateHelo).allowed, was.allowed)
    }
    /// Heather, January 1: "If crew is relieved and refueled then why still 10 min launch timer?"
    func testABoatThatJustSaidItIsReadyCastsOffAtOnce() {
        let g = Game(seed: 3, edition: .phone, kind: .kayak)
        XCTAssertEqual(g.launchMinutes, 10); g.perform(.launch)
        while !g.state.boat.isOut { g.advance(10) }
        g.advance(60); g.perform(.recall)
        for _ in 0..<1200 where said(g, "ready") == nil { g.advance(10) }
        XCTAssertNotNil(said(g, "ready")); XCTAssertEqual(g.launchMinutes, 2)
        XCTAssertTrue(g.available(.launch).note.contains("2 minutes"))
        for _ in 0..<190 { g.advance(10) }; XCTAssertEqual(g.launchMinutes, 10, "the crew has gone back inside")
    }
}
