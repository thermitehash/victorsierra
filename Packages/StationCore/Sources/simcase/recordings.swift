import Foundation
import StationCore

/// Prints every recording the game needs, for the voice tool in the private repository.
func printRecordings() {
    struct Row: Encodable { let name: String, speaker: String, words: String, waiting: Bool }
    let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
    print(String(decoding: try! e.encode(Script.recordings.map { Row(name: $0.name, speaker: $0.speaker.rawValue, words: $0.words, waiting: Script.awaitingVoice.contains($0.name)) }), as: UTF8.self))
}

/// Plays one case with any orders and replies at all, and gives the lines that were said.
func playWildly(_ k: CaseKind, _ coast: Coast.ID, _ seed: UInt64) -> [String] {
    let g = Game(seed: seed, edition: .phone, isFirst: false, kind: k, coast: coast); playWildly(g, seed); return g.state.messages.map(\.line)
}
func playWildly(_ g: Game, _ seed: UInt64, each: (Game) -> Void = { _ in }) {
    var r = SeededRandom(seed: seed &* 77)
    for i in 0..<1500 where !g.isClosed && g.clock < g.state.opened + 12 * 3600 {
        if let p = g.state.prompt, r.chance(0.6) { g.reply(Int(r.uniform(0, Double(p.replies.count) - 0.01))) }
        if r.chance(0.15), let o = g.orders.filter({ g.available($0).allowed && $0 != .search && $0 != .suspend }).randomElement(using: &r) { g.perform(o) }
        if g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, r.chance(0.3), let s = g.suggestion() { g.order(s.plan) }
        g.advance(i < 300 ? 20 : 60); each(g)
    }
}

/// Writes one station's own script for the voice tool, with that station's names and word lists: Script.swift and recordings.json.
func printScript(_ coast: Coast.ID, folder: String) {
    struct Row: Encodable { let name: String, speaker: String, words: String, waiting: Bool }
    let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
    let rows = Script.recordings(at: coast).map { Row(name: $0.name, speaker: $0.speaker.rawValue, words: $0.words, waiting: Script.awaitingVoice.contains($0.name)) }
    try! String(decoding: e.encode(rows), as: UTF8.self).write(toFile: folder + "/recordings.json", atomically: true, encoding: .utf8)
    try! Script.source(at: coast).write(toFile: folder + "/Script.swift", atomically: true, encoding: .utf8)
}
