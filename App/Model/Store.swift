import Foundation
import StationCore

/// One finished case on the player's record. Outcomes stand.
struct CaseRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    let seed: UInt64, edition: Edition, wasFirst: Bool
    let month: Int, day: Int, opened: Double, minutes: Double
    let outcome: Outcome, score: Int
    /// Which kind of case it was. Optional, because every case before build 10 was the empty kayak.
    var kind: CaseKind?
}
extension CaseRecord {
    init(game: Game, review: Review) {
        let s = game.state
        self.init(seed: s.seed, edition: s.edition, wasFirst: s.isFirst, month: s.weather.month, day: s.weather.day, opened: s.opened,
                  minutes: ((s.closed ?? s.clock) - s.opened) / 60, outcome: s.outcome ?? .suspended, score: review.score, kind: s.kind)
    }
    static let samples = [
        CaseRecord(seed: 0, edition: .kayak, wasFirst: true, month: 9, day: 12, opened: 50000, minutes: 65, outcome: .foundWell, score: 94),
        CaseRecord(seed: 6, edition: .kayak, wasFirst: false, month: 5, day: 3, opened: 58000, minutes: 214, outcome: .suspended, score: 81),
        CaseRecord(seed: 7, edition: .phone, wasFirst: false, month: 7, day: 21, opened: 48000, minutes: 71, outcome: .towedIn, score: 88, kind: .disabled),
    ]
}
struct Career: Codable, Equatable {
    var records: [CaseRecord] = []
    /// Lessons heard to the end. Optional, so a record from an earlier build still opens.
    var heard: [String]?
    /// Rank, boards and posting, then the daily cases, then the board's letter still to be read. All came with ranks.
    var service: ServiceRecord?, events: EventLog?, unread: Int?
    /// The kinds of case played so far.
    var played: Set<CaseKind> { Set(records.map { $0.kind ?? .kayak }) }
    func best(_ k: CaseKind) -> Int? { records.filter { ($0.kind ?? .kayak) == k }.map(\.score).max() }
}

/// Saves to files in the app's own folder. Nothing leaves the phone.
struct Store {
    var folder = URL.applicationSupportDirectory.appending(path: "VictorSierra")
    var caseFile: URL { folder.appending(path: "case.json") }
    private var careerFile: URL { folder.appending(path: "career.json") }

    func write<T: Encodable>(_ v: T, _ url: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do { try JSONEncoder().encode(v).write(to: url, options: .atomic) } catch { print("Could not save \(url.lastPathComponent): \(error)") }
    }
    func read<T: Decodable>(_ t: T.Type, _ url: URL) -> T? { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(t, from: $0) } }
    func save(_ s: GameState) { write(s, caseFile) }
    func save(_ c: Career) { write(c, careerFile) }
    func loadCase() -> GameState? { read(GameState.self, caseFile) }
    func loadCareer() -> Career { read(Career.self, careerFile) ?? Career() }
    func clearCase() { try? FileManager.default.removeItem(at: caseFile) }
    func clearAll() { clearCase(); clearEvent(); try? FileManager.default.removeItem(at: careerFile) }
}

struct Settings: Codable, Equatable {
    enum ChartLight: String, Codable, CaseIterable { case followCase, day, night, phone
        var name: String { switch self { case .followCase: "Follows the case"; case .day: "Always day"; case .night: "Always night"; case .phone: "Matches the phone" } } }
    var chart = ChartLight.followCase
    var haptics = true
    var volume = 0.8, squelch = 0.25

    static func load() -> Settings {
        UserDefaults.standard.data(forKey: "settings").flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "settings") }
}
