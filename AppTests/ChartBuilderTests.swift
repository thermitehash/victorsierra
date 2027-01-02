import CoreGraphics
import StationCore
import XCTest
@testable import VictorSierra

/// The squares of the chart that the phone draws by itself, and how it keeps them.
@MainActor
final class ChartBuilderTests: XCTestCase {
    private var root = URL.temporaryDirectory
    override func setUp() async throws { root = URL.temporaryDirectory.appending(path: UUID().uuidString) }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    private func ink(_ c: Coast.ID) throws -> ChartInk {
        let p = Ground.prefix(c), sea = try XCTUnwrap(Bundle.main.url(forResource: p + "sea", withExtension: "bin")), hills = Bundle.main.url(forResource: p + "hills", withExtension: "heic")        // Auckland has none
        return try XCTUnwrap(ChartInk(try XCTUnwrap(Ground.sheets[c]), sea: sea, hills: hills))
    }
    /// The mean color of every cell when a picture is cut in so many each way, 0 to 255. What the eye takes in, without the grain.
    private func cells(_ i: CGImage, _ n: Int, _ part: CGRect? = nil) throws -> [Double] {
        let j = try XCTUnwrap(part.map { i.cropping(to: $0) } ?? i), w = j.width, h = j.height; var d = [UInt8](repeating: 0, count: w * h * 4)
        let c = try XCTUnwrap(CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        c.draw(j, in: CGRect(x: 0, y: 0, width: w, height: h)); let rows = min(n, h), columns = min(n, w); var sum = [Double](repeating: 0, count: rows * columns * 3), count = sum
        d.withUnsafeBufferPointer { d in for y in 0..<h { for x in 0..<w { let k = (y * rows / h * columns + x * columns / w) * 3; for q in 0..<3 { sum[k + q] += Double(d[(y * w + x) * 4 + q]); count[k + q] += 1 } } } }
        return zip(sum, count).map { $0 / $1 }
    }
    private func apart(_ a: [Double], _ b: [Double]) -> (mean: Double, most: Double) { let d = zip(a, b).map { abs($0 - $1) }; return (d.reduce(0, +) / Double(d.count), d.max() ?? 0) }

    /// Eight squares as pictures from before, drawn by the tool: deep water, both shallower tints, hills and inland lakes.
    func testDrawnSquaresLookLikeThePicturesTheyReplace() throws {
        for (c, l, x, y) in [(Coast.ID.ludington, 3, 18, 4), (.ludington, 3, 13, 8), (.ludington, 2, 9, 5), (.ludington, 2, 11, 16), (.littlecreek, 3, 8, 10), (.littlecreek, 3, 6, 6), (.marquette, 3, 1, 1), (.marquette, 3, 1, 5)] {
            let t = Tile(coast: c, level: l, column: x, row: y); XCTAssertTrue(t.isDrawn, t.name)
            let u = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "before-" + t.name, withExtension: "webp"), t.name), before = try XCTUnwrap(ChartInk.picture(u)), ink = try ink(c), t0 = ContinuousClock.now, now = try XCTUnwrap(ink.draw(t.square)), t1 = ContinuousClock.now
            XCTAssertEqual(now.width, ChartSquare.pixels); let packed = try XCTUnwrap(ChartInk.packed(now)), t2 = ContinuousClock.now, d = apart(try cells(before, 48), try cells(now, 48))
            print("CHART \(t.name): apart \(String(format: "%.2f", d.mean)) on average, \(String(format: "%.1f", d.most)) at most, \(packed.count / 1000) KB, drawn in \(String(format: "%.2f", (t1 - t0) / .seconds(1))) s, packed in \(String(format: "%.2f", (t2 - t1) / .seconds(1))) s")
            add(pair(t.name, before, now)); XCTAssertLessThan(d.mean, 2, t.name); XCTAssertLessThan(d.most, 22, t.name)
        }
    }
    private func pair(_ name: String, _ a: CGImage, _ b: CGImage) -> XCTAttachment {
        let i = UIGraphicsImageRenderer(size: CGSize(width: 1160, height: 578)).image { _ in UIImage(cgImage: a).draw(in: CGRect(x: 0, y: 0, width: 578, height: 578)); UIImage(cgImage: b).draw(in: CGRect(x: 582, y: 0, width: 578, height: 578)) }
        // Into the log too, for machines that can't open the results.
        if ProcessInfo.processInfo.environment["SHOW_PAIRS"] != nil, let j = i.jpegData(compressionQuality: 0.6) { print("SHOT pair-\(name) \(j.base64EncodedString())") }
        let x = XCTAttachment(image: i); x.name = "\(name), picture and drawing"; x.lifetime = .keepAlways; return x
    }
    /// Along every place where a drawn square meets a picture, the last strip of one matches the first strip of the other.
    func testNoSeamShowsBesideTheCoast() throws {
        for c in [Coast.ID.ludington, .marquette, .littlecreek, .sanjuan, .falmouth, .auckland] {
            let sheet = try XCTUnwrap(Ground.sheets[c]), ink = try ink(c), n = ChartSquare.pixels; var seams = 0, worst = (0.0, ""), all = 0.0
            for s in sheet.order(fromX: 0, y: 0) {
                let sides = [(1, 0), (-1, 0), (0, 1), (0, -1)].map { ($0, Tile(coast: c, level: s.level, column: s.column + $0.0, row: s.row + $0.1)) }.filter { !$0.1.isDrawn && $0.1.isThere }
                guard !sides.isEmpty else { continue }
                let mine = try XCTUnwrap(ink.draw(s))
                for ((dx, dy), t) in sides {
                    guard let u = Bundle.main.url(forResource: t.name, withExtension: "heic"), let other = ChartInk.picture(u), other.width == n else { continue }
                    // The 4 pixels that both squares hold.
                    func strip(_ far: Bool) -> CGRect { dx != 0 ? CGRect(x: far ? n - 4 : 0, y: 0, width: 4, height: n) : CGRect(x: 0, y: far ? n - 4 : 0, width: n, height: 4) }
                    func part(_ i: CGImage, _ far: Bool) throws -> [Double] { let j = try XCTUnwrap(i.cropping(to: strip(far))); return try bands(j) }
                    let d = apart(try part(mine, dx + dy > 0), try part(other, dx + dy < 0)); seams += 1; all += d.mean
                    if d.mean > 3.5 { print("CHART seam \(String(format: "%.1f", d.mean)): \(Tile(coast: c, square: s).name) and \(t.name)"); if d.mean > 5 { add(pair("seam-\(t.name)", mine, other)) } }
                    if d.mean > worst.0 { worst = (d.mean, "\(Ground.prefix(c))\(s.level)-\(s.column)-\(s.row) and \(t.name)") }
                }
            }
            print("CHART seams of \(c.rawValue): \(seams) looked at, \(String(format: "%.2f", all / Double(max(seams, 1)))) apart on average, worst \(String(format: "%.2f", worst.0)) at \(worst.1)")
            XCTAssertGreaterThan(seams, 3); XCTAssertLessThan(worst.0, 5, worst.1)
        }
    }
    /// Mean colors of 24 pieces along a strip.
    private func bands(_ i: CGImage) throws -> [Double] {
        let w = i.width, h = i.height, long = max(w, h); var sum = [Double](repeating: 0, count: 72)
        for k in 0..<24 { let a = k * long / 24, b = (k + 1) * long / 24, r = w > h ? CGRect(x: a, y: 0, width: b - a, height: h) : CGRect(x: 0, y: a, width: w, height: b - a); let m = try cells(i, 1, r); for q in 0..<3 { sum[k * 3 + q] = m[q] } }
        return sum
    }

    // MARK: Keeping them

    private func saved(_ use: String) -> [String: Int] {
        var all: [String: Int] = [:]; let f = FileManager.default
        for d in (try? f.contentsOfDirectory(atPath: root.appending(path: use).path)) ?? [] { all[String(d.prefix { $0 != "-" })] = ((try? f.contentsOfDirectory(atPath: root.appending(path: use).appending(path: d).path)) ?? []).filter { $0.hasSuffix(".heic") }.count }
        return all
    }
    private func count(_ c: Coast.ID) -> Int { Ground.sheets[c]!.drawn.count }

    /// The whole life of the charts: a station, an event in the middle of it, an app that is closed halfway, and a move.
    func testTheStationsChartStaysThroughAnEventAndGoesWithTheStation() async throws {
        let first = ChartBuilder(root: root); await first.want(station: .littlecreek)
        // Closed halfway: another start goes on with what is missing.
        while (saved("station")["littlecreek"] ?? 0) < 12 { try await Task.sleep(for: .milliseconds(30)) }
        await first.stop(); let half = saved("station")["littlecreek"]!; XCTAssertLessThan(half, count(.littlecreek))
        let b = ChartBuilder(root: root); await b.want(station: .littlecreek); await b.want(station: .littlecreek, playing: .marquette); await b.finish()
        XCTAssertEqual(saved("station"), ["littlecreek": count(.littlecreek)]); XCTAssertEqual(saved("event"), ["marquette": count(.marquette)])
        let r = await b.reports; print("CHART times: \(r.map { "\($0.coast.rawValue) \($0.squares) squares \(String(format: "%.1f", $0.seconds)) s" })")
        XCTAssertLessThanOrEqual(r.filter { $0.coast == .littlecreek }.map(\.squares).max() ?? 0, count(.littlecreek) - half, "nothing is drawn twice")
        // Back from the event, and into it again: nothing to do.
        await b.want(station: .littlecreek); await b.want(station: .littlecreek, playing: .marquette); await b.finish(); let again = await b.reports; XCTAssertEqual(again, r)
        // The event's place becomes the station: its chart moves over, and the old station's goes.
        await b.want(station: .marquette); await b.finish(); XCTAssertEqual(saved("station"), ["marquette": count(.marquette)]); XCTAssertEqual(saved("event"), [:])
        let last = await b.reports; XCTAssertEqual(last, r, "nothing had to be drawn")
    }
    func testABadFileIsDrawnAgain() async throws {
        let b = ChartBuilder(root: root); await b.want(station: .littlecreek); await b.stop()
        let t = Tile(coast: .littlecreek, level: 3, column: 8, row: 10), one = await b.picture(t); XCTAssertEqual(one?.image.width, ChartSquare.pixels)
        let f = try XCTUnwrap(try FileManager.default.contentsOfDirectory(at: root.appending(path: "station"), includingPropertiesForKeys: nil).first), u = ChartShelf.file(t.square, in: f)
        try await size(of: u, over: 10000)
        for bad in [Data(), Data([1, 2, 3]), try Data(contentsOf: u).prefix(2000)] {
            try bad.write(to: u); let i = await b.picture(t); XCTAssertEqual(i?.image.width, ChartSquare.pixels); try await size(of: u, over: 10000)
        }
        // Cleared away while the app runs: the window still gets its square.
        try FileManager.default.removeItem(at: root); let i = await b.picture(t); XCTAssertEqual(i?.image.width, ChartSquare.pixels)
    }
    /// The picture comes before its file, so the file may need a moment.
    private func size(of u: URL, over n: Int) async throws {
        for _ in 0..<200 { if let d = try? Data(contentsOf: u), d.count > n { try await Task.sleep(for: .milliseconds(60)); return }; try await Task.sleep(for: .milliseconds(25)) }; XCTFail("\(u.lastPathComponent) was not kept")
    }
    /// An app with another chart starts over the files of the last one, whole or not. Only the new chart is left.
    func testAnUpdatedAppClearsTheOldChart() async throws {
        let old = try ChartShelf(root: root).open("littlecreek", version: "before-0", use: .station), square = Ground.sheets[.littlecreek]!.drawn.keys.first!
        try ChartShelf.save(Data([1, 2, 3]), as: square, in: old)
        let b = ChartBuilder(root: root); await b.want(station: .littlecreek); await b.finish()
        XCTAssertFalse(FileManager.default.fileExists(atPath: old.path)); XCTAssertEqual(saved("station"), ["littlecreek": count(.littlecreek)])
        let r = await b.reports; XCTAssertEqual(r.map(\.squares), [count(.littlecreek)])
        var bytes = 0; for f in FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey])! { bytes += (try? (f as! URL).resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 }
        print("CHART littlecreek takes \(bytes / 1_000_000) MB on the phone"); XCTAssertLessThan(bytes, 40_000_000)
    }
    /// The phone fills up in the middle. What was kept stays, the window is still served, and the next start with room goes on.
    func testThePhoneFillsUpHalfway() async throws {
        let b = ChartBuilder(root: root); await b.want(station: .littlecreek)
        while (saved("station")["littlecreek"] ?? 0) < 8 { try await Task.sleep(for: .milliseconds(30)) }
        let f = try XCTUnwrap(try FileManager.default.contentsOfDirectory(at: root.appending(path: "station"), includingPropertiesForKeys: nil).first)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: f.path); await b.finish(); let half = saved("station")["littlecreek"]!
        XCTAssertLessThan(half, count(.littlecreek)); let r = await b.reports; XCTAssertTrue(r.isEmpty)
        let missing = try XCTUnwrap(ChartShelf.missing(Array(Ground.sheets[.littlecreek]!.drawn.keys), in: f).first), i = await b.picture(Tile(coast: .littlecreek, square: missing)); XCTAssertEqual(i?.image.width, ChartSquare.pixels)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: f.path)
        let next = ChartBuilder(root: root); await next.want(station: .littlecreek); await next.finish(); XCTAssertEqual(saved("station"), ["littlecreek": count(.littlecreek)])
    }
    /// Nothing can be saved, as on a full phone: the window is still served, and the rest isn't drawn for nothing.
    func testAFullPhoneStillShowsTheChart() async throws {
        try Data([1]).write(to: root)        // a file where the folder should be
        let b = ChartBuilder(root: root); await b.want(station: .littlecreek); await b.finish(); let r = await b.reports; XCTAssertTrue(r.isEmpty)
        let i = await b.picture(Tile(coast: .littlecreek, level: 3, column: 8, row: 10)); XCTAssertEqual(i?.image.width, ChartSquare.pixels)
    }
    /// Stations changed quickly, with turns that arrive out of order.
    func testOnlyTheLastStationCounts() async throws {
        let b = ChartBuilder(root: root)
        for (n, c) in [Coast.ID.ludington, .marquette, .littlecreek, .ludington, .marquette].enumerated() { await b.want(station: c, turn: n + 1) }
        await b.want(station: .ludington, turn: 2); try await Task.sleep(for: .milliseconds(300)); await b.want(station: .littlecreek, turn: 6); await b.finish()
        XCTAssertEqual(saved("station"), ["littlecreek": count(.littlecreek)]); XCTAssertEqual(saved("event"), [:])
    }
    /// Away and straight back while squares are being drawn, and a move to the place of an event that isn't drawn yet. A square that lost its folder on the way must not look like a full phone.
    func testThereAndBackInTheMiddle() async throws {
        let b = ChartBuilder(root: root)
        for wait in [40, 90, 150, 260] {
            await b.want(station: .littlecreek); try await Task.sleep(for: .milliseconds(wait)); await b.want(station: .marquette); try await Task.sleep(for: .milliseconds(wait / 3))
        }
        await b.want(station: .littlecreek); await b.finish(); XCTAssertEqual(saved("station"), ["littlecreek": count(.littlecreek)])
        await b.want(station: .littlecreek, playing: .marquette); while (saved("event")["marquette"] ?? 0) < 6 { try await Task.sleep(for: .milliseconds(20)) }
        await b.want(station: .marquette); await b.finish(); XCTAssertEqual(saved("station"), ["marquette": count(.marquette)]); XCTAssertEqual(saved("event"), [:])
    }
    /// While the whole chart is being drawn, a picture of the coast that the window needs still comes quickly.
    func testTheCoastDoesNotWaitForTheDrawing() async throws {
        let b = ChartBuilder(root: root); await b.want(station: .littlecreek); while (saved("station")["littlecreek"] ?? 0) < 3 { try await Task.sleep(for: .milliseconds(20)) }
        let names = Tile.pictures.filter { $0.hasPrefix("littlecreek-chart-3") || $0.hasPrefix(Ground.prefix(.littlecreek) + "chart-3") }.sorted().prefix(12); XCTAssertEqual(names.count, 12)
        func time(_ b: ChartBuilder) async throws -> [Double] {
            var all: [Double] = []
            for n in names { let u = try XCTUnwrap(Bundle.main.url(forResource: n, withExtension: "heic")), t = ContinuousClock.now, i = await b.picture(at: u); XCTAssertNotNil(i); all.append((ContinuousClock.now - t) / .seconds(1)) }
            return all.sorted()
        }
        let busy = try await time(b); await b.stop(); let calm = try await time(b)
        print("CHART coast squares: \(String(format: "%.3f", busy[6])) s and at most \(String(format: "%.3f", busy[11])) s while drawing, \(String(format: "%.3f", calm[6])) s otherwise"); XCTAssertLessThan(busy[6], max(1, calm[6] * 5))
    }
    /// The game asks for the right charts: the event's when it opens, and the new station's after a move.
    func testTheGameAsksForItsCharts() async throws {
        let b = ChartBuilder(root: root); var s = Store(); s.folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let m = GameModel(store: s, arguments: [], charts: b)
        func wanted(_ use: String, _ c: String) async throws { for _ in 0..<100 { if saved(use)[c] != nil { return }; try await Task.sleep(for: .milliseconds(50)) }; XCTFail("\(c) was never begun as \(use): \(saved("station")) \(saved("event"))") }
        try await wanted("station", "ludington"); m.playEvent(m.thisWeek); try await wanted("event", m.event.coast.rawValue); XCTAssertNotNil(saved("station")["ludington"]); await b.stop()
    }
}
