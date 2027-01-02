import XCTest
@testable import StationCore

/// "Helicopter clears itself once boat found. Should be cleared by station. Time left idle should count against player score." (Heather, build 12)
final class WaitingTests: XCTestCase {
    /// Plays a case soundly, but never lets the aircraft go unless `frees`.
    private func play(_ k: CaseKind, _ seed: UInt64, frees: Bool, each: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: k); var n = 0
        while !g.isClosed, n < 4000 {
            n += 1
            if let p = g.state.prompt {
                let i = g.soundReply
                if !["airRelease", "wrRelease"].contains(p.replies[i].tag) || p.replies.count > 1 || frees { g.reply(i) }
            }
            for o in [Order.harborOffice, .launch, .helicopter] where g.available(o).allowed && !(o == .helicopter && g.assets.contains { $0.kind == .helicopter }) && !(k == .overdue && o != .harborOffice && g.clock < g.state.opened + 600) { g.perform(o) }
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
            g.advance(10); each(g)
        }
        return g
    }
    private let ownWord: Set = ["heloBingo", "heloFuel", "heloSailFuel", "fuelCrew"]
    func testOnlyTheStationOrTheFuelSendsTheAircraftHome() {
        var let_go = 0, waited = 0, fuel = 0
        for k in CaseKind.allCases { for seed in 0..<5 as Range<UInt64> { for frees in [true, false] {
            var before: Asset.Phase?
            let g = play(k, seed, frees: frees) { g in
                guard let a = g.assets.last(where: { $0.kind == .helicopter }) else { return }
                defer { before = a.phase }
                if !g.isClosed, a.phase == .waiting, g.state.flight?.release != nil { waited += 1; XCTAssertTrue(g.canRelease || g.state.flight?.release?.freed != nil) }
                guard a.phase == .leaving, before != nil, before != .leaving, g.state.flight?.lift == nil else { return }
                let said = Set(g.state.messages.map(\.line))
                XCTAssertTrue(said.contains("tellRelease") || said.contains("fuelGo") || !said.isDisjoint(with: self.ownWord), "\(k) \(seed): it left without a word from the station")
                if said.contains("tellRelease") { let_go += 1 } else { fuel += 1 }
            }
            let said = g.state.messages.map(\.line)
            XCTAssertFalse(said.contains("heloHome") || said.contains("heloLeavesNow"))
            if let i = said.firstIndex(of: "heloFreed") { XCTAssertTrue(said[..<i].contains("tellRelease")) }
            XCTAssertLessThanOrEqual(said.filter { $0 == "heloFreed" }.count, 1, "\(k) \(seed)")
        } } }
        XCTAssertGreaterThan(let_go, 5); XCTAssertGreaterThan(waited, 5); print("let go \(let_go), fuel \(fuel), waited \(waited)")
    }
    func testTheOrderPanelReleasesItToo() {
        var n = 0
        for k in [CaseKind.kayak, .overdue, .sinking, .breakwater] { for seed in 0..<6 as Range<UInt64> {
            var done = false
            _ = play(k, seed, frees: false) { g in
                guard !done, g.canRelease else { return }
                done = true; n += 1
                XCTAssertTrue(g.orders.contains(.updateHelo), "\(k)"); XCTAssertEqual(g.title(of: .updateHelo), "Release Rescue 6059"); XCTAssertTrue(g.available(.updateHelo).allowed)
                g.perform(.updateHelo); XCTAssertFalse(g.canRelease); XCTAssertFalse(g.state.isAskedAnywhere("airRelease"))
                g.advance(60); if !g.isClosed { XCTAssertEqual(g.assets.last { $0.kind == .helicopter }?.phase, .leaving, "\(k) \(seed)") }
            }
        } }
        XCTAssertGreaterThan(n, 3)
    }
    func testIdleTimeCosts() {
        // The same case, with a boat that never gets a plan.
        func run(_ idle: Bool) -> Game {
            let g = Game(seed: 4, edition: .phone); g.perform(.launch)
            while !g.isClosed, g.clock < g.state.opened + 3 * 3600 {
                if g.state.prompt != nil { g.reply(0) }
                if !idle, g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
                g.advance(10)
            }
            g.perform(.suspend); g.advance(600); return g
        }
        let slow = run(true), quick = run(false)
        XCTAssertGreaterThan(slow.state.log.idleBy?["boat"] ?? 0, 1800); XCTAssertLessThan(quick.state.log.idleBy?["boat"] ?? 0, 300)
        XCTAssertNotNil(slow.state.log.idleBy)
        // Heather, January 1: "Says boat waited 33 min for orders but not sure when and where that happened."
        let waits = slow.boatWaits, note = slow.review()?.items.first { $0.title == "Nobody left waiting" }?.note ?? ""
        XCTAssertFalse(waits.isEmpty); XCTAssertEqual(waits.reduce(0) { $0 + $1.to - $1.from }, slow.state.log.idleBy?["boat"] ?? 0, accuracy: 60)
        XCTAssertTrue(note.contains("\(Clock.text(waits[0].from)) to \(Clock.text(waits[0].to)) "), note); print("waits", note)
        // The advice fits where the boat waited.
        let places = (slow.state.log.left ?? []).filter { $0.who == "boat" && $0.to - $0.from >= 60 }.compactMap(\.place)
        XCTAssertEqual(note.contains("it was ready to go out again"), places.contains("at the station")); XCTAssertEqual(note.contains("next plan ready"), places.contains { $0 != "at the station" })
    }
    /// Whoever acts at once is never charged, and waiting that the game forces doesn't count.
    func testSoundPlayIsNeverChargedForWaiting() {
        for k in CaseKind.allCases { for seed in 0..<6 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); _ = AutoPlay.run(g)
            guard let i = g.review()?.items.first(where: { $0.title == "Nobody left waiting" }) else { continue }
            XCTAssertGreaterThanOrEqual(Double(i.points), 0.85 * Double(i.outOf), "\(k) \(seed) \(i.note) \(g.state.log.idleBy ?? [:])")
        } }
    }
    func testPausedTimeCannotCount() {
        let g = Game(seed: 4, edition: .phone); g.perform(.launch); let a = g.state; for _ in 0..<100 { g.advance(0) }; XCTAssertEqual(a.log, g.state.log)
    }
}

/// "Overdue sailboat has a few delayed responses." and what Heather heard in build 12.
final class PromptReplyTests: XCTestCase {
    /// After every call the station makes, someone answers within a breath, or has said when they will call back.
    func testSomebodyAlwaysAnswersSoon() {
        for (k, orders) in [(CaseKind.overdue, [Order.harborOffice, .county, .phoneCompany, .helicopter]), (.disabled, [.towboat, .sheriffTow]), (.breakwater, [.deputies]), (.ice, [.helicopter, .airboat, .iceTeam, .ambulances])] {
            for o in orders { for seed in 0..<4 as Range<UInt64> {
                let g = Game(seed: seed, edition: .phone, kind: k); g.perform(o)
                let mine = g.state.messages.last { $0.speaker == .station }!, end = g.clock + Double(mine.silentLength) / RadioSound.sampleRate, n = g.state.messages.count
                while g.state.messages.count == n, g.clock < end + 60 { g.advance(1) }
                XCTAssertGreaterThan(g.state.messages.count, n, "\(k) \(o)"); XCTAssertLessThan(g.clock - end, 22, "\(k) \(o) \(seed): nobody answered for \(Int(g.clock - end)) s")
            } }
        }
    }
    func testAPromisedCallComesWhenTheScreenSays() {
        let g = Game(seed: 3, edition: .phone, kind: .overdue); g.perform(.county); XCTAssertEqual(g.callingBack.count, 1); XCTAssertTrue(g.callingBack[0].hasPrefix("County, about the harbors: in about"))
        for _ in 0..<80 where !g.isClosed && !g.callingBack.isEmpty { g.advance(10) }
        XCTAssertTrue(g.callingBack.isEmpty, "within 13 minutes"); XCTAssertTrue(g.state.messages.contains { $0.line.hasPrefix("odHarbor") && $0.line != "odHarborsRoger" })
    }
    /// SOURCE: NENA-STA-048.1-2026, 4.3.
    func testAPositionIsSaidWithItsUnits() {
        XCTAssertEqual(Script.figures("43 58.2"), ["digit 4", "digit 3", "degrees", "digit 5", "digit 8", "digit .", "digit 2", "minutes"]); XCTAssertEqual(Script.figures("270"), ["digit 2", "digit 7", "digit 0"])
        let g = Game(seed: 3, edition: .phone, kind: .disabled), m = g.state.messages.first { $0.line == "dzReport" }!, p = m.pieces.first { $0.kind == .digits }!
        XCTAssertEqual(Script.clips(m.speaker, p).count, 8); XCTAssertTrue(Set(Script.recordings.map(\.name)).isSuperset(of: Script.clips(m.speaker, p)))
        XCTAssertEqual(m.words(clips: m.silentClips, times: [:]).map(\.text).joined(separator: " "), m.text)
    }
    /// SOURCE: SAR Addendum M16130.2D, 2.6.1. Not before anyone is in danger.
    func testAPanPanWaitsForDanger() {
        var later = 0
        for seed in 0..<6 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .disabled); guard !g.isUrgentNow else { continue }
            XCTAssertFalse(g.available(.broadcast).allowed); XCTAssertTrue(g.orders.contains(.broadcast)); XCTAssertEqual(g.title(of: .broadcast), "Broadcast to all vessels: a pan-pan")
            while !g.isClosed, !g.available(.broadcast).allowed { if g.state.prompt != nil { g.reply(0) }; g.advance(60) }
            guard !g.isClosed else { continue }
            later += 1; g.perform(.broadcast); XCTAssertEqual(g.state.messages.last?.line, "broadcast@disabled"); XCTAssertFalse(g.available(.broadcast).allowed)
        }
        XCTAssertGreaterThan(later, 2)
    }
}
