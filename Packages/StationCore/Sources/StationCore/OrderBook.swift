import Foundation

// The order book: every order is defined here once, for every station. Heather, January 1, 2027: "Make order modular so that orders can be added or removed from a
// case ... a launch station boat order is programatically the same for every station with a boat."
//
// Three things decide whether the player sees an order: the case's sheet lists it (`CaseSheet`), the station has what it needs (`StationSheet`), and what it waits
// for has happened (`CaseSheet.Unlock`). If it can't be used at the moment, its note says why.

/// What the player can order a crew to do, or ask someone for. The names are saved in cases and in the order history, so they never change.
public enum Order: String, Codable, CaseIterable, Sendable {
    case medic, launch, search, broadcast, county, patrol, harborOne, locate, recall, suspend
    // The newer kinds of case
    case callBack, forecast, assist, towboat, sheriffTow, helicopter, deputies, seek, harborOffice, phoneCompany, airboat, iceTeam, ambulances, updateHelo
    // Added in build 14
    case surgeon, meet, manifest, lookout, fireBoat, replay, retrace
    // Added in build 22
    case resume, relieve, standBy, warn
    /// Boats from nearby stations. Added in build 23.
    case nearby, nearbyJob
    /// A search pattern for somebody other than boat 1. Added after build 23.
    case pattern
    // Added with the order book. The first six took the place of `request1` and `request2`, which meant something else in every case.
    case divers, beachRescue, beacon, cutter, tugs, tide
    /// The second boat and the second aircraft, at a station that has them.
    case launch2, recall2, helicopter2
    /// A long-range search plane. Added in build 26.
    case searchPlane

    /// Orders that do the same kind of work, for comparing cases and stations.
    public enum Family: String, Codable, CaseIterable, Sendable {
        case boats, aircraft, iceTeam, search, tow, shore, localBoats, radio, asking, medical, ending
        public var title: String {
            switch self {
            case .boats: "Launching boats"; case .aircraft: "Asking for aircraft"; case .iceTeam: "Launching the ice team"; case .search: "Planning searches"; case .tow: "Asking for a tow"
            case .shore: "Looking from shore"; case .localBoats: "Calling local boats"; case .radio: "Calls and broadcasts"; case .asking: "Finding out more"; case .medical: "Medical help"; case .ending: "Coming home"
            }
        }
    }
    public struct Entry: Sendable {
        /// The one name it has everywhere. A case can add which one or where after a colon.
        public let name: String
        public let family: Family
        /// Who it is said to. Nil where that changes, as with the people in trouble, or where nobody is called.
        let to: Speaker?
        /// What the station must have.
        var needs: StationSheet.Role? = nil
        /// The calls that mean yes and no, for the order history.
        var yes: [String] = [], no: [String] = []
    }
    public var entry: Entry { Self.book[self]! }
    public var family: Family { entry.family }
    /// Orders about the rescue aircraft, which are shown in its own color.
    public var isForAircraft: Bool { [.helicopter, .updateHelo, .helicopter2, .searchPlane].contains(self) }
    /// The name alone, as the stats have it.
    public var title: String { entry.name }

    private static let crewNo = ["refuseWeather", "refuseShoal", "refuseSectors", "refuseHours", "refuseFuel"]
    private static let book: [Order: Entry] = [
        .launch: .init(name: "Launch the boat", family: .boats, to: .rescue29, needs: .boat1, yes: ["mustering"], no: ["refuseWeather"]),
        .launch2: .init(name: "Launch the second boat", family: .boats, to: .boat2, needs: .boat2, yes: ["boat2Mustering"], no: ["boat2Refuses"]),
        .iceTeam: .init(name: "Launch ice team", family: .iceTeam, to: .iceTeam, needs: .iceTeam, yes: ["iceTeamRoger"]),
        .helicopter: .init(name: "Ask for the aircraft", family: .aircraft, to: .sector, needs: .aircraft1, yes: ["heloYes"], no: ["heloWait", "heloConfirm"]),
        .helicopter2: .init(name: "Ask for the second aircraft", family: .aircraft, to: .sector, needs: .aircraft2, yes: ["air2Yes"], no: ["air2No"]),
        .searchPlane: .init(name: "Ask for a search plane", family: .aircraft, to: .sector, needs: .searchPlane, yes: ["planeYes"], no: ["planeNo", "heloConfirm"]),
        .search: .init(name: "Search an area", family: .search, to: .rescue29, needs: .boat1, yes: ["searchRoger", "searchRogerNear"], no: crewNo),
        .pattern: .init(name: "Search an area", family: .search, to: nil, yes: ["heloPlanRoger", "heloPlanNear", "manisteePlanRoger", "manisteePlanNear", "muskegonPlanRoger", "muskegonPlanNear", "boat2PlanRoger", "boat2PlanNear", "air2PlanRoger", "air2PlanNear", "planePlanRoger", "planePlanNear"],
                        no: ["heloNoFuel", "refuseSectors", "planeTurns", "planeTooLong"] + ["manistee", "muskegon", "boat2", "air2"].flatMap { [$0 + "Shoal", $0 + "Sectors", $0 + "TooLong"] }),
        .resume: .init(name: "Resume the search they left", family: .search, to: .rescue29, needs: .boat1, yes: ["resumeRoger"]),
        .seek: .init(name: "Change what you search for", family: .search, to: nil),
        .updateHelo: .init(name: "Update Rescue 6059", family: .aircraft, to: .helo, needs: .aircraft1, yes: ["heloRoger", "guideRoger", "heloFreed"]),
        .assist: .init(name: "Ask for a tow", family: .tow, to: nil, yes: ["tugYes"], no: ["noAnswerAssist"]),
        .towboat: .init(name: "Ask for a tow", family: .tow, to: .towboat, needs: .towBoat, yes: ["towboatYes"], no: ["towboatNo"]),
        .sheriffTow: .init(name: "Ask for a tow", family: .tow, to: .patrol, needs: .policeBoat, yes: ["sheriffYes"], no: ["sheriffFar", "patrolRough", "patrolNo"]),
        .tugs: .init(name: "Ask for a tow", family: .tow, to: .sector, yes: ["lcgTugs"]),
        .deputies: .init(name: "Look from shore", family: .shore, to: .county, needs: .officers, yes: ["bwDeputiesRoger", "prDeputiesRoger", "lcqBeach"]),
        .lookout: .init(name: "Look from shore", family: .shore, to: .county, needs: .rangers),
        .beachRescue: .init(name: "Ask for beach rescue", family: .shore, to: .county, needs: .beachRescue, yes: ["lcsBeach"]),
        .divers: .init(name: "Ask for divers", family: .shore, to: .county, needs: .divers),
        .airboat: .init(name: "Ask for the airboat", family: .localBoats, to: .county, needs: .airboat, yes: ["airboatYes"], no: ["airboatNo", "airboatWind"]),
        .patrol: .init(name: "Call Marine Patrol", family: .localBoats, to: .patrol, needs: .policeBoat, yes: ["patrolYes", "patrolStatus"], no: ["patrolNo", "patrolRough"]),
        .harborOne: .init(name: "Call Harbor One", family: .localBoats, to: .harborOne, needs: .fireBoat, yes: ["harborYes", "harborStatus"], no: ["harborNo", "harborRough", "harborFog"]),
        .fireBoat: .init(name: "Send Harbor One to the fire", family: .localBoats, to: .harborOne, needs: .fireBoat, yes: ["frHarborYes"], no: ["frHarborNo"]),
        .nearby: .init(name: "Ask Sector for another boat", family: .boats, to: .sector, needs: .otherStations, yes: ["nearbyYes"], no: ["nearbyNo"]),
        .nearbyJob: .init(name: "Give the other boat new orders", family: .search, to: nil, needs: .otherStations, yes: ["manisteeRoger", "muskegonRoger"]),
        .cutter: .init(name: "Ask for a cutter", family: .boats, to: .sector, needs: .cutter, yes: ["lcfCutter"]),
        .broadcast: .init(name: "Broadcast to all vessels", family: .radio, to: nil),
        .callBack: .init(name: "Call them back", family: .radio, to: nil),
        .warn: .init(name: "Ask for a broadcast notice", family: .radio, to: nil, yes: ["closeRoger"]),
        .meet: .init(name: "Tell the tug how to steer", family: .radio, to: .tugMaster, yes: ["tgHere"]),
        .retrace: .init(name: "Send the ship back along its track", family: .radio, to: .mate, yes: ["obRetraceRoger"]),
        .county: .init(name: "Ask County to check", family: .asking, to: .county),
        .locate: .init(name: "Text a location link", family: .asking, to: .sector),
        .forecast: .init(name: "Ask Sector for the forecast", family: .asking, to: .sector),
        .harborOffice: .init(name: "Call the Manitowoc harbor office", family: .asking, to: .harborOffice),
        .phoneCompany: .init(name: "Ask where the phone was last", family: .asking, to: .county),
        .manifest: .init(name: "Call the charter's owner", family: .asking, to: nil),
        .replay: .init(name: "Have the call played back", family: .asking, to: .sector),
        .beacon: .init(name: "Ask about a beacon signal", family: .asking, to: .sector),
        .tide: .init(name: "Ask when the tide is high", family: .asking, to: .sector),
        .surgeon: .init(name: "Ask for the flight surgeon", family: .medical, to: .sector),
        .medic: .init(name: "Ask for an ambulance", family: .medical, to: .county, yes: ["medicYes"]),
        .ambulances: .init(name: "Stage ambulances", family: .medical, to: .county, yes: ["staged", "lcxMedic"]),
        .relieve: .init(name: "Have the boat take the people aboard", family: .boats, to: .rescue29, needs: .boat1),
        .standBy: .init(name: "Have our boat stand by theirs", family: .boats, to: .rescue29, needs: .boat1, yes: ["frGuardRoger"]),
        .recall: .init(name: "Bring the boat home", family: .ending, to: .rescue29, needs: .boat1),
        .recall2: .init(name: "Bring the second boat home", family: .ending, to: .boat2, needs: .boat2, yes: ["boat2Returning"]),
        .suspend: .init(name: "Suspend the search", family: .ending, to: nil),
    ]

    /// Reads an order saved by any build. Until the order book, Little Creek's cases shared two nameless slots.
    static func saved(_ raw: String, in k: CaseKind?) -> Order? {
        if let o = Order(rawValue: raw) { return o }
        return switch (raw, k) {
        case ("request1", .crossing?): .ambulances
        case ("request1", .squall?), ("request1", .rocks?), ("request1", .truck?): .deputies
        case ("request2", .truck?): .divers
        case ("request1", .cruise?): .surgeon
        case ("request1", .lynnhaven?): .county
        case ("request1", .offshore?): .beacon
        case ("request2", .offshore?): .cutter
        case ("request1", .swimmers?): .beachRescue
        case ("request1", .collier?): .tugs
        case ("request2", .collier?): .tide
        default: nil
        }
    }
}

extension GameState {
    /// A case from before the order book keeps what was ordered and when, under the names that orders have now.
    mutating func renameOrders() {
        // A case begun in an earlier build knows when each order was first given, and not what came of it.
        if history == nil, outcome == nil, let w = log.when {
            let all = w.compactMap { k, t in k.hasPrefix("order ") ? Order.saved(String(k.dropFirst(6)), in: kind).map { GivenOrder(order: $0, at: t - opened, to: nil) } : nil }
            if !all.isEmpty { history = all.sorted { ($0.at, $0.order!.rawValue) < ($1.at, $1.order!.rawValue) } }
        }
        if let w = log.when, w.keys.contains(where: { $0.hasPrefix("order request") }) {
            log.when = w.reduce(into: [:]) { all, x in
                let name = x.key.hasPrefix("order ") ? Order.saved(String(x.key.dropFirst(6)), in: kind).map { "order " + $0.rawValue } ?? x.key : x.key
                all[name] = min(all[name] ?? .infinity, x.value)
            }
        }
        held = held?.map { h in Order.saved(h.order, in: kind).map { HeldOrder(order: $0.rawValue, plan: h.plan, since: h.since, to: h.to, unit: h.unit) } ?? h }
    }
}

extension Game {
    // MARK: What the player can order

    /// The case's own sheet, or the one that came with the app for its kind and place.
    public var sheet: CaseSheet { state.sheet ?? CaseSheet.builtIn(state.kind ?? .kayak, at: state.coast ?? .ludington) }
    private func stationHas(_ o: Order) -> Bool { Self.needed[o].map(StationSheet.here.has) ?? true }
    /// What each order needs, apart from the rest of the book, because this is asked at every step of the clock.
    private static let needed: [Order: StationSheet.Role] = Order.allCases.reduce(into: [:]) { $0[$1] = $1.entry.needs }
    /// Turned off for this case, or not at this station.
    func isOff(_ o: Order) -> Bool { sheet.isOff(o) || !stationHas(o) }
    /// The line of the case's sheet that stands for an order now.
    func item(_ o: Order) -> CaseSheet.Item? { sheet.orders.first { $0.order == o && isOpen($0) } }
    private func isOpen(_ i: CaseSheet.Item) -> Bool { i.state != .off && (i.when.isEmpty || i.when.contains(where: isUnlocked)) && i.also.allSatisfy(isUnlocked) }
    func isListed(_ o: Order) -> Bool { stationHas(o) && item(o) != nil }

    /// The orders on the player's list now, in the order of the case's sheet.
    public var orders: [Order] {
        // With someone aboard, every case comes down to the same few.
        if let h = state.handover {
            return ((canResume ? [.resume] : []) + (h.boat == 0 ? [.medic, .recall] : [.medic]) + (canRelease ? [.updateHelo] : [])).filter { !isOff($0) }
        }
        var all: [Order] = []
        for i in sheet.orders { if let o = i.order, !all.contains(o), stationHas(o), isOpen(i) { all.append(o) } }
        return all
    }
    func isUnlocked(_ u: CaseSheet.Unlock) -> Bool {
        switch u {
        case .hasPhones: state.edition == .phone
        case .hasAircraft: state.edition != .kayak
        case .someoneAboard: story.aboard > 0
        case .someoneLifted: state.flight?.lift != nil
        case .aircraftIsFree: canRelease
        case .searchWasLeft: canResume
        case .othersCanCome: hasNeighbors && state.handover == nil
        case .otherBoatIsOut: hasNeighbors && state.handover == nil && neighbors.contains { $0.isFree && !$0.home.isOurs }
        case .boat2IsOut: state.handover == nil && neighbors.contains { $0.home == .boat2 && $0.isOut }
        case .othersCanSearch: !patternOrders().isEmpty
        case .boatIsMissing: !story.isLocated
        case .boatIsFound: story.isLocated
        case .aircraftMayStay: sailHoldIsOpen
        case .everyoneIsOffTheWreck: wreck != nil
        case .someoneIsOnTheWreck: wreck == nil
        }
    }

    // MARK: Names

    /// What an order is called in this case: its one name, then which one or where.
    public func title(of o: Order) -> String { Script.shown(orderTitle(o)) }
    private func orderTitle(_ o: Order) -> String {
        func with(_ detail: String?) -> String { detail.map { "\(o.entry.name): \($0)" } ?? o.entry.name }
        func named(_ r: StationSheet.Role, _ words: (String) -> String) -> String { StationSheet.here.asset(r).map { words($0.name) } ?? o.entry.name }
        switch o {
        // By name, never by number. Heather, January 2, 2027: "Don't need aircraft 1 labeled just name it".
        case .launch: return named(.boat1) { "Launch \($0)" }
        case .launch2: return named(.boat2) { "Launch \($0)" }
        case .recall: return named(.boat1) { "Bring \($0) home" }
        case .recall2: return named(.boat2) { "Bring \($0) home" }
        case .helicopter: return named(.aircraft1) { "Ask for \($0)" }
        case .helicopter2: return named(.aircraft2) { "Ask for \($0)" }
        case .searchPlane: return named(.searchPlane) { "Ask for \($0)" }
        case .standBy: return named(.boat1) { "Have \($0) stand by the boat" }
        case .search: return with(StationSheet.here.asset(.boat1)?.name)
        case .pattern: return with(patternDetail())
        case .nearby where neighbors.contains(where: { $0.wasSent && !$0.home.isOurs }): return "Ask Sector for a second boat"
        case .nearbyJob: return jobTitle()
        case .callBack where state.kind == .overdue: return with(hasSailRadio ? "the Windrose" : "the family")
        case .relieve: return named(.boat1) { "Have \($0) take the people aboard from " + (more.holder == "fireBoat" ? "Harbor One" : "the Blue Heron") }
        case .updateHelo where canRelease: return "Release Rescue 6059"
        case .updateHelo where state.kind == .overdue && sailHoldIsOpen: return "New orders for Rescue 6059"
        case .updateHelo where state.kind == .ice && iceTeamSees && guidable != nil: return "Have the ice team guide Rescue 6059"
        case .seek: return state.story?.seeking == .raft ? "Plan for people in the water" : "Plan for a life raft"
        default: return with(item(o)?.detail)
        }
    }

    // MARK: Orders that only ask something

    /// Asks somebody something that takes them a while to find out. The same for every station. The case's sheet has the words, the wait and who answers.
    func isAsked(_ a: CaseSheet.Ask, _ note: String) -> (allowed: Bool, note: String) {
        guard story.used.contains(a.tag) else { return (true, note) }
        guard let q = state.queue.first(where: { $0.tag == a.tag }) else { return (false, "Asked already.") }
        let m = Int(((q.time - state.clock) / 300).rounded(.up)) * 5
        return (false, m <= 5 ? "Asked. Waiting for an answer." : "Asked. They'll call back, in about \(m) minutes.")
    }
    func ask(_ a: CaseSheet.Ask) {
        let d = r(a.tag + "wait"), isQuick = a.wait[0] < 30
        say(a.line); story.used.append(a.tag)
        later(a.tag, in: isQuick ? answerTime() + d.uniform(0, 4) : d.uniform(a.wait[0], a.wait[1]))
        // The other side says it has heard before it goes away to find out.
        if let roger = a.roger { later(roger, in: answerTime()) }
    }
}
