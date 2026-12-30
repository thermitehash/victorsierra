import Foundation
import StationCore

// Plays many cases by following the station's own advice, to check balance.
// Usage: simcase [cases] [kayak|radio|phone] [seed to print], or simcase [cases] kind:sinking [seed]
if CommandLine.arguments.contains("recordings") { printRecordings(); exit(0) }
if CommandLine.arguments.contains("spread") {
    let words = CommandLine.arguments.dropFirst(), named = words.filter { $0.hasPrefix("kind:") }, kinds = named.compactMap { CaseKind(rawValue: String($0.dropFirst(5))) }
    guard kinds.count == named.count else { print("No such kind:", named.joined(separator: " ")); exit(1) }
    spread(words.compactMap(Int.init).first ?? 20, kinds.isEmpty ? CaseKind.allCases : kinds); exit(0)
}
let n = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 20 : 20
let word = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "kayak", kind = word.hasPrefix("kind:") ? CaseKind(rawValue: String(word.dropFirst(5)))! : .kayak
let edition = kind != .kayak ? .phone : Edition(rawValue: word) ?? .kayak
var tally: [String: Int] = [:], scores = 0, expected = 0.0, first = 0
for i in 0..<n {
    let r = AutoPlay.run(Game(seed: UInt64(i), edition: edition, isFirst: i == 0, kind: kind))
    tally[r.outcome.rawValue, default: 0] += 1; scores += r.score; expected += r.firstChance
    if r.plans == 1, r.outcome != .suspended { first += 1 }
    print("seed \(i): \(r.outcome.rawValue) after \(Int(r.minutes)) min, \(r.plans) plans, searched \(Int(r.searched * 100))%, score \(r.score)")
}
print(tally.sorted { $0.key < $1.key }, "average score", scores / max(n, 1), "first plan: expected", Int(expected), "found", first)
if CommandLine.arguments.count > 3, let seed = UInt64(CommandLine.arguments[3]) {
    let g = Game(seed: seed, edition: edition, isFirst: seed == 0, kind: kind)
    _ = AutoPlay.run(g)
    print("water", g.state.weather.waterC, "wind", g.state.weather.windKnots(g.state.opened), g.state.weather.windFrom(g.state.opened), "seas", g.state.weather.seasFeet(g.state.opened), g.state.weather.seasFeet(g.clock))
    for m in g.state.messages.prefix(90) { print(Clock.text(m.time), m.speaker.name, m.text) }
}
if CommandLine.arguments.count > 3 , let seed = UInt64(CommandLine.arguments[3]) { let g = Game(seed: seed, edition: edition, isFirst: seed == 0, kind: kind); _ = AutoPlay.run(g); for i in g.review()?.items ?? [] { print(i.points, "/", i.outOf, i.title, "-", i.note) } }
