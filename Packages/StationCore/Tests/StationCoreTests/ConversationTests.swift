import XCTest
@testable import StationCore

/// Calls that overlap, and how fast people answer (Heather, build 10).
final class ConversationTests: XCTestCase {
    private func line(_ g: Game) -> String? { g.state.prompt.map { g.state.messages[$0.messageID].line } }

    /// "I was talking to kayak caller and kestrel called which ended previous call."
    func testAnotherCallWaitsForTheKayaker() throws {
        var tried = 0
        for seed in 1..<40 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone)
            for _ in 0..<400 where g.state.phone?.mode != .direct && !g.isClosed { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            for _ in 0..<6 where g.state.prompt == nil { g.advance(10) }
            guard g.state.phone?.mode == .direct, let before = g.state.prompt, g.state.messages[before.messageID].speaker == .caller else { continue }
            tried += 1
            // The Kestrel calls while the question is showing, and again while the kayaker is about to answer.
            let id = g.say("sighted", ["time": "0905", "miles": Script.lists["count"]![1], "direction": Script.lists["direction"]![0], "mark": Script.lists["mark"]![0]]); g.ask(id, [Reply(label: "Roger", line: "rogerKestrel", effect: .checkKayak)])
            XCTAssertEqual(g.state.prompt?.messageID, before.messageID); XCTAssertEqual(g.state.phone?.mode, .direct); XCTAssertEqual(g.waitingCalls.count, 1)
            g.reply(0); g.nextCall(); XCTAssertNil(g.state.prompt, "nobody cuts in before the answer")
            for _ in 0..<4 where g.state.prompt == nil && g.state.phone?.mode == .direct { g.advance(10) }
            if g.state.phone?.mode == .direct { XCTAssertEqual(g.state.messages[g.state.prompt!.messageID].speaker, .caller) }
            // It comes up once the kayaker is off the line.
            for _ in 0..<12 where g.state.phone?.mode == .direct { if let p = g.state.prompt { g.reply(p.replies.lastIndex { $0.effect == .hangUp } ?? 0) }; g.advance(10) }
            for _ in 0..<8 where g.state.prompt?.messageID != id && !g.isClosed { g.advance(10) }
            XCTAssertEqual(g.state.prompt?.messageID, id, "seed \(seed) \(String(describing: line(g)))")
        }
        XCTAssertGreaterThan(tried, 4)
    }
    /// A pilot over a survivor may break in. Then the first talk picks up where it stopped.
    func testAnUrgentCallGivesTheTalkBack() {
        let g = Game(seed: 5, edition: .phone, kind: .overdue), first = g.state.prompt!
        let id = g.say("patrolLow"); g.ask(id, [Reply(label: "In", line: "heloDeploy", effect: .none, tag: "swimIn")])
        XCTAssertEqual(g.state.prompt?.messageID, id); g.reply(0); g.nextCall(); XCTAssertEqual(g.state.prompt, first.expiring(g.state.prompt!.expires))
    }
    /// No question is ever thrown away by another, in any kind of case, unless it is settled, answered or minutes old.
    func testNoCallReplacesAnother() {
        for k in CaseKind.allCases { for seed in 0..<6 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); var last: Prompt?, wait = 0
            for _ in 0..<900 where !g.isClosed {
                if let p = last, !g.isClosing(p), let now = g.state.prompt, now.messageID != p.messageID, g.party(g.state.messages[now.messageID].speaker) != g.party(g.state.messages[p.messageID].speaker), g.clock < p.expires {
                    XCTAssertTrue(now.replies.contains { $0.tag == "swimIn" } || g.isAsked(p.messageID) || g.state.handover != nil || g.state.messages.contains { ["skLost", "iceBroke", "lostCall"].contains($0.line) && $0.time >= g.clock - 30 }, "\(k) \(seed): \(g.state.messages[p.messageID].line) lost to \(g.state.messages[now.messageID].line)")
                }
                last = g.state.prompt; wait += 1
                if g.state.prompt != nil, wait > 4 { g.reply(0); wait = 0; last = nil }
                for o in [Order.launch, .broadcast, .helicopter, .county, .phoneCompany, .harborOffice, .patrol, .harborOne, .assist] where g.available(o).allowed && g.orders.contains(o) && g.clock > g.state.opened + 60 { g.perform(o); break }
                g.advance(10)
            }
        } }
    }
    /// On the telephone an answer follows the question the way talk does. Build 10 could take nineteen seconds.
    func testPhoneAnswersComePromptly() {
        for k in [CaseKind.breakwater, .overdue, .ice] { for seed in 0..<5 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k)
            for _ in 0..<3 {
                guard let r = g.state.prompt?.replies.first, r.effect == .story, r.tag != "icePhone" else { break }
                g.reply(0); let asked = g.state.messages.last!, said = Double(asked.silentLength) / RadioSound.sampleRate, n = g.state.messages.count
                for _ in 0..<400 where g.state.messages.count == n { g.advance(0.1) }
                XCTAssertLessThan(g.clock - asked.time - said, 2, "\(k) \(asked.line)"); XCTAssertGreaterThan(g.clock - asked.time, said - 0.2)
                for _ in 0..<40 where g.state.prompt == nil { g.advance(0.5) }
            }
        } }
    }
    /// Whoever is asked says something right away, even when finding out takes half an hour (County, overdue sailboat, build 10).
    func testEveryRequestIsAcknowledged() {
        let from: [Order: Set<Speaker>] = [.county: [.county], .phoneCompany: [.county], .harborOffice: [.harborOffice], .helicopter: [.sector], .deputies: [.county], .airboat: [.county], .iceTeam: [.iceTeam], .ambulances: [.county], .patrol: [.patrol], .harborOne: [.harborOne], .launch: [.rescue29], .towboat: [.towboat], .sheriffTow: [.patrol, .county], .updateHelo: [.helo], .locate: [.sector], .surgeon: [.sector], .manifest: [.county], .lookout: [.county], .fireBoat: [.harborOne], .replay: [.sector], .retrace: [.mate], .meet: [.tugMaster]]
        for k in CaseKind.allCases { for seed in 0..<4 as Range<UInt64> { for order in [1, -1] {
            let g = Game(seed: seed, edition: .phone, kind: k)
            for _ in 0..<60 where !g.isClosed {
                for o in (order == 1 ? g.orders : g.orders.reversed()) { if let who = from[o], g.available(o).allowed {
                    let n = g.state.messages.count; g.perform(o); guard g.state.messages.count > n else { continue }
                    let t = g.clock; var heard = false
                    for _ in 0..<200 where !g.isClosed && !heard { heard = g.state.messages[n...].contains { who.contains($0.speaker) }; if !heard { g.advance(1) } }
                    // A rescue ends the question: everyone is told to stand down.
                    XCTAssertTrue(heard || g.isClosed || g.state.handover.map { $0.found >= t } == true, "\(k) \(o) silent after \(Int(g.clock - t)) s, seed \(seed) \(g.state.messages.suffix(5).map(\.line)) \(g.state.prompt != nil) \(g.state.handover != nil)")
                } }
                g.advance(60); if g.state.prompt != nil { g.reply(0) }
            }
        } } }
    }
}
private extension Prompt { func expiring(_ t: Double) -> Prompt { var p = self; p.expires = t; return p } }
