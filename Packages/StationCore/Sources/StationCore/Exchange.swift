import Foundation

// Conversations kept apart. Heather: "When issuing ordering during another call need way to keep conversations separate."
//
// One conversation has the radio at a time, and an order by radio to somebody else waits until it is over. The telephone is another line, so
// County, Sector and people on a phone can be talked to alongside. SOURCE: the Radiotelephone Handbook, CGTTP 6-01.1B: listen first and make
// sure that no other transmission is in progress (3.m), and distress has priority over everything else (8.a), so an order that can't wait
// can be sent at once. What an interrupted vessel is told is not in the handbook, so nothing is made up for it.

/// Calls with one other side that belong together, for the log.
public struct Exchange: Identifiable, Equatable, Sendable {
    /// The first call's number.
    public var id: Int { calls[0] }
    /// Who it is with. `.station` stands for a broadcast to everyone.
    public let with: Speaker
    public internal(set) var calls: [Int]
    var last: Double
    public var title: String { with == .station ? "ALL STATIONS" : with.name }
    public var isPhone: Bool { with.isLandline }

    /// The log in exchanges, the one that was added to last at the end. Two that go on at the same time each stay in one piece.
    public static func sorted(_ log: [Message]) -> [Exchange] {
        var out: [Exchange] = [], before = Speaker.station
        for m in log {
            // Logs from older builds don't say who the station was talking to.
            let who = m.speaker != .station ? m.speaker : m.to ?? Script.addressee(m.line) ?? before
            if m.speaker != .station { before = m.speaker }
            if let i = out.lastIndex(where: { $0.with == who }), m.time - out[i].last < apart {
                var e = out.remove(at: i); e.calls.append(m.id); e.last = m.time; out.append(e)
            } else { out.append(Exchange(with: who, calls: [m.id], last: m.time)) }
        }
        return out
    }
    /// GUESS. After this many seconds of quiet, the next call is a new conversation.
    static let apart = 120.0
}

/// An order that waits for the radio.
public struct HeldOrder: Codable, Equatable, Sendable {
    let order: String, plan: SearchPlan?, since: Double
    public let to: Speaker
    /// Whose search plan it is. Nil for 29500.
    public var unit: Searcher?
    public var isPlan: Bool { plan != nil }
    public func isFor(_ o: Order) -> Bool { order == o.rawValue }
    var kind: Order { Order(rawValue: order) ?? .search }
}

extension Speaker {
    /// On a telephone or a line of their own, and not on the radio.
    public var isLandline: Bool { isPhone || self == .sector || self == .harborOffice || self == .console }
}

extension Script {
    private static let calledFirst: [(String, Speaker)] = [
        ("Two nine five zero zero", .rescue29), ("Five zero zero", .rescue29), ("Four five seven nine one", .rescue29), ("Seven nine one", .rescue29), ("Marine Patrol", .patrol), ("Harbor One", .harborOne), ("Fire Boat", .harborOne),
        ("County", .county), ("Dispatch", .county), ("Sector", .sector), ("Rescue six zero three three", .helo), ("Dorothy Kane", .tugMaster), ("Silver Lining", .sinking), ("Windrose", .windrose), ("Stardust", .burning), ("Thomas Harlan", .mate),
        ("Lazy Daze", .skipper), ("Blue Heron", .goodBoat), ("Wolverine", .ferry), ("Lucky Coho", .charter), ("Lake Voyager", .freighter), ("Third Coast Lady", .lady), ("Second Wind", .fishingBoat), ("Kestrel", .sailboat), ("Petrel", .cutter), ("Cutter Petrel", .cutter),
        ("Muskegon Tow", .towboat), ("Wolverine", .ferry), ("Ice team", .iceTeam), ("Four seven two eight four", .manisteeBoat), ("Muskegon boat", .muskegonBoat), ("Manitowoc harbor", .harborOffice), ("Bridge police", .bridgePolice), ("Iron Harvest", .coalShip), ("Meridian Star", .pilot), ("Ocean Lark", .cruiseShip), ("Blue Errand", .sportFisher),
        ("Pan-pan", .station), ("Mayday relay", .station), ("Securite", .station), ("All stations", .station)]
    private static let addressees: [String: Speaker] = byID.values.reduce(into: [:]) { all, l in
        if l.speaker == .station, let who = calledFirst.first(where: { l.template.hasPrefix($0.0) }) { all[l.id] = who.1 }
    }
    /// Who a line of the station's is said to, when it opens with their name.
    static func addressee(_ line: String) -> Speaker? { addressees[line] ?? addressees[String(line.split(separator: "@").first ?? "")] }
}

extension Game {
    // MARK: Who has the radio

    /// Who an order goes to by radio. Nil for the telephone, for a crew that is still ashore, and for a broadcast, which everyone hears.
    public func radioParty(_ o: Order) -> Speaker? {
        switch o {
        case .search, .recall, .resume, .relieve, .standBy: state.boat.isOut ? .rescue29 : nil
        case .patrol, .sheriffTow: .patrol
        case .harborOne, .fireBoat: .harborOne
        case .updateHelo: .helo
        case .nearbyJob: jobBoat?.home.speaker
        case .towboat: .towboat
        case .meet: .tugMaster
        case .retrace: .mate
        case .iceTeam: .iceTeam
        default: nil
        }
    }
    /// The one the station is talking with on the radio: they have asked something, they owe an answer, or one of the two is still speaking.
    public var onTheRadio: Speaker? {
        guard !isClosed else { return nil }
        if let p = question { let m = state.messages[p.messageID]; if !m.speaker.isLandline, state.clock < max(heard(m), p.expires < 1e12 ? p.expires - 6 * 60 : 0) + Self.standsBy { return m.speaker } }
        if let c = state.called, c.until > state.clock, !c.who.isLandline { return c.who }
        guard let m = state.messages.last(where: { ($0.speaker == .station ? $0.to ?? .station : $0.speaker).isLandline == false }), heard(m) > state.clock else { return nil }
        return m.speaker == .station ? (m.to == .station ? nil : m.to) : m.speaker
    }
    /// GUESS. A question nobody answers leaves the radio free after this many seconds, and can still be answered.
    static let standsBy = 90.0
    /// When a call has been said to the end. Calls are heard one after another.
    func heard(_ m: Message) -> Double { m.time + Double(m.silentLength) / RadioSound.sampleRate }

    /// Somebody owes the station an answer to an order.
    func expectAnswer(from who: Speaker?) { if let who { state.called = Called(who: who, until: state.clock + 30) } }
    private func partner(_ o: Order) -> Speaker? {
        switch o {
        case .launch: .rescue29
        case .county, .medic, .deputies, .phoneCompany, .airboat, .ambulances, .lookout: .county
        case .helicopter, .locate, .surgeon, .forecast, .replay, .nearby: .sector
        case .harborOffice: .harborOffice
        default: radioParty(o) ?? ([.search, .recall, .resume].contains(o) ? .rescue29 : nil)
        }
    }
    /// Keeps track of who an order is said to while it is given.
    func addressing<T>(_ who: Speaker?, _ act: () -> T) -> T { let was = speakingTo; speakingTo = who; defer { speakingTo = was }; return act() }
    func addressing<T>(_ o: Order, _ act: () -> T) -> T { addressing([.broadcast, .assist].contains(o) ? .station : partner(o), act) }
    func owesAnswer(_ o: Order) -> Speaker? { partner(o) }

    // MARK: Orders that wait

    public var heldOrders: [HeldOrder] { state.held ?? [] }
    public func title(of h: HeldOrder) -> String { h.isPlan ? h.unit.map { "Search plan for \(Script.shown($0.name))" } ?? "Search plan" : title(of: h.kind) }
    /// Gives an order, or has it wait while the station talks with somebody else on the radio. Given a second time, it goes out at once.
    /// True when it has gone out.
    @discardableResult
    public func send(_ o: Order) -> Bool {
        if let i = heldOrders.firstIndex(where: { $0.order == o.rawValue && !$0.isPlan }) { sendNow(i); return true }
        guard available(o).allowed, let who = radioParty(o), isBusy(for: who) else { perform(o); return true }
        state.held = heldOrders + [HeldOrder(order: o.rawValue, plan: nil, since: state.clock, to: who)]; return false
    }
    /// The same for a search plan. Nil when the crew turns it down.
    public func send(_ p: SearchPlan) -> Bool? {
        guard available(.search).allowed, objection(to: p) == nil, let who = radioParty(.search), isBusy(for: who) else { return order(p) ? true : nil }
        state.held = heldOrders.filter { !$0.isPlan || $0.unit != nil } + [HeldOrder(order: Order.search.rawValue, plan: p, since: state.clock, to: who)]; return false
    }
    func isBusy(for who: Speaker) -> Bool { onTheRadio.map { party($0) != party(who) } ?? false || heldOrders.contains { $0.to != who } && onTheRadio != nil }
    /// The order can't wait for the other conversation.
    public func sendNow(_ i: Int) {
        guard heldOrders.indices.contains(i) else { return }
        let h = state.held!.remove(at: i); if let p = h.plan { assign(p, to: h.unit ?? .boat) } else { perform(h.kind) }
    }
    public func dropHeld(_ i: Int) { if heldOrders.indices.contains(i) { state.held!.remove(at: i) } }
    /// Sends the next order that waits, once the radio is free. Orders that no longer make sense are dropped. True when one went out.
    @discardableResult
    public func sendHeld() -> Bool {
        guard !heldOrders.isEmpty else { return false }
        if isClosed { state.held = nil; return false }
        state.held = heldOrders.filter { h in h.unit.map(canSearch) ?? available(h.isPlan ? .search : h.kind).allowed }
        guard onTheRadio == nil || heldOrders.first.map({ party(onTheRadio!) == party($0.to) }) == true, !heldOrders.isEmpty else { return false }
        sendNow(0); return true
    }

    // MARK: The pace of talk

    /// A conversation is going on: somebody is speaking, owes an answer, or waits for the player's. The case stays in real time until it is
    /// over (Heather: "Don't resume fast speed until conversation over. Including reply back and forth").
    public var isTalking: Bool {
        guard !isClosed else { return false }
        return isAnswerComing || state.called.map { $0.until > state.clock } == true || !heldOrders.isEmpty || state.messages.suffix(3).contains { !$0.speaker.isSilent && heard($0) + 1.5 > state.clock } || state.prompt.map(isClosing) == true
    }
}
/// Who owes the station an answer to an order, and how long the station waits for it.
struct Called: Codable, Equatable { var who: Speaker, until: Double }
