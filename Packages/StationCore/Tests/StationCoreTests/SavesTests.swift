import XCTest
@testable import StationCore

/// An update must never clear a case that is being played. `Saves` holds cases written by the code of each build that went
/// to TestFlight. Add new ones with every build, and never change or remove an old one.
final class SavesTests: XCTestCase {
    func testEverySavedCaseFromEveryBuildOpensAndPlaysOn() throws {
        let folder = try XCTUnwrap(Bundle.module.url(forResource: "Saves", withExtension: nil))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
        for b in [1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15, 19, 20, 21, 22, 23] { XCTAssertTrue(files.contains { $0.lastPathComponent.hasPrefix("build-\(b)-") }, "no save from build \(b)") }
        for f in files {
            let name = f.lastPathComponent, s: GameState
            do { s = try JSONDecoder().decode(GameState.self, from: Data(contentsOf: f)) } catch { XCTFail("\(name): \(error)"); continue }
            let g = Game(state: s), at = g.clock, calls = s.messages.count
            XCTAssertFalse(g.isClosed, name); XCTAssertGreaterThan(calls, 0, name)
            XCTAssertEqual(g.state.kind?.rawValue ?? "kayak", String(name.split(separator: "-")[2]), name)
            _ = g.orders; _ = g.suggestion()
            for _ in 0..<30 { g.advance(60) }
            XCTAssertGreaterThan(g.clock, at, name); XCTAssertGreaterThanOrEqual(g.state.messages.count, calls, name)
            for _ in 0..<1800 where !g.isClosed { if g.state.prompt != nil { g.reply(0) }; if g.orders.contains(.suspend) { g.perform(.suspend) }; g.advance(60) }
            XCTAssertNotNil(g.review(), name)
        }
    }
    /// Heather: "Make updates not clear progress." So only an open ice rescue or sick crewman from before build 19 starts again.
    func testOnlyTheSpoiledCasesStartAgain() throws {
        let folder = try XCTUnwrap(Bundle.module.url(forResource: "Saves", withExtension: nil)); var again = Set<String>()
        for f in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter({ $0.pathExtension == "json" }) {
            let s = try JSONDecoder().decode(GameState.self, from: Data(contentsOf: f)), name = f.lastPathComponent
            guard let n = Game.startedAgain(s) else { XCTAssertTrue(!["ice", "tug"].contains(s.kind?.rawValue ?? "") || ["build-19-", "build-20-", "build-21-", "build-22-", "build-23-"].contains { name.hasPrefix($0) }, name); continue }
            again.insert(n.kind!.rawValue); XCTAssertTrue([.ice, .tug].contains(s.kind), name)
            XCTAssertEqual(n.kind, s.kind); XCTAssertEqual(n.seed, s.seed); XCTAssertEqual(n.clock, n.opened, name); XCTAssertNil(Game.startedAgain(n), "only once")
        }
        XCTAssertEqual(again, ["ice", "tug"])
        let g = Game(seed: 5, edition: .radio, kind: .ice); var s = g.state; s.version = 3; s.outcome = .suspended; XCTAssertNil(Game.startedAgain(s), "a finished case stands")
    }
}
