import XCTest
@testable import StationCore

/// 29500 and the aircraft as a team (Heather: "Build the first three together").
final class JointSearchTests: XCTestCase {
    /// Plays on the station's advice. `pick` chooses among a question's answers by tag.
    private func play(_ k: CaseKind, _ seed: UInt64, minutes: Int = 600, pick: [String] = [], plan: (Game, SearchPlan) -> SearchPlan = { $1 }, each: (Game) -> Void) {
        let g = Game(seed: seed, edition: .phone, kind: k)
        for _ in 0..<(minutes * 6) where !g.isClosed {
            if let p = g.state.prompt { g.reply(p.replies.firstIndex { pick.contains($0.tag ?? "") } ?? g.soundReply) }
            for o in [Order.harborOffice, .launch, .helicopter] where g.available(o).allowed && !(o == .helicopter && g.assets.contains { $0.kind == .helicopter }) { g.perform(o) }
            if g.state.boat.phase == .standingBy, g.state.boat.route.isEmpty, g.state.plan == nil, g.state.boat.isStanding != true, g.available(.search).allowed, let s = g.suggestion() { g.order(plan(g, s.plan)) }
            g.advance(10); each(g)
        }
    }
    private let searches: [CaseKind] = [.kayak, .overdue, .hoax, .overboard]

    func testLanesGoAroundTheHole() {
        var p = SearchPlan(kind: .parallelTrack, center: .zero, reference: 0, heading: 0, spacing: 500, length: 8000, width: 6000)
        let whole = p.totalLength; p.hole = Hole(low: Vec(-1200, -1500), high: Vec(1200, 1500))
        // Lanes stay out of it. The aircraft may still cross a corner of it on the way from one to the next.
        for i in stride(from: 0, to: p.path.count, by: 2) { let a = p.path[i], b = p.path[i + 1]; for k in 1..<20 as Range<Int> { let q = a + (b - a) * (Double(k) / 20); XCTAssertFalse(abs(q.x) < 1199 && abs(q.y) < 1499, "\(q)") } }
        XCTAssertLessThan(p.totalLength, whole); XCTAssertGreaterThan(p.totalLength, whole / 2)
        // Water on every side of it is still looked at.
        func isSeen(_ q: Vec) -> Bool { zip(p.path, p.path.dropFirst()).contains { a, b in (0...40).contains { q.distance(to: a + (b - a) * (Double($0) / 40)) < 300 } } }
        for q in [Vec(0, 3000), Vec(0, -3000), Vec(2500, 0), Vec(-2500, 0), Vec(2500, 3500), Vec(-2500, -3500)] { XCTAssertTrue(isSeen(q), "\(q)") }
        // A hole beside the area changes nothing, and one that swallows it is ignored.
        p.hole = Hole(low: Vec(9000, 0), high: Vec(9900, 900)); XCTAssertEqual(p.totalLength, whole, accuracy: 1)
        p.hole = Hole(low: Vec(-9000, -9000), high: Vec(9000, 9000)); XCTAssertEqual(p.totalLength, whole, accuracy: 1)
    }
    /// The aircraft searches around the boat only when the plan says so, hears it by radio first, and takes the rest on its next pass.
    func testTheAircraftSearchesAroundTheBoat() {
        var told = 0, around = 0, again = 0
        for k in searches { for seed in 0..<8 as Range<UInt64> {
            play(k, seed, minutes: 300, plan: { g, p in var p = p; if g.canSplit { p.around = .zero }; return p }) { g in
                let said = g.state.messages.map(\.line)
                guard let a = g.assets.last(where: { $0.kind == .helicopter }), let q = a.plan, q.hole != nil else { return }
                around += 1; XCTAssertTrue(said.contains("splitHelo") && said.contains("splitRoger") || g.state.flight?.brief?.clear != nil, "\(k) \(seed)")
                if said.last == "splitRoger" { told += 1 }
                if said.contains("splitDone") { again += 1 }
            }
        } }
        print("told", told, "around", around, "again", again); XCTAssertGreaterThan(told, 3); XCTAssertGreaterThan(around, 100)
        for seed in 0..<4 as Range<UInt64> { play(.overdue, seed, minutes: 200, plan: { var p = $1; p.around = nil; return p }) { g in
            XCTAssertNil(g.assets.last { $0.kind == .helicopter }?.plan?.hole); XCTAssertFalse(g.state.messages.contains { $0.line == "splitHelo" })
        } }
    }
    func testTheStationSuggestsTheSplitWhereTheBoatSeesAsWell() {
        var with = 0, without = 0
        for k in searches { for seed in 0..<12 as Range<UInt64> { var seen = false
            play(k, seed, minutes: 240) { g in
                guard !seen, g.canSplit, g.available(.search).allowed, let s = g.suggestion() else { return }
                seen = true; XCTAssertNil(g.objection(to: s.plan))
                if s.plan.around != nil { with += 1; XCTAssertTrue(s.why.contains("around it")); XCTAssertGreaterThan(g.aircraftLanes(around: s.plan).count, 1) } else { without += 1; XCTAssertTrue(g.aircraftLanes(around: s.plan).isEmpty) }
            }
        } }
        print("split", with, "not", without); XCTAssertGreaterThan(with, 3); XCTAssertGreaterThan(without, 3)
    }
    /// It gives a bearing and a range that are right, each time nearer, until the boat's crew has them in sight.
    func testTheAircraftLeadsTheBoatIn() {
        var led = 0, seenThem = 0
        for k in [CaseKind.kayak, .overboard, .sinking, .hoax] { for seed in 0..<14 as Range<UInt64> {
            var count = 0, before = Double.infinity
            play(k, seed, pick: ["swimHold"]) { g in
                let calls = g.state.messages.filter { $0.line.hasPrefix("lead") }
                guard calls.count > count, let m = calls.last else { return }
                defer { count = calls.count }
                if m.line == "leadSeen" { seenThem += 1; XCTAssertNil(g.lead); before = .infinity; return }
                led += 1; if m.line == "leadFirst" { before = .infinity }
                guard let l = g.lead, g.clock - m.time < 11 else { return }
                let clean = g.state.clean[m.id] ?? m, said = clean.pieces.filter { $0.kind == .digits }.map(\.text)
                XCTAssertLessThan(abs(angleDifference(Double(said[0])!, g.state.boat.position.bearing(to: l.to))), 12, "\(k) \(seed)")
                let d = g.state.boat.position.distance(to: l.to); if said.count > 1 { XCTAssertEqual(Double(said[1])!, d / Unit.nm, accuracy: 0.35) }
                XCTAssertLessThan(d, before); before = d
            }
        } }
        print("led", led, "in sight", seenThem); XCTAssertGreaterThan(led, 8); XCTAssertGreaterThan(seenThem, 3)
    }
    /// Heather: "Says boat waited 33 min for orders". Standing by on an order is not waiting for one.
    func testStandingByOnAnOrderIsFree() {
        var stood = 0, asked = 0, freed = 0
        for k in searches { for seed in 0..<8 as Range<UInt64> {
            var idle: Double?
            play(k, seed, pick: ["teamNear"]) { g in
                if g.state.isAskedAnywhere("teamNear") { asked += 1 }
                let now = g.state.log.idleBy?["boat"] ?? 0
                if g.standsByOnOrder { stood += 1; if let i = idle { XCTAssertEqual(now, i, "\(k) \(seed)") }; idle = now } else { idle = nil }
                if g.state.boat.isStanding == true { XCTAssertEqual(g.state.boat.phase, .standingBy) }
                if g.state.messages.last?.line == "nearDone" { freed += 1; XCTAssertTrue(g.state.isAskedAnywhere("teamNext")); XCTAssertFalse(g.standsByOnOrder) }
            }
        } }
        print("asked", asked, "stood", stood, "freed", freed); XCTAssertGreaterThan(asked, 3); XCTAssertGreaterThan(stood, 60); XCTAssertGreaterThan(freed, 0)
    }
    func testComingInForFuelFromTheQuestion() {
        var home = 0
        for k in searches { for seed in 0..<6 as Range<UInt64> { var was = false
            play(k, seed, minutes: 400, pick: ["teamHome"]) { g in
                if !was, g.state.boat.phase == .returning, g.state.messages.contains(where: { $0.line == "recall" }) { was = true; home += 1; XCTAssertFalse(g.state.isAskedAnywhere("teamHome")) }
            }
        } }
        XCTAssertGreaterThan(home, 2)
    }
    /// A case saved in the middle of any of it goes on the same.
    func testASaveInTheMiddle() {
        var saved = 0
        for k in searches { for seed in 0..<3 as Range<UInt64> { var n = 0
            play(k, seed, pick: ["teamNear", "swimHold"], plan: { g, p in var p = p; if g.canSplit { p.around = Vec(500, 0) }; return p }) { g in
                guard g.state.flight?.brief?.clear != nil || g.state.flight?.lead != nil || g.state.boat.isStanding == true else { return }
                n += 1; guard n % 200 == 1, let d = try? JSONEncoder().encode(g.state), let s = try? JSONDecoder().decode(GameState.self, from: d) else { return }
                saved += 1; XCTAssertEqual(s, g.state)
            }
        } }
        XCTAssertGreaterThan(saved, 3)
    }
}
