import Foundation
import StationCore

// Plays many cases by following the station's own advice, to check balance.
// Usage: simcase [cases] [kayak|radio|phone] [seed to print], or simcase [cases] kind:sinking@littlecreek [seed]
if CommandLine.arguments.contains("recordings") { printRecordings(); exit(0) }
if CommandLine.arguments.count > 3, ["morse", "am"].contains(CommandLine.arguments[1]) { try makeOldRadio(CommandLine.arguments); exit(0) }
if let i = CommandLine.arguments.firstIndex(of: "script") { printScript(Coast.ID(rawValue: CommandLine.arguments[i + 1])!, folder: CommandLine.arguments[i + 2]); exit(0) }      // simcase script littlecreek folder
if CommandLine.arguments.contains("making") {     // how long each new case takes to make: simcase 20 kind:truck@littlecreek making
    let w = CommandLine.arguments[2].dropFirst(5).split(separator: "@"); var all: [Double] = []
    for i in 0..<(Int(CommandLine.arguments[1]) ?? 20) { let a = Date(); _ = Game(seed: UInt64(i), edition: .phone, isFirst: false, kind: CaseKind(rawValue: String(w[0]))!, coast: Coast.ID(rawValue: String(w[1]))!); all.append(Date().timeIntervalSince(a) * 1000) }
    all.sort(); print(w[0], "ms to make: middle", Int(all[all.count / 2]), "slowest", Int(all.last!)); exit(0)
}
if CommandLine.arguments.contains("lines") {     // every line said in many games played well and badly: simcase 40 kind:truck@littlecreek lines
    let w = CommandLine.arguments[2].dropFirst(5).split(separator: "@"), skip: [[Order]] = [[], [.launch], [.ambulances, .deputies, .surgeon, .county, .beacon, .beachRescue, .tugs], [.helicopter, .divers, .cutter, .tide], [.broadcast]]; var said = Set<String>()
    for i in 0..<(Int(CommandLine.arguments[1]) ?? 40) { let g = Game(seed: UInt64(i), edition: .phone, isFirst: false, kind: CaseKind(rawValue: String(w[0]))!, coast: Coast.ID(rawValue: String(w[1]))!); _ = AutoPlay.run(g, without: skip[i % 5]); said.formUnion(g.state.messages.map(\.line)) }
    for i in 0..<(Int(CommandLine.arguments[1]) ?? 40) { said.formUnion(playWildly(CaseKind(rawValue: String(w[0]))!, Coast.ID(rawValue: String(w[1]))!, UInt64(i))) }
    for l in said.sorted() { print(l) }; exit(0)
}
if CommandLine.arguments.count > 4, CommandLine.arguments[1] == "event" {     // turns of a place for weekly events: simcase event falmouth sinking 60, or one of them with every call: simcase event falmouth sinking 60 12
    let a = CommandLine.arguments, c = Coast.ID(rawValue: a[2])!, k = CaseKind(rawValue: a[3])!, one = a.count > 5 ? Int(a[5]) : nil; var ends: [String: Int] = [:], scores = 0, n = 0
    for i in one.map({ $0...$0 }) ?? 0...(Int(a[4])! - 1) {
        let g = WeeklyEvent.sample(c, k, i)!.game(), from = g.clock, r = AutoPlay.run(g, aircraft: true); ends[r.outcome.rawValue, default: 0] += 1; scores += r.score; n += 1
        print(i, r.outcome.rawValue, "score", r.score, "minutes", Int((g.clock - from) / 60), g.isClosed ? "" : "STILL OPEN", "wind", g.state.weather.windKnots(from), g.state.weather.windFrom(from), "seas", g.state.weather.seasFeet(from))
        if one != nil { for m in g.state.messages.prefix(140) { print(Clock.text(m.time), m.speaker.name, m.text) }; for x in g.review()?.items ?? [] { print(x.points, "/", x.outOf, x.title, "-", x.note) } }
    }
    print(ends.sorted { $0.key < $1.key }, "average score", scores / max(n, 1)); exit(0)
}
if CommandLine.arguments.contains("practice") {     // simcase practice kind:truck@littlecreek 4
    let w = CommandLine.arguments[2].dropFirst(5).split(separator: "@"); practice(CaseKind(rawValue: String(w[0]))!, Coast.ID(rawValue: String(w[1]))!, seeds: Int(CommandLine.arguments[3]) ?? 3); exit(0)
}
if CommandLine.arguments.contains("spread") {
    let words = CommandLine.arguments.dropFirst(), named = words.filter { $0.hasPrefix("kind:") }, kinds = named.compactMap { CaseKind(rawValue: String($0.dropFirst(5))) }
    guard kinds.count == named.count else { print("No such kind:", named.joined(separator: " ")); exit(1) }
    spread(words.compactMap(Int.init).first ?? 20, kinds.isEmpty ? CaseKind.allCases : kinds); exit(0)
}
let n = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 20 : 20
let word = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "kayak", named = word.dropFirst(5).split(separator: "@"), kind = word.hasPrefix("kind:") ? CaseKind(rawValue: String(named[0]))! : .kayak
let coast = named.count > 1 ? Coast.ID(rawValue: String(named[1]))! : .ludington
let edition = kind != .kayak ? .phone : Edition(rawValue: word) ?? .kayak
var tally: [String: Int] = [:], scores = 0, expected = 0.0, first = 0
for i in 0..<n {
    let r = AutoPlay.run(Game(seed: UInt64(i), edition: edition, isFirst: i == 0, kind: kind, coast: coast))
    tally[r.outcome.rawValue, default: 0] += 1; scores += r.score; expected += r.firstChance
    if r.plans == 1, r.outcome != .suspended { first += 1 }
    print("seed \(i): \(r.outcome.rawValue) after \(Int(r.minutes)) min, \(r.plans) plans, searched \(Int(r.searched * 100))%, score \(r.score)")
}
print(tally.sorted { $0.key < $1.key }, "average score", scores / max(n, 1), "first plan: expected", Int(expected), "found", first)
if CommandLine.arguments.count > 3, let seed = UInt64(CommandLine.arguments[3]) {
    let g = Game(seed: seed, edition: edition, isFirst: seed == 0, kind: kind, coast: coast)
    _ = AutoPlay.run(g)
    print("water", g.state.weather.waterC, "wind", g.state.weather.windKnots(g.state.opened), g.state.weather.windFrom(g.state.opened), "seas", g.state.weather.seasFeet(g.state.opened), g.state.weather.seasFeet(g.clock))
    for m in g.state.messages.prefix(90) { print(Clock.text(m.time), m.speaker.name, m.text) }
}
if CommandLine.arguments.count > 3 , let seed = UInt64(CommandLine.arguments[3]) { let g = Game(seed: seed, edition: edition, isFirst: seed == 0, kind: kind, coast: coast); _ = AutoPlay.run(g); for i in g.review()?.items ?? [] { print(i.points, "/", i.outOf, i.title, "-", i.note) } }
