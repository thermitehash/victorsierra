import Foundation
import StationCore

/// The pages about the player's career. The world map takes the chart's place on all of them.
enum CareerPage: Equatable { case map, posting(Posting.ID), service, letter(Int), event }

/// Which kind of case is being played.
enum Play: Codable, Equatable {
    case career
    /// The day's shared case. A replay is for practice and is never scored.
    case event(day: Int, isScored: Bool)
}
/// A daily case in progress, kept apart from the career's own case so both can wait.
struct EventSave: Codable { let play: Play, state: GameState }

extension Screen {
    /// Pages that belong to no case. Time stands still on them and the big keys do nothing.
    var isMenu: Bool { if case .career = self { return true }; return [.home, .cases, .settings, .record, .about, .confirmClear].contains(self) }
    var isCareer: Bool { if case .career = self { return true }; return false }
}

extension GameModel {
    var service: ServiceRecord { career.service ?? ServiceRecord() }
    var eventLog: EventLog { career.events ?? EventLog() }
    var event: WeeklyEvent { .on(day: today) }
    func status(of day: Int) -> EventLog.Status { eventLog.status(of: day, today: today) }
    var isEvent: Bool { play != .career }
    /// The day being played, if a daily case is open.
    var eventDay: Int? { if case .event(let d, _) = play, game != nil { return d }; return nil }

    /// Ranks came after the first cases were played, so those cases are read in once.
    func openService() {
        guard career.service == nil, !career.records.isEmpty else { return }
        let s = ServiceRecord(earlier: career.records.map(\.score)); career.service = s; career.unread = s.letters.last?.atCase
        store.save(career)
    }
    /// Puts a finished case on the record, wherever it belongs.
    func file(_ r: Review, _ g: Game) {
        switch play {
        case .career:
            var s = service; let letter = s.add(Marks(r, at: s.posting)); career.service = s
            if let letter { career.unread = letter.atCase }
            career.records.append(CaseRecord(game: g, review: r)); store.save(career); store.clearCase()
        case .event(let day, let isScored):
            if isScored { var e = eventLog; e.finish(day, score: r.score, today: WeeklyEvent.day(Date())); career.events = e }
            store.save(career); store.clearEvent(); sendScores()
        }
    }
    /// Where to go once the review is put away.
    var afterReview: Screen { isEvent ? .career(.event) : career.unread.map { .career(.letter($0)) } ?? .home }

    /// What the day's key does, or nil when there is nothing to do.
    func canPlay(_ day: Int) -> Bool { switch status(of: day) { case .ready, .playing, .replay: true; case .done, .missed, .ahead: false } }
    func playEvent(_ day: Int) {
        refreshDay()
        guard canPlay(day) else { return }
        if eventDay == day, review == nil { continueCase(); return }
        save()
        if let e = store.loadEvent(), case .event(day: day, isScored: let scored) = e.play, scored == (day == today) { open(Game(state: e.state), as: e.play); return }
        let isScored = day == today
        // A try whose save was lost starts again from its first call.
        if status(of: day) == .ready { var e = eventLog; _ = e.start(day, today: today); career.events = e; store.save(career) }
        begin(WeeklyEvent.on(day: day).game(day), as: .event(day: day, isScored: isScored))
    }
    /// Goes back to the station's own cases.
    var careerCaseWaits: Bool { play == .career ? hasCase : store.loadCase() != nil }
    func playCareer() {
        if play == .career { hasCase ? continueCase() : chooseCase(); return }
        save()
        if let s = store.loadCase() { open(Game(state: s), as: .career) } else { chooseCase() }
    }
    func move(to p: Posting) { var s = service; s.move(to: p); career.service = s; store.save(career); screen = .career(.map) }
    func readLetter(_ id: Int) { if career.unread == id { career.unread = nil; store.save(career) } }

    /// Sends whatever the open leaderboards are still missing.
    func sendScores() {
        let now = WeeklyEvent.day(Date()), due = eventLog.unsent(today: now)
        guard due.daily != nil || due.weekly != nil else { return }
        center.send(daily: due.daily, weekly: due.weekly) { [weak self] board in
            guard let self else { return }
            var e = eventLog
            switch board { case .daily: e.markSent(daily: now); case .weekly: if let w = due.weekly { e.markSent(weekly: w, today: now) } }
            career.events = e; store.save(career)
        }
    }
}

extension Store {
    private var eventFile: URL { folder.appending(path: "event.json") }
    func save(_ e: EventSave) { write(e, eventFile) }
    func loadEvent() -> EventSave? { read(EventSave.self, eventFile) }
    func clearEvent() { try? FileManager.default.removeItem(at: eventFile) }
    /// The daily case, when it was played more recently than the career's.
    func latestEvent() -> EventSave? {
        func time(_ u: URL) -> Date? { (try? FileManager.default.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date }
        guard let e = time(eventFile) else { return nil }
        return e >= time(caseFile) ?? .distantPast ? loadEvent() : nil
    }
}

#if DEBUG
extension GameModel {
    /// Career pages for the automatic pictures. True when the name was one of them.
    func showCareerScene(_ name: String) -> Bool {
        func year(_ good: Double, planning: Double) -> Marks {
            Marks(.sample([(.planning, 36, planning), (.planning, 20, good), (.response, 20, good), (.asking, 24, good)].map { (s: Skill, of: Int, share: Double) in (s, Int(Double(of) * share), of) }))
        }
        var s = ServiceRecord()
        switch name {
        case "map", "mapnight", "mapclose", "service", "posting", "event", "maplessons", "maplesson":
            for i in 0..<8 { s.add(year(0.9, planning: i < 6 ? 0.85 : 0.7)) }
        case "letter": for _ in 0..<6 { s.add(year(0.9, planning: 0.4)) }
        case "promoted": for _ in 0..<6 { s.add(year(0.93, planning: 0.8)) }
        case "newmap": break
        case "eventcase": playEvent(today); perform(.launch); game?.advance(1500); return true
        default: return false
        }
        career.service = s; career.records = s.marks.isEmpty ? [] : CaseRecord.samples
        if name == "mapnight" { settings.chart = .night }
        if name == "event" { var e = EventLog(); for d in event.days where d < today { _ = e.start(d, today: d); e.finish(d, score: 71 + d % 20, today: d) }; career.events = e }
        screen = .career(name == "service" ? .service : name == "posting" ? .posting(.iceTug) : name == "event" ? .event : ["letter", "promoted"].contains(name) ? .letter(6) : .map)
        if name == "maplessons" { openLessons() }; if name == "maplesson" { open(Lesson.byID("career-insignia")!) }
        return true
    }
}
#endif
