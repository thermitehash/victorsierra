import XCTest
@testable import StationCore

/// The six newest Ludington cases.
final class LudingtonTests: XCTestCase {
    static let kinds: [CaseKind] = [.tug, .pier, .floatie, .fire, .hoax, .overboard]
    private func lines(_ g: Game) -> [String] { g.state.messages.map(\.line) }

    func testTheyFollowTheFirstSix() { XCTAssertEqual(Array(CaseKind.allCases.suffix(6)), Self.kinds) }
    /// Every line exists once, and a special version always has the ordinary line's name before the "@".
    func testEveryLineIsNamedOnce() {
        XCTAssertEqual(Set(Script.newerLines.map(\.id)).count, Script.newerLines.count)
        XCTAssertEqual(Set(Script.all.map(\.id)).count, Script.all.count)
        for l in Script.newerLines { if let at = l.id.firstIndex(of: "@") { XCTAssertNotNil(CaseKind(rawValue: String(l.id[l.id.index(after: at)...])), l.id) } }
    }
    /// The flight surgeon decides on the hoist, and nobody is flown when the answer is no.
    func testTheSurgeonDecides() {
        var yes = 0, no = 0
        for seed in 0..<60 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .tug); _ = AutoPlay.run(g)
            XCTAssertEqual(lines(g).contains("surgeonYes"), g.more.grave, "seed \(seed)")
            if g.more.grave { yes += 1 } else { no += 1; XCTAssertFalse(lines(g).contains("heloPerson")) }
        }
        XCTAssertGreaterThan(yes, 4); XCTAssertGreaterThan(no, 4)
    }
    /// Whoever counts by name learns that someone is missing. Nobody is told more than was asked.
    func testTheCountCanBeWrong() {
        var short = 0
        for seed in 0..<30 as Range<UInt64> { let g = Game(seed: seed, edition: .phone, kind: .pier); _ = AutoPlay.run(g); XCTAssertFalse(g.more.trap, "seed \(seed)"); if lines(g).contains(where: { ["prNamesDone", "prBoatNames", "prShort", "prBoatShort"].contains($0) }) { short += 1 } }
        XCTAssertGreaterThan(short, 5)
    }
    /// Finding the deckhand first must not lock the search for the others open for ever.
    func testASearchForTheOthersCanStillBeStopped() {
        for k in [CaseKind.pier, .sinking] { for seed in 0..<60 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k)
            for _ in 0..<1500 where !g.isClosed {
                if g.state.prompt != nil { g.reply(g.soundReply) }
                for o in [Order.launch, .helicopter] where g.available(o).allowed { g.perform(o) }
                g.advance(30)
                if let s = g.state.story, s.found != nil, s.raftFound == nil, !g.isClosed, ![.investigating, .recovering].contains(g.state.boat.phase) { XCTAssertTrue(g.available(.suspend).allowed, "\(k) \(seed)") }
            }
        } }
    }
    /// Someone who does nothing gets no credit for a count they never checked.
    func testNoCreditForACountNobodyChecked() {
        for seed in 0..<30 as Range<UInt64> { let g = Game(seed: seed, edition: .phone, kind: .pier); while !g.isClosed, g.clock < g.state.opened + 40 * 3600 { g.advance(120) }; XCTAssertLessThanOrEqual(g.review()?.items.first { $0.title == "Deciding alongside" }?.points ?? 0, 5, "\(seed)") }
    }
    /// The false call is sometimes real, and nothing on the screens says which before the case ends.
    func testAFalseCallIsSometimesReal() {
        var real = 0
        for seed in 0..<200 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .hoax); if g.more.isReal { real += 1 }
            XCTAssertNil(g.revealed); XCTAssertFalse(g.newerWhy.localizedCaseInsensitiveContains("false") || g.newerWhy.localizedCaseInsensitiveContains("hoax"))
        }
        XCTAssertTrue((30...75).contains(real), "\(real)")
        XCTAssertFalse(CaseKind.hoax.title.localizedCaseInsensitiveContains("hoax") || CaseKind.hoax.title.localizedCaseInsensitiveContains("false"))
    }
    /// Never told, and never suggested, as anything but a fall.
    func testAFallIsAFall() {
        for l in Script.newerLines { XCTAssertNil(l.template.range(of: "jumped overboard|suicid|on purpose|depress|note he left", options: [.regularExpression, .caseInsensitive]), l.id) }
        for seed in 0..<6 as Range<UInt64> { let g = Game(seed: seed, edition: .phone, kind: .overboard); _ = AutoPlay.run(g); XCTAssertNil(g.endStory.range(of: "jump|suicid|purpose", options: [.regularExpression, .caseInsensitive])) }
    }
}
