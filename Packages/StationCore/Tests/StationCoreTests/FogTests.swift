import XCTest
@testable import StationCore

/// Heather, in the breakwater case: "Why is harbor and marine boats not options in this case?" and "Also why would third coast lady not respond to relay mayday"
final class FogTests: XCTestCase {
    /// Plays the case with both local boats asked and 29500 kept in, so that they are the ones who find people.
    private func play(_ seed: UInt64, launch: Bool = false, _ look: (Game) -> Void = { _ in }) -> Game {
        let g = Game(seed: seed, edition: .phone, kind: .pier)
        while !g.isClosed, g.clock < g.state.opened + 3 * 3600 {
            if g.state.prompt != nil { let p = g.state.prompt!; g.reply(p.replies.firstIndex { $0.tag == "prNames" } ?? 0) }
            for o in [Order.patrol, .harborOne] + (launch ? [.launch] : []) where (o == .patrol ? g.state.patrol == nil : o == .harborOne ? g.state.harborOne == nil : true) && g.available(o).allowed { g.perform(o) }
            g.advance(10); look(g)
        }
        return g
    }
    func testBothLocalBoatsCanBeAskedAndSomeComeSlowly() {
        var out = Set<String>(), lines = Set<String>()
        for seed in 1...24 as ClosedRange<UInt64> {
            let g0 = Game(seed: seed, edition: .phone, kind: .pier); XCTAssertTrue(g0.orders.contains(.patrol) && g0.orders.contains(.harborOne)); XCTAssertTrue(g0.available(.patrol).allowed)
            let g = play(seed) { g in for p in g.helpers { out.insert(p.owner.name); XCTAssertLessThanOrEqual(p.speedKnots, Tuning.fogSmallKnots + 0.01) } }
            lines.formUnion(g.state.messages.map(\.line))
        }
        print("FOG", out, lines.filter { $0.hasPrefix("patrol") || $0.hasPrefix("harbor") || $0.hasPrefix("prPatrol") || $0.hasPrefix("prHarbor") }.sorted())
        XCTAssertEqual(out.count, 2); XCTAssertTrue(lines.contains("harborFog")); XCTAssertTrue(lines.contains { $0.hasPrefix("prPatrol") || $0.hasPrefix("prHarbor") }, "one of them finds the group")
        XCTAssertFalse(lines.contains("patrolKayak"), "there is only one place to look")
    }
}
extension FogTests {
    /// Every boat with a voice that is near enough to matter answers the relay, and comes or says why not.
    func testBoatsNearbyAnswerTheRelay() {
        var lines: [CaseKind: Set<String>] = [:], silent: [String] = []
        for k in [CaseKind.pier, .kayak, .breakwater, .sinking, .floatie, .overboard] { for seed in 1...(k == .pier ? 40 : 14) as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k); g.advance(60); g.perform(.broadcast); let at = g.clock
            let near = g.passing.filter { [Traffic.coho, Traffic.lady].contains($0.name) && $0.position.distance(to: g.datum ?? g.kayak.position) < Tuning.relayReach }.map(\.name)
            while !g.isClosed, g.state.handover == nil, g.clock < at + 400 { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            let said = Set(g.state.messages.map(\.line)); lines[k, default: []].formUnion(said.filter { $0.hasPrefix("lady") || $0.hasPrefix("charter") || $0.hasPrefix("ship") })
            guard !g.isClosed, g.state.handover == nil, g.passing.contains(where: { near.contains($0.name) }) else { continue }
            if near.contains(Traffic.lady), !said.contains(where: { $0.hasPrefix("lady") }) { silent.append("\(k) \(seed) lady") }
            if near.contains(Traffic.coho), !said.contains(where: { $0.hasPrefix("charter") }) { silent.append("\(k) \(seed) coho") }
        } }
        print("RELAY", lines.map { "\($0.key): \($0.value.sorted())" }.joined(separator: "\n"))
        XCTAssertEqual(silent, [])
        XCTAssertTrue(lines[.pier]!.contains("shipCant"))
    }
    /// The case Heather played: a second charter boat is out in the fog when the station calls. Few mornings have one, so the test looks for them.
    func testTheThirdCoastLadyAnswersAtTheBreakwater() {
        var out = 0, said = Set<String>()
        for seed in 1...400 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .pier); g.advance(60)
            guard g.passing.contains(where: { $0.name == Traffic.lady && $0.position.distance(to: g.datum ?? g.kayak.position) < 15 * Unit.nm }) else { continue }
            out += 1; g.perform(.broadcast); let at = g.clock
            while !g.isClosed, g.clock < at + 120 { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            let l = g.state.messages.map(\.line).filter { $0.hasPrefix("lady") }; XCTAssertFalse(l.isEmpty && !g.isClosed, "seed \(seed)"); said.formUnion(l)
            if out == 12 { break }
        }
        print("LADY", out, said.sorted()); XCTAssertGreaterThan(out, 3); XCTAssertTrue(said.contains { ["ladyComing", "ladyNear"].contains($0) })
    }
    /// In thick fog nobody runs fast, and the yachts stay in.
    func testBoatsGoSlowlyInFog() {
        for seed in 1...20 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .pier); XCTAssertTrue(g.isThickFog)
            for m in stride(from: 0.0, through: 5 * 3600, by: 900) { for v in g.passing(at: g.state.opened + m) where v.kind != .freighter && v.kind != .barge { XCTAssertEqual(v.kind, .charter); XCTAssertLessThanOrEqual(v.speedKnots, Tuning.fogCharterKnots) } }
            g.perform(.launch); for _ in 0..<80 where !g.isClosed { g.advance(10); XCTAssertLessThanOrEqual(g.state.boat.speedKnots, Tuning.fogTransitKnots + 0.01); if g.state.prompt != nil { g.reply(0) } }
        }
    }
}
