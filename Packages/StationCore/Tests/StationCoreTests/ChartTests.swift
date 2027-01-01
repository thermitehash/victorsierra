import XCTest
@testable import StationCore

/// The part of the chart that is data: its marks, its curves, the old paper, and the shelf where drawn squares are kept.
final class ChartTests: XCTestCase {
    private var root = URL(fileURLWithPath: "/")
    override func setUp() { root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testEveryMarkIsCompleteAndOnItsChart() {
        for c in [Coast.ludington, .marquette, .littlecreek] {
            let all = ChartMark.all(c.id); XCTAssertEqual(Set(all.map(\.id)).count, all.count)
            for m in all {
                XCTAssertFalse(m.source.isEmpty, m.id); XCTAssertFalse(m.name.isEmpty, m.id)
                XCTAssertEqual(m.kind == .light, m.label == nil, m.id); if m.kind != .light { XCTAssertNotNil(m.zoom, m.id); XCTAssertFalse(m.isSmall, m.id) } else if !m.isSmall { XCTAssertNil(m.zoom, m.id) }; XCTAssertTrue(m.offset == nil || m.offset?.count == 2, m.id); XCTAssertTrue(m.side == nil || m.side == "left", m.id)
                for w in ["Coast Guard", "USCG"] { XCTAssertFalse((m.name + (m.label ?? "") + (m.looks ?? "")).contains(w), m.id) }
            }
            // The two lights that the rules know are the first two on the chart.
            XCTAssertEqual(c.lights.prefix(2).map(\.x), [c.farLight.x, c.breakwaterLight.x]); XCTAssertEqual(c.lights.prefix(2).map(\.y), [c.farLight.y, c.breakwaterLight.y])
            XCTAssertEqual(all.first { $0.kind == .light }?.feet, c.farLightFeet); XCTAssertEqual(all.filter { $0.kind == .light }[1].feet, c.breakwaterFeet)
        }
        XCTAssertEqual([Coast.ludington, .marquette, .littlecreek].map(\.lights.count), [22 + 48, 6 + 2, 3 + 10]); XCTAssertEqual(ChartMark.all(.ludington).filter { $0.label != nil }.count, 27)
    }

    // MARK: Lights
    private func light(_ c: Coast.ID, _ id: String) -> ChartMark { ChartMark.all(c).first { $0.id == id }! }
    func testEveryLampAndHornIsComplete() {
        for m in [Coast.ID.ludington, .marquette, .littlecreek].flatMap(ChartMark.all) where m.kind == .light {
            if let l = m.lamp {
                XCTAssertNotNil(m.feet, m.id); XCTAssertEqual(l.period == nil, l.kind == "F", m.id); XCTAssertEqual(l.lit == nil, l.kind == "F", m.id); XCTAssertTrue(l.colors == nil || l.colors?.count == l.lit?.count, m.id)
                if let p = l.period, let lit = l.lit {
                    var end = -1.0; for s in lit { XCTAssertGreaterThan(s[0], end, m.id); end = s[0] + s[1] }; XCTAssertLessThan(end, p, m.id)
                    let share = lit.map { $0[1] }.reduce(0, +) / p
                    switch l.kind { case "Iso": XCTAssertEqual(share, 0.5, m.id); case "Oc": XCTAssertGreaterThan(share, 0.5, m.id); default: XCTAssertLessThan(share, 0.5, m.id) }
                }
            } else { XCTAssertNil(m.horn, m.id); XCTAssertNil(m.short, m.id) }
            if let h = m.horn { XCTAssertLessThan(h.starts.last! + h.length, h.every, m.id) }
        }
    }
    func testLightsKeepTheirRealRhythm() {
        let l = light(.ludington, "ludington-light"); XCTAssertEqual(l.lettering, "Ludington North Breakwater\nIso G 6s 55ft HORN")
        for (t, b) in [(1.5, 1.0), (4.5, 0), (7.5, 1), (10.5, 0)] { XCTAssertEqual(l.lamp!.brightness(at: t), b, "\(t)") }
        let s = light(.ludington, "big-sable-light"); XCTAssertEqual(s.lettering, "F 106ft"); XCTAssertEqual(s.lamp!.brightness(at: 77.7), 1)
        XCTAssertNil(light(.ludington, "little-sable-light").lettering); XCTAssertEqual(light(.ludington, "white-river-light").lettering, "White River")
        let h = light(.ludington, "holland-light").lamp!; XCTAssertEqual([0.5, 5.5].map { h.color(at: $0) }, [.white, .red])
        XCTAssertEqual(light(.ludington, "sturgeon-bay-light").short, "Fl R 2.5s 40ft HORN"); XCTAssertEqual(light(.littlecreek, "cape-henry-light").short, "Mo(U) WR 20s 164ft")
    }
    /// Heather: "Ludington has a red light on the south side of breakwater opening that isn't shown". The first lists were of lighthouses, which leave small lights out.
    func testBothSidesOfAHarborsMouthAreLit() {
        let south = light(.ludington, "ludington-south-breakwater-light"), north = light(.ludington, "ludington-light"); XCTAssertEqual(south.lettering, "Ludington South Breakwater\nFl R 2.5s 30ft")
        XCTAssertLessThan(south.latitude, north.latitude); XCTAssertEqual(south.longitude, north.longitude, accuracy: 0.001)
        // Coming in from the lake or the bay, red is on the right and green on the left. SOURCE: 33 CFR 62.25.
        for (c, pairs) in [(Coast.ID.ludington, [("ludington-light", "ludington-south-breakwater-light"), ("ludington-north-pierhead-light", "ludington-south-pierhead-light"), ("manistee-light", "manistee-south-breakwater-light"), ("pentwater-north-light", "pentwater-south-pierhead-light"), ("portage-lake-north-pierhead-light", "portage-lake-south-pierhead-light"), ("arcadia-1-light", "arcadia-2-light"), ("white-lake-north-pierhead-light", "white-lake-south-pierhead-light"), ("muskegon-north-breakwater-light", "muskegon-light"), ("grand-haven-north-pierhead-light", "grand-haven-light"), ("holland-north-breakwater-light", "holland-south-breakwater-light")]),
                           (.littlecreek, [("little-creek-jetty-3-light", "little-creek-jetty-4-light"), ("little-creek-5-light", "little-creek-jetty-6-light"), ("lynnhaven-inlet-1l-light", "lynnhaven-inlet-2-light"), ("lynnhaven-inlet-3-light", "lynnhaven-inlet-4-light")])] { for (a, b) in pairs {
            let g = light(c, a), r = light(c, b); XCTAssertEqual(g.lamp?.color, .green, a); XCTAssertEqual(r.lamp?.color, .red, b)
            if c == .ludington { XCTAssertGreaterThan(g.latitude, r.latitude, a) } else { XCTAssertGreaterThan(g.longitude, r.longitude, a) }
        } }
        for m in [Coast.ID.ludington, .marquette, .littlecreek].flatMap(ChartMark.all) where m.isSmall {
            XCTAssertEqual(m.kind, .light); XCTAssertTrue(["pole-red", "pole-green", "post-red", "post-green", "tower-red"].contains(m.tower!), m.id); XCTAssertEqual(m.tower!.hasSuffix("red"), m.lamp?.color == .red, m.id); XCTAssertTrue(m.source.contains("number "), m.id)
        }
        XCTAssertEqual(light(.littlecreek, "little-creek-jetty-3-light").short, "Q G 25ft")
        // None stands far from water, and none is in the middle of nowhere.
        for c in [Coast.ludington, .marquette, .littlecreek] { for m in ChartMark.all(c.id) where m.isSmall {
            let p = c.chart.position(latitude: m.latitude, longitude: m.longitude); guard c.chart.contains(p) else { continue }
            XCTAssertTrue((0..<16).contains { k in c.chart.isWater(p + Vec.polar(Double(k) * 22.5, 250)) }, m.id); XCTAssertTrue((0..<32).contains { k in !c.chart.isWater(p + Vec.polar(Double(k) * 11.25, 900)) } || m.id.contains("breakwater") || m.id.contains("shoal"), m.id)
        } }
    }
    func testAHornSoundsItsBlastsOnce() {
        let h = light(.ludington, "ludington-light").horn!, step = 1.0 / 60; XCTAssertEqual(h.starts, [0, 4])
        var began: [Double] = []; for i in 1...(60 * 64) { let t = 7 + Double(i) * step; if h.begins(after: t - step, by: t) { began.append(t) } }
        XCTAssertEqual(began.count, 4); for (a, b) in zip(began, [30.0, 34, 60, 64]) { XCTAssertEqual(a, b, accuracy: 0.02) }
        XCTAssertFalse(h.begins(after: 5, by: 5)); XCTAssertEqual(h.ages(at: 35).count, 2)
    }
    func testAHornsSoundIsCleanAndEndsQuietly() {
        let s = Horn.sound(2), peak = s.map(abs).max()!; XCTAssertEqual(Double(s.count), 3.6 * RadioSound.sampleRate, accuracy: 1)
        XCTAssertGreaterThan(peak, 0.3); XCTAssertLessThan(peak, 1); XCTAssertEqual(s.first!, 0, accuracy: 0.01); XCTAssertEqual(s.last!, 0, accuracy: 0.001)
    }

    // MARK: Curves
    private func file(_ steps: [Int16] = [64, 0, 0, 64]) -> Data {
        var d = Data("VSS1".utf8); func add<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        add(UInt32(2)); add(UInt16(3)); add(UInt16(0)); add(UInt32(3)); add(Int32(-640)); add(Int32(128)); steps.forEach { add($0) }
        add(UInt16(5)); add(UInt16(1)); add(UInt32(2)); add(Int32(0)); add(Int32(0)); add(Int32(64 * 6000)); add(Int32(-32)); return d
    }
    func testCurvesAreReadAndACutFileIsRefused() throws {
        let d = file(), c = try XCTUnwrap(DrawnChart.curves(d)); XCTAssertEqual(c.map(\.kind), [.lake, .grid])
        XCTAssertEqual(c[0].points.map(\.x), [-10, -9, -9]); XCTAssertEqual(c[0].points.map(\.y), [2, 2, 3]); XCTAssertEqual(c[1].points.last?.x, 6000); XCTAssertEqual(c[1].points.last?.y, -0.5)
        for n in 0..<d.count { XCTAssertNil(DrawnChart.curves(d.prefix(n)), "\(n)") }; XCTAssertNil(DrawnChart.curves(d + Data([0]))); XCTAssertNil(DrawnChart.curves(Data(repeating: 255, count: 900)))
        XCTAssertNotNil(DrawnChart.curves((Data([9, 9, 9]) + d).dropFirst(3)), "a slice reads like a file")
    }
    func testSquaresAreDrawnFromTheHarborOutward() throws {
        let j = #"{"note":"","x":-768,"y":-1536,"width":6144,"height":6912,"version":"a","hillsAcross":2,"hills":[[1,2],[2,2]],"drawn":[[3,0,0,1],[2,2,4,0],[3,9,9,0],[2,3,4,0]]}"#
        let s = try JSONDecoder().decode(DrawnChart.Sheet.self, from: Data(j.utf8)); XCTAssertEqual(s.drawn.count, 4); XCTAssertEqual(s.drawn[ChartSquare(level: 3, column: 0, row: 0)], true); XCTAssertEqual(s.hills[[2, 2]], 1)
        let p = s.place(ChartSquare(level: 2, column: 2, row: 4)); XCTAssertEqual(p.x, 0); XCTAssertEqual(p.y, 0); XCTAssertEqual(p.side, 384)
        XCTAssertEqual(s.order(fromX: 190, y: 190).first, ChartSquare(level: 2, column: 2, row: 4)); XCTAssertEqual(s.order(fromX: 190, y: 190).last, ChartSquare(level: 3, column: 9, row: 9)); XCTAssertEqual(s.order(fromX: 1800, y: 1800).first, ChartSquare(level: 3, column: 9, row: 9))
    }

    // MARK: Paper
    /// Read off pictures of the browser's own noise, the one the picture squares were drawn with.
    func testThePaperIsTheSameAsInThePictures() {
        for (x, y, v) in [(686, -452, 80), (258, -147, 55), (37, -172, 91), (442, -114, 56), (2354, 3277, 112), (2864, 3079, 80), (2840, 3418, 53), (3003, 3614, 88), (-586, -1332, 43), (-77, -809, 49), (-446, -1403, 43), (-524, -841, 71)] as [(Double, Double, Double)] { XCTAssertEqual(Double(OldPaper.shared.stain(x, y)) / 0.42 * 255, v, accuracy: 1.6, "\(x) \(y)") }
    }
    func testSquaresOfPaperMeetWithoutASeam() {
        func square(_ x: Double, _ side: Int) -> [UInt8] { var p = [UInt8](repeating: 236, count: side * side * 4); p.withUnsafeMutableBufferPointer { OldPaper.shared.finish($0.baseAddress!, side: side, x: x, y: -40, scale: 3) }; return p }
        let a = square(-384 - 2 / 3.0, 200), b = square(-384 - 2 / 3.0 + 50, 200)      // the second starts 150 pixels into the first
        var worst = 0; for j in 0..<200 { for i in 0..<50 { for c in 0..<3 { worst = max(worst, abs(Int(a[(j * 200 + i + 150) * 4 + c]) - Int(b[(j * 200 + i) * 4 + c]))) } } }
        XCTAssertLessThanOrEqual(worst, 1)
        let mean = a.enumerated().filter { $0.offset % 4 == 0 }.map { Double($0.element) }.reduce(0, +) / 40000; XCTAssertGreaterThan(mean, 215); XCTAssertLessThan(mean, 250)
    }

    // MARK: Shelf
    private let squares = [ChartSquare(level: 2, column: 1, row: 1), ChartSquare(level: 3, column: 10, row: 4), ChartSquare(level: 3, column: 1, row: 14)]
    func testAnEventDoesNotReplaceTheStationsChart() throws {
        let s = ChartShelf(root: root), home = try s.open("ludington", version: "1", use: .station); for q in squares { try ChartShelf.save(Data([1]), as: q, in: home) }
        let away = try s.open("marquette", version: "1", use: .event); try ChartShelf.save(Data([1]), as: squares[0], in: away)
        XCTAssertEqual(ChartShelf.missing(squares, in: home), []); XCTAssertEqual(ChartShelf.missing(squares, in: away), Array(squares.dropFirst()))
        // The next event's place takes the last one's room. The station's is still whole, also after the app was closed.
        _ = try s.open("littlecreek", version: "1", use: .event); XCTAssertFalse(FileManager.default.fileExists(atPath: away.path)); XCTAssertEqual(ChartShelf.missing(squares, in: try ChartShelf(root: root).open("ludington", version: "1", use: .station)), [])
        // A new station does replace it.
        let new = try s.open("littlecreek", version: "1", use: .station); XCTAssertFalse(FileManager.default.fileExists(atPath: home.path)); XCTAssertEqual(ChartShelf.missing(squares, in: new), squares)
    }
    func testAnInterruptedChartGoesOnWhereItStopped() throws {
        let s = ChartShelf(root: root); try ChartShelf.save(Data([1]), as: squares[1], in: s.open("ludington", version: "1", use: .station))
        XCTAssertEqual(ChartShelf.missing(squares, in: try s.open("ludington", version: "1", use: .station)), [squares[0], squares[2]])
        // Everything was cleared away: it is all drawn again.
        try FileManager.default.removeItem(at: root); XCTAssertEqual(ChartShelf.missing(squares, in: try s.open("ludington", version: "1", use: .station)), squares)
    }
    func testAFileThatWasCutOffIsFound() throws {
        let f = try ChartShelf(root: root).open("ludington", version: "1", use: .station), u = ChartShelf.file(squares[0], in: f); XCTAssertFalse(ChartShelf.isWhole(u))
        try ChartShelf.save(Data(repeating: 7, count: 500), as: squares[0], in: f); XCTAssertTrue(ChartShelf.isWhole(u)); let all = try Data(contentsOf: u)
        for n in [0, 5, 12, 300, all.count - 1] { try all.prefix(n).write(to: u); XCTAssertFalse(ChartShelf.isWhole(u), "\(n)") }
    }
    func testAnUpdatedChartIsDrawnAgainAndTheOldOneCleared() throws {
        let s = ChartShelf(root: root), old = try s.open("ludington", version: "1", use: .station); try ChartShelf.save(Data([1]), as: squares[0], in: old)
        let new = try s.open("ludington", version: "2", use: .station); XCTAssertEqual(ChartShelf.missing(squares, in: new), squares); XCTAssertFalse(FileManager.default.fileExists(atPath: old.path))
        // A square of the old one that was still being drawn doesn't bring its folder back.
        XCTAssertThrowsError(try ChartShelf.save(Data([1]), as: squares[1], in: old)); XCTAssertFalse(FileManager.default.fileExists(atPath: old.path))
    }
}
