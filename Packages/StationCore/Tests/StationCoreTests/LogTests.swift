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
        XCTAssertEqual(new[1].text, "Station, five zero zero, roger. Underway in about ... minutes. Over.")
        XCTAssertTrue(new[2].text.hasPrefix("Two nine five zero zero, Station Ludington."))
        XCTAssertEqual(g.state.messages.map { $0.refreshed() }, g.state.messages, "a new case is unchanged")
    }
    /// Second Wind stays by the kayak until it signs off, then only its last report is known, and that fades.
    func testTheFinderStaysUntilItSignsOff() {
        let g = Game(seed: 4, edition: .kayak); XCTAssertEqual(g.finder?.isHere, true)
        g.reply(0); g.advance(60); XCTAssertEqual(g.finder?.isHere, true, "looking the kayak over")
        for _ in 0..<60 where g.state.messages.last?.line != "kayak" { g.advance(10) }
        XCTAssertEqual(g.finder?.isHere, true); g.reply(0)
        XCTAssertEqual(g.finder?.isHere, false); XCTAssertEqual(g.finder?.strength, 1); let heard = g.finder?.heard
        g.advance(22 * 60); XCTAssertEqual(g.finder?.heard, heard); XCTAssertLessThan(g.finder?.strength ?? 0, 0.6)
        g.advance(10 * 60); XCTAssertNil(g.finder)
        let h = Game(seed: 5, edition: .kayak); h.reply(1); XCTAssertEqual(h.finder?.isHere, false, "thanked and sent on its way")
    }
    /// The first case teaches Victor Sierra, so the suggested one leaves room for both passes, whatever was ordered on the way.
    func testTheFirstSearchHasRoomForBothPasses() {
        for busy in [false, true] {
            let g = Game(seed: 0, edition: .phone, isFirst: true); g.reply(0); g.perform(.launch)
            if busy { g.perform(.county); g.perform(.broadcast) }
            for _ in 0..<200 where g.state.boat.phase != .standingBy { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
            let p = g.suggestion()!.plan; XCTAssertEqual(p.kind, .victorSierra); XCTAssertEqual(g.flown(p).passes, 2, "busy \(busy), \(p.spacing / Unit.nm) nm")
        }
    }
    /// The chart shows where 29500 is going whenever it is under way: to the kayak, to the plan and home.
    func testTheCourseShowsOnEveryPassage() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.reply(1); XCTAssertTrue(g.courseAhead.isEmpty, "at the dock")
        g.perform(.launch); for _ in 0..<60 where !g.state.boat.isOut { g.advance(60) }
        XCTAssertEqual(g.courseAhead.first, g.state.boat.position); XCTAssertEqual(g.courseAhead.last, g.kayak.position)
        let p = g.suggestion()!.plan; XCTAssertTrue(g.order(p)); XCTAssertEqual(g.state.boat.phase, .transit)
        g.advance(60); XCTAssertEqual(g.courseAhead.last, g.planPath[0])
        for _ in 0..<200 where g.state.boat.phase != .searching { g.advance(60) }
        XCTAssertTrue(g.courseAhead.isEmpty, "the search itself is drawn instead"); XCTAssertGreaterThan(g.planPath.count, 1)
        g.perform(.recall); g.advance(60); XCTAssertEqual(g.courseAhead.last, Place.dock)
    }
    /// Each boat leaves a track from the dock. Second Wind has none, and an older save without tracks still opens.
    func testBoatsLeaveAPastTrack() throws {
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.reply(1); XCTAssertTrue(g.pastTracks.isEmpty)
        g.perform(.launch); g.perform(.patrol)
        for _ in 0..<40 { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        XCTAssertEqual(g.pastTracks.map(\.isOurs), [true, false])
        for t in g.pastTracks { XCTAssertLessThan(t.line[0].distance(to: Place.harborEntrance), 1500); XCTAssertGreaterThan(t.line.count, 10) }
        XCTAssertEqual(g.pastTracks[0].line.last, g.state.boat.position)
        var old = g.state; old.trails = nil
        let h = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(old))); XCTAssertTrue(h.pastTracks.isEmpty)
        h.advance(120); XCTAssertFalse(h.pastTracks.isEmpty)
    }
    /// However fast it is played, each frame moves a boat no farther than its speed allows, along its real path, and the case is the same.
    func testBoatsGlideBetweenSteps() {
        func play(_ frame: Double) -> (Game, Double) {
            let g = Game(seed: 0, edition: .kayak, isFirst: true); g.reply(1); g.perform(.launch); g.perform(.patrol)
            while !g.state.boat.isOut { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            g.order(g.suggestion()!.plan); g.advance(60)
            var last = g.shownBoat.position, worst = 0.0, end = g.clock + 5400
            while g.clock < end, !g.isClosed, g.state.boat.phase == .transit || g.state.boat.phase == .searching {
                let c = g.clock; g.advance(min(frame, end - c)); let p = g.shownBoat.position
                worst = max(worst, p.distance(to: last) / max((g.clock - c) * 34 * Unit.knot, 0.01)); last = p
                XCTAssertLessThan(p.distance(to: g.state.boat.position), 10.5 * 34 * Unit.knot)
                if g.state.prompt != nil { g.reply(0) }
            }
            _ = end; end = 0
            return (g, worst)
        }
        let (slow, a) = play(1), (fast, b) = play(4)
        XCTAssertLessThan(a, 1.1); XCTAssertLessThan(b, 1.1)
        XCTAssertEqual(slow.state.boat.position, fast.state.boat.position); XCTAssertEqual(slow.state.messages.map(\.line), fast.state.messages.map(\.line))
    }
    /// Times are said in pairs, as Heather hears them on the radio.
    func testTimesAreSaidInPairs() {
        let c = { Script.timeWords(.county, $0) }, r = { Script.timeWords(.rescue29, $0) }
        XCTAssertEqual(c("1111"), ["11", "11"]); XCTAssertEqual(c("0905"), ["oh 9", "oh 5"]); XCTAssertEqual(c("1300"), ["13", "hundred"])
        XCTAssertEqual(c("0900"), ["oh 9", "hundred"]); XCTAssertEqual(c("1305"), ["13", "oh 5"]); XCTAssertEqual(c("1345"), ["13", "40", "digit 5"])
        XCTAssertEqual(r("1349"), ["13", "40", "9"]); XCTAssertEqual(c("2040"), ["20", "40"]); XCTAssertEqual(c("0015"), ["digit 0", "digit 0", "digit 1", "digit 5"])
        let all = Set(Script.recordings.map(\.name))
        for m in 0..<1440 { for n in Script.clips(.sector, Piece(kind: .time, text: String(format: "%02d%02d", m / 60, m % 60))) { XCTAssertTrue(all.contains(n)) } }
        // On a poor signal, or when asked again, one digit at a time.
        let hard = Script.slowly([Piece(kind: .words, text: "at "), Piece(kind: .time, text: "0905")])
        XCTAssertEqual(hard.map(\.kind), [.words, .digits]); XCTAssertEqual(Script.clips(.county, hard[1]), ["0", "9", "0", "5"].map { Script.clipName(.county, "digit " + $0) })
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.reply(1); g.perform(.county)
        for _ in 0..<60 where !g.state.messages.contains(where: { $0.line == "car" }) { g.advance(60) }
        XCTAssertEqual(g.state.messages.first { $0.line == "car" }?.pieces.contains { $0.kind == .time }, true)
    }
    /// Heather: "When boat sees something in the water it should be immediately plotted."
    func testSightingsArePlottedAtOnce() {
        var junk = [Double](), people = [Double](), patrols = 0
        for seed in UInt64(1)...60 {
            let g = Game(seed: seed, edition: .kayak); g.reply(1); g.perform(.launch); g.perform(.patrol)
            var before = 0, last = g.state.boat.position
            for _ in 0..<4000 where !g.isClosed {
                g.advance(10)
                if g.state.prompt != nil { g.reply(0) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
                if g.state.boat.isOut { XCTAssertLessThan(g.state.boat.position.distance(to: last), 260, "seed \(seed)"); last = g.state.boat.position } else { last = Place.dock }
                if g.contacts.count > before {
                    before = g.contacts.count; let c = g.contacts.last!
                    if c.boat != 0 { patrols += 1; XCTAssertTrue(c.isPaddler); continue }
                    // On the chart with the call itself, and nothing said about what it is.
                    XCTAssertEqual(g.state.messages.last { $0.speaker == .rescue29 }?.line, "sighting"); XCTAssertNil(c.what); XCTAssertFalse(c.isPaddler)
                    let d = c.position.distance(to: g.state.boat.position)
                    if g.state.falseSighting { junk.append(d) } else { people.append(d); XCTAssertNotEqual(c.position, g.state.truth.position) }
                }
            }
            for c in g.contacts.dropLast() { XCTAssertNotNil(c.what); XCTAssertFalse(c.isPaddler) }
        }
        XCTAssertLessThan(abs(junk.reduce(0, +) / Double(junk.count) - people.reduce(0, +) / Double(max(people.count, 1))), 90)
        XCTAssertGreaterThan(junk.count, 10); XCTAssertGreaterThan(people.count, 10)
    }
    private func aboard(_ seed: UInt64, _ boat: Int? = 0) -> Game? {
        let g = Game(seed: seed, edition: .kayak); g.reply(1); if boat == 0 { g.perform(.launch) } else { g.perform(.patrol); g.perform(.harborOne) }
        for _ in 0..<2500 where !g.isClosed && g.state.handover == nil {
            g.advance(10); if g.state.prompt != nil, g.state.handover == nil { g.reply(0) }
            if boat == 0, g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
        }
        return g.state.handover == nil || g.isClosed ? nil : g
    }
    /// Heather: "Brought paddler on board but no more options. Need option to call county and coordinate rendezvous with EMS."
    func testACardShowsOnlyWhatTheStationKnows() throws {
        let g = Game(seed: 3, edition: .radio)
        XCTAssertNil(g.card(.ours)); XCTAssertNil(g.card(.sheriff)); XCTAssertNotNil(g.card(.kayak))
        XCTAssertEqual(g.card(.finder)?.state, "Standing by the kayak")
        g.perform(.launch); g.perform(.patrol)
        var ours = 0, theirs = 0
        for _ in 0..<600 where !g.isClosed {
            g.advance(10)
            if let r = g.state.prompt?.replies.firstIndex(where: { $0.effect != .sayAgain }) { g.reply(r) }
            if let c = g.card(.ours) { ours += 1; XCTAssertEqual(c.position, g.shownBoat.position); XCTAssertNotNil(c.fuel); XCTAssertNotNil(c.crewHours) }
            if let c = g.card(.sheriff) { theirs += 1; XCTAssertNil(c.fuel); XCTAssertNil(c.crewHours); XCTAssertTrue(c.source.contains("AIS")) }
        }
        XCTAssertGreaterThan(ours, 20); XCTAssertGreaterThan(theirs, 20)
    }

    func testLandVehiclesKeepToTheRoads() throws {
        for l in Landing.allCases { let r = Roads.ambulance[l.rawValue]; XCTAssertLessThan(r.last!.distance(to: l.position), 1700, l.name); XCTAssertEqual(Roads.along(r, 0), r[0]); XCTAssertLessThan(Roads.along(r, 1).distance(to: r.last!), 1) }
        let g = try XCTUnwrap((UInt64(1)...16).lazy.compactMap { self.aboard($0) }.first)
        XCTAssertFalse(g.landVehicles.contains { $0.kind == .ambulance })
        g.reply(0); var seen = 0, last: Vec?
        for _ in 0..<400 where !g.isClosed {
            g.advance(10)
            guard let v = g.landVehicles.first(where: { $0.kind == .ambulance }) else { continue }
            seen += 1; if let last { XCTAssertLessThan(v.position.distance(to: last), 260) }; last = v.position
        }
        XCTAssertGreaterThan(seen, 20); XCTAssertEqual(last, Roads.ambulance[0].last)
    }

    func testTheAmbulanceMeetsTheBoat() throws {
        // The channel to the station's dock is narrower than a square of the depth grid.
        for l in Landing.allCases { if l != .ludington { XCTAssertGreaterThan(SeaChart.ludington.depth(l.position), 1.5, l.name) }; XCTAssertNotNil(Router.route(from: Place.harborEntrance, to: l.position), l.name) }
        var cases = 0
        for seed in UInt64(1)...16 {
            guard let g = aboard(seed) else { continue }
            cases += 1
            XCTAssertEqual(g.orders, [.medic, .recall]); XCTAssertTrue(g.available(.medic).allowed)
            XCTAssertEqual(g.state.prompt?.replies.filter { $0.effect != .sayAgain }.count, 4)
            let c = g.state.handover!.condition, saved = g.state, forgot = Game(state: saved)
            // It waits for the player, who can come back to it from the orders too.
            g.advance(30); g.state.prompt = nil; g.perform(.medic); XCTAssertNotNil(g.state.prompt); g.reply(0)
            XCTAssertNil(g.state.handover?.course, "calling an ambulance never moves the boat"); XCTAssertEqual(g.state.messages.last?.line, "medicAsk")
            XCTAssertTrue(g.available(.recall).allowed); g.reply(0); XCTAssertEqual(g.state.handover?.course, .ludington); XCTAssertFalse(g.available(.medic).allowed); XCTAssertEqual(g.state.handover?.landing, .ludington)
            var last = g.state.boat.position
            for _ in 0..<2000 where !g.isClosed { g.advance(10); if !g.isClosed { XCTAssertLessThan(g.state.boat.position.distance(to: last), 260); last = g.state.boat.position } }
            XCTAssertEqual(g.state.outcome, [.foundWell, .foundPoor, .foundDeceased][c]); XCTAssertLessThan(last.distance(to: Landing.ludington.position), 1)
            let said = g.state.messages.map(\.line); XCTAssertTrue(["handover", "handoverThen"].contains(said.last), "\(said.suffix(5))"); XCTAssertEqual(said.last == "handoverThen", said.contains("dockWaits"), "\(said.suffix(5))")
            XCTAssertEqual(g.review()!.items.last!.title, "Meeting the ambulance"); XCTAssertGreaterThan(g.review()!.items.last!.points, 4)
            // Nobody called: the crew does, and only the decision costs points.
            for _ in 0..<2000 where !forgot.isClosed { forgot.advance(10) }
            XCTAssertEqual(forgot.state.outcome, g.state.outcome); XCTAssertEqual(forgot.review()!.items.last!.points, 0)
            XCTAssertEqual(g.review()!.items.reduce(0) { $0 + $1.outOf }, 100)
        }
        XCTAssertGreaterThan(cases, 5)
        var helpers = 0
        for seed in UInt64(1)...40 {
            guard let g = aboard(seed, nil) else { continue }
            helpers += 1; XCTAssertEqual(g.state.prompt?.replies.filter { $0.effect != .sayAgain }.count, 1); g.reply(0)
            for _ in 0..<2000 where !g.isClosed { g.advance(10) }
            XCTAssertTrue(["patrolHandover", "harborHandover"].contains(g.state.messages.last!.line))
        }
        XCTAssertGreaterThan(helpers, 0); print("aboard", cases, "helpers", helpers)
    }
    func testNobodySaysWhatTheCrewWears() {
        for l in Script.lines where l.speaker == .rescue29 { for w in ["dry suit", "coverall", "uniform", "gear"] { XCTAssertFalse(l.template.contains(w), l.id) } }
    }
    func testCountyAlwaysAnswersAndReportsBack() {
        for s in UInt64(1)...25 {
            let g = Game(seed: s, edition: .phone); g.reply(0); g.perform(.county); for _ in 0..<4 { g.advance(10) }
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
            var q = p; q.kind = .victorSierra; q.spacing = Unit.nm; q.heading = g.driftHeading
            if p.kind == .victorSierra { XCTAssertEqual(p.heading, g.driftHeading) }
        }
    }
    /// Whoever you ask says something back within 20 seconds, so a request never seems to be ignored.
    func testEveryoneYouAskAnswersSoon() {
        let asks = ["askKayak", "callCounty", "launch", "search", "recall", "askLink", "takeCall", "askRelay", "askCount", "askSee", "sayAgain", "phSee", "phWear", "phTime", "phAgain"]
        var met = Set<String>(), said = Set<String>()
        for (edition, seeds) in [(Edition.phone, [1, 2, 5, 7, 11, 12, 13, 14, 17, 19] as [UInt64]), (.radio, [1, 2, 3, 4])] { for s in seeds {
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
            run(600); if g.state.boat.phase == .standingBy { XCTAssertLessThan(g.state.boat.position.distance(to: g.kayak.position), far, "seed \(s)") }
            for _ in 0..<90 where g.state.boat.phase == .standingBy && !g.state.messages.contains(where: { $0.line == "atKayak" }) { run(60) }
            if g.state.boat.phase == .standingBy { XCTAssertLessThan(g.state.boat.position.distance(to: g.kayak.position), 5, "seed \(s)"); XCTAssertEqual(g.state.boat.speedKnots, 0) }
        }
    }
    func testCornersTurnWithThePlan() {
        for k in PatternKind.allCases {
            var p = SearchPlan(kind: k, center: .zero, reference: 0, heading: 20, spacing: 500, length: 4000, width: 2000); let a = p.corners.map { p.path[$0] }
            XCTAssertGreaterThanOrEqual(a.count, 4); p.heading = 65
            for (x, y) in zip(a, p.corners.map { p.path[$0] }) { XCTAssertLessThan(x.rotated(clockwise: 45).distance(to: y), 0.01, "\(k)") }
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

final class DriftingPlanTests: XCTestCase {
    /// A game with the boat at the kayak, and a Victor Sierra well offshore so nothing gets in its way.
    private func offshore(_ seed: UInt64, _ kind: PatternKind = .victorSierra) -> (Game, SearchPlan)? {
        let g = Game(seed: seed, edition: .kayak); g.reply(0); g.perform(.launch)
        for _ in 0..<40 where g.state.boat.phase != .standingBy { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        guard g.state.boat.phase == .standingBy else { return nil }
        let p = SearchPlan(kind: kind, center: g.kayak.position + Vec(-9000, 0), reference: g.clock, heading: g.driftHeading, spacing: 0.5 * Unit.nm, length: 3000, width: 3000)
        return g.objection(to: p) == nil ? (g, p) : nil
    }
    func testSecondPassTurnsThirtyDegreesRight() {
        var p = SearchPlan(kind: .victorSierra, center: .zero, reference: 0, heading: 20, spacing: 1000)
        let once = p.path; p.passes = 2; let both = p.path
        XCTAssertEqual(both.count, 19); XCTAssertEqual(Array(both[0...9]), once)
        for i in 0...9 { XCTAssertLessThan(both[9 + i].distance(to: once[i].rotated(clockwise: 30)), 0.01) }
    }
    /// The drawn path is where the boat goes: moved by the expected drift at the time it gets to each corner.
    func testDrawnPlanIsTheTrackTheBoatLeaves() {
        var checked = 0
        for s in UInt64(1)...5 {
            for k in PatternKind.allCases {
                guard let (g, p) = offshore(s, k) else { continue }
                let drawn = g.groundTrack(g.flown(p)).points, n = p.path.count
                let fixed = p.path.map { $0 + p.center }
                XCTAssertGreaterThan(drawn[n - 1].distance(to: fixed[n - 1]), 20, "seed \(s) \(k) doesn't move")
                g.order(p)
                for _ in 0..<240 where (g.state.track.last?.count ?? 0) < n && !g.isClosed && g.state.boat.phase != .investigating { g.advance(60) }
                guard let t = g.state.track.last, t.count >= n, g.state.track.count == 1 else { continue }
                checked += 1
                // Seas can change the speed a little on the way, and time moves in ten-second steps.
                for i in 0..<n { XCTAssertLessThan(t[i].distance(to: drawn[i]), 250, "seed \(s) \(k) corner \(i)") }
            }
        }
        XCTAssertGreaterThan(checked, 3)
    }
    /// Nine legs, nine more turned thirty degrees, then the search the player picks, or a square if nobody answers.
    func testVictorSierraRunsTwiceThenTheNextSearch() {
        for (pick, kind) in [(nil, .expandingSquare), (0, .expandingSquare), (1, .parallelTrack)] as [(Int?, PatternKind)] {
            var seen = 0
            for s in UInt64(1)...8 {
                guard let (g, p) = offshore(s) else { continue }
                XCTAssertEqual(g.estimate(p).passes, 2); g.order(p)
                var asked = false
                for _ in 0..<2400 where !g.isClosed && ![.returning, .refueling].contains(g.state.boat.phase) && !g.state.messages.contains(where: { $0.line == "nextUp" }) {
                    g.advance(10)
                    guard let q = g.state.prompt else { continue }
                    if q.replies.first?.line == "nextSquare" { asked = true; if let pick { g.reply(pick) } } else { g.reply(0) }
                }
                let lines = g.state.messages.map(\.line)
                guard let b = lines.firstIndex(of: "nextUp") else { continue }
                seen += 1
                XCTAssertTrue(asked); XCTAssertLessThan(lines.firstIndex(of: "secondPass") ?? .max, b)
                XCTAssertFalse(lines.contains("halfway")); XCTAssertFalse(lines.contains("complete"))
                XCTAssertEqual(g.state.plan?.kind, kind, "seed \(s)"); XCTAssertTrue(g.available(.search).allowed)
                XCTAssertNil(g.state.prompt?.replies.first { $0.line == "nextSquare" })
                XCTAssertEqual(g.state.log.plans.count, 1)     // the crew's next step isn't graded as the player's plan
            }
            XCTAssertGreaterThan(seen, 1, "\(kind)")
        }
    }
    /// The crew refuses a plan that is clear of the shallows now but would drift into them.
    func testShallowWaterCheckFollowsTheDrift() {
        var caught = 0
        for s in UInt64(1)...30 {
            let g = Game(seed: s, edition: .kayak)
            guard let d = g.datum else { continue }
            for x in stride(from: -3000.0, to: 4000, by: 250) {
                let p = SearchPlan(kind: .victorSierra, center: d + Vec(x, 0), reference: g.clock, heading: 0, spacing: 0.5 * Unit.nm)
                let still = p.path.map { $0 + p.center }, moved = g.groundTrack(p).points, c = SeaChart.ludington
                func clear(_ v: [Vec]) -> Bool { zip(v, v.dropFirst()).allSatisfy { c.isClear(from: $0, to: $1) } }
                if !clear(moved) { XCTAssertNotNil(g.objection(to: p)); if clear(still) { caught += 1 } }
            }
        }
        XCTAssertGreaterThan(caught, 0)
    }
    func testSearchedWaterDrifts() {
        for s in UInt64(1)...6 {
            guard let (g, p) = offshore(s) else { continue }
            g.order(p); for _ in 0..<60 where g.state.boat.phase != .searching { g.advance(60) }
            g.advance(300); guard let a = g.searchedWater.first?.line.first else { return XCTFail() }
            let t = g.clock; g.advance(1800)
            let b = g.searchedWater.first!.line.first!, d = Drifter.expectedPersonDrift(g.state.weather, t, g.clock)
            XCTAssertLessThan((b - a).distance(to: d), 1)
        }
    }
    /// A case saved by an older build has no number of passes.
    func testOldPlansStillOpen() throws {
        let old = #"{"kind":"victorSierra","center":{"x":1,"y":2},"reference":0,"heading":30,"spacing":900,"length":0,"width":0}"#
        let p = try JSONDecoder().decode(SearchPlan.self, from: Data(old.utf8))
        XCTAssertNil(p.passes); XCTAssertEqual(p.path.count, 10)
    }
}

final class FuelTests: XCTestCase {
    func testFasterBurnsMore() {
        for k in stride(from: 0.0, to: 40, by: 1) { XCTAssertGreaterThan(Tuning.gallonsPerHour(k + 1), Tuning.gallonsPerHour(k)) }
        XCTAssertEqual(Tuning.fuelGallons / Tuning.gallonsPerHour(25) * 25, 200, accuracy: 2)     // the published range
    }
    /// The crew says how much fuel they have on scene, warns before the limit, then heads home with fuel to spare.
    func testCrewReportsFuelAndGoesHomeInTime() {
        var warned = 0
        for s in UInt64(1)...8 {
            let g = Game(seed: s, edition: .kayak); g.reply(0); g.perform(.launch)
            for _ in 0..<40 where g.state.boat.phase != .standingBy { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
            guard g.state.boat.phase == .standingBy else { continue }
            let p = SearchPlan(kind: .victorSierra, center: g.kayak.position + Vec(-9000, 0), reference: g.clock, heading: 0, spacing: Unit.nm)
            g.order(p); var last = 1.0
            for _ in 0..<720 where !g.isClosed && ![.returning, .refueling, .moored].contains(g.state.boat.phase) {
                g.advance(60); if g.state.prompt != nil { g.reply(0) }
                XCTAssertLessThanOrEqual(g.fuelLeft, last); last = g.fuelLeft
                if g.state.boat.phase == .standingBy { g.order(SearchPlan(kind: .victorSierra, center: g.state.boat.position, reference: g.clock, heading: 0, spacing: Unit.nm / 2)) }
            }
            let lines = g.state.messages.map(\.line)
            // Heather: "When boat gets on scene can use one message for on scene and endurance instead of 2".
            if let m = g.state.messages.first(where: { $0.line == "onScene" }) { XCTAssertTrue(m.text.contains("endurance"), m.text); XCTAssertFalse(lines.contains("endurance"), "seed \(s)") }
            guard let home = lines.lastIndex(where: { $0 == "crewLimit" || $0 == "fuel" }) else { continue }
            warned += 1
            XCTAssertLessThan(lines.firstIndex(of: "low") ?? .max, home); XCTAssertEqual(lines.filter { $0 == "low" }.count, 1)
            while g.state.boat.phase == .returning { g.advance(60) }
            XCTAssertGreaterThan(g.fuelLeft, 0.15)
        }
        XCTAssertGreaterThan(warned, 0)
    }
    func testRunningOutOfFuelSendsThemHome() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.reply(0); g.perform(.launch)
        for _ in 0..<40 where !g.state.boat.isOut { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        XCTAssertTrue(g.state.boat.isOut); g.state.boat.gallons = 84; g.advance(60)
        XCTAssertEqual(g.state.boat.phase, .returning); XCTAssertTrue(g.state.messages.contains { $0.line == "fuel" })
    }
}

final class PatrolTests: XCTestCase {
    /// Runs a case where the station only asks the patrol, and gives back the lines heard.
    private func ask(_ seed: UInt64, first: Bool = false, near: Int = 0, _ each: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .kayak, isFirst: first); g.reply(1); g.perform(.patrol)
        for _ in 0..<900 where !g.isClosed {
            g.advance(60)
            if let q = g.state.prompt { g.reply(q.replies.count > near && q.replies[0].line == "patrolBeach" ? near : 0) }
            each(g)
            if let p = g.state.patrol, [.home, .noCrew, .tooRough].contains(p.phase) { break }
        }
        return g
    }
    func testTheyAnswerAndDecideForThemselves() {
        var ends: [String: Int] = [:]
        for s in UInt64(1)...40 {
            let g = ask(s), lines = g.state.messages.map(\.line), i = lines.firstIndex(of: "patrolAsk")!
            let answer = lines[(i + 1)...].first { $0.hasPrefix("patrol") }
            XCTAssertTrue(["patrolYes", "patrolNo", "patrolRough"].contains(answer), "seed \(s)")
            ends[answer ?? "none", default: 0] += 1
            if g.state.weather.month == 10 { XCTAssertEqual(answer, "patrolNo") }
            if answer != "patrolYes" { XCTAssertFalse(g.available(.patrol).allowed) }
        }
        XCTAssertGreaterThan(ends["patrolYes"] ?? 0, 8); XCTAssertGreaterThan(ends["patrolNo"] ?? 0, 3)
    }
    /// They search in deep enough water, report their fuel, and go home with some left. Their searching narrows the likely area.
    func testTheySearchReportAndGoHome() {
        var home = 0, found = 0, reported = 0
        for s in UInt64(1)...30 {
            var last = 1.0
            let g = ask(s, near: Int(s % 2)) { g in
                guard let p = g.state.patrol, p.isOut else { return }
                if p.phase != .recovering, !Harbor.contains(p.position) { XCTAssertGreaterThan(SeaChart.ludington.depth(p.position), 0, "seed \(s)") }
                XCTAssertLessThanOrEqual(p.fuelLeft, last); last = p.fuelLeft
            }
            let lines = g.state.messages.map(\.line)
            guard lines.contains("patrolOut") else { continue }
            if lines.contains("patrolLow") { reported += 1 }
            if lines.contains("patrolHome") { home += 1; XCTAssertGreaterThan(g.state.patrol!.fuelLeft, 0.15); XCTAssertGreaterThan(g.searched, 0) }
            if let i = lines.firstIndex(where: { ["patrolWell", "patrolPoor", "patrolLost"].contains($0) }) {
                found += 1; XCTAssertEqual(g.state.outcome, ["patrolWell": .foundWell, "patrolPoor": .foundPoor, "patrolLost": .foundDeceased][lines[i]], "seed \(s)")
            }
        }
        XCTAssertGreaterThan(home, 2); XCTAssertGreaterThan(found, 1); XCTAssertGreaterThan(reported, 2)
    }
    /// Heather, December 29: they say nothing about fuel, only once that their time is short.
    func testTheyWarnOnceBeforeGoingInAndNeverGiveTheirFuel() {
        var warned = [0, 0]
        for s in UInt64(1)...30 {
            let g = Game(seed: s, edition: .kayak); g.reply(1); g.perform(.patrol); g.perform(.harborOne)
            for _ in 0..<400 where !g.isClosed { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
            for (i, name) in ["patrol", "harbor"].enumerated() {
                let said = g.state.messages.filter { $0.line.hasPrefix(name) }, lines = said.map(\.line)
                for m in said where m.line != name + "Home" { XCTAssertFalse(m.text.lowercased().contains("fuel"), m.text) }
                XCTAssertLessThanOrEqual(lines.filter { $0 == name + "Low" }.count, 1, "seed \(s)")
                guard let home = said.first(where: { $0.line == name + "Home" }) else { continue }
                guard let low = said.first(where: { $0.line == name + "Low" }) else { XCTFail("\(name) went in without a warning, seed \(s)"); continue }
                XCTAssertLessThan(low.time, home.time); XCTAssertLessThan(home.time - low.time, 50 * 60, "seed \(s)"); warned[i] += 1
            }
        }
        XCTAssertGreaterThan(warned[0], 2); XCTAssertGreaterThan(warned[1], 2); print("Warned:", warned)
    }
    /// A case saved by build 7 has a fuel step that is no longer used, and no warning.
    func testBuild7PatrolsStillOpen() throws {
        var p = Patrol(.sheriff); p.gallons = 40
        var d = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as? [String: Any]); d["saidLow"] = nil; d["toldFuel"] = 2
        XCTAssertEqual(try JSONDecoder().decode(Patrol.self, from: JSONSerialization.data(withJSONObject: d)), p)
    }
    func testTheFirstCaseMeetsThem() {
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.perform(.patrol); g.reply(1)
        for _ in 0..<90 where g.state.patrol?.phase != .searching || g.state.patrol?.isOnTheWay == true { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        XCTAssertEqual(g.state.patrol?.phase, .searching)
        g.perform(.patrol); g.advance(10); XCTAssertEqual(g.state.messages.last?.line, "patrolStatus")
    }
    /// Harbor One answers without a question, keeps near the harbor, and can make the rescue too.
    func testHarborOneStaysNearTheHarbor() {
        var out = 0, found = 0
        for s in UInt64(1)...30 {
            let g = Game(seed: s, edition: .kayak); g.reply(1); g.perform(.harborOne); g.advance(10)
            XCTAssertTrue(["harborYes", "harborNo", "harborRough"].contains(g.state.messages.last?.line), "seed \(s)")
            for _ in 0..<400 where !g.isClosed && [.asked, .preparing, .transit, .searching, .recovering, .returning].contains(g.state.harborOne?.phase) {
                g.advance(60); if g.state.prompt != nil { g.reply(0) }
                if let p = g.helpers.first, p.phase != .recovering { XCTAssertLessThan(p.position.distance(to: Place.harborEntrance), 6000, "seed \(s)"); XCTAssertTrue(Harbor.contains(p.position) || SeaChart.ludington.depth(p.position) > 0) }
            }
            let lines = g.state.messages.map(\.line)
            if lines.contains("harborHome") || lines.contains("harborRough") { out += 1 }
            if lines.contains("harborFound") { found += 1; XCTAssertTrue([.foundWell, .foundPoor, .foundDeceased].contains(g.state.outcome)) }
        }
        XCTAssertGreaterThan(out, 3)
        print("Harbor One finds", found, "of 30")
    }
    /// Both out at once with the station's own boat: one rescue, one ending.
    func testAllThreeBoatsTogether() {
        for s in UInt64(0)...8 {
            let g = Game(seed: s, edition: .phone, isFirst: s == 0); g.perform(.patrol); g.perform(.harborOne)
            _ = AutoPlay.run(g); let lines = g.state.messages.map(\.line)
            XCTAssertTrue(g.isClosed)
            XCTAssertLessThanOrEqual(lines.filter { ["foundWell", "foundPoor", "foundLost", "patrolWell", "patrolPoor", "patrolLost", "harborFound"].contains($0) }.count, 1, "seed \(s)")
        }
    }
    /// Saves from before the patrol, and saves with it out, both open and carry on.
    func testSavesWithAndWithoutThePatrol() throws {
        let g = Game(seed: 0, edition: .kayak, isFirst: true); g.perform(.patrol)
        for _ in 0..<40 { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        let back = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g.state)))
        XCTAssertEqual(back.state.patrol, g.state.patrol)
        for _ in 0..<20 { g.advance(60); back.advance(60) }
        XCTAssertEqual(back.state.patrol, g.state.patrol); XCTAssertEqual(back.state.boat, g.state.boat)
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Game(seed: 3, edition: .phone).state)) as! [String: Any]
        old["patrol"] = nil; old["harborOne"] = nil
        XCTAssertNil(try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: old)).patrol)
    }
}
