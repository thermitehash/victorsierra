import Foundation

/// Who is who on the chart. Heather: "Why is lake voyager calling but not on map?" She was, a few miles outside the part being looked at.
extension Game {
    /// The one on the chart that a voice belongs to. Nil for anyone ashore, and for a boat that is not on it.
    public func ship(of s: Speaker) -> Ship? {
        func named(_ n: String) -> Ship? { passing.first { $0.name == n }.map { .passing($0.id) } }
        let ship: Ship? = switch s {
        case .rescue29: .ours
        case .patrol: state.patrol?.isOut == true ? .sheriff : .sheriffTow
        case .harborOne: state.harborOne?.isOut == true ? .city : .fireBoat
        case .fishingBoat: .finder
        case .helo: .helicopter
        case .towboat: .towboat
        case .manisteeBoat: .lifeboat47
        case .muskegonBoat: .response45
        case .boat2: .secondBoat
        case .aircraft2: .secondAircraft
        case .searchPlane: .searchPlane
        case .tug: .tug
        case .cutter: .cutter
        case .mate: .searchShip
        case .ferry: .ferry
        case .goodBoat: shownAssets.contains { $0.kind == .goodBoat } ? .goodBoat : named("BLUE HERON")
        case .freighter: named(Traffic.voyager)
        case .charter: named(Traffic.coho)
        case .lady: named(Traffic.lady)
        case .sailboat: .passing(Traffic.sailer)
        default: nil
        }
        return ship.flatMap { k in card(k).flatMap { SeaChart.now.contains($0.position) ? k : nil } }
    }
    /// Everyone who is out helping: the station's own boat, the boats and aircraft that were asked, and the vessels that answered a broadcast.
    public var helping: [Ship] {
        guard !isClosed else { return [] }
        var all: [Ship] = state.boat.isOut ? [.ours] : []
        all += helpers.filter { $0.phase != .returning }.map { $0.owner == .sheriff ? .sheriff : .city }
        all += shownAssets.filter { [.coming, .searching, .working].contains($0.phase) && ![.iceTeam, .airboat].contains($0.kind) }.map { Ship($0.kind) }
        all += (state.traffic?.helps ?? []).map { .passing($0.id) }
        return all.filter { k in card(k).map { SeaChart.now.contains($0.position) } ?? false }
    }
    /// The middle of what the case is about, as far as the station knows.
    public var focus: Vec { datum ?? kayak.position }
}
