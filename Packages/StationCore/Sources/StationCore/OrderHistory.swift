import Foundation

// Every order of a case, when it was given, who got it and what came of it. It is a short list for the stats, not the radio log, which isn't kept (Heather, December
// 31: "Don't save case radio log"). The same order is the same at every station, so it can be compared from case to case.

public struct GivenOrder: Codable, Equatable, Sendable {
    public enum Answer: String, Codable, Sendable { case yes, no, cameBack }
    /// Nil for an order that this build doesn't know.
    public let order: Order?
    /// Seconds into the case.
    public let at: Double
    /// Who it was said to. Nil for everyone, as with a broadcast.
    public let to: Speaker?
    /// Yes, no, or that they came back with something, and when.
    public internal(set) var answer: Answer?, answered: Double?
    public init(order: Order, at: Double, to: Speaker?, answer: Answer? = nil, answered: Double? = nil) { self.order = order; self.at = at; self.to = to; self.answer = answer; self.answered = answered }
    private enum Key: String, CodingKey { case order, at, to, answer, answered }
    /// Names that a later build added are passed over, so one of them never costs the whole record.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Key.self)
        order = Order(rawValue: try c.decode(String.self, forKey: .order)); at = try c.decode(Double.self, forKey: .at)
        to = (try? c.decodeIfPresent(String.self, forKey: .to)).flatMap { $0 }.flatMap(Speaker.init)
        answer = (try? c.decodeIfPresent(String.self, forKey: .answer)).flatMap { $0 }.flatMap(Answer.init); answered = try? c.decodeIfPresent(Double.self, forKey: .answered)
    }
}

extension Game {
    public var history: [GivenOrder] { state.history ?? [] }
    func note(_ o: Order, to who: Speaker? = nil) { state.history = history + [GivenOrder(order: o, at: state.clock - state.opened, to: who ?? owesAnswer(o))] }
    /// A call came in. If it answers an order, the latest one of that kind gets the answer. What somebody finds out counts for more than "roger".
    func noteAnswer(_ line: String) {
        guard let all = state.history else { return }
        for i in all.indices.reversed() {
            guard let o = all[i].order, all[i].answer == nil || all[i].answer == .yes else { continue }
            let items = sheet.orders.filter { $0.order == o }, e = o.entry
            let answer: GivenOrder.Answer
            if items.contains(where: { $0.finds.contains(line) }) { answer = .cameBack }
            else if all[i].answer != nil { continue }
            else if e.no.contains(line) { answer = .no }
            else if e.yes.contains(line) { answer = .yes }
            else if items.contains(where: { $0.ask?.tag == line }) { answer = .cameBack }
            else { continue }
            state.history![i].answer = answer; state.history![i].answered = state.clock - state.opened; return
        }
    }
}

// MARK: Stats

/// How a player's orders compare over their finished cases.
public struct OrderStats: Sendable {
    /// One finished case's orders.
    public struct Played: Sendable {
        public let station: Coast.ID, kind: CaseKind, orders: [GivenOrder]
        public init(station: Coast.ID, kind: CaseKind, orders: [GivenOrder]) { self.station = station; self.kind = kind; self.orders = orders }
    }
    /// What a line is about: one order, or every launch of the station's boats together.
    public enum Subject: Hashable, Sendable {
        case order(Order), anyBoat
        public var title: String { switch self { case .order(let o): o.title; case .anyBoat: "Launch any boat" } }
        func covers(_ o: Order?) -> Bool { switch self { case .order(let x): x == o; case .anyBoat: o == .launch || o == .launch2 } }
    }
    public struct Row: Equatable, Sendable {
        /// In how many cases it was given, and how many times.
        public let cases: Int, times: Int
        /// The middle one of the times to the first of each case, in seconds. Half were sooner.
        public let usual: Double
        public let yes: Int, no: Int, cameBack: Int
    }
    public let played: [Played]
    public init(_ p: [Played]) { played = p.filter { !$0.orders.isEmpty } }

    public func row(_ s: Subject, at c: Coast.ID? = nil, kind k: CaseKind? = nil) -> Row? {
        let given = played.filter { (c == nil || $0.station == c) && (k == nil || $0.kind == k) }.map { $0.orders.filter { s.covers($0.order) } }.filter { !$0.isEmpty }
        guard !given.isEmpty else { return nil }
        let first = given.map { $0.map(\.at).min()! }.sorted(), n = first.count, all = given.flatMap { $0 }
        func count(_ a: GivenOrder.Answer) -> Int { all.filter { $0.answer == a }.count }
        return Row(cases: n, times: all.count, usual: n % 2 == 1 ? first[n / 2] : (first[n / 2 - 1] + first[n / 2]) / 2, yes: count(.yes), no: count(.no), cameBack: count(.cameBack))
    }
    /// Everything that was ever ordered, by the kind of work, the most used first.
    public func subjects(at c: Coast.ID? = nil) -> [(family: Order.Family, subjects: [Subject])] {
        Order.Family.allCases.compactMap { f in
            var all = Order.allCases.filter { $0.family == f }.compactMap { o in row(.order(o), at: c).map { (Subject.order(o), $0.cases) } }
            all = all.enumerated().sorted { ($1.element.1, $0.offset) < ($0.element.1, $1.offset) }.map(\.element)
            if f == .boats, row(.order(.launch), at: c) != nil, row(.order(.launch2), at: c) != nil { all.insert((.anyBoat, 0), at: 0) }
            return all.isEmpty ? nil : (f, all.map(\.0))
        }
    }
    /// The same order by station and kind of case, in the order of the stations.
    public struct Place: Identifiable, Sendable { public let station: Coast.ID, kind: CaseKind, row: Row; public var id: String { "\(station.rawValue) \(kind.rawValue)" } }
    public func places(_ s: Subject) -> [Place] {
        Coast.ID.allCases.flatMap { c in CaseKind.all(at: c).compactMap { k in row(s, at: c, kind: k).map { Place(station: c, kind: k, row: $0) } } }
    }
}
