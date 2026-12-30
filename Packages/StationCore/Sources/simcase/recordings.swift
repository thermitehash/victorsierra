import Foundation
import StationCore

/// Prints every recording the game needs, for the voice tool in the private repository.
func printRecordings() {
    struct Row: Encodable { let name: String, speaker: String, words: String, waiting: Bool }
    let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
    print(String(decoding: try! e.encode(Script.recordings.map { Row(name: $0.name, speaker: $0.speaker.rawValue, words: $0.words, waiting: Script.awaitingVoice.contains($0.name)) }), as: UTF8.self))
}
