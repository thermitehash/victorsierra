import XCTest
@testable import StationCore

/// Heather, playing build 19: "When halycon reports cushions and oil location of that vessel and sighting should show on map. Vessel and
/// other normal traffic should probably already show."
final class PresenceTests: XCTestCase {
    override func tearDown() { Coast.now = .ludington }
    private let places: [(Coast, [CaseKind])] = [(.ludington, CaseKind.all(at: .ludington)), (.marquette, [.kayak, .disabled, .sinking]), (.littlecreek, CaseKind.all(at: .littlecreek))]
    private func play(_ g: Game, hours: Double = 4, _ look: (Game) -> Void) {
        while !g.isClosed, g.clock < g.state.opened + hours * 3600 {
            if g.state.prompt != nil { g.reply(g.soundReply) }
            for o in [Order.broadcast, .harborOffice] where g.state.prompt == nil && g.orders.contains(o) && g.available(o).allowed { g.perform(o) }
            g.advance(Tuning.tick); look(g)
        }
    }
    /// Whoever calls from the water is on the chart when they call, and the sailing vessel is there from the first minute.
    func testEveryVesselThatCallsIsOnTheChart() {
        var heard: Set<String> = []
        for (coast, kinds) in places { for k in kinds { for seed in 0..<4 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k, coast: coast.id); var n = 0
            let sails = Script.shown("KESTREL"), early = g.passing.contains { $0.name == sails }
            play(g) { g in
                for m in g.state.messages.dropFirst(n) {
                    let names = g.passing.map(\.name)
                    let isThere: Bool? = switch m.speaker {
                    case .sailboat: early && names.contains(sails)
                    case .freighter: names.contains(Traffic.voyager) || m.line.hasPrefix("roger")
                    case .charter: k == .pier || names.contains(Traffic.coho)
                    case .ferry: g.ferry != nil
                    case .cutter: g.shownAssets.contains { $0.kind == .cutter }
                    case .goodBoat: g.shownAssets.contains { $0.kind == .goodBoat } || names.contains("BLUE HERON")
                    case .pilot, .cruiseShip, .coalShip: g.shipOnChart != nil || SeaChart.now.contains(g.kayak.position)
                    case .mate: g.shownAssets.contains { $0.kind == .searchShip } || SeaChart.now.contains(g.kayak.position)
                    case .tugMaster: g.tugOnChart != nil
                    case .fishingBoat: g.finder != nil
                    default: nil
                    }
                    if let isThere, !g.isClosed { heard.insert("\(m.speaker)"); XCTAssertTrue(isThere, "\(coast.id) \(k) \(seed): \(m.speaker) \(m.line)") }
                }
                n = g.state.messages.count
            }
        } } }
        XCTAssertTrue(heard.isSuperset(of: ["sailboat", "freighter", "charter", "tugMaster", "fishingBoat"]), "\(heard.sorted())")
    }
    /// The mark goes where she says it is, she is beside it, and it is no place the rules keep to themselves.
    func testTheCushionsAreMarkedWhereTheyWereReported() {
        var found = 0, bay: [Int] = []
        for (coast, k, line) in [(Coast.marquette, CaseKind.sinking, "skDebris"), (.ludington, .sinking, "skDebris"), (.littlecreek, .lynnhaven, "lcvKayak")] { for seed in 0..<14 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k, coast: coast.id); var before = 0
            play(g, hours: 2.5) { g in
                guard g.state.messages.contains(where: { $0.line == line }), before == 0 else { return }
                before = 1; found += 1; if coast.id == .littlecreek { bay.append(g.state.sailer!.waited) }
                let c = g.contacts.last { $0.isHearsay }!, s = g.sailerPassing!
                XCTAssertLessThan(c.position.distance(to: s.position), 500, "\(coast.id) \(seed) waited \(g.state.sailer!.waited)")
                XCTAssertEqual(c.by, ["Halcyon", "Kestrel", "Sandpiper"][coast.id == .marquette ? 0 : coast.id == .ludington ? 1 : 2])
                let said = g.state.messages.last { $0.line == line }!.text, (a, _) = Clock.coordinate(c.position)
                XCTAssertTrue(said.contains(a) || said.contains("..."), "\(said) \(a)")
            }
        } }
        print("WAITED", bay); XCTAssertGreaterThan(found, 6)
    }
    /// Seeing her says nothing about whether she will call.
    func testSheIsThereWhetherOrNotSheReports() {
        for (coast, k) in [(Coast.marquette, CaseKind.sinking), (.ludington, .hoax), (.ludington, .kayak), (.littlecreek, .lynnhaven), (.littlecreek, .offshore)] { for seed in 0..<12 as Range<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: k, coast: coast.id); XCTAssertNotNil(g.sailerPassing, "\(coast.id) \(k) \(seed)")
        } }
    }
    /// Ships keep to deep water, and there is something to see on most days. In summer, often more.
    func testOrdinaryTraffic() {
        for (coast, k, month) in [(Coast.ludington, CaseKind.overdue, 7), (.marquette, .sinking, 7), (.littlecreek, .squall, 7), (.littlecreek, .offshore, 1)] {
            var some = 0
            for seed in 0..<12 as Range<UInt64> {
                let g = Game(seed: seed, edition: .phone, kind: k, coast: coast.id); var w = g.state.weather; w.month = month
                let t = Traffic(seed: seed, weather: w, opened: g.state.opened); XCTAssertEqual(Set(t.all.map(\.id)).count, t.all.count); XCTAssertLessThan(t.all.count, Traffic.sailer)
                for h in 0..<30 { let n = t.all.filter { $0.kind == .freighter && Traffic.place($0, g.state.opened + Double(h) * 3600) != nil }.map(\.name); XCTAssertEqual(Set(n).count, n.count, "\(coast.id) \(seed) \(n)") }
                if (0..<5).contains(where: { h in t.all.contains { Traffic.place($0, g.state.opened + Double(h) * 3600).map { SeaChart.now.contains($0.position) } ?? false } }) { some += 1 }
                for v in t.all { for m in stride(from: 0.0, to: 34 * 60, by: 4) {
                    guard let p = Traffic.place(v, g.state.opened + m * 60), SeaChart.now.contains(p.position) else { continue }
                    XCTAssertGreaterThan(SeaChart.now.depth(p.position), v.kind == .freighter ? 7.5 : v.kind == .barge ? 5 : 1, "\(coast.id) \(v.name) \(SeaChart.now.coordinate(p.position))")
                } }
            }
            XCTAssertGreaterThan(some, 7, "\(coast.id)")
        }
    }
}
