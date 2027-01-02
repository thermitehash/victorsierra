import Foundation

// What a case is allowed to use. The sheets are data, in Resources/case-sheets.json, one for each case at each station, so an order is added to a case or taken out
// of it there and not in code. What the case itself does, such as when the ship turns back, is still code.

public struct CaseSheet: Codable, Equatable, Sendable {
    public enum Switch: String, Codable, Sendable { case on, off, unlocked }
    /// What has to happen before an order shows. Any one of those listed is enough.
    public enum Unlock: String, Codable, CaseIterable, Sendable {
        /// Callers have phones and there is an aircraft to ask for, which was not so in the first builds' cases.
        case hasPhones, hasAircraft
        case someoneAboard, someoneLifted, aircraftIsFree, aircraftMayStay
        /// A search that was broken off can go on.
        case searchWasLeft
        case othersCanCome, otherBoatIsOut, othersCanSearch, boat2IsOut
        case boatIsMissing, boatIsFound
        case someoneIsOnTheWreck, everyoneIsOffTheWreck
    }
    /// For an order that only asks somebody something: what is said, how long they take in seconds, and what they say before they go and find out.
    public struct Ask: Codable, Equatable, Sendable {
        /// Names the answer in the case's events. It is saved, so it never changes.
        public let line: String, tag: String, wait: [Double]
        public var roger: String?
    }
    public struct Item: Codable, Equatable, Sendable {
        /// Nil for an order this build doesn't know, which is passed over.
        public let order: Order?
        public var state: Switch
        public var when: [Unlock]
        /// All of these have to be so too.
        public var also: [Unlock]
        /// Which one or where, after the order's own name. And what stands under it, where the rules don't work that out.
        public var detail: String?, note: String?
        public var ask: Ask?
        /// The calls it can turn up.
        public var finds: [String]
        /// The parts of the review it counts for. With every order that counts for a part turned off, that part is left out.
        public var grades: [String]

        public init(_ o: Order, state: Switch = .on, when: [Unlock] = [], also: [Unlock] = [], detail: String? = nil, note: String? = nil, ask: Ask? = nil, finds: [String] = [], grades: [String] = []) {
            order = o; self.state = state; self.when = when; self.also = also; self.detail = detail; self.note = note; self.ask = ask; self.finds = finds; self.grades = grades
        }
        private enum Key: String, CodingKey { case order, state, when, also, detail, note, ask, finds, grades }
        public init(from d: Decoder) throws {
            let c = try d.container(keyedBy: Key.self)
            let any = try c.decodeIfPresent([String].self, forKey: .when) ?? [], every = try c.decodeIfPresent([String].self, forKey: .also) ?? []
            when = any.compactMap(Unlock.init); also = every.compactMap(Unlock.init)
            // A condition this build doesn't know can't be met, so the order stays away instead of showing too soon.
            let isKnown = also.count == every.count && (any.isEmpty || !when.isEmpty)
            order = isKnown ? Order(rawValue: try c.decode(String.self, forKey: .order)) : nil
            state = try c.decodeIfPresent(Switch.self, forKey: .state) ?? .on
            detail = try c.decodeIfPresent(String.self, forKey: .detail); note = try c.decodeIfPresent(String.self, forKey: .note); ask = try c.decodeIfPresent(Ask.self, forKey: .ask)
            finds = try c.decodeIfPresent([String].self, forKey: .finds) ?? []; grades = try c.decodeIfPresent([String].self, forKey: .grades) ?? []
        }
    }

    public let station: Coast.ID, kind: CaseKind
    public var orders: [Item]

    /// Turned off here, or never in this case. Someone can be lifted or brought in in any case, so the ambulance and a broken-off search are off only when a sheet says so.
    func isOff(_ o: Order) -> Bool {
        // Asked at every step of the clock, so nothing is copied.
        var isThere = false
        for i in orders.indices where orders[i].order == o { if orders[i].state != .off { return false }; isThere = true }
        if isThere { return true }
        switch o { case .medic, .resume, .recall, .updateHelo: return false; default: return true }
    }
    /// The same case without an order, or with it again.
    public mutating func turn(_ o: Order, on: Bool) {
        for i in orders.indices where orders[i].order == o { orders[i].state = !on ? .off : orders[i].when.isEmpty && orders[i].also.isEmpty ? .on : .unlocked }
    }
    /// Parts of the review that only orders that are turned off count for.
    var ungraded: Set<String> {
        let off = orders.filter { $0.state == .off }.flatMap(\.grades); return Set(off).subtracting(orders.filter { $0.state != .off }.flatMap(\.grades))
    }

    /// Whether the question that gets this answer is turned off. A broadcast has no answer of its own.
    func isOff(tag: String) -> Bool { tag == "broadcast" ? isOff(.broadcast) : orders.contains { $0.ask?.tag == tag } && orders.allSatisfy { $0.ask?.tag != tag || $0.state == .off } }

    // MARK: The sheets that come with the app

    public static let all: [CaseSheet] = {
        guard let u = Bundle.module.url(forResource: "case-sheets", withExtension: "json"), let d = try? Data(contentsOf: u) else { fatalError("No case sheets") }
        do { return try JSONDecoder().decode([CaseSheet].self, from: d) } catch { fatalError("Case sheets: \(error)") }
    }()
    private static let byPlace: [Coast.ID: [CaseKind: CaseSheet]] = all.reduce(into: [:]) { $0[$1.station, default: [:]][$1.kind] = $1 }
    /// The sheet of a case. Any case can be tried on any coast while testing, and then it has the sheet of the place it was made for.
    static func builtIn(_ k: CaseKind, at c: Coast.ID) -> CaseSheet {
        byPlace[c]?[k] ?? all.first { $0.kind == k } ?? CaseSheet(station: c, kind: k, orders: [])
    }
}
