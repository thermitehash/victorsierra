import Foundation

// The station's second boat and second aircraft. Heather, January 1, 2027: "Should have launch boat 1, launch boat 2 for station with multiple boats. Same with aircraft."
//
// No published source was found for a station here with a second one that goes out on the same case, so no station's sheet lists one yet (docs/SOURCES.md, "What each
// station has"). Each runs as the boats from other stations do (`NearbyBoats.swift`), with fuel, hours and a search plan of its own. What differs is here: the station
// launches boat 2 itself, and it can come home, refuel and go out again. Boat 1 stays `GameState.boat`.

extension Neighbor.Home {
    /// How the station calls them, and how they open a call once they have been heard.
    /// The numbers are invented, like that of 29500. A station that gets a second boat or aircraft names them in its own words, as `CoastWords` does for the first.
    var call: String { switch self { case .manistee: "Four seven two eight four"; case .muskegon: "Muskegon boat"; case .boat2: "Two nine five zero one"; case .air2: "Rescue six zero three five"; case .plane: "Rescue two zero one seven" } }
    var opening: String { switch self { case .manistee: "Station, two eight four"; case .muskegon: "Station Ludington, Muskegon boat"; case .boat2: "Station, five zero one"; case .air2: "Station Ludington, Rescue six zero three five"; case .plane: "Station Ludington, Rescue two zero one seven" } }
}

extension Tuning {
    static var secondIsBig: Bool { StationSheet.here.asset(.boat2)?.hull == .response45 }
    /// Minutes before it can go out again: as for boat 1, and for the aircraft the time on the ground that it takes at any airport.
    static func secondTurnaround(_ h: Neighbor.Home) -> Double { h == .boat2 ? turnaroundMinutes : 30 }        // GUESS
    /// How often Sector has a second aircraft free, and how long it stays over somebody it has found. GUESSES.
    static let secondAircraftFree = 0.6, secondHolds = 45.0 * 60
}

extension Game {
    private func second(_ h: Neighbor.Home) -> Int? { state.neighbors?.firstIndex { $0.home == h } }

    func secondAvailable(_ o: Order) -> (allowed: Bool, note: String) {
        if state.story != nil, !isListed(o) { return (false, "Not for this case.") }
        let h: Neighbor.Home = o == .helicopter2 ? .air2 : .boat2, n = second(h).map { neighbors[$0] }, t = state.clock
        if o == .recall2 {
            guard let n, n.isFree else { return (false, "\(StationSheet.here.asset(.boat2)?.name ?? "That boat") isn't out searching.") }
            return (true, "They refuel and can go again in about \(Int(Tuning.turnaroundMinutes)) minutes.")
        }
        guard needsNeighbors else { return (false, "Nobody is missing any more.") }
        if let n, n.phase == .home, t < n.until { return (false, "Refueling. Ready at \(Clock.text(n.until)).") }
        if let n, n.phase != .home, n.phase != .noBoat { return (false, n.phase == .preparing ? "Getting ready." : n.phase == .returning ? "On its way back." : h == .boat2 ? "Already under way." : "It's on the case.") }
        if h == .boat2 { return (true, "Crew of four, under way in about \(Int(Tuning.launchMinutes)) minutes.") }
        if state.queue.contains(where: { $0.tag == "nearby.air2" }) { return (false, "Asked. Waiting for an answer.") }
        return n?.phase == .noBoat ? (false, "Sector has no second aircraft free.") : (true, "Sector decides.")
    }
    func secondPerform(_ o: Order) {
        switch o {
        case .launch2:
            say("launch2")
            guard !isTooRough(.boat2) else { later("nearby.refuses", in: answerTime()); return }
            send(.boat2, until: state.clock + Tuning.launchMinutes * 60); later("nearby.mustering", in: answerTime())
        case .recall2:
            guard let i = second(.boat2) else { return }
            say("recall2"); sendHome(i); later("nearby.roger", in: answerTime())
        default: say("askAir2"); later("nearby.air2", in: answerTime() + 3)
        }
    }
    /// The water it has searched stays searched when it goes out again.
    private func send(_ h: Neighbor.Home, until: Double) {
        var n = Neighbor(h, until: until)
        if let i = second(h) { n.sweeps = neighbors[i].sweeps; n.trail = neighbors[i].trail; state.neighbors![i] = n } else { state.neighbors = neighbors + [n] }
    }
    func secondEvent(_ what: String) {
        switch what {
        case "mustering": say("boat2Mustering")
        case "refuses": say("boat2Refuses", ["seas": Self.feet(state.weather.seasFeet(state.clock))])
        case "roger": say("boat2Returning")
        case "plane": planeAnswer()
        case "air2":
            guard needsNeighbors else { return }
            let d = r("air2\(neighbors.first { $0.home == .air2 }?.trail.count ?? 0)")
            guard !isTooRough(.air2), d.chance(Tuning.secondAircraftFree) else { send(.air2, until: state.clock); state.neighbors![second(.air2)!].phase = .noBoat; say("air2No"); return }
            let ready = d.uniform(Tuning.heloReady.lowerBound, Tuning.heloReady.upperBound) * 60, to = datum ?? kayak.position
            send(.air2, until: state.clock + ready); say("air2Yes", ["eta": Self.longEta(ready + Tuning.heloHome.distance(to: to) / (Tuning.heloKnots * Unit.knot))])
        default: break
        }
    }
    /// The second aircraft holds over what it has found and brings the boats in. Lifting people is left to the first, which has its own rules for it. That is a simplification.
    func reports(_ i: Int, _ k: Target, at p: Vec) {
        let t = state.clock, h = neighbors[i].home
        state.contacts = contacts + [Contact(boat: h.contact, time: t, position: p, what: k == .person ? "a person in the water" : Self.word(k), isPaddler: true)]
        state.neighbors![i].phase = .standingBy; state.neighbors![i].until = t + Tuning.secondHolds; state.neighbors![i].plan = nil; state.neighbors![i].sighted = k
        say(h.line + "Over", place(p))
        if state.story != nil { story.known.append(.init(position: p, radius: 60, time: t)); rebuildBelief() } else { learn(.spotted(at: p, radius: 60, time: t)) }
        if [.standingBy, .transit, .searching].contains(state.boat.phase) { state.plan = nil; state.boat.phase = .standingBy; state.boat.route = Router.route(from: state.boat.position, to: p) ?? []; cachedSuggestionReset() }
        for j in neighbors.indices where j != i && neighbors[j].isFree && !neighbors[j].home.isAircraft { state.neighbors![j].phase = .closing; state.neighbors![j].sighted = k; state.neighbors![j].plan = nil }
    }
}

extension Script {
    /// Text only, until a station has them. The wording follows the calls to and from 29500 and Sector's answers about Rescue 6059.
    static let secondLines: [Line] = [
        Line("launch2", .station, "Two nine five zero one, Station Ludington. Launch and join the search. Search plan to follow. Over."),
        Line("boat2Mustering", .boat2, "Station, five zero one, roger. Underway in about 10 minutes. Over."),
        Line("boat2Refuses", .boat2, "Station, five zero one, unable. Seas are {seas:seas}, past our limits. Over."),
        Line("recall2", .station, "Two nine five zero one, Station Ludington. Return to station. Over."),
        Line("boat2Returning", .boat2, "Station, five zero one, roger. Returning to station. Out."),
        Line("askAir2", .station, "Sector Lake Michigan, Station Ludington. Request a second aircraft for this case. Over."),
        Line("air2Yes", .sector, "Station Ludington, Sector. A second aircraft is launching. On scene in about {eta:longEta}. Over."),
        Line("air2No", .sector, "Station Ludington, Sector. We have no second aircraft free. Over."),
        Line("air2Over", .aircraft2, "Station Ludington, Rescue six zero three five. We have them in sight. Position {lat:#} north, {lon:#} west. Holding overhead. Over."),
    ]
}

extension StationSheet {
    /// A station that isn't real, with two boats, two aircraft and an ice team, to test the orders with.
    static let twoOfEverything = StationSheet(coast: .ludington, name: "Test station", assets: ludington.assets + [
        Asset(role: .boat2, name: "29501", what: "29-foot rescue boat", model: "response29", control: .commands, home: "Station Ludington", source: "Invented, for tests only.", hull: .response29),
        Asset(role: .aircraft2, name: "Rescue 6035", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "Sector"), home: "Air Station Traverse City", source: "Invented, for tests only."),
    ])
}
