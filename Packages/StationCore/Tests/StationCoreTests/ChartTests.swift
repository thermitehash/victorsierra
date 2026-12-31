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
                XCTAssertEqual(m.kind == .light, m.label == nil, m.id); XCTAssertEqual(m.kind == .light, m.zoom == nil, m.id); XCTAssertTrue(m.offset == nil || m.offset?.count == 2, m.id); XCTAssertTrue(m.side == nil || m.side == "left", m.id)
                for w in ["Coast Guard", "USCG"] { XCTAssertFalse((m.name + (m.label ?? "") + (m.looks ?? "")).contains(w), m.id) }
            }
            // The two lights that the rules know are the first two on the chart.
            XCTAssertEqual(c.lights.prefix(2).map(\.x), [c.farLight.x, c.breakwaterLight.x]); XCTAssertEqual(c.lights.prefix(2).map(\.y), [c.farLight.y, c.breakwaterLight.y])
            XCTAssertEqual(all.first { $0.kind == .light }?.feet, c.farLightFeet); XCTAssertEqual(all.filter { $0.kind == .light }[1].feet, c.breakwaterFeet)
        }
        XCTAssertEqual([Coast.ludington, .marquette, .littlecreek].map(\.lights.count), [20, 6, 2]); XCTAssertEqual(ChartMark.all(.ludington).filter { $0.label != nil }.count, 27)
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
