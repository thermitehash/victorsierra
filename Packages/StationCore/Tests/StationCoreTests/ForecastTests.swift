import XCTest
@testable import StationCore

/// The weather page, and the boat that comes to tow.
final class ForecastTests: XCTestCase {
    private func every(_ body: (Game) -> Void) {
        for k in CaseKind.allCases { for s in 0..<20 as Range<UInt64> { body(Game(seed: s, edition: .phone, kind: k)) } }
        for w in 0..<30 { body(WeeklyEvent.on(week: w).game()) }
        Coast.goHome()
    }
    func testItReadsLikeARealOne() {
        let wind = "(North|Northeast|East|Southeast|South|Southwest|West|Northwest) winds (less than 10 knots|[0-9]+ to [0-9]+ knots)( (becoming [a-z]+|increasing to|diminishing to)( ?(less than 10 knots|[0-9]+ to [0-9]+ knots))?)?\\."
        var seen: Set<String> = []
        every { g in
            let f = g.forecast; XCTAssertEqual(f.periods.count, 3); XCTAssertLessThanOrEqual(f.issued, g.clock); XCTAssertGreaterThan(f.issued, g.clock - 6.7 * 3600)
            XCTAssertEqual(f.zone, g.state.coast == nil ? "Pentwater to Manistee" : g.state.coast == .marquette ? "Marquette to Munising" : EventCoast.of(g.state.coast!)!.zone); XCTAssertEqual(Set(f.periods.map(\.name)).count, 3)
            XCTAssertNotNil(f.stamp.range(of: "^[0-2][0-9][0-5][0-9] (Mon|Tue|Wed|Thu|Fri|Sat|Sun) [A-Z][a-z]{2} [0-9]{1,2}$", options: .regularExpression), f.stamp)
            for p in f.periods {
                XCTAssertNotNil(p.text.range(of: "^" + wind, options: .regularExpression), p.text); XCTAssertTrue(p.text.contains(g.state.kind == .ice ? "Waves omitted" : " Waves "), p.text)
                XCTAssertNil(p.text.range(of: "coast guard|uscg|[0-9]{4}", options: [.regularExpression, .caseInsensitive]), p.text)
            }
            seen.insert(f.headline ?? "none")
        }
        XCTAssertTrue(seen.contains("none") && seen.contains("Small craft advisory"), "\(seen)")
        // The names follow the hour it came out.
        let g = Game(seed: 3, edition: .phone, kind: .sinking); var firsts: [String] = []
        g.state.clock = 5.5 * 3600; while g.state.clock < 30 * 3600 { let n = g.forecast.periods[0].name; if firsts.last != n { firsts.append(n) }; g.state.clock += 600 }
        XCTAssertEqual(firsts, ["Today", "This afternoon", "Tonight", "Rest of tonight", "Today"])
    }
    /// It stays the same until the next one comes out, and looking at it changes nothing in the case.
    func testItHoldsStillAndCostsNothing() {
        every { g in
            let before = g.state, a = g.forecast, _ = g.conditions; XCTAssertEqual(g.forecast, a); XCTAssertEqual(before.random, g.state.random); XCTAssertEqual(before.messages, g.state.messages)
            g.advance(60); let b = g.forecast; if b.issued == a.issued { XCTAssertEqual(a, b) }
        }
    }
    /// In the engine case it says that storms are likely but never when. The radar on the chart shows that, to whoever reads it.
    func testTheStormsHourIsForThePlayerToWorkOut() {
        for s in 0..<30 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .disabled), f = g.forecast
            XCTAssertTrue(f.periods.contains { $0.text.contains("Thunderstorms likely") }); XCTAssertNotNil(f.headline); XCTAssertNotEqual(f.headline, "Gale warning")
        }
    }
    /// Heather, December 31, 2026: "should be no reason to call sector for weather".
    func testNobodyIsAskedForTheWeather() {
        for k in CaseKind.allCases { let g = Game(seed: 1, edition: .phone, kind: k); XCTAssertFalse(g.orders.contains(.forecast), "\(k)") }
    }
    /// Off by something, but not nonsense: the first period's wind is mostly within ten knots of what comes.
    func testItIsUsefulButNotExact() {
        var near = 0, all = 0, exact = 0
        for s in 0..<200 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .overdue), t = g.forecast.periods[0].text, real = g.state.weather.windKnots(g.clock)
            let low = t.contains("winds less") ? 5 : Double(t.components(separatedBy: "winds ")[1].prefix { $0.isNumber })!
            all += 1; if abs(low + 2.5 - real) < 10 { near += 1 }; if abs(low + 2.5 - real) < 2.5 { exact += 1 }
        }
        XCTAssertGreaterThan(near, all * 9 / 10); XCTAssertLessThan(exact, all * 9 / 10)
    }

    /// The tow boat is on the chart from the moment it says yes, at its own dock, with its course ahead of it all the way up.
    func testTheTowBoatIsOnTheChartAllTheWay() throws {
        var towed = 0, came = 0
        for s in 0..<8 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .disabled)
            for _ in 0..<60 where !g.available(.towboat).allowed { if g.state.prompt != nil { g.reply(0) } else { g.advance(10) } }
            guard g.available(.towboat).allowed else { continue }
            g.perform(.towboat); for _ in 0..<60 where g.shownAssets.isEmpty { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            // Now and then it is out on another job.
            if g.state.messages.contains(where: { $0.line == "towboatNo" }) { continue }
            let a = try XCTUnwrap(g.shownAssets.first { $0.kind == .towboat }); came += 1; XCTAssertEqual(a.phase, .getting); XCTAssertLessThan(a.position.distance(to: Tuning.muskegon), 100); XCTAssertEqual(g.note(a), "Getting ready")
            XCTAssertEqual(g.assetCountdowns.first { $0.kind == .towboat }?.position, a.position)
            var last = a, turned = 0.0
            for _ in 0..<6000 where !g.isClosed {
                g.advance(5); if g.state.prompt != nil { g.reply(0) }
                guard let b = g.assets.first(where: { $0.kind == .towboat }), b.phase != .gone else { break }
                guard !g.isClosed else { break }
                XCTAssertTrue(g.shownAssets.contains { $0.kind == .towboat }, "seed \(s) hidden while \(b.phase)")
                XCTAssertLessThan(b.position.distance(to: last.position), 200, "seed \(s) jumps")
                if b.isOut, b.phase == .coming, last.phase == .coming { XCTAssertGreaterThan(g.courseAhead(b).count, 1); XCTAssertEqual(g.courseAhead(b).last, g.story.known.last!.position) }
                if g.tow != nil, last.isOut { turned = max(turned, abs(angleDifference(b.heading, last.heading))); towed += 1 }
                last = b
            }
        }
        XCTAssertGreaterThan(came, 3); XCTAssertGreaterThan(towed, 50)
    }
    func testATowTurnsALittleAtATimeInDeepWater() throws {
        Coast.goHome(); let c = SeaChart.now, from = c.position(latitude: 43.80, longitude: -86.62)
        let way = [Place.harborEntrance + Vec(-900, -300), Place.harborEntrance, Harbor.marina], r = Router.rounded(from: from, way)
        XCTAssertEqual(r.last, way.last); XCTAssertGreaterThan(r.count, way.count)
        for (a, b) in zip([from] + r, r) where a.distance(to: way.last!) > 1500 { XCTAssertTrue(c.isClear(from: a, to: b)) }
        XCTAssertEqual(Router.rounded(from: from, [way[0]]), [way[0]])
        // The line pulls the boat behind round, less than the tower turned and never past it.
        var h = 90.0; for _ in 0..<200 { let n = Towline.pulled(h, toward: 0, by: 5, length: 60); XCTAssertLessThan(n, h); XCTAssertGreaterThanOrEqual(n, 0); h = n }
        XCTAssertLessThan(h, 1)
    }
}
