import Foundation
import StationCore

/// The pages about the player's career. `MenuStage` shows them, some beside the world map or the player's ship.
enum CareerPage: Equatable { case station, map, posting(Posting.ID), assets(Posting.ID, fromMap: Bool), service, letter(Int), event, special(SpecialEvent.ID), year(Int), flags(Int) }

/// Which kind of case is being played.
enum Play: Codable, Equatable {
    case career
    /// The week's shared case. A replay is for practice and is never scored.
    case event(week: Int, isScored: Bool)
    /// A case at a station the tester doesn't command. It is saved like an event's practice, and never goes on the record.
    case trial
    /// A case at the player's own station, played again after every one there was passed. It is saved like a trial. It counts
    /// toward the level on the station screen, and never goes on the record.
    case practice
}
/// A weekly case in progress, kept apart from the career's own case so both can wait.
struct EventSave: Codable { let play: Play, state: GameState }

extension Screen {
    /// Pages that belong to no case. Time stands still on them and the big keys do nothing.
    var isMenu: Bool { if case .career = self { return true }; return [.home, .cases, .settings, .record, .past, .stats, .about, .confirmClear, .howTo, .testers].contains(self) }
    var isCareer: Bool { if case .career = self { return true }; return false }
}

extension GameModel {
    var service: ServiceRecord { career.service ?? ServiceRecord() }
    var eventLog: EventLog { career.events ?? EventLog() }
    var thisWeek: Int { WeeklyEvent.week(day: today) }
    var event: WeeklyEvent { .on(week: thisWeek) }
    /// How long the week's case stays open, in words.
    var weekLeft: String { let n = (thisWeek + 1) * 7 - today; return n == 1 ? "Last day" : "\(n) days left" }
    func status(of week: Int) -> EventLog.Status { eventLog.status(of: week, now: thisWeek) }
    var isEvent: Bool { play != .career }
    var isTrial: Bool { play == .trial }
    var isPractice: Bool { play == .practice }
    /// Testers can try Little Creek's cases before their rank opens it, one at a time from the list. That takes the place that an event in progress would need.
    var canTry: Bool { AppInfo.isForTesting && !hasCase && canPractice }
    /// Someone who commands the station plays them for the record.
    func canPick(at c: Coast.ID) -> Bool { c == coast ? AppInfo.isForTesting : canTry }
    func pick(_ kind: CaseKind, at c: Coast.ID) { c == coast ? newCase(kind, at: c) : tryCase(kind, at: c) }
    func tryCase(_ kind: CaseKind, at coast: Coast.ID) { guard canTry else { return }; begin(Game(seed: UInt64.random(in: 1...UInt64(UInt32.max)), edition: AppInfo.edition, kind: kind, coast: coast), as: .trial) }
    /// Heather, December 31: "Once all cases passed allow click any to replay." One at a time, and never in the place of this week's one play.
    var canReplay: Bool { stationIsDone && !careerCaseWaits && !hasCase && canPractice }
    func replay(_ k: CaseKind) { guard canReplay else { return }; begin(NextCase.replay(k, at: coast, edition: AppInfo.edition, seed: UInt64.random(in: 1...UInt64(UInt32.max))), as: .practice) }
    /// The week being played, if an event is open.
    var eventWeek: Int? { if case .event(let w, _) = play, game != nil { return w }; return nil }

    /// Ranks came after the first cases were played, so those cases are read in once.
    func openService() {
        if var s = career.service {
            // Someone an earlier version's board turned down may have passed enough cases by now.
            if let l = s.meet() { career.service = s; career.unread = l.atCase; store.save(career) }
            return
        }
        guard !career.records.isEmpty else { return }
        let s = ServiceRecord(earlier: career.records.map(\.score)); career.service = s; career.unread = s.letters.last?.atCase
        store.save(career)
    }
    /// Puts a finished case on the record, wherever it belongs.
    func file(_ r: Review, _ g: Game) {
        switch play {
        case .career:
            var s = service; let letter = s.add(Marks(r, at: Posting.at(g.state.coast ?? .ludington) ?? s.posting, kind: g.state.kind)); career.service = s
            if let letter { career.unread = letter.atCase }
            let record = CaseRecord(game: g, review: r)
            career.records.append(record); store.save(career); store.save(CaseReport(game: g, review: r), for: record.id); store.clearCase(); sendScores()
        case .event(let week, let isScored):
            if isScored { var e = eventLog; e.finish(week, score: r.score, now: WeeklyEvent.week(day: WeeklyEvent.day(Date()))); career.events = e }
            store.save(career); store.clearEvent(); sendScores()
        case .practice:
            let k = g.state.kind ?? .kayak, c = g.state.coast ?? .ludington
            career.drills = (career.drills ?? []) + [Drill(kind: k, coast: c, score: r.score, after: career.past(at: c).filter { $0.kind == k }.count)]
            store.save(career); store.clearEvent()
        case .trial: store.clearEvent()
        }
    }
    /// Where to go once the review is put away. A scored event shows the flag it earned.
    var afterReview: Screen {
        if case .event(let w, let isScored) = play { return .career(isScored ? .year(EventLog.year(ofWeek: w)) : .event) }
        return career.unread.map { .career(.letter($0)) } ?? .career(.station)
    }
    /// Where a letter or the year of flags leads once it has been read: on to the station right after a case, and otherwise to the service record.
    var afterReading: Screen { .career(isBetweenCases ? .station : .service) }
    /// The cases at the player's station, each a mystery until it has been played.
    var stationCases: [StationCase] { StationCase.all(past: career.past(at: coast), sentBack: service.sentBack, drills: career.drills ?? [], at: coast) }
    /// The latest play of a kind at this station, for its review.
    func latest(_ k: CaseKind) -> CaseRecord? { career.records.last { ($0.kind ?? .kayak) == k && ($0.coast ?? .ludington) == coast } }
    var thisYear: Int { EventLog.year(ofWeek: thisWeek) }
    /// The year of flags on the screen, if a yearly page is open.
    var yearShown: EventYear? { switch careerPage { case .year(let y), .flags(let y): eventLog.year(y, now: thisWeek); default: nil } }

    /// A link was tapped. The event page comes up from anywhere, and whatever was open is saved first. It never starts the case: that is the
    /// player's one play.
    func openThisWeek() {
        refreshDay()
        if review != nil { putAwayReview() }
        if screen == .lesson || screen == .lessons { closeLessons() }
        openMenu(); openEvent()
    }
    /// The week's page from the menu or a link. Its BACK goes to the menu, and to the map only if it was opened there.
    func openEvent() { eventFromMap = false; screen = .career(.event) }
    func canPlay(_ week: Int) -> Bool { switch status(of: week) { case .ready, .playing, .replay: true; case .done, .ahead: false } }
    /// Only one event case is kept at a time, so practice waits until this week's one play is finished.
    var canPractice: Bool { status(of: thisWeek) != .playing }
    /// `isTest` is for test copies only: this week's case as often as the tester likes, without using the one play, a score or a flag.
    func playEvent(_ week: Int, isTest: Bool = false) {
        refreshDay()
        let isScored = week == thisWeek && !isTest
        guard isScored ? canPlay(week) : canPractice && (status(of: week) == .replay || (isTest && AppInfo.isForTesting && (thisWeek..<thisWeek + WeeklyEvent.coasts.count).contains(week))) else { return }
        let wanted = Play.event(week: week, isScored: isScored)
        if play == wanted, game != nil, review == nil { continueCase(); return }
        save()
        if let e = store.loadEvent(), e.play == wanted { open(Game(state: e.state), as: e.play); return }
        // A play whose save was lost starts again from its first call.
        if isScored, status(of: week) == .ready { var e = eventLog; _ = e.start(week, now: thisWeek); career.events = e; store.save(career) }
        begin(WeeklyEvent.on(week: week).game(), as: .event(week: week, isScored: isScored))
    }
    /// Goes back to the station's own cases.
    var careerCaseWaits: Bool { play == .career ? hasCase : store.loadCase() != nil }
    func playCareer() {
        if play == .career { hasCase ? continueCase() : nextCase(); return }
        save()
        if let s = store.loadCase() { open(Game(state: s), as: .career) } else { nextCase() }
    }
    /// Orders wait until the open case is finished, for it belongs to the station it began at.
    var mayMove: Bool { service.mayMove(isDone: career.isMastered(.byID(service.posting))) }
    func move(to p: Posting) { guard !careerCaseWaits else { return }; var s = service; s.move(to: p, isDone: career.isMastered(.byID(s.posting))); career.service = s; store.save(career); wantCharts(); screen = .career(.map) }
    func readLetter(_ id: Int) { if career.unread == id { career.unread = nil; store.save(career) } }

    /// Where the player stands on the boards for the whole game. Only what has a value yet.
    var standings: [String: Int] {
        let r = career.records; var all: [String: Int] = [:]
        let scores = Standings.passes(by: r.map { (kind: $0.place, score: $0.score, value: $0.score) }), lean = Standings.passes(by: r.map { c in (kind: c.place, score: c.score, value: c.sent.map { Standings.lean(score: c.score, sent: $0) }) })
        all[GameCenter.career] = Standings.career(rank: service.rank, scores: scores.compactMap { $0 }); all[GameCenter.bestYear] = Standings.bestYear(scores)
        all[GameCenter.madeItCount] = Standings.bestYear(lean)
        // Last year's too, in case its last score could not be sent before New Year.
        for y in [thisYear - 1, thisYear] { if let id = GameCenter.season(y) { all[id] = eventLog.season(y) } }
        return all
    }
    /// Sends the week's score, if the leaderboard doesn't have it yet.
    func sendScores() {
        center.send(standings: standings)
        let now = WeeklyEvent.week(day: WeeklyEvent.day(Date()))
        guard let score = eventLog.unsent(now: now) else { return }
        center.send(score) { [weak self] in
            guard let self else { return }
            var e = eventLog; e.markSent(now); career.events = e; store.save(career)
        }
    }
}

#if DEBUG
extension GameModel {
    /// Career pages for the automatic pictures. True when the name was one of them.
    func showCareerScene(_ name: String) -> Bool {
        func year(_ good: Double, planning: Double, _ k: CaseKind? = nil) -> Marks {
            Marks(.sample([(.planning, 36, planning), (.planning, 20, good), (.response, 20, good), (.asking, 24, good)].map { (s: Skill, of: Int, share: Double) in (s, Int(Double(of) * share), of) }), kind: k)
        }
        var s = ServiceRecord()
        switch name {
        case "map", "mapdone", "postingopen", "postinghere", "mapnight", "mapclose", "mapnear", "mapcoast", "mapbench", "service", "posting", "event", "eventdone", "special", "year", "yearnight", "yearfull", "yearnew", "flags", "maplessons", "maplesson":
            for i in 0..<8 { s.add(year(0.9, planning: i < 6 ? 0.85 : 0.7)) }
        case "letter":
            for k in CaseKind.allCases.prefix(ServiceRecord.firstBoard) {
                for _ in 0..<(k == .breakwater ? 3 : k == .sinking ? 1 : 0) { s.add(year(0.6, planning: 0.3, k)) }
                s.add(year(0.9, planning: 0.8, k))
            }
        case "promoted", "sealed": for _ in 0..<ServiceRecord.firstBoard { s.add(year(0.93, planning: 0.8)) }
        case "lieutenant": for _ in 0..<20 { s.add(year(0.93, planning: 0.8)) }
        case "captain", "captainservice": for _ in 0..<86 { s.add(year(0.93, planning: 0.8)) }
        case "laterservice": for p in Posting.all { for k in p.cases.prefix(10) { s.add(Marks(.sample([(.planning, 60, 70), (.response, 28, 30)]), at: p.id, kind: k)) } }
        case "newmap": break
        case "station", "stationnew", "stationdone", "stationbay":        // between cases: some played, none, all, and Little Creek
            let bay = name == "stationbay", kinds = CaseKind.all(at: bay ? .littlecreek : .ludington), n = name == "stationnew" ? 0 : name == "stationdone" ? kinds.count : bay ? 3 : 6
            if bay { for _ in 0..<ServiceRecord.firstBoard { s.add(year(0.93, planning: 0.8)) }; s.move(to: .byID(.chesapeake), isDone: true) } else { for _ in 0..<n { s.add(year(0.9, planning: 0.8)) } }
            career.service = s
            career.records = kinds.prefix(n).enumerated().map { i, k in CaseRecord(seed: UInt64(i), edition: .phone, wasFirst: false, month: 7, day: 3 + i, opened: 50000, minutes: 80, outcome: .foundWell, score: name == "station" && i >= n - 2 ? [58, 31][i - n + 2] : [94, 81, 88, 72, 90][i % 5], kind: k, coast: bay ? .littlecreek : nil) }
            screen = .career(.station); return true
        case "assets", "assetsbay": screen = .career(.assets(name == "assets" ? .ludington : .chesapeake, fromMap: false)); return true
        case "eventcase": playEvent(thisWeek); perform(.launch); game?.advance(1500); return true
        // "eventat-falmouth": the next case at one place of the weekly events.
        case let n where n.hasPrefix("eventat-"):
            guard let w = (thisWeek..<thisWeek + WeeklyEvent.coasts.count).first(where: { WeeklyEvent.on(week: $0).coast.rawValue == n.dropFirst(8) }) else { return false }
            playEvent(w, isTest: true); perform(.launch); game?.advance(1500); return true
        default: return false
        }
        career.service = s; career.records = s.marks.isEmpty ? [] : CaseRecord.samples
        if name == "mapdone" { career.records = CaseKind.allCases.map { k in var r = CaseRecord.samples[0]; r.id = UUID(); r.kind = k; return r } }
        if name == "mapnight" || name == "yearnight" { settings.chart = .night }
        if name == "sealed" { career.unread = ServiceRecord.firstBoard }
        if name.hasPrefix("event") { var e = EventLog(); for (w, n) in [(thisWeek - 1, 78), (thisWeek, 91)] where w < thisWeek || name == "eventdone" { _ = e.start(w, now: w); e.finish(w, score: n, now: w) }; career.events = e }
        if name.hasPrefix("year") || name == "flags" {
            // Weeks of this year that a player might have taken part in.
            var e = EventLog(); let n = name == "yearfull" ? 40 : name == "yearnew" ? 0 : 14
            for w in (thisWeek - 60...thisWeek).filter({ EventLog.year(ofWeek: $0) == thisYear }).suffix(n) { _ = e.start(w, now: w); e.finish(w, score: 70, now: w) }
            career.events = e; screen = .career(name == "flags" ? .flags(thisYear) : .year(thisYear)); return true
        }
        if name == "special" { screen = .career(.special(.novemberStorm)); return true }
        screen = .career(name.hasSuffix("service") ? .service : name == "posting" ? .posting(.iceTug) : name == "postingopen" ? .posting(.chesapeake) : name == "postinghere" ? .posting(.ludington) : name.hasPrefix("event") ? .event : ["letter", "promoted", "lieutenant", "captain", "sealed"].contains(name) ? .letter(s.letters.last!.atCase) : .map)
        if name == "maplessons" { openLessons() }; if name == "maplesson" { open(Lesson.byID("career-insignia")!) }
        return true
    }
}
#endif
