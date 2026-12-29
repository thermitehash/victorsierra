import XCTest
@testable import StationCore

final class LogTests: XCTestCase {
    /// A case from build 3 carried its old names into build 4.
    func testAnOldCaseSpeaksInTodaysNames() throws {
        func words(_ s: String) -> Piece { Piece(kind: .words, text: s) }
        func message(_ id: Int, _ who: Speaker, _ line: String, _ p: [Piece], lost: [Int] = []) -> Message { Message(id: id, time: 0, speaker: who, line: line, pieces: p, quality: 1, lost: lost) }
        let g = Game(seed: 4, edition: .phone); var s = g.state
        s.messages = [
            message(0, .county, "car", [words("Station Sable, County. We have a car with an empty kayak rack at "), words("Stearns Park beach"), words(". The parking slip says "), Piece(kind: .digits, text: "1125"), words(". We're finding the family now.")]),
            message(1, .rescue29, "mustering", [words("Station, two nine, roger. The crew is going in "), words("uniforms and life jackets"), words(". Underway in about "), words("12"), words(" minutes. Over.")], lost: [3]),
            message(2, .station, "launch", [words("Rescue two nine, Station Sable. Launch for a person in the water. Stand by for your search plan. Over.")]),
        ]
        let new = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))).state.messages
        XCTAssertEqual(new[0].text, "Station Ludington, County. We have a car with an empty kayak rack at Stearns Park. The parking slip says 1125. We're finding the family now.")
        XCTAssertEqual(new[1].text, "Station, two nine, roger. Underway in about ... minutes. Over.")
        XCTAssertTrue(new[2].text.hasPrefix("Two nine five zero zero, Station Ludington."))
        XCTAssertEqual(g.state.messages.map { $0.refreshed() }, g.state.messages, "a new case is unchanged")
    }
    func testNobodySaysWhatTheCrewWears() {
        for l in Script.lines where l.speaker == .rescue29 { for w in ["dry suit", "coverall", "uniform", "gear"] { XCTAssertFalse(l.template.contains(w), l.id) } }
    }
    func testCountyAlwaysAnswersAndReportsBack() {
        for s in UInt64(1)...25 {
            let g = Game(seed: s, edition: .phone); g.reply(0); g.perform(.county); g.advance(10)
            XCTAssertTrue(g.state.messages.contains { $0.line == "countyRoger" }, "seed \(s)")
            for _ in 0..<170 where !g.isClosed { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            XCTAssertTrue(g.isClosed || g.state.messages.contains { ["car", "noCar"].contains($0.line) }, "seed \(s)")
        }
    }
    /// The words on the screen are exactly the transcript, and their times only move forward, inside the sound.
    func testWordsFollowTheVoice() {
        for s in UInt64(1)...12 {
            let g = Game(seed: s, edition: .phone); _ = AutoPlay.run(g)
            for m in g.state.messages where !m.speaker.isSilent {
                let clips = m.pieces.map { Script.clips(m.speaker, $0).map { _ in 6000 } }, w = m.words(clips: clips)
                XCTAssertEqual(w.map(\.text), m.text.split(separator: " ").map(String.init), m.line)
                XCTAssertEqual(w.map(\.start), w.map(\.start).sorted(), m.line)
                XCTAssertGreaterThan(w.first?.start ?? 0, 0)
                let sound = RadioSound.render(.init(pieces: clips.map { $0.map { [Float](repeating: 0.1, count: $0) } }, lost: [], quality: 1, squelch: 0.2, isPhone: m.speaker.isPhone, isOurs: m.speaker == .station, seed: 1))
                XCTAssertLessThan(w.last?.start ?? 0, Double(sound.count) / RadioSound.sampleRate, m.line)
                if s > 1 { break }
            }
        }
    }
    func testVictorSierraStartsDownTheDrift() {
        for s in UInt64(1)...8 {
            let g = Game(seed: s, edition: .phone); g.reply(0); g.perform(.launch); g.advance(1200)
            guard g.state.boat.isOut, let p = g.suggestion()?.plan else { continue }
            let d = Drifter.expectedPersonDrift(g.state.weather, g.clock, g.clock + 3600)
            if d.length >= 90 { XCTAssertEqual(cos((g.driftHeading - Vec.zero.bearing(to: d)) * .pi / 180), 1, accuracy: 0.001) } else { XCTAssertEqual(g.driftHeading, 0) }
            var q = p; q.kind = .victorSierra; q.spacing = Unit.nm; q.heading = g.victorSierraHeading
            XCTAssertEqual(g.victorSierraHeading, g.driftHeading)
            if p.kind == .victorSierra { XCTAssertEqual(p.heading, g.driftHeading) }
            g.order(q)
            if g.state.log.plans.last?.kind == .victorSierra { XCTAssertEqual(g.victorSierraHeading, normalizedDegrees(g.driftHeading + 30)) }
        }
    }
}
