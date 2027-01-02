import XCTest
@testable import StationCore

/// The radar, the clouds and the airports' reports.
final class SkyTests: XCTestCase {
    override func tearDown() { Coast.goHome() }
    private func at(_ g: Game, _ l: SkyPicture.Layer, across: Double = 200_000) -> SkyPicture { g.skyView.picture(l, .init(around: g.sky.harbor, across: across), at: g.clock) }
    private func every(_ seeds: Range<UInt64>, _ body: (Game) -> Void) {
        for k in CaseKind.allCases { for s in seeds { body(Game(seed: s, edition: .phone, kind: k)) } }
        for k in CaseKind.littleCreek { for s in seeds { body(Game(seed: s, edition: .phone, kind: k, coast: .littlecreek)) } }
        for w in 0..<8 { body(WeeklyEvent.on(week: w).game()) }
    }
    /// For pictures: SKY_DUMP=folder writes a few skies as raw pixels.
    func testDump() throws {
        guard let to = ProcessInfo.processInfo.environment["SKY_DUMP"] else { throw XCTSkip("Only for pictures") }
        func save(_ n: String, _ g: Game, _ l: SkyPicture.Layer) throws {
            let start = Date(), p = g.skyView.picture(l, .init(around: Coast.now.harborView, across: 150_000), at: g.clock)
            try Data(p.bytes).write(to: URL(fileURLWithPath: "\(to)/\(n)-\(l.rawValue).rgba")); print("DUMP", n, l, Clock.text(g.clock), Clock.text(p.time), p.area.side, p.area.middle, Date().timeIntervalSince(start)); g.metars.forEach { print("   ", $0.raw, "|", $0.wind, "|", $0.sky, "|", $0.sight, "|", $0.temperature, "|", $0.short, $0.category.rawValue) }
        }
        let storm = Game(seed: 3, edition: .phone, kind: .disabled), s = storm.state.story!.stormAt
        for (n, before) in [("storm-far", 3.0), ("storm-near", 1.0), ("storm-here", 0.0), ("storm-past", -1.0)] { storm.state.clock = s - before * 3600; for l in SkyPicture.Layer.allCases { try save(n, storm, l) } }
        let tug = Game(seed: 5, edition: .phone, kind: .tug); for l in SkyPicture.Layer.allCases { try save("tug", tug, l) }
        let fog = Game(seed: 5, edition: .phone, kind: .pier); try save("fog-dark", fog, .clouds); fog.state.clock = 9.5 * 3600; try save("fog-day", fog, .clouds)
        for s in 0..<4 as Range<UInt64> { let g = Game(seed: s, edition: .phone, kind: .sinking); for l in SkyPicture.Layer.allCases { try save("sinking\(s)", g, l) } }
    }
    func testReportsReadLikeRealOnes() {
        // Abroad: sight in metres, pressure in hectopascals, and no remarks.
        let metric = "^(SPECI )?(EG|NZ)[A-Z]{2} [0-9]{6}Z [0-9]{5}(G[0-9]{2})?KT [0-9]{4} ([-+]?(TS)?(RA|SN) |TS )?((FG|BR|HZ) )?(NSC|((FEW|SCT|BKN|OVC|VV)[0-9]{3} ?)+) M?[0-9]{2}/M?[0-9]{2} Q(09|10)[0-9]{2}$"
        let form = "^(SPECI )?(K[A-Z]{3}|TJSJ) [0-9]{6}Z (AUTO )?([0-9]{3}[0-9]{2}(G[0-9]{2})?)KT (M1/4|[0-9]{1,2}|[12] [13]/[24]|[13]/[24])SM ([-+]?(TS)?(RA|SN) |TS )?((FG|BR|HZ) )?(CLR|((FEW|SCT|BKN|OVC|VV)[0-9]{3} ?)+) M?[0-9]{2}/M?[0-9]{2} A[23][0-9]{3} RMK AO2$"
        every(0..<6) { g in
            for h in 0..<6 { g.state.clock = g.state.opened + Double(h) * 2700; for m in g.metars {
                XCTAssertNotNil(m.raw.range(of: ["EG", "NZ"].contains(m.station.code.prefix(2)) ? metric : form, options: .regularExpression), m.raw); XCTAssertLessThanOrEqual(m.time, g.clock - 120); XCTAssertGreaterThan(m.time, g.clock - 3900)
                XCTAssertFalse(m.station.code == "KLDM" && m.raw.contains("TS"), "it can't tell thunder"); XCTAssertFalse((m.sky + m.sight).contains("  "))
            } }
        }
    }
    /// What the station can see for itself agrees with what Sector says.
    func testTheStormComesWhenItShould() {
        for s in 0..<20 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .disabled), due = g.state.story!.stormAt, sky = g.sky, h = sky.harbor
            XCTAssertEqual(sky.rain(h, due - 1800).dBZ, 0); XCTAssertGreaterThan((0...6).map { sky.rain(h, due + Double($0) * 300).dBZ }.max()!, 35, "seed \(s)")
            XCTAssertEqual(sky.ahead(h, due, of: due), 0, accuracy: 1)
            g.state.clock = due - 3600; XCTAssertTrue(g.skyView.hasRain(at: g.clock)); XCTAssertFalse(g.metars[0].raw.contains("RA"))
            let after = (1...24).map { n in g.state.clock = due + Double(n) * 300; return g.metars.map(\.raw) }
            XCTAssertTrue(after.contains { $0[0].contains("RA") }, "seed \(s)"); XCTAssertTrue(after.contains { $0[1].contains("TSRA") }, "seed \(s)")
        }
    }
    func testMasonCountyClosesAndManisteeStaysOpen() {
        for s in 0..<20 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .tug), shut = g.state.story!.more!.closes!
            g.state.clock = shut - 60; XCTAssertFalse(g.metars[0].raw.contains("OVC002")); g.state.clock = shut + 1500; XCTAssertTrue(g.metars[0].raw.contains(" 1/2SM ") && g.metars[0].raw.contains("OVC002"), g.metars[0].raw)
            XCTAssertEqual(g.metars[0].category, .lifr); XCTAssertGreaterThanOrEqual(Int(g.metars[1].raw.components(separatedBy: "OVC")[1].prefix(3))!, 8)
        }
    }
    /// Fog shows by daylight and hardly at all by warmth, never on the radar, and always in the harbor's own report.
    func testFog() {
        for s in 0..<8 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .pier), dark = at(g, .clouds), middle = (128 * 256 + 128) * 4 + 3
            XCTAssertTrue(g.skyView.isByWarmth(dark.time)); XCTAssertLessThan(dark.bytes[middle], 40); g.state.clock = 10 * 3600
            XCTAssertGreaterThan(at(g, .clouds).bytes[middle], 150); XCTAssertTrue(at(g, .radar).bytes.allSatisfy { $0 == 0 }); XCTAssertTrue(g.metars[0].raw.contains("1/4SM FG"), g.metars[0].raw)
        }
    }
    /// Shallow rain far from the radar is under its beam, and nothing shows past its range.
    func testTheBeamClimbs() {
        XCTAssertEqual(RadarSite.of(.ludington).beamFeet(over: Coast.ludington.entrance, on: .ludington), 7700, accuracy: 500)
        let g = Game(seed: 5, edition: .phone, kind: .tug), v = g.skyView, c = SeaChart.ludington, r = RadarSite.of(.ludington), o = c.position(latitude: r.latitude, longitude: r.longitude)
        var near = 0, far = 0, past = 0
        for a in 0..<360 { for (km, k) in [(60.0, 0), (330, 1), (480, 2)] { if v.echo(o + Vec.polar(Double(a), km * 1000), g.clock) >= SkyView.least { if k == 0 { near += 1 } else if k == 1 { far += 1 } else { past += 1 } } } }
        XCTAssertGreaterThan(near, 60); XCTAssertEqual(far, 0); XCTAssertEqual(past, 0)
    }
    /// Looking back shows the pictures there were, at their own spacing and never a newer one, and the storm coming nearer in them.
    func testLookingBack() {
        let g = Game(seed: 3, edition: .phone, kind: .disabled), v = g.skyView, due = g.state.story!.stormAt; g.state.clock = due - 1800
        for l in SkyPicture.Layer.allCases {
            let t = v.times(l, at: g.clock, back: 7200); XCTAssertEqual(t.first, v.time(l, at: g.clock)); XCTAssertEqual(t.count, Int(7200 / v.every(l)) + 1)
            for (a, b) in zip(t, t.dropFirst()) { XCTAssertEqual(a - b, v.every(l)) }
            XCTAssertEqual(v.time(l, by: g.clock, at: g.clock), v.time(l, at: g.clock)); XCTAssertEqual(v.time(l, by: t[3], at: g.clock), t[3])
        }
        func far(_ t: Double) -> Double { let s = g.sky; return stride(from: 0.0, through: 200_000, by: 1000).first { s.rain(s.harbor - s.steer * ($0 / s.steer.length), t).dBZ > 30 } ?? .infinity }
        let t = v.times(.radar, at: g.clock, back: 3600); XCTAssertLessThan(far(t.first!) + 20_000, far(t.last!))
        let old = g.metars(by: g.clock - 7200); for (a, b) in zip(old, g.metars) { XCTAssertLessThan(a.time, b.time) }; XCTAssertEqual(g.metars(by: g.clock + 9999), g.metars)
        g.state.clock = 600; XCTAssertEqual(g.metars(by: -6000).count, 2); XCTAssertEqual(Clock.text(-300), "2355")
    }
    /// The wind map is a little old and a little off, and it has the storm's wind where the storm is.
    func testTheWindMap() {
        every(0..<3) { g in
            let v = g.skyView, h = g.sky.harbor, t = v.windTime(at: g.clock)
            XCTAssertGreaterThanOrEqual(g.clock - t, 900); XCTAssertLessThan(g.clock - t, 1800); XCTAssertEqual(v.windTime(by: g.clock, at: g.clock), t); XCTAssertEqual(v.windTime(by: t - 1, at: g.clock), t - 900)
            XCTAssertEqual(v.wind(at: h, taken: t), v.wind(at: h, taken: t))
            var off = 0.0, most = 0.0
            for i in 0..<100 {
                let p = h + Vec(Double(i % 10) * 9000 - 45_000, Double(i / 10) * 9000 - 45_000), b = v.wind(at: p, taken: t); XCTAssertEqual(b.knots % 5, 0); XCTAssertEqual(b.pennants * 50 + b.full * 10 + b.half * 5, b.knots)
                let e = abs(Double(b.knots) - g.state.weather.windKnots(g.sky.when(p, t))); off += e / 100; most = max(most, e)
            }
            XCTAssertGreaterThan(off, 0.5); XCTAssertLessThan(off, 4); XCTAssertLessThan(most, 10)
        }
        every(0..<2) { g in
            let v = g.skyView, t = v.seasTime(at: g.clock); XCTAssertGreaterThanOrEqual(g.clock - t, 1800); XCTAssertLessThan(g.clock - t, 5400); XCTAssertEqual(v.seasTime(by: t - 1, at: g.clock), t - 3600)
            for i in 0..<40 {
                let p = g.sky.harbor + Vec(Double(i) * -2500, 0), n = v.seas(at: p, taken: t); if g.state.kind == .ice { XCTAssertNil(n); continue }
                let real = g.state.weather.seasFeet(g.sky.when(p, t)); XCTAssertEqual(Double(n!), max(real, 1), accuracy: 0.5 + 0.21 * real)
            }
        }
        for s in 0..<6 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .disabled), sky = g.sky, due = g.state.story!.stormAt, v = g.skyView, back = sky.steer * (-1 / sky.steer.length)
            func mean(_ far: Double) -> Double { (0..<9).map { Double(v.wind(at: sky.harbor + back * (far + Double($0) * 4000), taken: due - 5400).knots) }.reduce(0, +) / 9 }
            XCTAssertGreaterThan(mean(110_000), mean(0) + 4, "seed \(s)")
        }
    }
    /// The sea map leaves out the harbor, and nothing of the water off it. These are the places the chart asks about around it at zoom 1.25.
    func testNoSeasInsideTheHarbor() {
        for c in Coast.ID.allCases {
            let g = EventCoast.of(c) != nil ? WeeklyEvent.on(week: WeeklyEvent.coasts.firstIndex(of: c)!).game() : Game(seed: 5, edition: .phone, kind: c == .littlecreek ? .rocks : .kayak, coast: c), v = g.skyView, t = v.seasTime(at: g.clock), here = Coast.now
            XCTAssertNotNil(v.seas(at: here.entrance, taken: t), "\(c)"); XCTAssertNotNil(v.seas(at: here.entrance + here.out * 3000, taken: t), "\(c)")
            guard c == .ludington else { continue }
            XCTAssertNil(v.seas(at: here.station, taken: t))
            var inside = 0, off = 0
            for j in -40...40 { for i in -40...40 {
                let p = Vec((Double(i) + (j.isMultiple(of: 2) ? 0 : 0.5)) * 2048, Double(j) * 2048); guard SeaChart.now.contains(p), SeaChart.now.isWater(p) else { continue }
                if p.distance(to: here.station) < 900 { inside += 1; XCTAssertNil(v.seas(at: p, taken: t), "\(SeaChart.now.coordinate(p))") }
                if p.x < here.entrance.x, p.distance(to: here.entrance) < 2500 { off += 1; XCTAssertNotNil(v.seas(at: p, taken: t)) }
            } }
            XCTAssertEqual(inside, 1); XCTAssertGreaterThan(off, 1)
        }
    }
    /// The water has the station's own readings at the harbor and the maps' farther out, and it changes little by little.
    func testTheWaterFollowsTheMaps() {
        every(0..<2) { g in
            let v = g.skyView, h = g.sky.harbor, w = g.state.weather, a = v.water(at: g.clock), here = a.at(h), far = h + Vec(-60_000, 9000)
            XCTAssertEqual(here.wind.length, w.windKnots(g.clock), accuracy: 0.01); XCTAssertEqual(here.feet, w.seasFeet(g.clock), accuracy: 0.01)
            // Far out it is the map and nothing newer.
            let old = v.water(at: g.clock, back: g.clock - 3600).at(far); XCTAssertEqual(old.feet, max(v.feet(at: far, taken: v.seasTime(by: g.clock - 3600, at: g.clock)), 0.3), accuracy: 0.001)
            var last = a.at(far), lastHome = here
            for i in 1...400 { let b = v.water(at: g.clock + Double(i) * 10), x = b.at(far), y = b.at(h); XCTAssertLessThan((x.wind - last.wind).length, 2.5); XCTAssertLessThan(abs(x.feet - last.feet), 0.6); XCTAssertLessThan((y.wind - lastHome.wind).length, 1); last = x; lastHome = y }
        }
        // Before the storm the water it has reached is rougher than the harbor's.
        for s in 0..<6 as Range<UInt64> {
            let g = Game(seed: s, edition: .phone, kind: .disabled), sky = g.sky, a = g.skyView.water(at: g.state.story!.stormAt - 3600), back = sky.steer * (-1 / sky.steer.length)
            XCTAssertGreaterThan(a.at(sky.harbor + back * 120_000).wind.length, a.at(sky.harbor).wind.length + 4, "seed \(s)")
        }
    }
    /// Looking changes nothing, a picture is a few minutes old, and the same moment always gives the same one.
    func testLookingCostsNothing() {
        every(0..<2) { g in
            let before = g.state, a = at(g, .radar), b = at(g, .clouds); _ = g.metars
            XCTAssertEqual(before, g.state); XCTAssertEqual(a.bytes, at(Game(state: before), .radar).bytes)
            for p in [a, b] { XCTAssertGreaterThanOrEqual(g.clock - p.time, 120); XCTAssertLessThan(g.clock - p.time, 660) }
        }
    }
}
private extension Coast { var harborView: Vec { entrance + Vec(-15000, 0) } }
