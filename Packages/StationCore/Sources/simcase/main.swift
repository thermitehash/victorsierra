import Foundation
import StationCore

// Plays many cases by following the station's own advice, to check balance.
// Usage: simcase [cases] [kayak|radio]
if CommandLine.arguments.contains("recordings") { printRecordings(); exit(0) }
let n = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 20 : 20
let edition = CommandLine.arguments.count > 2 ? Edition(rawValue: CommandLine.arguments[2]) ?? .kayak : .kayak
var tally: [String: Int] = [:], scores = 0, expected = 0.0, first = 0
for i in 0..<n {
    let r = AutoPlay.run(Game(seed: UInt64(i), edition: edition, isFirst: i == 0))
    tally[r.outcome.rawValue, default: 0] += 1; scores += r.score; expected += r.firstChance
    if r.plans == 1, r.outcome != .suspended { first += 1 }
    print("seed \(i): \(r.outcome.rawValue) after \(Int(r.minutes)) min, \(r.plans) plans, searched \(Int(r.searched * 100))%, score \(r.score)")
}
print(tally.sorted { $0.key < $1.key }, "average score", scores / max(n, 1), "first plan: expected", Int(expected), "found", first)
if CommandLine.arguments.count > 3, let seed = UInt64(CommandLine.arguments[3]) {
    let g = Game(seed: seed, edition: edition, isFirst: seed == 0)
    _ = AutoPlay.run(g)
    print("water", g.state.weather.waterC, "wind", g.state.weather.windKnots(g.state.opened), g.state.weather.windFrom(g.state.opened), "seas", g.state.weather.seasFeet(g.state.opened), g.state.weather.seasFeet(g.clock))
    for m in g.state.messages.prefix(60) { print(Clock.text(m.time), m.speaker.name, m.text) }
}
