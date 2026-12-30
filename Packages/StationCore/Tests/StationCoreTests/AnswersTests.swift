import XCTest
@testable import StationCore

/// Heather, December 29, build 10: "county doesn't reply but it wants me to". REPLY may light only after someone else has spoken.
final class AnswersTests: XCTestCase {
    func testREPLYOnlyLightsWhenSomeoneHasCalled() {
        var asked: Set<String> = []
        for kind in CaseKind.allCases { for seed in 1...6 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: kind); var r = SeededRandom(seed: seed &* 31), last: Int?
            func check(_ after: String) {
                guard let p = g.state.prompt else { last = nil; return }
                guard p.messageID != last else { return }
                last = p.messageID; let m = g.state.messages[p.messageID]; asked.insert(m.line)
                XCTAssertNotEqual(m.speaker, .station, "\(kind) \(seed) after \(after): REPLY lit after the station's own call, \(m.line)")
                // What the player is answering has to come after the station's own last call to the same people.
                // Calling the ambulance is said to County, and leaves 29500's own question open.
                if after.hasPrefix("order"), !(g.state.messages.last!.line == "medicEarly" && m.speaker == .rescue29) { XCTAssertFalse(g.state.messages.last!.speaker == .station && g.state.messages.last!.id > p.messageID, "\(kind) \(seed) after \(after): nobody answered \(g.state.messages.last!.line)") }
            }
            check("the start")
            while !g.isClosed, g.clock < g.state.opened + 5 * 3600 {
                if g.state.prompt != nil, r.chance(0.7) { g.reply(Int(r.uniform(0, Double(g.state.prompt!.replies.count) - 0.01))); check("a reply") }
                let had = g.state.prompt != nil
                if r.chance(0.5), let o = g.orders.filter({ $0 != .suspend && $0 != .recall && g.available($0).allowed }).randomElement(using: &r) { g.perform(o); if !had { check("order \(o)") } }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, let s = g.suggestion() { g.order(s.plan) }
                g.advance(20); check("a while")
            }
        } }
        for l in ["callHere", "callHere@disabled", "callHere@sinking", "callHere@overdue", "deputiesWhere"] { XCTAssertTrue(asked.contains(l), "never asked: \(l)") }
    }
}
