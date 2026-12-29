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
    /// Whoever you ask says something back within 20 seconds, so a request never seems to be ignored.
    func testEveryoneYouAskAnswersSoon() {
        let asks = ["askKayak", "callCounty", "launch", "search", "recall", "askLink", "takeCall", "askRelay", "askCount", "askSee", "sayAgain", "phSee", "phWear", "phTime", "phAgain"]
        var met = Set<String>(), said = Set<String>()
        for (edition, seeds) in [(Edition.phone, [1, 2, 5, 7, 11, 12] as [UInt64]), (.radio, [1, 2, 3, 4])] { for s in seeds {
            let g = Game(seed: s, edition: edition); g.reply(0); g.perform(.launch); g.perform(.county)
            var pick = Int(s)
            for _ in 0..<(100 * 12) where !g.isClosed {
                g.advance(5)
                if let p = g.state.prompt {       // ask what has not been asked yet, then take turns
                    let new = p.replies.indices.first { asks.contains(p.replies[$0].line) && !said.contains(p.replies[$0].line) }
                    let i = new ?? pick % p.replies.count; said.insert(p.replies[i].line); g.reply(i); pick += 1
                }
                if g.available(.locate).allowed { g.perform(.locate) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, g.state.log.plans.count < 2, let p = g.suggestion() { g.order(p.plan) }
                if g.state.boat.phase == .searching, g.state.log.plans.count == 2, g.clock > g.state.opened + 4000 { g.perform(.recall) }
            }
            for (i, m) in g.state.messages.enumerated() where asks.contains(m.line) && m.time + 20 < g.clock {
                met.insert(m.line)
                XCTAssertTrue(g.state.messages[(i + 1)...].contains { $0.speaker != .station && $0.time <= m.time + 20 }, "\(edition) seed \(s): nobody answered \(m.line)")
            }
        } }
        XCTAssertEqual(Set(asks).subtracting(met).subtracting(["sayAgain", "phAgain"]), [], "never asked in these cases")
    }
    /// With no plan yet the boat heads for the kayak, answers the launch, and says when it gets there.
    func testTheBoatHeadsForTheKayakWithoutAPlan() {
        for s in UInt64(0)...8 {
            let g = Game(seed: s, edition: .phone, isFirst: s == 0); g.reply(1); g.perform(.launch)
            guard let left = g.launchCountdown else { continue }
            XCTAssertEqual(left, Tuning.launchMinutes * 60, accuracy: 0.01)
            func run(_ seconds: Double) { let end = g.clock + seconds; while g.clock < end, !g.isClosed { g.advance(1); if g.state.prompt?.replies.count == 1 { g.reply(0) } } }
            run(12); XCTAssertTrue(g.state.messages.contains { $0.line == "mustering" }, "seed \(s)")
            run(Tuning.launchMinutes * 60); XCTAssertNil(g.launchCountdown)
            guard g.state.boat.phase == .standingBy else { continue }
            let far = g.state.boat.position.distance(to: g.kayak.position)
            run(120); if g.state.boat.phase == .standingBy { XCTAssertLessThan(g.state.boat.position.distance(to: g.kayak.position), far, "seed \(s)") }
            for _ in 0..<90 where g.state.boat.phase == .standingBy && !g.state.messages.contains(where: { $0.line == "atKayak" }) { run(60) }
            if g.state.boat.phase == .standingBy { XCTAssertLessThan(g.state.boat.position.distance(to: g.kayak.position), 5, "seed \(s)"); XCTAssertEqual(g.state.boat.speedKnots, 0) }
        }
    }
    func testCornersTurnWithThePlan() {
        for k in PatternKind.allCases {
            var p = SearchPlan(kind: k, center: .zero, reference: 0, heading: 20, spacing: 500, length: 4000, width: 2000); let a = p.corners
            XCTAssertGreaterThanOrEqual(a.count, 4); p.heading = 65
            for (x, y) in zip(a, p.corners) { XCTAssertLessThan(x.rotated(clockwise: 45).distance(to: y), 0.01, "\(k)") }
        }
    }
    /// Nothing the player reads during a case gives the chance of success. The numbers wait for the review.
    func testNoChancesAreShownDuringACase() {
        let g = Game(seed: 0, edition: .phone, isFirst: true)
        _ = AutoPlay.run(g) { g in
            guard !g.isClosed, Int(g.clock) % 600 == 0 else { return }
            let s = g.suggestion()
            var read = g.orders.map { g.available($0).note }
            read.append(s?.why ?? "")
            for l in g.lessons(for: s?.plan) { read += l.steps; read.append(g.note(l, for: s?.plan) ?? "") }
            read += g.state.messages.suffix(3).map(\.text)
            for t in read { XCTAssertFalse(t.contains("%"), t) }
        }
        if !g.state.log.plans.isEmpty { XCTAssertTrue(g.review()!.items.contains { $0.note.contains("% chance") }) }
    }
    func testTheKayakIsAlwaysCheckedAndReported() {
        for s in UInt64(1)...25 {
            let g = Game(seed: s, edition: .phone); g.reply(0); g.advance(10)
            XCTAssertEqual(g.state.messages.last?.line, "kayakRoger"); g.advance(125)
            XCTAssertTrue(g.state.messages.contains { $0.line == "kayak" }, "seed \(s)")
        }
    }
}
