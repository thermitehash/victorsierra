import SwiftUI
import StationCore

/// The November storm in progress. This is its save file.
struct StormSave: Codable { let week: Int, isScored: Bool, state: StormState }

/// The November storm on the screen: its clock, its speed and its pages. The rules are in `StormGame`.
@Observable @MainActor
final class StormDesk {
    enum Page: Equatable { case intro, log, reply, orders, area, suspend, review, history }

    @ObservationIgnored let game: StormGame
    @ObservationIgnored let week: Int
    @ObservationIgnored let isScored: Bool
    /// Bumped whenever the case moves, so views redraw.
    private(set) var beat = 0
    var page: Page
    private(set) var rate = Rate.paused
    private(set) var review: Review?
    /// The water being picked, and who it is for.
    var draft: StormArea?
    private(set) var draftFor: StormUnit?
    /// Real time until then, long enough to read what was just said.
    @ObservationIgnored private var quietUntil = Date.distantPast
    /// A question the player has chosen to speed past.
    @ObservationIgnored private var letPass: StormPrompt?
    @ObservationIgnored private var read: Int
    @ObservationIgnored private var lastBeat = Date.distantPast
    @ObservationIgnored private var lastSave = Date()
    @ObservationIgnored private var wasRunning: Rate?
    @ObservationIgnored private let keep: (StormSave) -> Void
    @ObservationIgnored private let file: (Review) -> Void
    @ObservationIgnored private let buzz: () -> Void
    @ObservationIgnored private let music = StormMusic()
    /// How loud the music may be, and 0 when it is off.
    @ObservationIgnored private let loudness: () -> Double

    init(_ s: StormSave?, week: Int, year: Int, isScored: Bool, keep: @escaping (StormSave) -> Void, file: @escaping (Review) -> Void, buzz: @escaping () -> Void = {}, loudness: @escaping () -> Double = { 0 }) {
        let g = s.map { StormGame(state: $0.state) } ?? StormGame(year: year)
        game = g
        self.week = week; self.isScored = isScored; self.keep = keep; self.file = file; self.buzz = buzz; self.loudness = loudness
        page = s == nil ? .intro : .log; read = g.state.messages.count
        if s != nil { rate = .live }
    }

    var messages: [StormMessage] { _ = beat; return game.state.messages }
    var prompt: StormPrompt? { _ = beat; return review == nil ? game.prompt : nil }
    var clock: Double { _ = beat; return game.state.clock }
    var isDark: Bool { StormWeather.isDark(clock) }

    // MARK: Time

    func begin() { page = .log; rate = .live; hush(game.state.messages); save() }
    /// PAUSE and LIVE are as they say. FAST is 60 times, and 240 when pressed again. While a question holds the case back, it goes on without the answer.
    func setRate(_ r: Rate) {
        guard review == nil, page != .intro else { return }
        guard r == .fast else { rate = r; return }
        if rate.rawValue > 1, let p = game.prompt, p != letPass { letPass = p; return }
        rate = rate == .fast ? .faster : .fast
    }
    /// The player's own speed, but never faster than real time while a call is being read, a question waits or water is being picked.
    func pace(_ now: Date) -> Rate { rate.rawValue > 1 && (now < quietUntil || page == .area || game.prompt != nil && game.prompt != letPass) ? .live : rate }
    func tick(_ now: Date, _ dt: Double) {
        music.follow(game.state, plays: review != nil || rate != .paused && page != .intro, volume: loudness())   // it dies away once the case is closed
        guard rate != .paused, review == nil, page != .intro else { return }
        let called = game.advance(dt * Double(pace(now).rawValue))
        heard(called)
        if called || now.timeIntervalSince(lastBeat) > 0.045 { beat += 1; lastBeat = now }
        if game.isClosed { finish() } else if now.timeIntervalSince(lastSave) > 5 { save() }
    }
    private func heard(_ called: Bool) {
        let all = game.state.messages; guard all.count > read else { return }
        hush(Array(all[read...])); read = all.count
        if called { buzz() }
        // A question that is gone can't be answered, and water can't be given to a crew that has left.
        if page == .reply, game.prompt == nil { page = .log }
        if page == .area, let u = draftFor, !game.searchers.contains(u) { dropArea() }
    }
    /// GUESS: three words a second, and a moment to take it in.
    private func hush(_ new: [StormMessage]) { quietUntil = max(quietUntil, Date()) + new.reduce(0) { $0 + Double($1.text.split(separator: " ").count) / 3 + 1 } }
    func close() { save(); music.stop() }
    /// Another app is in front.
    func hold() { save(); music.stop(); if rate != .paused { wasRunning = rate; rate = .paused } }
    func release() { if let r = wasRunning { wasRunning = nil; rate = r } }
    func save() { lastSave = Date(); if !game.isClosed, page != .intro { keep(StormSave(week: week, isScored: isScored, state: game.state)) } }
    private func finish() { guard let r = game.review else { return }; review = r; rate = .paused; page = .log; draft = nil; draftFor = nil; beat += 1; file(r) }

    // MARK: What the player does

    func pressReply() { page = page == .reply ? .log : .reply }
    func pressOrders() { if page == .area { dropArea() } else { page = page == .orders ? .log : .orders } }
    private func acted() { heard(false); wake(); beat += 1; if game.isClosed { finish() } else { save() } }
    private func wake() { if rate == .paused { rate = .live } }
    func reply(_ i: Int) {
        if let u = game.asksForArea { pickArea(for: u); return }
        game.reply(i); page = .log; acted()
    }
    func give(_ o: StormOrder) {
        if o == .suspend, page != .suspend { if game.orders.contains(where: { $0.order == o && $0.isOpen }) { page = .suspend }; return }
        game.give(o); page = .log; acted()
    }
    /// It opens over the last drift that was worked out, or over the last known position.
    func pickArea(for u: StormUnit) {
        guard game.searchers.contains(u) else { return }
        draftFor = u; draft = game.state.crews[u]?.area ?? StormArea(center: game.state.drift?.center ?? StormGame.lastKnown, side: StormArea.sides[1]); page = .area
    }
    func dropArea() { draft = nil; draftFor = nil; page = .log }
    func moveArea(to p: Vec) {
        guard var d = draft else { return }; let c = StormChart.shared
        d.center = Vec(min(max(p.x, 0), c.width), min(max(p.y, 0), c.height)); draft = d
    }
    var canSendArea: Bool { draft.map { StormChart.shared.isLake($0.center) } ?? false }
    func sendArea() { guard let d = draft, let u = draftFor, canSendArea else { return }; game.assign(d, to: u); dropArea(); acted() }
}

/// Where the storm fits among the weekly events.
extension GameModel {
    /// Whether the storm is that week's event.
    func isStorm(_ week: Int) -> Bool { SpecialEvent.takes(week: week) == .novemberStorm }
    var weekPage: CareerPage { isStorm(thisWeek) ? .special(.novemberStorm) : .event }
    var weekEventName: String { isStorm(thisWeek) ? SpecialEvent.byID(.novemberStorm).name : event.name }
    /// This week's one scored play, not yet finished.
    var canScoreStorm: Bool { isStorm(thisWeek) && canPlay(thisWeek) }
    private var stormIsBeingScored: Bool { isStorm(thisWeek) && status(of: thisWeek) == .playing }
    /// Practice in the week after, as with every weekly event, and at any time in test copies. Only one storm is kept at a time.
    var canPracticeStorm: Bool { !stormIsBeingScored && (isStorm(thisWeek - 1) || AppInfo.isForTesting && !SpecialEvent.locksTestCopies) }
    /// The player has finished one that counted, so its history is no surprise.
    var knowsStorm: Bool { eventLog.tries.contains { $0.score != nil && isStorm($0.week) } }

    func playStorm(isScored: Bool) {
        refreshDay(); guard isScored ? canScoreStorm : canPracticeStorm else { return }
        save()
        let saved = store.loadStorm().flatMap { $0.isScored == isScored && (!isScored || $0.week == thisWeek) && $0.state.closed == nil ? $0 : nil }
        if isScored, status(of: thisWeek) == .ready { var e = eventLog; _ = e.start(thisWeek, now: thisWeek); career.events = e; store.save(career) }
        let store = store, week = saved?.week ?? thisWeek
        storm = StormDesk(saved, week: week, year: EventLog.year(ofWeek: week), isScored: isScored, keep: { store.save($0) }, file: { [weak self] in self?.fileStorm($0, week: week, isScored: isScored) },
                          buzz: { [weak self] in if self?.settings.haptics == true { UINotificationFeedbackGenerator().notificationOccurred(.warning) } },
                          loudness: { [weak self] in self.map { $0.settings.music ? $0.settings.volume : 0 } ?? 0 })
    }
    private func fileStorm(_ r: Review, week: Int, isScored: Bool) {
        if isScored { var e = eventLog; e.finish(week, score: r.score, now: WeeklyEvent.week(day: WeeklyEvent.day(Date()))); career.events = e; store.save(career) }
        store.clearStorm(); if isScored { sendScores() }
    }
    /// Back to the event's page, or to the new flag after the play that counts.
    func closeStorm() {
        guard let s = storm else { return }
        s.close(); storm = nil; screen = .career(s.isScored && s.review != nil ? .year(EventLog.year(ofWeek: s.week)) : .special(.novemberStorm))
    }
    /// The keys under the event's page.
    var stormKeys: [CareerKey] {
        let hasOpen = store.loadStorm() != nil
        return (isStorm(thisWeek) ? [CareerKey(id: "scores", title: "SCORES") { self.showScores() }] : [])
            + (canScoreStorm ? [CareerKey(id: "go", title: status(of: thisWeek) == .playing ? "CONTINUE" : "PLAY", main: true) { self.playStorm(isScored: true) }]
               : canPracticeStorm ? [CareerKey(id: "go", title: hasOpen ? "CONTINUE" : "PRACTICE", main: true) { self.playStorm(isScored: false) }] : [])
    }
}

#if DEBUG
extension GameModel {
    /// Pictures of the storm for the automatic screenshots.
    func showStormScene(_ name: String) -> Bool {
        guard name.hasPrefix("storm") else { return false }
        screen = .career(.special(.novemberStorm)); store.clearStorm(); playStorm(isScored: false)
        guard let s = storm, name != "storm" else { return true }
        s.showScene(name); return true
    }
}
extension StormDesk {
    func showScene(_ name: String) {
        begin(); rate = .paused
        func run(to t: Double) { while game.state.clock < t, !game.isClosed { game.advance(30); if let p = game.prompt, p.replies.first?.act != .giveArea { game.reply(0) } } }
        // A square of its own for each crew, round the middle of the drift.
        func spread(_ side: Double) { for (i, u) in game.searchers.enumerated() { let to = [Vec(-1, 1), Vec(1, 1), Vec(-1, -1), Vec(1, -1), Vec(0, 0), Vec(0, 2)][i % 6]; game.assign(StormArea(center: game.state.drift!.center + to * (5.5 * Unit.nm), side: side), to: u) } }
        game.reply(0); for o in [StormOrder.plane, .helo1, .panAll, .watch] { game.give(o) }
        if name == "stormorders" { page = .orders }
        if name != "stormlog", name != "stormorders" {
            run(to: 19 * 3600 + 30 * 60); for o in [StormOrder.helo2, .canada, .ships, .woodrush, .guardPlane, .eastPlane] { game.give(o) }
            run(to: 23 * 3600); game.give(.drift); spread(StormArea.sides[1])
            if name == "stormarea" { pickArea(for: .plane) }
        }
        if ["stormday", "stormreview", "stormhistory"].contains(name) {
            run(to: 86400 + 8.5 * 3600); game.give(.drift); spread(StormArea.sides[2])
            run(to: 86400 + 12 * 3600)
        }
        if ["stormreview", "stormhistory"].contains(name) { game.give(.suspend); finish(); page = name == "stormreview" ? .review : .history }
        beat += 1
    }
}
#endif
