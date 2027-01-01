import Foundation

// What the instructor says about boats and aircraft searching together. Heather, January 1, 2027: "Do more research on how coast guard boats
// and air assets work together and coordinate joint searches. Add findings to training". Sources are in docs/SOURCES.md, "Boats and aircraft together".

extension Lesson {
    static let together = Lesson(id: "together", title: "Boats and aircraft together", steps: [
        "An aircraft searches fast, and often gets there first. A boat is slower, but it can look closely, stop, and bring people aboard. Each one does what the other can't.",
        "So divide the water. Normally each crew gets its own area, so nobody goes over the same water by accident. Before you send your boat, look at the chart. Where has the aircraft been, and where is it going?",
        "Sometimes the aircraft finds someone it can't pick up. Then it stays overhead. It gives the boat a bearing and a distance, again and again, until the boat's crew has them in sight.",
        "Crews finish at different times, and the search goes on. Have the next area ready for whoever is free. A second look from a new direction can find what the first one missed.",
    ], sources: ["Boat Crew Seamanship Manual, chapter 19", "Search and Rescue Manual Addendum, H.6.3 and 3.4.2", "SAR Unit Operations, 5.3"], kinds: searches, priority: { g, _ in
        guard let a = g.aircraftOnCase else { return 0 }
        return a.phase == .searching && g.boatHasNoOrders ? 90 : 82
    }, here: { g, _ in
        guard let a = g.aircraftOnCase else { return nil }
        switch a.phase {
        case .searching where g.boatHasNoOrders: return "The aircraft is still searching. Your boat is waiting for its next area."
        case .searching where g.state.boat.phase == .searching: return "Both are searching now. The violet lines are the aircraft's, and the dashes are your boat's."
        case .searching: return "The aircraft is searching now. Its lines on the chart are violet."
        case .getting: return "The aircraft is getting ready. Your boat can start before it arrives."
        case .coming: return "The aircraft is on its way to the search area."
        default: return "The aircraft is on this case with you."
        }
    }, isUnvoiced: true)

    static let scene = Lesson(id: "scene", title: "Who is in charge out there", steps: [
        "Sector runs the search and makes the plan. When two or more crews are out there, Sector names one of them on-scene coordinator.",
        "Usually the first crew there takes the job. It should go to the one best able to do it, with good radios and the most time to stay. So it can change hands.",
        "The coordinator tells arriving crews where to search. It keeps track of how long each can stay, and asks for a replacement before one has to leave.",
        "A crew calls about fifteen minutes before it arrives. It says what it can do, and how long it can stay. It calls again before it leaves.",
    ], sources: ["Boat Crew Seamanship Manual, chapter 15, A.2.c", "National Search and Rescue Supplement, 1.17 and 1.18", "Search and Rescue Manual Addendum, appendix C"], kinds: searches, priority: { g, _ in
        g.aircraftOnCase == nil ? 0 : 18
    }, here: { _, _ in "In this game you give those orders from the station." }, isUnvoiced: true)
}

extension Game {
    /// The rescue aircraft, from the moment it is sent until it heads home.
    var aircraftOnCase: Asset? { isClosed ? nil : assets.last { $0.kind == .helicopter && ![.leaving, .gone].contains($0.phase) } }
    /// Out there, stopped, and able to take a search.
    var boatHasNoOrders: Bool { state.boat.phase == .standingBy && state.boat.route.isEmpty && state.plan == nil && isLooking && available(.search).allowed }
}
