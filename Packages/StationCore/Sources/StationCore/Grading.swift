import Foundation

/// What the grade is made of, in every kind of case.
///
/// Until build 10 anyone who followed the station's advice scored 100. Now the station's advice alone earns a good score, and the rest
/// comes from what a watchstander does with it: answering at once, asking the important things first, and planning as well as the
/// station can. A part that a case never tested leaves the grade instead of counting as full marks.
/// The times and shares are GUESSES, set by playing each kind of case at five levels of care (`simcase spread`).
struct Grading {
    let opened: Double, log: DecisionLog
    private(set) var items: [Review.Item] = []
    /// Parts that only orders that are turned off in the case's sheet count for. They leave the grade.
    private let left: Set<String>
    init(_ g: Game) { opened = g.state.opened; log = g.state.log; left = g.sheet.ungraded }

    /// All of the points until `full` minutes, none from `none` minutes on.
    func fade(_ m: Double?, _ full: Double, _ none: Double, _ out: Int) -> Int {
        guard let m else { return 0 }; return Int((Double(out) * min(max(1 - (m - full) / (none - full), 0), 1)).rounded())
    }
    /// Minutes into the case. A case saved before build 11 kept no times, and counts as prompt.
    func after(_ tag: String, _ happened: Bool) -> Double? { happened ? log.when.map { (($0[tag] ?? opened) - opened) / 60 } ?? 0 : nil }
    mutating func add(_ title: String, _ note: String, _ points: Int, _ outOf: Int) { if left.contains(title) { return }; items.append(.init(title: title, note: Script.shown(note), points: min(max(points, 0), outOf), outOf: outOf)) }

    /// Plans, against the best one the station knew of. The station's own, sent as drawn, earns most of the points.
    static let asDrawn = 0.85
    mutating func plans(_ outOf: Int, _ extra: String = "") {
        let l = log; guard !l.plans.isEmpty else { return }
        let all = l.plans + (l.given ?? [])
        let ratios = all.map { $0.best > 0.001 ? min(1, $0.chance / $0.best) : 1 }, mean = ratios.reduce(0, +) / Double(ratios.count), drawn = l.plans.filter { $0.isOwn == false }.count
        let worth = zip(ratios, all).reduce(0) { $0 + min(max(($1.0 - 0.4) / 0.55, 0), $1.1.isOwn == false ? Self.asDrawn : 1) } / Double(ratios.count)
        var note = "\(all.count) plan\(all.count == 1 ? "" : "s"), on average \(Int((mean * 100).rounded()))% as good as the best one available at the time.\(extra)"
        if l.refusals > 0 { note += " The crew turned down \(l.refusals)." }
        if mean < 0.85 { note += " Center it on the likely area, and keep the lanes close enough to see between them." }
        else if drawn == all.count { note += " You sent the station's suggestion as drawn. A plan of your own that is just as good earns the rest." }
        add("Search plans", note, Int((Double(outOf) * worth).rounded()) - 3 * l.refusals, outOf)
    }
    /// An aircraft searches where it was told to, until someone tells it more. The times are GUESSES.
    mutating func informed(_ outOf: Int) {
        guard let s = log.stale.map({ $0 / 60 }) else { return }
        add("Keeping the aircraft informed", s < 4 ? "Rescue 6059 heard what you learned right away." : "Rescue 6059 went \(Int(s.rounded())) minutes without hearing something you knew. Update it whenever a call changes the picture.", fade(s, 3, 25, outOf), outOf)
    }
    mutating func sequence(_ g: Game) { if let s = g.inOrder() { add("First things first", s.note, s.points, s.outOf) } }
    /// How long people waited for an answer. The times are GUESSES: all of it up to ten seconds, nothing from a hundred seconds on.
    mutating func watch(_ outOf: Int) {
        guard let w = log.waits, !w.isEmpty else { return }
        let share = w.reduce(0) { $0 + min(max(1 - ($1 - 10) / 90, 0), 1) } / Double(w.count), middle = w.sorted()[w.count / 2], long = w.filter { $0 > 60 }.count
        let time = middle < 90 ? "\(Int(middle.rounded())) seconds" : "\(Int((middle / 60).rounded())) minutes"
        add("On the radio", share > 0.97 ? "You answered every question almost at once." : "People usually waited \(time) for your answer." + (long > 0 ? " \(long == 1 ? "One question" : "\(long) questions") waited more than a minute. Someone in trouble hears only silence." : ""), Int((Double(outOf) * share).rounded()), outOf)
    }
    /// The same parts, scaled so that they add up to 100.
    func review() -> Review {
        let whole = items.reduce(0) { $0 + $1.outOf }; guard whole > 0, whole != 100 else { return Review(items: items) }
        let exact = items.map { Double($0.outOf) * 100 / Double(whole) }; var out = exact.map { Int($0) }
        for i in exact.indices.sorted(by: { exact[$0] - Double(out[$0]) > exact[$1] - Double(out[$1]) }).prefix(100 - out.reduce(0, +)) { out[i] += 1 }
        return Review(items: zip(items, out).map { .init(title: $0.title, note: $0.note, points: $0.points == $0.outOf ? $1 : min(Int((Double($0.points) * Double($1) / Double($0.outOf)).rounded()), $1 - 1), outOf: $1) })
    }
}

extension Game {
    /// A real question, not one that only wants a roger.
    func isDecision(_ p: Prompt) -> Bool { p.replies.filter { $0.effect != .sayAgain }.count > 1 && p.replies[0].tag?.hasPrefix("area.") != true && p.replies.contains { $0.effect != .none && $0.effect != .sayAgain } }
    /// From when the question had been heard, or came up again after another call.
    func noteWait(_ p: Prompt) {
        // Nobody can answer before the call is over, so that time is never held against them. Calls are heard one after another.
        let heard = heard(through: p.messageID), up = p.expires < 1e12 ? p.expires - 6 * 60 : heard
        state.log.waits = (state.log.waits ?? []) + [max(0, state.clock - max(heard, up))]
    }
    /// The time of everything asked or ordered for the first time.
    func stamp(_ order: Order? = nil) {
        var w = state.log.when ?? [:]
        for tag in (state.story?.used ?? []) + (order.map { ["order " + $0.rawValue] } ?? []) where w[tag] == nil { w[tag] = state.clock }
        state.log.when = w
    }
    static func isSame(_ a: SearchPlan, _ b: SearchPlan) -> Bool {
        a.kind == b.kind && a.center.distance(to: b.center) < 60 && abs(a.spacing - b.spacing) < 5 && abs(a.width - b.width) < 20 && abs(a.length - b.length) < 20 && abs(angleDifference(a.heading, b.heading)) < 3
    }
}
