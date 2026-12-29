import Foundation

/// Something on the chart the player can tap for more about it.
public enum Ship: Int, CaseIterable, Sendable { case ours, sheriff, city, finder, kayak }

/// What the station knows about one of them. Its own boat reports everything. The others show only what they send out by AIS,
/// what they have said on the radio, and what is published about them.
public struct BoatCard: Equatable, Sendable {
    public let ship: Ship, name: String, kind: String, state: String
    public let position: Vec, speedKnots: Double?, heading: Double?, fuel: Double?, crewHours: Double?
    public let source: String
}

extension Game {
    public func card(_ s: Ship) -> BoatCard? {
        switch s {
        case .ours:
            let b = shownBoat; guard b.isOut, !isClosed else { return nil }
            let legs = state.plan.map { $0.path.count - 1 }
            let doing: String
            switch b.phase {
            case .transit: doing = "On the way to the search"
            case .searching: doing = legs.map { "Searching, leg \(min(max(state.boat.leg, 1), $0)) of \($0)" } ?? "Searching"
            case .investigating: doing = contacts.last?.what == nil ? "Checking something in the water" : "Going back to the search"
            case .recovering: doing = state.handover?.moored != nil ? "At the dock" : state.handover?.landing.map { "Taking the paddler to \($0.name)" } ?? "Paddler aboard"
            case .returning: doing = "Heading home"
            default: doing = b.route.isEmpty ? "Waiting for a plan" : "Heading for the kayak"
            }
            return BoatCard(ship: s, name: "29500", kind: "29-foot rescue boat, crew of 4", state: doing, position: b.position, speedKnots: b.speedKnots, heading: b.heading, fuel: fuelLeft, crewHours: crewHoursLeft, source: "Your own boat, live.")
        case .sheriff, .city:
            guard !isClosed, let p = shownHelpers.first(where: { $0.owner == (s == .sheriff ? .sheriff : .city) }) else { return nil }
            let doing: String
            switch p.phase {
            case .recovering: doing = "Paddler aboard"
            case .returning: doing = "Heading home"
            default: doing = p.owner == .city ? "Searching near the harbor" : p.nearKayak ? "Searching around the kayak" : "Searching along the beach"
            }
            let last = state.messages.last { $0.speaker == (s == .sheriff ? .patrol : .harborOne) }
            return BoatCard(ship: s, name: p.owner.name, kind: s == .sheriff ? "25-foot sheriff's boat, 2 aboard" : "26-foot fire and police boat", state: doing, position: p.position, speedKnots: p.speedKnots, heading: p.heading, fuel: nil, crewHours: nil,
                            source: "Position from its AIS signal." + (last.map { " Last call \(Clock.text($0.time))." } ?? ""))
        case .finder:
            guard let f = finder else { return nil }
            return BoatCard(ship: s, name: "SECOND WIND", kind: "Fishing boat that found the kayak", state: f.isHere ? "Standing by the kayak" : "Signed off", position: kayak.position, speedKnots: nil, heading: nil, fuel: nil, crewHours: nil, source: "Position by radio. Last call \(Clock.text(f.heard)).")
        case .kayak:
            return BoatCard(ship: s, name: "KAYAK", kind: "Yellow kayak, found empty", state: "Reported at \(Clock.text(kayak.time))", position: kayak.position, speedKnots: nil, heading: nil, fuel: nil, crewHours: nil, source: "Where Second Wind reported it.")
        }
    }
}
