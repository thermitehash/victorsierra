import XCTest
@testable import StationCore

/// What the screens read from the newer kinds of case.
final class ScreensTests: XCTestCase {
    private static let kinds = CaseKind.allCases.filter { $0 != .kayak }
    /// Sound play by the stock player, looking at everything the screens show every minute.
    private func play(_ k: CaseKind, _ seed: UInt64, _ look: (Game) -> Void) -> Game { let g = Game(seed: seed, edition: .phone, kind: k); look(g); _ = AutoPlay.run(g, each: look); return g }

    func testCardsAndLessonsFitTheCase() {
        for k in Self.kinds { for seed in 0..<4 {
            var ships = Set<Ship>()
            let g = play(k, UInt64(seed)) { g in
                XCTAssertNil(g.finder)
                for s in Ship.allCases { if let c = g.card(s) {
                    ships.insert(s); XCTAssertEqual(c.ship, s)
                    for t in [c.name, c.kind, c.state, c.source] { XCTAssertFalse(t.isEmpty, "\(k) \(s)"); XCTAssertNil(t.range(of: "kayak|paddler", options: [.regularExpression, .caseInsensitive]), "\(k): \(t)") }
                } }
                for c in g.contacts { XCTAssertFalse(c.by.isEmpty); XCTAssertNotEqual(c.what, "the paddler") }
                let lessons = g.lessons(); XCTAssertFalse(lessons.isEmpty)
                for l in lessons { for t in l.steps + [g.note(l) ?? ""] { XCTAssertNil(t.range(of: "kayak|paddler", options: [.regularExpression, .caseInsensitive]), "\(k): \(t)") } }
            }
            XCTAssertTrue(g.isClosed)
            if let r = g.revealed {
                XCTAssertFalse(r.track.isEmpty); XCTAssertEqual(r.final, r.track.last); XCTAssertEqual(r.kayakTrack.isEmpty, k != .pier && (k != .sinking || g.state.story?.lostTouch == nil), k.rawValue)
                for (a, b) in zip(r.track, r.track.dropFirst()) { XCTAssertLessThan(a.distance(to: b), 3000, "\(k) jumps") }
                // The helicopter sees an ice floe some time before the last person is off it, and it goes on drifting.
                if let c = g.contacts.last(where: \.isPaddler), ![.sinking, .ice, .pier, .tug].contains(k) { XCTAssertLessThan(c.position.distance(to: r.final), 250, "\(k) seed \(seed) \(g.state.outcome!)") }
            } else if k == .hoax { XCTAssertTrue([.neverLaunched, .suspended].contains(g.state.outcome), "\(g.state.outcome!)") } else { XCTAssertEqual(k, .overdue); XCTAssertEqual(g.state.outcome, .safeAshore) }
        } }
    }
    func testEachKindHasItsOwnLessonFirst() {
        let first: [CaseKind: String] = [.disabled: "tow", .breakwater: "throw", .sinking: "sinking", .overdue: "overdue", .ice: "ice", .tug: "tug", .pier: "pier", .floatie: "floatie", .fire: "fire", .hoax: "hoax", .overboard: "overboard"]
        for (k, id) in first { XCTAssertEqual(Game(seed: 3, edition: .phone, kind: k).lessons().first?.id, id) }
        XCTAssertFalse(Game(seed: 3, edition: .phone, kind: .ice).lessons().contains { $0.id == "pattern" }, "no search to plan")
        XCTAssertNotNil(Lesson.byID(Lesson.markings(for: .sinking))); XCTAssertEqual(Lesson.markings(for: nil), Lesson.markings)
    }
    /// The debug pictures must reach what they are named for.
    func testThePicturesCanBeTaken() {
        for k in Self.kinds {
            for stage in ["out", "with", "plan"] {
                let g = Game(seed: k == .disabled ? 3 : [.breakwater, .fire, .overdue].contains(k) ? 2 : k == .hoax ? 4 : 1, edition: .phone, kind: k)
                func done() -> Bool { stage == "out" ? !g.shownAssets.isEmpty && g.clock > g.state.opened + 1500 : stage == "with" ? g.state.boat.phase == .assisting || g.state.handover != nil || g.contacts.contains { $0.isPaddler } : g.available(.search).allowed && g.state.prompt == nil }
                for _ in 0..<6000 where !g.isClosed && !done() {
                    if g.state.prompt != nil { g.reply(0) }
                    for o in [Order.launch, .helicopter, .towboat, .assist, .deputies, .airboat, .iceTeam, .harborOffice, .phoneCompany, .surgeon, .broadcast, .fireBoat, .retrace, .lookout] where g.state.prompt == nil && g.orders.contains(o) && g.available(o).allowed { if o != .helicopter || k != .overdue || g.clock > g.state.opened + 1500 { g.perform(o) } }
                    if stage != "plan", g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, g.courseAhead.isEmpty, let s = g.suggestion() { g.order(s.plan) }
                    g.advance(10)
                }
                // Off the breakwater nobody else comes out, a tow needs no plan, and nobody goes alongside a floe. The aircraft takes the sailor off the tug.
                let never = ["breakwater-out", "disabled-plan", "ice-with", "ice-plan", "tug-plan", "fire-plan", "tug-with", "pier-out"].contains("\(k.rawValue)-\(stage)")
                if !never { XCTAssertTrue(done() && !g.isClosed, "\(k) \(stage)") }
            }
        }
    }
    /// A call with no recording still takes the time it would take to say, and every word of it comes up in order.
    func testACallWithNoRecordingScrollsAtThePaceOfSpeech() {
        for k in CaseKind.allCases where k != .kayak {
            let m = Game(seed: 6, edition: .phone, kind: k).state.messages[0], words = m.words(clips: m.silentClips), length = Double(m.silentLength) / RadioSound.sampleRate
            XCTAssertEqual(words.map(\.start), words.map(\.start).sorted()); XCTAssertGreaterThan(words.last!.start, words[0].start + 2)
            XCTAssertLessThan(words.last!.start, length); XCTAssertLessThan(length, 45, m.text); XCTAssertGreaterThan(length, 5)
        }
        XCTAssertFalse(Script.awaitingVoice.contains(Script.recordings[0].name))
    }
    /// Openings are recorded once and shared. Calls recorded before that, and calls full of feeling, stay whole.
    func testCallsShareTheirOpenings() {
        XCTAssertEqual(Script.parts(.county, "Station Ludington, County. Two ambulances are on the way to the beach"), ["Station Ludington, County", "Two ambulances are on the way to the beach"])
        XCTAssertEqual(Script.parts(.rescue29, "Station, five zero zero. We have recovered the swimmer. Unresponsive, not breathing, no pulse. CPR in progress. Over").count, 1)
        for l in Script.lines { for case .fixed(let s) in Script.parts(l.template) where !Script.spoken(s).isEmpty { XCTAssertEqual(Script.parts(l.speaker, Script.spoken(s)).count, 1, s) } }
        // Every word of a joined call still comes up, in order, and the rest starts with its own recording.
        let text = "Station Ludington, County. Two ambulances are on the way to the beach."
        let m = Message(id: 1, time: 0, speaker: .county, line: "iceEMS", pieces: [Piece(kind: .words, text: text)], quality: 1, lost: []), w = m.words(clips: [[24_000, 48_000]])
        XCTAssertEqual(w.map(\.text).joined(separator: " "), text); XCTAssertEqual(w.map(\.start), w.map(\.start).sorted())
        XCTAssertEqual(w[3].start, w[0].start + 24_000 / RadioSound.sampleRate + RadioSound.gap, accuracy: 0.06)
    }
    /// In a tight case the suggested search has to cover the likely water, not a place beside it.
    func testTheBreakwaterSuggestionCoversTheLikelyWater() {
        for seed in 1..<13 {
            let g = Game(seed: UInt64(seed), edition: .phone, kind: .breakwater); g.reply(0); g.perform(.launch); g.advance(20)
            guard let s = g.suggestion() else { continue }
            print("ADVICE", seed, s.plan.kind, Int(s.plan.center.distance(to: g.datum!)), Int(s.chance * 100))
            XCTAssertLessThan(s.plan.center.distance(to: g.datum!), 700, "seed \(seed)")
        }
        for seed in 1..<7 {
            let g = Game(seed: UInt64(seed), edition: .phone, kind: .overdue); g.reply(0); g.perform(.launch); g.perform(.harborOffice); while g.clock < g.state.opened + 1500 { g.advance(60) }
            if let s = g.suggestion() { print("ROUTE", seed, s.plan.kind, s.plan.length / Unit.nm, s.plan.width / Unit.nm, s.plan.spacing / Unit.nm, Int(s.chance * 100)) }
        }
    }
}
