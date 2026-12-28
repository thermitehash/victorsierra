import AVFoundation
import XCTest
import StationCore
@testable import VictorSierra

@MainActor
final class AppTests: XCTestCase {
    private func store() -> Store { var s = Store(); s.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString); return s }

    func testArtAndTypeAreInTheApp() {
        for night in [false, true] { XCTAssertEqual(Art.boat[night]!.count, 120); XCTAssertEqual(Art.kayak[night]!.count, 40) }; XCTAssertEqual(Art.wake.count, 16); XCTAssertEqual(Art.names.count, 4)
        for l in ["sea", "water-mask"] { XCTAssertGreaterThan(Art.load(l, "png").size.width, 1000, l) }
        XCTAssertEqual(Art.load("chart-base", "jpg").size.width, 3513, accuracy: 3); XCTAssertEqual(Art.load("panel-night", "jpg").size.width, 891, accuracy: 2)
        for f in ["DINishVS-SemiBold", "DINishVS-Medium", "BarlowSemiCondensed-SemiBold", "BarlowSemiCondensed-Medium", "IM_FELL_English_Roman"] { XCTAssertNotNil(UIFont(name: f, size: 12), f) }
    }
    func testChartArtLinesUpWithTheRules() {
        // The art is 895 by 822 cells of 50 m; the rules grid covers the same ground.
        XCTAssertEqual(SeaChart.ludington.width, 44750, accuracy: 100); XCTAssertEqual(SeaChart.ludington.height, 41100, accuracy: 100)
        var v = Viewport(); let s = CGSize(width: 500, height: 393); v.settle(s)
        let p = v.position(CGPoint(x: 120, y: 60), s), q = v.point(p, s)
        XCTAssertEqual(q.x, 120, accuracy: 1e-6); XCTAssertEqual(q.y, 60, accuracy: 1e-6)
    }
    func testBoatsTurnIntoSymbolsWhenZoomedOut() {
        XCTAssertEqual(SeaLook.symbols(1), 0); XCTAssertEqual(SeaLook.symbols(0.7), 0.5, accuracy: 0.01); XCTAssertEqual(SeaLook.symbols(0.5), 1)
    }
    func testDepthsNeverCrowdAndMatchTheRules() {
        XCTAssertGreaterThan(Sounding.all.count, 3000)
        for z in [0.5, 1, 2, 3.2] {
            let d = Sounding.all.filter { $0.zoom <= z }; XCTAssertGreaterThan(d.count, 100)
            for (i, a) in d.enumerated() { for b in d[(i + 1)...] where hypot(a.x - b.x, a.y - b.y) * z < 34 { XCTFail("crowded at \(z)") } }
        }
        for s in Sounding.all.prefix(300) {
            let p = Vec(s.x / Viewport.base, SeaChart.ludington.height - s.y / Viewport.base), feet = SeaChart.ludington.depth(p) * 3.28084
            XCTAssertEqual(Double(s.fathoms * 6 + s.feet), feet, accuracy: max(8, feet * 0.12))
        }
    }
    func testTheBoatRocksGently() {
        for feet in [1.0, 3, 6, 12] { for beam in [0.0, 45, 90] { for t in stride(from: 0.0, to: 30, by: 0.1) { XCTAssertLessThanOrEqual(abs(SeaLook.roll(t, feet: feet, beam: beam)), 4) } } }
        XCTAssertEqual(SeaLook.wake(0).opacity, 0); XCTAssertGreaterThan(SeaLook.wake(20).length, SeaLook.wake(5).length)
    }
    func testTheWaterStopsWhenTheCaseIsPaused() {
        let m = GameModel(store: store(), arguments: []); m.newCase()
        RunLoop.main.run(until: Date() + 0.4); let t = m.waterTime; XCTAssertGreaterThan(t, 0.1)
        m.setRate(.paused); RunLoop.main.run(until: Date() + 0.3); XCTAssertEqual(m.waterTime, t, accuracy: 0.06)
    }
    func testACaseIsSavedAndComesBack() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); m.reply(0); m.perform(.launch); m.leave()
        let again = GameModel(store: s, arguments: [])
        XCTAssertTrue(again.hasCase); XCTAssertEqual(again.game?.state.messages, m.game?.state.messages); XCTAssertEqual(again.screen, .home)
    }
    func testAnOutcomeGoesOnTheRecordAndStays() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); XCTAssertTrue(m.game!.state.isFirst); m.perform(.suspend); XCTAssertEqual(m.screen, .confirmSuspend); m.suspend()
        XCTAssertNotNil(m.review); XCTAssertNil(s.loadCase()); XCTAssertEqual(s.loadCareer().records.count, 1)
        m.putAwayReview(); m.newCase(); XCTAssertFalse(m.game!.state.isFirst)
        m.clearEverything(); XCTAssertTrue(s.loadCareer().records.isEmpty); XCTAssertNil(s.loadCase())
    }
    func testNightFollowsTheCase() {
        let m = GameModel(store: store(), arguments: []); m.settings.chart = .followCase; m.newCase()
        XCTAssertFalse(m.isNight(system: true)); m.settings.chart = .night; XCTAssertTrue(m.isNight(system: false))
        m.settings.chart = .phone; XCTAssertTrue(m.isNight(system: true)); XCTAssertFalse(m.isNight(system: false)); m.settings.chart = .followCase
    }
    func testACallIsJoinedFromItsRecordings() throws {
        let g = Game(seed: 4, edition: .radio), m = g.state.messages[0]
        var asked: [String] = []
        let tone = (0..<4_800).map { Float(sin(Double($0) * 0.25) * 0.3) }
        let s = try XCTUnwrap(RadioVoice.sound(for: m, squelch: 0.2, load: { asked.append($0); return tone }))
        XCTAssertEqual(asked, m.pieces.flatMap { Script.clips(m.speaker, $0) }); XCTAssertGreaterThan(s.count, asked.count * tone.count)
        XCTAssertNil(RadioVoice.sound(for: m, squelch: 0.2, load: { _ in nil }), "a missing recording falls back to text")
        XCTAssertNotNil(RadioVoice.buffer(s, AVAudioFormat(standardFormatWithSampleRate: RadioSound.sampleRate, channels: 1)!))
    }
    /// Runs in full only in a build that has the recordings.
    func testEveryRecordingIsPresentAndReadable() throws {
        try XCTSkipUnless(RadioVoice.hasRecordings, "This copy has no recordings")
        for r in Script.recordings { XCTAssertGreaterThan(try XCTUnwrap(RadioVoice.recording(r.name), r.words).count, 2_000, r.words) }
    }
    func testNewCasesHavePhones() { let m = GameModel(store: store(), arguments: []); m.newCase(); XCTAssertEqual(m.game?.state.edition, .phone) }
    func testALessonStopsTheClockAndComesBackToThePlan() {
        let s = store(), m = GameModel(store: s, arguments: ["-scene", "plan"]); m.setRate(.live); let plan = m.draft
        XCTAssertNotNil(plan); m.openBestLesson(); XCTAssertEqual(m.screen, .lesson); XCTAssertEqual(m.rate, .paused); XCTAssertTrue(m.isPlanning)
        let l = m.lesson!; for _ in l.steps { m.nextStep() }
        XCTAssertEqual(m.screen, .lessons); XCTAssertTrue(m.heard.contains(l.id)); XCTAssertTrue(s.loadCareer().heard!.contains(l.id))
        m.closeLessons(); XCTAssertEqual(m.screen, .plan); XCTAssertEqual(m.rate, .live); XCTAssertEqual(m.draft, plan)
    }
    func testARecordFromAnEarlierBuildStillOpens() throws { XCTAssertNil(try JSONDecoder().decode(Career.self, from: Data(#"{"records":[]}"#.utf8)).heard) }
    /// The real player, with short tones in place of the recordings.
    func testCallsPlayInOrderAndThenTheRadioGoesQuiet() async {
        let g = Game(seed: 4, edition: .radio); g.reply(0)
        let calls = Array(g.state.messages.filter { !$0.speaker.isSilent }.prefix(2)); XCTAssertEqual(calls.count, 2)
        let radio = RadioVoice(load: { _ in (0..<1_200).map { Float(sin(Double($0) * 0.25) * 0.05) } })
        var heard: [Int?] = []; let quiet = expectation(description: "quiet")
        radio.onChange = { heard.append($0?.id); if $0 == nil { quiet.fulfill() } }
        radio.say(calls)
        await fulfillment(of: [quiet], timeout: 60)
        XCTAssertEqual(heard, [calls[0].id, calls[1].id, nil]); print("RADIO engine ran: \(radio.isReady)")
    }
}
