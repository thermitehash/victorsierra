import AVFoundation
import XCTest
import StationCore
@testable import VictorSierra

@MainActor
final class StormAppTests: XCTestCase {
    private func store() -> Store { Store(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)) }
    private func run(_ d: StormDesk, until done: () -> Bool) { var n = Date().addingTimeInterval(60); for _ in 0..<20_000 where !done() { n += 60; d.tick(n, 0.25) } }

    func testItIsPlayedAsPracticeInTestCopies() throws {
        let s = store(), m = GameModel(store: s, arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek), "this week it counts")
        m.openCareer(.special(.novemberStorm)); XCTAssertEqual(m.careerKeys(.special(.novemberStorm)).map(\.id), ["back", "go"])
        m.playStorm(isScored: true); XCTAssertNil(m.storm, "it only counts in its own week")
        m.playStorm(isScored: false); let d = try XCTUnwrap(m.storm); XCTAssertEqual(d.page, .intro); d.tick(Date().addingTimeInterval(60), 0.25); XCTAssertEqual(d.clock, StormGame.opens, "time waits for BEGIN")
        d.begin(); XCTAssertEqual(d.rate, .live); d.pressReply(); XCTAssertEqual(d.page, .reply); d.reply(0); XCTAssertEqual(d.page, .log)
        d.give(.plane); let calls = d.messages; m.closeStorm(); XCTAssertNil(m.storm); XCTAssertEqual(m.screen, .career(.special(.novemberStorm)))
        // It waits where it was left, also after the app is closed.
        let again = GameModel(store: s, arguments: []); again.playStorm(isScored: false); let e = try XCTUnwrap(again.storm); XCTAssertEqual(e.messages, calls); XCTAssertEqual(e.page, .log)
        e.give(.suspend); XCTAssertEqual(e.page, .log, "nothing to suspend yet")
    }
    func testAWholeCaseLeavesNoTrace() throws {
        let s = store(), m = GameModel(store: s, arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek))
        m.playStorm(isScored: false); let d = try XCTUnwrap(m.storm); d.begin(); d.give(.plane)
        d.setRate(.fast); d.setRate(.fast)
        run(d) { d.game.asksForArea != nil || d.review != nil }
        XCTAssertEqual(d.game.asksForArea, .plane); d.reply(0); XCTAssertEqual(d.page, .area)
        d.moveArea(to: StormChart.shared.place("Sault Ste. Marie") + Vec(-3000, -8000)); XCTAssertFalse(d.canSendArea); d.moveArea(to: StormGame.lastKnown); d.sendArea(); XCTAssertEqual(d.page, .log)
        XCTAssertEqual(d.game.state.crews[.plane]?.area?.center, StormGame.lastKnown)
        d.give(.suspend); XCTAssertEqual(d.page, .suspend, "it asks first"); d.give(.suspend); let r = try XCTUnwrap(d.review); XCTAssertEqual(d.rate, .paused)
        XCTAssertEqual(r.items.reduce(0) { $0 + $1.outOf }, 100); m.closeStorm()
        XCTAssertNil(s.loadStorm()); XCTAssertTrue(m.career.records.isEmpty); XCTAssertTrue(m.eventLog.tries.isEmpty); XCTAssertEqual(m.screen, .career(.special(.novemberStorm)))
    }
    func testSpeedWaitsForQuestions() throws {
        let m = GameModel(store: store(), arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek)); m.playStorm(isScored: false); let d = try XCTUnwrap(m.storm); d.begin(); d.setRate(.fast)
        let later = Date().addingTimeInterval(600); XCTAssertNotNil(d.prompt); XCTAssertEqual(d.pace(later), .live); d.setRate(.fast); XCTAssertEqual(d.pace(later), .fast, "pressed again, it goes on without the answer"); XCTAssertEqual(d.pace(Date()), .live, "the call is still being read")
        m.leave(); XCTAssertEqual(d.rate, .paused); m.resume(); XCTAssertEqual(d.rate, .fast)
    }
    func testTheChartFillsItsWindow() {
        let c = StormChart.shared
        for s in [CGSize(width: 522, height: 368), CGSize(width: 570, height: 402), CGSize(width: 380, height: 375)] {
            var v = StormView.start(s); XCTAssertTrue(CGRect(origin: .zero, size: s).contains(v.point(StormGame.lastKnown, s))); XCTAssertTrue(CGRect(origin: .zero, size: s).contains(v.point(c.place("Sault Ste. Marie"), s)), "\(s)")
            for m in [1.0, 100, 9999] { for x in [-1e6, 1e6] { v.metres = m; v.center = Vec(x, x); v.settle(s); let a = v.place(.zero, s), b = v.place(CGPoint(x: s.width, y: s.height), s); XCTAssertGreaterThanOrEqual(a.x, -1); XCTAssertLessThanOrEqual(a.y, c.height + 1); XCTAssertLessThanOrEqual(b.x, c.width + 1); XCTAssertGreaterThanOrEqual(b.y, -1) } }
        }
    }
    func testAStormThatCannotBeReadIsSetAside() throws {
        let s = store(), m = GameModel(store: s, arguments: []); try XCTSkipIf(m.isStorm(m.thisWeek)); m.playStorm(isScored: false); m.storm?.begin(); m.closeStorm()
        let f = s.folder.appending(path: "storm.json"); try Data("not a case".utf8).write(to: f); XCTAssertNil(s.loadStorm())
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: s.folder.path).contains { $0.hasPrefix("unread-storm-") })
    }
    /// A build without the recordings has no music, and then the settings don't offer any. What plays when is tested in `StormTests`.
    func testEveryPartOfTheMusicCanBePlayed() throws {
        try XCTSkipUnless(StormMusic.isThere, "the music isn't in the public repository")
        for s in StormScore.Section.allCases { let f = try AVAudioFile(forReading: XCTUnwrap(StormMusic.file(s))); XCTAssertEqual(Double(f.length) / f.processingFormat.sampleRate, StormScore.lead + s.loop + StormScore.tail, accuracy: 0.06, s.rawValue) }
    }
    /// A tone of its own stands in for each recording, so the whole way to the speaker is tested without them.
    func testTheMusicIsHeardAndChanges() async throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)), tones: [StormScore.Section: Double] = [.quiet: 440, .building: 1000, .rising: 1500, .peak: 2000, .aftermath: 3000]
        var sounds: [StormScore.Section: AVAudioPCMBuffer] = [:]
        for (s, hz) in tones {
            let n = Int((StormScore.lead + s.loop + s.tail) * 44100), b = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))); b.frameLength = AVAudioFrameCount(n)
            for c in 0..<2 { for i in 0..<n { b.floatChannelData![c][i] = Float(0.5 * sin(2 * .pi * hz * Double(i) / 44100)) } }; sounds[s] = b
        }
        let g = StormGame(year: 2027), m = StormMusic(sounds: sounds), ear = Ear(Array(tones.values)); defer { m.stop() }
        m.follow(g.state, plays: true, volume: 1); try XCTSkipUnless(m.engine.isRunning, "no sound on this machine")
        m.engine.mainMixerNode.installTap(onBus: 0, bufferSize: 4096, format: nil) { b, _ in ear.hear(b) }
        func waits(for hz: Double, _ seconds: Double) async throws -> Bool {
            for _ in 0..<Int(seconds * 20) { m.follow(g.state, plays: true, volume: 1); if ear.loudest == hz { return true }; try await Task.sleep(for: .milliseconds(50)) }; return false
        }
        let first = try await waits(for: 440, 10); try XCTSkipUnless(first || ear.count > 0, "this machine's speaker never ran"); XCTAssertTrue(first, "the quiet part")
        g.give(.plane); let second = try await waits(for: 1000, 10); XCTAssertTrue(second, "help is ordered")
        while !g.state.messages.contains(where: { $0.line == "mayday" }) { g.advance(30) }; let third = try await waits(for: 1500, 10); XCTAssertTrue(third, "the Mayday")
        let fourth = try await waits(for: 2000, 24); XCTAssertTrue(fourth, "the peak follows by itself")
        // There is nothing to suspend until the search is under way.
        while g.state.clock < 20 * 3600 { g.advance(30) }; g.give(.suspend); XCTAssertNotNil(g.state.closed)
        for _ in 0..<100 { m.follow(g.state, plays: true, volume: 1); try await Task.sleep(for: .milliseconds(50)) }; XCTAssertFalse(m.engine.isRunning, "the case is closed")
    }
}
/// Which of some tones is the loudest in what reaches the speaker. It is called from the sound thread.
private final class Ear: @unchecked Sendable {
    private let lock = NSLock(), tones: [Double]; private var best: Double?, heard = 0
    init(_ t: [Double]) { tones = t }
    var loudest: Double? { lock.withLock { best } }
    var count: Int { lock.withLock { heard } }
    func hear(_ b: AVAudioPCMBuffer) {
        guard let d = b.floatChannelData?[0], b.frameLength > 0 else { return }; let n = Int(b.frameLength), rate = b.format.sampleRate
        let power = tones.map { hz -> Double in var x = 0.0, y = 0.0; for i in 0..<n { let a = 2 * Double.pi * hz * Double(i) / rate; x += Double(d[i]) * cos(a); y += Double(d[i]) * sin(a) }; return (x * x + y * y).squareRoot() / Double(n) }
        lock.withLock { heard += 1; best = power.max()! > 0.01 ? tones[power.firstIndex(of: power.max()!)!] : nil }
    }
}
