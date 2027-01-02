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
    /// Where it was played. Nil is Ludington, the only station before build 15.
    var coast: Coast.ID?
    /// How many boats, aircraft and teams were sent. Optional, because it was not kept before build 13.
    var sent: Int?
    /// Every order, when it was given and what came of it, for the stats. Optional, because it was not kept before the order book. It is not the radio log.
    var orders: [GivenOrder]?
}
extension CaseRecord {
    /// What tells one case from another. Two stations can have the same kind.
    var place: String { "\((coast ?? .ludington).rawValue) \((kind ?? .kayak).rawValue)" }
    init(game: Game, review: Review) {
        let s = game.state
        self.init(seed: s.seed, edition: s.edition, wasFirst: s.isFirst, month: s.weather.month, day: s.weather.day, opened: s.opened,
                  minutes: ((s.closed ?? s.clock) - s.opened) / 60, outcome: s.outcome ?? .suspended, score: review.score, kind: s.kind, coast: s.coast, sent: game.assetsSent, orders: game.history)
    }
    static let samples = [
        CaseRecord(seed: 0, edition: .kayak, wasFirst: true, month: 9, day: 12, opened: 50000, minutes: 65, outcome: .foundWell, score: 94),
        CaseRecord(seed: 6, edition: .kayak, wasFirst: false, month: 5, day: 3, opened: 58000, minutes: 214, outcome: .suspended, score: 81),
        CaseRecord(seed: 7, edition: .phone, wasFirst: false, month: 7, day: 21, opened: 48000, minutes: 71, outcome: .towedIn, score: 88, kind: .disabled),
    ]
}
/// The details of a finished case, for the record. The radio log is not kept: Heather, December 31, "Don't save case radio log."
/// Builds 11 to 18 did save it, as `calls`. Those files still open, and that part is passed over.
struct CaseReport: Codable, Equatable {
    let items: [Review.Item], story: String?
    /// Where every boat ended up. Optional, because it can be missing from a saved file.
    var accounts: [Review.Account]?
    let windKnots: Double, seasFeet: Double, waterC: Double
    init(game g: Game, review: Review) {
        let s = g.state
        items = review.items; accounts = review.accounts; story = g.revealed != nil || [.overdue, .hoax].contains(s.kind) ? g.endStory : nil
        windKnots = s.weather.windKnots(s.opened); seasFeet = s.weather.seasFeet(s.opened); waterC = s.weather.waterC
    }
}
struct Career: Codable, Equatable {
    var records: [CaseRecord] = []
    /// Lessons heard to the end. Optional, so a record from an earlier build still opens.
    var heard: [String]?
    /// Rank, boards and posting, then the daily cases, then the board's letter still to be read. All came with ranks.
    var service: ServiceRecord?, events: EventLog?, unread: Int?
    /// Practice at a finished station. It came with the levels on the station screen, and counts only there.
    var drills: [Drill]?
    /// Some of the file could not be read. What could be is here, and `Store` keeps a copy of the file. Never saved.
    private(set) var missed = false
    /// The kinds of case played so far.
    var played: Set<CaseKind> { Set(records.map { $0.kind ?? .kayak }) }
    /// The cases finished at one station.
    func past(at coast: Coast.ID) -> [(kind: CaseKind, score: Int)] { records.filter { ($0.coast ?? .ludington) == coast }.map { ($0.kind ?? .kayak, $0.score) } }
    /// How many of a posting's cases are passed, and nil where none was ever finished.
    func passed(_ p: Posting) -> Int? {
        guard let c = p.coast else { return nil }; let all = past(at: c); guard !all.isEmpty else { return nil }
        return p.cases.filter { k in all.contains { $0.kind == k && NextCase.isPassed($0.score) } }.count
    }
    /// Every case this posting has is passed. One that isn't built has none to pass.
    func isMastered(_ p: Posting) -> Bool { p.coast.map { NextCase.kind(past: past(at: $0), at: $0) == nil } ?? false }
    func best(_ k: CaseKind, at coast: Coast.ID = .ludington) -> Int? { past(at: coast).filter { $0.kind == k }.map(\.score).max() }

    /// Anything new here is read with `part` below, so that one bad part never costs the player the rest.
    private enum CodingKeys: String, CodingKey { case records, heard, service, events, unread, drills }
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); var bad = false
        let all = c.part([Maybe<CaseRecord>].self, .records, &bad) ?? []
        records = all.compactMap(\.value); heard = c.part([String].self, .heard, &bad)
        service = c.part(ServiceRecord.self, .service, &bad); events = c.part(EventLog.self, .events, &bad); unread = c.part(Int.self, .unread, &bad)
        let practice = c.part([Maybe<Drill>].self, .drills, &bad); drills = practice?.compactMap(\.value)
        missed = bad || records.count < all.count || (drills?.count ?? 0) < (practice?.count ?? 0)
    }
    /// Puts back whatever another copy of the record has and this one does not.
    mutating func add(_ c: Career) {
        let mine = Set(records.map(\.id)); records = c.records.filter { !mine.contains($0.id) } + records
        let more = (c.heard ?? []).filter { heard?.contains($0) != true }; if !more.isEmpty { heard = (heard ?? []) + more }
        // The service record that got further is the one that counts, with its letter.
        if let s = c.service, service.map({ ($0.rank, $0.marks.count) < (s.rank, s.marks.count) }) ?? true { service = s; unread = c.unread }
        if let e = c.events { events = events?.adding(e) ?? e }
        let known = Set((drills ?? []).map(\.id)), old = (c.drills ?? []).filter { !known.contains($0.id) }; if !old.isEmpty { drills = old + (drills ?? []) }
    }
}
/// One item of a list, or nothing if it can't be read.
struct Maybe<T: Decodable>: Decodable { let value: T?; init(from d: Decoder) { value = try? T(from: d) } }
extension KeyedDecodingContainer {
    /// One part of a file. A part that isn't there is nil. A part that can't be read is nil too, and is noted in `bad`.
    func part<T: Decodable>(_ t: T.Type, _ k: Key, _ bad: inout Bool) -> T? {
        do { return try decodeIfPresent(t, forKey: k) } catch { bad = true; return nil }
    }
}

/// Saves to files in the app's own folder. Nothing leaves the phone.
///
/// An update must never cost the player anything. So a file that can't be read is never written over: a copy is set aside first,
/// and each start tries those copies again, because a later build may be able to read them.
struct Store {
    var folder = URL.applicationSupportDirectory.appending(path: "VictorSierra")
    var caseFile: URL { folder.appending(path: "case.json") }
    private var careerFile: URL { folder.appending(path: "career.json") }

    private func write<T: Encodable>(_ v: T, _ url: URL) -> Bool {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do { try JSONEncoder().encode(v).write(to: url, options: .atomic); return true } catch { print("Could not save \(url.lastPathComponent): \(error)"); return false }
    }
    private func read<T: Decodable>(_ t: T.Type, _ url: URL) -> T? { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(t, from: $0) } }
    private func remove(_ url: URL) { try? FileManager.default.removeItem(at: url) }

    /// Copies of files that could not be read. The name comes from what is in the file, so the same one is kept once.
    private func asides(_ kind: String) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix("unread-\(kind)-") }.sorted { $0.path < $1.path }
    }
    /// True once a copy is safe. False if the file can't even be opened, as before the phone is first unlocked.
    @discardableResult private func setAside(_ url: URL, _ kind: String) -> Bool {
        guard let d = try? Data(contentsOf: url) else { return false }
        let mark = d.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        return (try? d.write(to: folder.appending(path: "unread-\(kind)-\(String(mark, radix: 16)).json"), options: .atomic)) != nil
    }
    private func isThere(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    func save(_ s: GameState) { _ = write(s, caseFile) }
    /// The open case. If it can't be read it is set aside, and an older one that now can be read comes back.
    func loadCase() -> GameState? {
        if let s = read(GameState.self, caseFile) { return Game.startedAgain(s) ?? s }
        if isThere(caseFile) { guard setAside(caseFile, "case") else { return nil }; remove(caseFile) }
        for f in asides("case") { if let s = read(GameState.self, f) { if write(s, caseFile) { remove(f) }; return Game.startedAgain(s) ?? s } }
        return nil
    }
    /// A daily case that is open. It is kept apart, so that the career's own case can wait beside it.
    private var eventFile: URL { folder.appending(path: "event.json") }
    func save(_ e: EventSave) {
        if isThere(eventFile), read(EventSave.self, eventFile) == nil, !setAside(eventFile, "event") { return }
        _ = write(e, eventFile)
    }
    func loadEvent() -> EventSave? {
        if let e = read(EventSave.self, eventFile) { return e }
        if isThere(eventFile) { guard setAside(eventFile, "event") else { return nil }; remove(eventFile) }
        for f in asides("event") { if let e = read(EventSave.self, f) { if write(e, eventFile) { remove(f) }; return e } }
        return nil
    }
    /// Once the event is finished, an older copy of it is of no use.
    func clearEvent() { ([eventFile] + asides("event")).forEach(remove) }
    /// The daily case, when it was played more recently than the career's.
    func latestEvent() -> EventSave? {
        func time(_ u: URL) -> Date? { (try? FileManager.default.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date }
        guard let e = time(eventFile) else { return nil }
        return e >= time(caseFile) ?? .distantPast ? loadEvent() : nil
    }
    /// The November storm, in a file of its own so that no other case is in its way.
    private var stormFile: URL { folder.appending(path: "storm.json") }
    func save(_ s: StormSave) {
        if isThere(stormFile), read(StormSave.self, stormFile) == nil, !setAside(stormFile, "storm") { return }
        _ = write(s, stormFile)
    }
    func loadStorm() -> StormSave? {
        if let s = read(StormSave.self, stormFile) { return s }
        if isThere(stormFile) { guard setAside(stormFile, "storm") else { return nil }; remove(stormFile) }
        for f in asides("storm") { if let s = read(StormSave.self, f) { if write(s, stormFile) { remove(f) }; return s } }
        return nil
    }
    func clearStorm() { ([stormFile] + asides("storm")).forEach(remove) }
    /// Keeps every finished case that is already in the file, even if `c` came from a file that could not be read.
    func save(_ c: Career) {
        var all = c
        if let old = read(Career.self, careerFile) { all.add(old); if old.missed, !setAside(careerFile, "career") { return } }
        else if isThere(careerFile), !setAside(careerFile, "career") { return }
        _ = write(all, careerFile)
    }
    func loadCareer() -> Career {
        var all = read(Career.self, careerFile) ?? Career()
        if isThere(careerFile), all.missed || read(Career.self, careerFile) == nil { setAside(careerFile, "career") }
        for f in asides("career") {
            guard let c = read(Career.self, f) else { continue }
            let before = all; all.add(c)
            if all != before { save(all) }
            if !c.missed, let kept = read(Career.self, careerFile), Set(c.records.map(\.id)).isSubset(of: kept.records.map(\.id)) { remove(f) }
        }
        return all
    }
    /// What the review said of a finished case, each in a file of its own so that the record stays small.
    private func reportFile(_ id: UUID) -> URL { folder.appending(path: "report-\(id.uuidString).json") }
    func save(_ r: CaseReport, for id: UUID) { _ = write(r, reportFile(id)) }
    /// Nothing for a case finished before build 11, or if it can't be read. It is never written over.
    func loadReport(_ id: UUID) -> CaseReport? { read(CaseReport.self, reportFile(id)) }
    private var reports: [URL] { ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix("report-") } }

    func clearCase() { remove(caseFile) }
    /// Only the player's own CLEAR ALL does this.
    /// A daily case that is open stays, or clearing would give the player a second try at it.
    func clearAll(keepsEvent: Bool = false) { clearCase(); if !keepsEvent { clearEvent(); clearStorm() }; remove(careerFile); (asides("case") + asides("career") + reports).forEach(remove) }
}

struct Settings: Codable, Equatable {
    enum ChartLight: String, Codable, CaseIterable { case followCase, day, night, phone
        var name: String { switch self { case .followCase: "Follows the case"; case .day: "Always day"; case .night: "Always night"; case .phone: "Matches the phone" } } }
    var chart = ChartLight.followCase
    var haptics = true
    var volume = 0.8, squelch = 0.25
    /// Play by reading, with no radio sound at all.
    var readsOnly = false
    /// The music of the November storm, the only music in the game.
    var music = true
    /// The page about the controls has been read.
    var knowsHow = false

    init() {}
    /// A setting that is new, or that can't be read, keeps its usual value and leaves the others alone.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); var bad = false
        chart = c.part(ChartLight.self, .chart, &bad) ?? chart; haptics = c.part(Bool.self, .haptics, &bad) ?? haptics
        volume = c.part(Double.self, .volume, &bad) ?? volume; squelch = c.part(Double.self, .squelch, &bad) ?? squelch
        readsOnly = c.part(Bool.self, .readsOnly, &bad) ?? readsOnly
        music = c.part(Bool.self, .music, &bad) ?? music
        knowsHow = c.part(Bool.self, .knowsHow, &bad) ?? knowsHow
    }

    static func load() -> Settings {
        UserDefaults.standard.data(forKey: "settings").flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "settings") }
}
