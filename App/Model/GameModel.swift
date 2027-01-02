import SwiftUI
import StationCore

/// What the radio's screen is showing.
enum Screen: Equatable { case home, cases, log, ship, weather, reply, orders, plan, confirmSuspend, review, record, past, stats, settings, about, confirmClear, howTo, testers, lessons, lesson, career(CareerPage) }

enum Rate: Int { case paused = 0, live = 1, fast = 60, faster = 240 }

/// What the chart was last moved to show. Every one is drawn only from what the station has been told.
enum Focus: Equatable { case search, kayak, boat, phone, bearings, seen, contact, landing, assigned }

@Observable @MainActor
final class GameModel {
    private(set) var game: Game? { didSet { if game == nil { Coast.goHome() }; wantCharts() } }
    /// Bumped whenever the case moves, so views redraw.
    private(set) var beat = 0
    /// Bumped on every screen refresh while the case moves. Only the boats read it, so they can glide without redrawing the rest as often.
    private(set) var pulse = 0
    @ObservationIgnored private var lastBeat = Date.distantPast
    /// The way each boat is drawn facing, which swings round to its heading rather than snapping.
    @ObservationIgnored private var facing: [Int: Double] = [:]
    /// Real seconds the water has been moving. It keeps its pace when the case is sped up and stops when it is paused.
    @ObservationIgnored private(set) var waterTime = 0.0
    var screen: Screen = .home { didSet { if screen == .home || screen == .career(.station) { hub = screen; isBetweenCases = false }; if screen == .orders, oldValue != .orders { askedBefore = game?.question?.messageID } } }
    /// Where the career pages lead back to: the menu, or the station between cases. Heather: "Don't go back to main menu between missions."
    var hub = Screen.home
    /// What the page about the controls leads to, and where it came from. See `HowTo.swift`.
    @ObservationIgnored var afterHow: (() -> Void)?
    @ObservationIgnored var howFrom = Screen.home
    /// From the end of a case until the station's screen is up.
    @ObservationIgnored private(set) var isBetweenCases = false
    /// The speed the player has set. It stays theirs: a call only slows the case down while it lasts.
    var rate: Rate = .paused { didSet { holdRadio() } }
    /// PAUSE stops the radio too: the voice, its words, the fog horn and the static. Outside a case nothing is held.
    private func holdRadio() { let still = rate == .paused && hasCase && wasRunning == nil; if radio.isHeld != still { radio.isHeld = still } }
    /// The speed the case is running at. Real time while anyone is speaking and while a call can't wait, and the player's own speed otherwise.
    var pace: Rate { rate.rawValue > 1 && isSlowed ? .live : rate }
    private(set) var isSlowed = false
    /// Real time until then. A little longer than the voice, so calls that follow each other don't make the speed jump about.
    @ObservationIgnored private var quietUntil = Date.distantPast
    /// A pressing call the player has chosen to speed past.
    @ObservationIgnored private var letPass: Int?
    var draft: SearchPlan?
    /// Whom the draft is for, and whether the list of everyone who could have it is open.
    private(set) var planFor = Searcher.boat
    var isChoosing = false
    private(set) var advice: (plan: SearchPlan, chance: Double, why: String)?
    var career: Career
    /// Which case is open: the station's own, or a daily one. See `CareerModel`.
    private(set) var play = Play.career
    /// Days on the events' calendar. It is read again whenever a page needs it, because the app can stay open past the change.
    private(set) var today = WeeklyEvent.day(Date())
    func refreshDay() { let d = WeeklyEvent.day(Date()); if d != today { today = d } }
    let center = GameCenter()
    /// The November storm, while it is on the screen. It has a clock and a radio of its own. See `StormDesk`.
    var storm: StormDesk?
    var needsGameCenter = false
    var settings: Settings { didSet {
        settings.save(); radio.volume = settings.volume; radio.squelch = settings.squelch
        if settings.readsOnly, !oldValue.readsOnly { radio.stop(); held = [] }
    } }
    /// Whether calls are said aloud. If not, the whole case is played by reading.
    var hasVoices: Bool { AppInfo.hasVoices && !settings.readsOnly }
    /// Set when a call arrives, for the flash on the display.
    private(set) var lastCall = Date.distantPast
    private(set) var review: Review?
    /// The call being heard right now.
    private(set) var onAir: Message?
    /// How many of its words have been said, whether it was heard before, and the calls still waiting to be heard.
    private(set) var wordsSaid = 0
    private(set) var isReplay = false
    private(set) var waiting: Set<Int> = []

    @ObservationIgnored private var metronome: Metronome?
    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var lastSave = Date()
    @ObservationIgnored let store: Store
    /// Draws the charts. Tests of other things run without it.
    @ObservationIgnored let charts: ChartBuilder?
    @ObservationIgnored private var chartTurn = 0
    @ObservationIgnored private let radio = RadioVoice()
    /// How much of the log has been read aloud, or was there before the case was opened.
    @ObservationIgnored private var spoken = 0

    init(store: Store = Store(), arguments: [String] = ProcessInfo.processInfo.arguments, charts: ChartBuilder? = NSClassFromString("XCTestCase") == nil ? .shared : nil) {
        self.store = store; self.charts = charts
        if arguments.contains("-fresh") { store.clearAll(); UserDefaults.standard.removeObject(forKey: "settings") }
        career = store.loadCareer(); settings = Settings.load()
        openSavedCase()
        radio.volume = settings.volume; radio.squelch = settings.squelch
        radio.onChange = { [weak self] m in guard let self else { return }; onAir = m; if let m { isReplay = m.id == replaying }; calls(m, for: nil); follow() }
        #if DEBUG
        if let i = arguments.firstIndex(of: "-scene"), i + 1 < arguments.count { showScene(arguments[i + 1]); spoken = game?.state.messages.count ?? 0 }
        if let i = arguments.firstIndex(of: "-knob"), i + 1 < arguments.count, let k = RadioKnob(rawValue: arguments[i + 1]) { knob = k; holdsKnob = true }        // for pictures
        if arguments.contains("-slowknob") { knobStays = 20 }                       // for tests on slow machines
        if arguments.contains("-rings") { showsRange = true }                       // for pictures
        if arguments.contains("-radar") { showsRadar = true; weatherKeysOpen = true }
        if arguments.contains("-clouds") { showsClouds = true; weatherKeysOpen = true }
        if arguments.contains("-seas") { showsSeas = true }
        if arguments.contains("-hourago") { slideSky(to: 12) }
        if arguments.contains("-airports") { showAirports() }
        if arguments.contains("-radioaway") { toggleRadio(); heardBefore = 0 }
        #endif
        openService()
        center.openEvent = { [weak self] in self?.openThisWeek() }
        if !arguments.contains("-fresh"), !arguments.contains("-scene"), NSClassFromString("XCTestCase") == nil { center.start { [weak self] in self?.sendScores() } }
        metronome = Metronome { [weak self] in self?.tick() }
        wantCharts()
    }

    private func openSavedCase() {
        if let e = store.latestEvent() { game = Game(state: e.state); play = e.play } else if let s = store.loadCase() { game = Game(state: s) }
        if let g = game { let s = g.state; placed = g.kayak.time; noteChart(); read = (s.messages.count, s.evidence.count); lastContact = s.contacts?.last; lastLanding = s.handover?.landing }
        spoken = game?.state.messages.count ?? 0
    }
    /// The phone may start the app before it is first unlocked, when no file can be opened. So an empty start looks again.
    private func lookAgain() {
        guard game == nil, review == nil, career.records.isEmpty, career.heard == nil, career.service == nil, career.events == nil else { return }
        career = store.loadCareer(); openService(); if screen == .home { openSavedCase() }
        let s = Settings.load(); if s != settings { settings = s }
        beat += 1; wantCharts()
    }
    /// The station's chart, and the chart of the open case if that is somewhere else. Called whenever either may have changed.
    func wantCharts() {
        guard let charts else { return }
        let home = coast, away = game.map { $0.state.coast ?? .ludington }; chartTurn += 1; let turn = chartTurn
        Task { await charts.want(station: home, playing: away, turn: turn) }
    }

    /// Red lamp: on for a moment after the station speaks.
    var transmitting: Bool { if let onAir { return onAir.speaker == .station }; _ = beat; guard let g = game, let m = g.state.messages.last, m.speaker == .station, !g.isClosed else { return false }; return g.clock - m.time < 4 }
    var signal: Double { _ = beat; return game?.state.messages.last(where: { $0.speaker != .station && !$0.speaker.isSilent })?.quality ?? 0 }

    // MARK: Time

    private func tick() {
        let now = Date(), dt = min(now.timeIntervalSince(lastTick), 0.25); lastTick = now
        storm?.tick(now, dt)
        #if DEBUG
        // "-rate 60" holds that speed through every call, for measuring the cost of drawing.
        if let r = Self.heldRate, game?.isClosed == false { rate = r }
        #endif
        holdRadio(); speak(); follow(); refreshDay()
        // A paused case keeps its place in time as well.
        if rate == .paused, hasCase { if quietUntil > now - dt { quietUntil += dt }; lastCall += dt }
        if onAir != nil || !waiting.isEmpty { quietUntil = max(quietUntil, now + 1.5) }
        // Real time until the talk is over, the player's answers and the other side's included (Heather: "Don't resume fast speed until conversation over").
        let slow = now < quietUntil || game.map { $0.isTalking || $0.pressing != nil && $0.pressing != letPass } == true
        let ready = isHeardOut; if ready != canReply { canReply = ready }
        if rate != .paused, onAir == nil, waiting.isEmpty, game?.sendHeld() == true { noticeEvents(); beat += 1 }
        if slow != isSlowed { isSlowed = slow }
        let runs = game.map { !$0.isClosed } == true && rate != .paused && !isAtMenu
        radio.isListening = !settings.readsOnly && (runs || knob == .squelch)
        metronome?.setPace(runs && pace.rawValue > 1 ? 60 : 20)
        guard runs, let game else { return }
        let called = game.advance(dt * Double(pace.rawValue))
        waterTime += dt; swing(game, dt); pulse += 1; soundHorns(dt)
        // The rest of the chart and the clock redraw twenty times a second at most, to keep the phone cool.
        if called || now.timeIntervalSince(lastBeat) > 0.045 { beat += 1; lastBeat = now }
        noticeEvents()
        if called { callArrived() }
        if followed != nil, card == nil { closeShip() }        // back at its dock
        if game.isClosed { finish() }
        if now.timeIntervalSince(lastSave) > 5 { save() }
    }
    /// The fog horns in sight on the chart and how loud each is. The chart fills it in.
    @ObservationIgnored var hornsInSight: [String: Double] = [:]
    /// The horns that begin a blast now. Where two would sound together, one is heard.
    private func soundHorns(_ dt: Double) {
        guard !settings.readsOnly, onAir == nil, !hornsInSight.isEmpty else { return }
        var due: (length: Double, loudness: Double)?
        for l in Art.ground.lights {
            guard let horn = l.mark.horn, let loud = hornsInSight[l.mark.id], horn.begins(after: waterTime - dt, by: waterTime) else { continue }
            if loud > due?.loudness ?? 0 { due = (horn.length, loud) }
        }
        if let due { radio.blast(due.length, loudness: due.loudness) }
    }
    #if DEBUG
    private static let heldRate = UserDefaults.standard.string(forKey: "rate").flatMap { Int($0) }.flatMap(Rate.init)
    #endif
    /// A boat turns at most twelve degrees a second of case time, and always takes a moment on the screen. GUESS, for looks only. One in tow is pulled round by its line.
    private func swing(_ g: Game, _ dt: Double) {
        var now: [Int: Double] = [:]
        if g.shownBoat.isOut { now[0] = g.shownBoat.heading }
        for p in g.shownHelpers { now[p.owner == .sheriff ? 1 : 2] = p.heading }
        for a in g.shownAssets { now[Self.turner(a)] = a.heading }
        if let t = g.tugOnChart { now[Self.bargeNumber] = t.heading }
        glide(g)
        let line = follow(g, dt)
        facing = now.reduce(into: [:]) { all, e in
            guard let old = facing[e.key] else { all[e.key] = e.value; return }
            let off = (e.value - old + 540).truncatingRemainder(dividingBy: 360) - 180, most = 12 * Double(pace.rawValue) * dt
            all[e.key] = normalizedDegrees(old + min(max(off * (1 - exp(-dt / 0.15)), -most), most))
        }
        facing[Self.towNumber] = line
    }
    /// How far behind the towed boat is drawn, in metres. The chart sets it: far out the line is drawn longer than it is, or the two would touch.
    @ObservationIgnored var towLength = 60.0
    @ObservationIgnored private var tower: (ship: Ship, at: Vec)?
    /// The way the towed boat points, after the boat ahead of it has moved. Never faster than a quarter turn a second on the screen.
    private func follow(_ g: Game, _ dt: Double) -> Double? {
        guard let t = g.tow else { tower = nil; return nil }
        let here = asset(t.by).map(position) ?? t.position; defer { tower = (t.by, here) }
        guard let old = facing[Self.towNumber], let last = tower, last.ship == t.by, last.at.distance(to: here) < 3000 else { return t.heading }
        let gone = last.at.distance(to: here); guard gone > 0.01 else { return old }
        let new = Towline.pulled(old, toward: last.at.bearing(to: here), by: gone, length: towLength), most = max(90 * dt, 1)
        return normalizedDegrees(old + min(max(angleDifference(new, old), -most), most))
    }
    /// The countdowns on the chart, and where the crew each one counts for is. The chart fills it in as it draws them.
    @ObservationIgnored private(set) var countdownSpots: [(box: CGRect, ship: Ship?, at: Vec)] = []
    /// Bumped just after the countdowns moved, so that what keeps clear of them is laid out again, on a paused clock too.
    private(set) var countdownsMoved = 0
    func placed(_ spots: [(box: CGRect, ship: Ship?, at: Vec)]) {
        let old = countdownSpots.map(\.box); countdownSpots = spots
        let isSame = old.count == spots.count && zip(old, spots).allSatisfy { abs($0.minX - $1.box.minX) < 0.5 && abs($0.minY - $1.box.minY) < 0.5 && abs($0.width - $1.box.width) < 0.5 }
        // The chart calls this while it draws, and a view may not change what it shows from there.
        if !isSame { Task { @MainActor in self.countdownsMoved += 1 } }
    }
    /// Which boat an asset is, to `eased`. 0 to 2 are 29500 and the two local boats.
    static func turner(_ a: Asset) -> Int { turner(Ship(a.kind)) }
    static func turner(_ s: Ship) -> Int { s == .ours ? 0 : 3 + s.number }
    /// The boat in tow, whichever boat is towing it.
    static let towNumber = -1
    /// The tug with the sick crewman, which turns as smoothly as the boats do.
    static let bargeNumber = -2
    func asset(_ s: Ship) -> Asset? { game?.shownAssets.last { Ship($0.kind) == s } }
    /// The rules move helpers once every ten seconds of case time, so the chart draws each a step behind and slides it along.
    @ObservationIgnored private var steps: [Ship: (from: Vec, to: Vec, at: Double)] = [:]
    private func glide(_ g: Game) {
        steps = g.shownAssets.reduce(into: [:]) { all, a in
            let k = Ship(a.kind)
            guard let old = steps[k] else { all[k] = (a.position, a.position, g.clock); return }
            all[k] = old.to == a.position ? old : (old.from + (old.to - old.from) * share(old, g.clock), a.position, g.clock)
        }
    }
    private func share(_ s: (from: Vec, to: Vec, at: Double), _ now: Double) -> Double { min(max((now - s.at) / 10, 0), 1) }
    func position(of a: Asset) -> Vec { guard let s = steps[Ship(a.kind)], let g = game else { return a.position }; return s.from + (s.to - s.from) * share(s, g.clock) }
    func eased(_ boat: Int, _ heading: Double) -> Double { facing[boat] ?? heading }
    /// Reads new log entries aloud. In a build without recordings the log is all there is.
    private func speak() {
        guard let all = game?.state.messages, all.count > spoken else { return }
        let new = all[spoken...]; spoken = all.count
        if hasVoices { radio.say(Array(new)); if isReplay, onAir != nil { radio.skip() }; follow() }
        // Read instead of heard: real time for about as long as the call would take to say.
        else { for m in new { quietUntil = max(quietUntil, Date()) + Double(m.silentLength) / RadioSound.sampleRate } }
    }
    /// Keeps the log in step with the voice.
    private func follow() {
        let n = onAir == nil ? 0 : radio.wordsSaid, w = Set(radio.waiting)
        if n != wordsSaid { wordsSaid = n }
        if w != waiting { waiting = w }
    }
    /// Hear one entry again, as it came in.
    /// Calls still waiting come after it. Through build 5 they were dropped, so an answer could go unheard.
    func hear(_ m: Message) {
        guard hasVoices else { return }
        hold(); let rest = held.filter { $0.id != m.id }; held = []; replaying = m.id; radio.say([m] + rest, again: m.id)
    }
    /// The entry being heard again, and the calls to come back to after a lesson.
    @ObservationIgnored private var replaying: Int?
    @ObservationIgnored private var held: [Message] = []
    private func hold() { held += radio.unheard.filter { $0.id >= 0 && !(isReplay && $0.id == onAir?.id) }; radio.stop(); replaying = nil }
    private func release() { let calls = held; held = []; if !calls.isEmpty { radio.say(calls) } }

    func callArrived() {
        lastCall = Date()
        if draft != nil, planFor != .boat, game?.canSearch(planFor) != true { draft = nil; if screen == .plan { screen = base } }       // they have seen something, or are on their way home
        if game?.state.handover != nil { draft = nil; if screen == .plan || screen == .confirmSuspend { screen = base } }       // the search is over
        // An answer being picked stays on the screen while the question is still the same one.
        // ORDERS stays open through a plain report, or it would close under a finger. A new question still puts it away.
        let asks = game?.question?.messageID
        if screen == .orders && asks != nil && asks != askedBefore || screen == .reply && asks != answering { screen = base }
        if settings.haptics { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    }
    func setRate(_ r: Rate) {
        guard game != nil, !isAtMenu else { return }
        // Fast, pressed while a call is holding the case back, means go on without answering it.
        guard r == .fast else { rate = r; return }
        // FAST during a conversation is remembered, and starts when it is over. Pressed again while a question waits in silence, it goes on without the answer.
        if rate.rawValue > 1, isSlowed { if canReply, let p = game?.pressing { letPass = p }; return }
        rate = rate == .fast ? .faster : .fast
    }

    // MARK: Cases

    var hasCase: Bool { game != nil && review == nil }
    /// NEW CASE. The easiest kind that isn't passed yet. Once all are, there is nothing to start, and the past cases open instead.
    func nextCase() {
        guard let g = NextCase.game(past: career.past(at: coast), sentBack: service.sentBack, at: coast, edition: AppInfo.edition, seed: UInt64.random(in: 1...UInt64(UInt32.max))) else { screen = .record; return }
        play = .career; start(g)
    }
    /// The waters of the station the player commands.
    var coast: Coast.ID { Posting.byID(service.posting).coast ?? .ludington }
    /// Every kind of case this station has is passed.
    var stationIsDone: Bool { NextCase.kind(past: career.past(at: coast), sentBack: service.sentBack, at: coast) == nil }
    /// Why a kind that was passed before comes in again. Nil when no board asked for it.
    var boardAsks: String? { service.sentBack.first.map { "The board wants to see “\($0.title)” again, so it comes in next." } }
    /// A chosen kind, for testers and pictures.
    func newCase(_ kind: CaseKind = .kayak, at coast: Coast.ID = .ludington) {
        let first = career.records.isEmpty && kind == .kayak && coast == .ludington
        play = .career
        start(Game(seed: first ? 0 : UInt64.random(in: 1...UInt64(UInt32.max)), edition: AppInfo.edition, isFirst: first, kind: kind, coast: coast))
    }
    private func start(_ g: Game) {
        radio.stop(); held = []; spoken = 0; game = g; facing = [:]; steps = [:]; placed = g.kayak.time; noteChart(); followed = nil; review = nil; draft = nil; screen = .log; rate = .live; beat += 1; lastCall = Date(); save()
        focus = .kayak; events += 1; read = (g.state.messages.count, g.state.evidence.count); radioAway = false; lastContact = g.contacts.last; lastLanding = g.state.handover?.landing
    }
    func begin(_ g: Game, as p: Play) { play = p; start(g) }
    /// Takes up a saved case, in place of the one that is open.
    func open(_ g: Game, as p: Play) {
        radio.stop(); held = []; play = p; game = g; spoken = g.state.messages.count; review = nil; draft = nil; followed = nil; facing = [:]; steps = [:]; placed = g.kayak.time; noteChart()
        read = (g.state.messages.count, g.state.evidence.count); lastContact = g.state.contacts?.last; lastLanding = g.state.handover?.landing; focus = .kayak; events += 1; beat += 1; continueCase()
    }
    /// Calls held back by a lesson are heard now, also when the lesson was left by way of the menu.
    func continueCase() { screen = .log; rate = .live; release() }
    private func finish() {
        guard let game, let r = game.review() else { return }
        review = r; rate = .paused; screen = .log; draft = nil; followed = nil; radioAway = false
        file(r, game)
    }
    /// A finished case opened from the record, and its details if they were saved.
    private(set) var past: (record: CaseRecord, report: CaseReport?)?
    @ObservationIgnored private var pastFrom = Screen.record
    func open(_ r: CaseRecord) { past = (r, store.loadReport(r.id)); pastFrom = screen; screen = .past }
    func closePast() { past = nil; screen = pastFrom }
    func putAwayReview() { radio.stop(); held = []; review = nil; let next = afterReview; if isEvent { play = .career; game = store.loadCase().map(Game.init(state:)); spoken = game?.state.messages.count ?? 0; steps = [:]; placed = game?.kayak.time ?? 0; noteChart() } else { game = nil }; hub = .career(.station); isBetweenCases = true; screen = next; beat += 1 }
    /// The daily tries stay, because a cleared career must not buy a second one.
    func clearEverything() {
        radio.stop(); held = []; store.clearAll(keepsEvent: true); let events = career.events; career = Career(); if events != nil { career.events = events; store.save(career) }
        play = .career; game = nil; review = nil; screen = .home; beat += 1
    }

    func save() { lastSave = Date(); guard let game, !game.isClosed else { return }; if isEvent { store.save(EventSave(play: play, state: game.state)) } else { store.save(game.state) } }
    /// Only another app stops the case. A banner, Notification Center or the app switcher makes the app inactive for a moment.
    func follow(_ phase: ScenePhase) {
        switch phase { case .background: leave(); case .active: resume(); default: break }
    }
    /// Time and the voice stop while another app is in front, and go on by themselves after it, the voice from the same place.
    func leave() { save(); storm?.hold(); radio.pause(); if rate != .paused { wasRunning = rate; rate = .paused } }
    func resume() { lookAgain(); lastTick = Date(); refreshDay(); sendScores(); storm?.release(); if let r = wasRunning { wasRunning = nil; if !isAtMenu { rate = r } }; radio.resume() }
    @ObservationIgnored private var wasRunning: Rate?

    // MARK: Events on the chart

    /// The last event with a place on the chart, and how many there have been. A new one moves the chart to it.
    private(set) var focus = Focus.search
    private(set) var events = 0
    /// Whether the chart still shows the last event. The recenter key goes back to it, then on to the whole search.
    var centered = false
    private(set) var recenterTaps = 0
    @ObservationIgnored private var read = (messages: 0, evidence: 0)
    @ObservationIgnored private var lastContact: Contact?
    /// When the last reported place was true. A newer one moves the chart to it.
    @ObservationIgnored private var placed = 0.0
    /// A crew was already watching them, and how many ambulances were on the chart, the last time anything was noticed.
    @ObservationIgnored private var wasWatched = false
    @ObservationIgnored private var ambulances = 0
    private var ambulancesShown: Int { game?.landVehicles.filter { $0.kind == .ambulance && SeaChart.now.contains($0.road.last ?? $0.position) }.count ?? 0 }
    private func noteChart() { wasWatched = game?.isInSight == true; ambulances = ambulancesShown }
    @ObservationIgnored private var lastLanding: Landing?

    func recenter() { isFollowing = false; recenterTaps += 1 }

    /// The boat on the radio's screen. The chart keeps it at the same place until the page is closed or the chart is dragged.
    private(set) var followed: Ship?
    var isFollowing = false
    /// The rings around the aircraft's base: a tap on it brings them out, another puts them away.
    var showsRange = false

    // MARK: Weather on the chart

    /// The layers over the chart, and whether their two keys are out.
    var showsRadar = false { didSet { if !showsWeather { restSky() } } }
    var showsClouds = false { didSet { if !showsWeather { restSky() } } }
    var weatherKeysOpen = false
    /// With both layers off, the slider goes back to now.
    private func restSky() { stopSky(); skyBack = 0; looksBack = false }
    var showsWeather: Bool { showsRadar || showsClouds }
    let sky = SkyPictures()
    /// How many pictures back from the newest the time slider stands.
    private(set) var skyBack = 0
    private(set) var playsSky = false
    /// Older pictures are only worked out once somebody has used the slider.
    private var looksBack = false
    @ObservationIgnored private var skyTurns: Task<Void, Never>?
    /// The times on the slider, newest first: those of the radar's pictures, or of the clouds' when they are alone.
    var skyTimes: [Double] { guard showsWeather, let g = game else { return [] }; return g.skyView.times(showsRadar ? .radar : .clouds, at: g.clock, back: 7200) }
    func slideSky(to back: Int) { stopSky(); looksBack = true; skyBack = max(back, 0) }
    func playSky() {
        guard !playsSky else { stopSky(); return }
        guard showsWeather else { return }
        looksBack = true; playsSky = true; if skyBack == 0 { skyBack = max(skyTimes.count - 1, 0) }
        skyTurns = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(self?.skyBack == 0 ? 1500 : 200))
                guard !Task.isCancelled, let self else { return }
                guard self.showsWeather, self.game != nil else { self.stopSky(); return }
                // It waits for the next picture rather than skip it.
                if self.skyBack == 0 { self.skyBack = max(self.skyTimes.count - 1, 0) } else if self.isNextReady { self.skyBack -= 1 }
            }
        }
    }
    private func stopSky() { skyTurns?.cancel(); skyTurns = nil; playsSky = false }
    @ObservationIgnored private var skyArea: SkyPicture.Area?
    private var isNextReady: Bool { skyArea.map { a in skyAsks(back: skyBack - 1, in: a).values.allSatisfy(sky.has) } ?? true }
    private func skyAsks(back: Int, in a: SkyPicture.Area) -> [SkyPicture.Layer: SkyPictures.Ask] {
        guard showsWeather, let g = game else { return [:] }
        let v = g.skyView, times = skyTimes, at = times[min(max(back, 0), times.count - 1)]
        return Dictionary(uniqueKeysWithValues: SkyPicture.Layer.allCases.filter { $0 == .radar ? showsRadar : showsClouds }.map { l in
            (l, .init(layer: l, area: a, time: back <= 0 ? v.time(l, at: g.clock) : v.time(l, by: at, at: g.clock), seed: g.state.seed))
        })
    }
    /// Which pictures the chart needs: one square of sky for each layer that is on, as new as a real one would be, and the older ones for the slider.
    func skyWish(around p: Vec, across: Double) -> SkyPictures.Wish {
        guard showsWeather, game != nil else { return .init() }
        let a = SkyPicture.Area(around: p, across: across); skyArea = a
        var w = SkyPictures.Wish(now: skyAsks(back: skyBack, in: a))
        // The next ones it will come to are worked out first.
        if looksBack { let n = skyTimes.count, order = stride(from: skyBack - 1, through: 0, by: -1).map { $0 } + stride(from: n - 1, to: skyBack, by: -1).map { $0 }; for b in order { for x in skyAsks(back: b, in: a).values.sorted(by: { $0.layer.rawValue < $1.layer.rawValue }) where !w.soon.contains(x) { w.soon.append(x) } } }
        return w
    }
    /// Whether the water shows how high the waves are, and not the wind, while a layer is on.
    var showsSeas = false
    /// The map to show in place of the depths, while a layer is on: the newest, or the one there was at the time on the slider.
    var chartWind: Winds? {
        guard let g = game, !skyTimes.isEmpty else { return nil }
        let v = g.skyView, back = skyBack == 0 ? nil : skyTimes[min(skyBack, skyTimes.count - 1)]
        let time = showsSeas ? back.map { v.seasTime(by: $0, at: g.clock) } ?? v.seasTime(at: g.clock) : back.map { v.windTime(by: $0, at: g.clock) } ?? v.windTime(at: g.clock)
        return Winds(time: time, sky: v, isSeas: showsSeas)
    }
    /// The wind and the waves the chart's water is drawn with. They follow the time slider too.
    var water: Water? {
        guard let g = game else { return nil }
        let back = skyBack > 0 && !skyTimes.isEmpty ? skyTimes[min(skyBack, skyTimes.count - 1)] : nil
        // Worked out every ten seconds of the case. The chart asks many times a second.
        let key = "\(g.state.seed) \(g.state.coast?.rawValue ?? "") \(g.state.kind?.rawValue ?? "") \(g.state.opened) \(Int((g.clock / 10).rounded(.down))) \(back ?? 0)"
        if let k = keptWater, k.key == key { return k.water }
        let w = g.skyView.water(at: g.clock, back: back); keptWater = (key, w); keptField = nil; return w
    }
    @ObservationIgnored private var keptWater: (key: String, water: Water)?
    @ObservationIgnored private var keptField: SeaField?
    /// The same for every part of the window.
    func seaField(from a: Vec, to b: Vec) -> SeaField {
        let w = water, f = SeaField.Frame(from: a, to: b); if let k = keptField, k.frame == f, w != nil { return k }
        let n = SeaField(frame: f, water: w); keptField = n; return n
    }
    /// The airports' newest reports. They change a few times an hour, and the chart asks many times a second.
    var metars: [Metar] { game.map { reports(by: $0.clock) } ?? [] }
    /// The reports there were at the time on the slider.
    var chartMetars: [Metar] { let t = skyTimes; return skyBack == 0 || t.isEmpty ? metars : reports(by: t[min(skyBack, t.count - 1)]) }
    private func reports(by t: Double) -> [Metar] {
        guard let g = game else { return [] }
        let key = "\(g.state.seed) \(g.state.coast?.rawValue ?? "") \(g.state.kind?.rawValue ?? "") \(Int((t / 60).rounded(.down)))"
        if let r = keptReports[key] { return r }
        if keptReports.count > 60 { keptReports = [:] }
        let r = g.metars(by: t); keptReports[key] = r; return r
    }
    @ObservationIgnored private var keptReports: [String: [Metar]] = [:]
    /// Set by a tap on an airport, so that the weather page opens at the airports.
    var startsAtAirports = false
    var canShowForecast: Bool { hasCase && !isPlanning && [.log, .ship, .weather, .orders, .reply].contains(screen) }
    func showForecast() { guard canShowForecast else { return }; startsAtAirports = false; radioAway = false; screen = .weather }
    func showAirports() {
        guard hasCase, !isPlanning, [.log, .ship, .weather, .orders, .reply].contains(screen) else { return }
        startsAtAirports = true; radioAway = false; screen = .weather
    }
    /// The page to go back to: the plan being drawn, the boat being looked at, or the log.
    private var base: Screen { draft != nil ? .plan : followed != nil ? .ship : .log }
    /// Shows a boat that was tapped, sliding the radio in if it was away.
    func show(_ s: Ship) {
        guard hasCase, !isPlanning, [.log, .ship, .weather, .orders, .reply].contains(screen) else { return }
        followed = s; isFollowing = true; radioAway = false; screen = .ship
    }
    func closeShip() { followed = nil; isFollowing = false; if screen == .ship { screen = .log } }
    /// What to show under the boat: the call being heard, one waiting for an answer, or in a build without voices the latest for a while.
    var callNow: Message? {
        _ = beat
        if let onAir, onAir.id >= 0 { return onAir }
        guard let s = game?.state else { return nil }
        if let p = game?.question { return s.messages.first { $0.id == p.messageID } }
        return hasVoices || Date().timeIntervalSince(lastCall) > 15 ? nil : s.messages.last
    }
    var card: BoatCard? { _ = beat; return followed.flatMap { game?.card($0) } }
    /// Where the followed boat is drawn this instant.
    var followedPosition: Vec? { _ = pulse; return !isFollowing ? nil : followed.flatMap { game?.card($0) }.map(drawn) }
    /// Where the chart draws the boat on a card. Helpers slide between the steps the rules move them in.
    func drawn(_ c: BoatCard) -> Vec {
        guard let a = game?.shownAssets.last(where: { Ship($0.kind) == c.ship }) else { return c.position }
        return position(of: a)
    }
    /// The nearest boat within reach of a tap, in meters. The boats near the kayak are told apart by where each is drawn.
    func ship(near p: Vec, reach: Double, beside: Vec) -> Ship? {
        guard let g = game else { return nil }
        return Ship.allCases.compactMap { s in g.card(s).map { (s, (drawn($0) + (s == .finder ? beside : .zero)).distance(to: p)) } }.filter { $0.1 <= reach }.min { $0.1 < $1.1 }?.0
    }
    private func noticeEvents() {
        guard let s = game?.state, s.messages.count != read.messages || s.evidence.count != read.evidence else { return }
        var f: Focus?
        if s.boat.isOut || s.boat.phase == .preparing, s.messages.dropFirst(read.messages).contains(where: { $0.speaker == .rescue29 }) { f = .boat }
        for e in s.evidence.dropFirst(read.evidence) {
            switch e {
            case .seen: f = .seen
            case .bearing: f = .bearings
            case .fix, .cell: f = .phone
            default: break
            }
        }
        if s.messages.dropFirst(read.messages).contains(where: { ["heloAirborne", "heloThere"].contains($0.line) }) { f = .search }
        read = (s.messages.count, s.evidence.count)
        // Somebody has given a newer place.
        if let k = game?.kayak, k.time != placed {
            // While a crew watches them the place is kept up to date by the minute, and the chart moves to them only the first time.
            let isWatched = game?.isInSight == true; if !(isWatched && wasWatched) { f = .kayak }
            placed = k.time; wasWatched = isWatched
        }
        // A sighting, and then the run in to the ambulance, show both ends.
        if let c = game?.contacts.last, c != lastContact { lastContact = c; f = .contact }
        if s.handover?.landing != nil, lastLanding != s.handover?.landing { lastLanding = s.handover?.landing; f = .landing }
        // The first sight of an ambulance that isn't going to a boat with a patient: to the beach, the dock or an airport on this chart.
        let sent = ambulancesShown
        if sent > ambulances, s.handover == nil { f = .landing }
        ambulances = sent
        if let f { focus = f; events += 1 }
        // With no voices playing, a call is over once there has been time to read it.
        if !hasVoices, let m = s.messages.last { calls(m, for: 6) }
    }
    /// Who is on the radio now, if they are on the chart. 29500 has its own place among the events.
    private(set) var caller: Ship?
    @ObservationIgnored private var callNumber = 0
    private func calls(_ m: Message?, for seconds: Double?) {
        let who = m.flatMap { m in m.id < 0 || isReplay ? nil : game?.ship(of: m.speaker) }, now = who == .ours ? nil : who
        if seconds != nil, now == nil { return }
        callNumber += 1; if caller != now { caller = now }
        guard let seconds, now != nil else { return }
        let n = callNumber; Task { [weak self] in try? await Task.sleep(for: .seconds(seconds)); if let self, callNumber == n { caller = nil } }
    }
    /// Heather: "Maybe when they call auto zoom to show them and rest of events." Only as wide as the caller and the scene need.
    func sceneWith(_ s: Ship) -> [Vec]? {
        guard let g = game, let c = g.card(s) else { return nil }
        let boat = g.state.boat; return [drawn(c), g.focus] + (boat.isOut && boat.position.distance(to: g.focus) < 5000 ? [boat.position] : [])
    }
    /// The places to fit on the screen, and the least distance to show across it. Only what the event is about, as close in as that allows.
    /// Heather: "Zoom keep zooming me out too far on this case with events." Through build 21 every call from 29500 showed at least five miles.
    func places(_ f: Focus) -> (points: [Vec], least: Double)? {
        guard let g = game else { return nil }
        let boat = g.state.boat, near = g.state.kind?.isClose == true
        // An overdue boat's last known place is across the lake, off this chart. Until it is seen, look at where it could be.
        let kayak = SeaChart.now.contains(g.kayak.position) ? g.kayak.position : g.datum ?? Place.harborEntrance
        // Beside the harbor a few hundred yards is a long way, whatever the case. Out on the lake there is nothing close by to show. GUESSES, set by eye.
        func fit(_ p: [Vec]) -> (points: [Vec], least: Double) { (p, near || p.allSatisfy { $0.distance(to: Place.harborEntrance) < 2800 } ? 700 : 3000) }
        switch f {
        case .kayak:
            if !g.expectedRoute.isEmpty { return places(.search) }
            return fit(near ? [kayak] : [kayak, Place.harborEntrance])
        case .boat:
            // Where it is, and where it is going if that is close enough to belong in the same view.
            let here = boat.isOut ? boat.position : Plot.stationHouse, goal = [.searching, .transit, .investigating].contains(boat.phase) ? g.planPath : [.standingBy, .preparing].contains(boat.phase) ? [kayak] : []
            return fit([here] + (boat.phase == .searching || goal.allSatisfy { $0.distance(to: here) < 5000 } ? goal : []))
        // Heather: "Show full search and boat current position or timer if at station". As close in as that allows.
        case .assigned:
            guard !g.planPath.isEmpty else { return places(.search) }
            return (g.planPath + [boat.isOut ? boat.position : Plot.stationHouse], 500)
        case .contact: return ([g.contacts.last?.position, boat.isOut ? boat.position : nil].compactMap { $0 } + (g.contacts.isEmpty ? [kayak] : []), 700)        // as near as the crew's report allows
        case .landing:
            let ends = [g.state.handover?.landing?.position, g.rescuer].compactMap { $0 } + (g.state.handover == nil ? g.landVehicles.filter { $0.kind == .ambulance }.flatMap { [$0.position] + $0.road.suffix(1) } : [])
            return fit(ends.isEmpty ? [kayak] : ends)
        case .seen: return fit([g.lastSeen?.position, kayak].compactMap { $0 })
        case .phone:
            guard let a = g.phoneAreas.last else { return places(.search) }
            var angles: [Double] = Array(stride(from: 0.0, through: 350.0, by: 10.0)), points: [Vec] = []
            if let d = a.toward { angles = Array(stride(from: d - Tuning.cellHalfWidth, through: d + Tuning.cellHalfWidth, by: 10.0)); points = [a.center] }
            points += angles.map { a.center + Vec.polar($0, a.radius) }
            return fit(points)
        case .bearings:
            guard let t = g.bearings.last?.time else { return places(.search) }
            return fit(g.bearings.filter { t - $0.time < 120 }.flatMap { [$0.from, $0.from + Vec.polar($0.degrees, near ? $0.from.distance(to: kayak) + 500 : 15000)] })
        case .search:
            var p = near && boat.position.distance(to: kayak) > 4000 ? [kayak] : [kayak, boat.position]
            if let a = g.probabilityMap?.area90.joined() { p += a }
            if let r = g.revealed { p += r.track + r.kayakTrack }
            p += g.shownAssets.filter { [.searching, .working].contains($0.phase) }.map(\.position)
            return fit(p)
        }
    }
    /// Directions matter while a search is being planned and while a bearing is news.
    var showsCompass: Bool { isPlanning || focus == .bearings && review == nil && game != nil }

    // MARK: The radio sliding away

    private var radioAway = false
    private var heardBefore = 0
    /// The review needs the radio's screen, so it is always there for that. The menus have no radio.
    var canPutRadioAway: Bool { game != nil && review == nil && !isAtMenu }
    var radioIsAway: Bool { radioAway && canPutRadioAway }
    func toggleRadio() { radioAway = !radioIsAway; heardBefore = game?.state.messages.count ?? 0 }
    /// Who has called while the radio was away, or is waiting for an answer.
    var missedCall: String? {
        _ = beat
        guard radioIsAway, let s = game?.state else { return nil }
        if let p = game?.question, let m = s.messages.first(where: { $0.id == p.messageID }) { return m.speaker.name }
        return s.messages.dropFirst(heardBefore).last { $0.speaker != .station && !$0.speaker.isSilent }?.speaker.name
    }

    // MARK: The knobs

    /// The knob whose setting is on the radio's screen. It goes away by itself a few seconds after the last touch.
    private(set) var knob: RadioKnob?
    @ObservationIgnored private var knobTouches = 0
    @ObservationIgnored private var holdsKnob = false
    @ObservationIgnored private var knobStays = 4.0
    func setting(_ k: RadioKnob) -> Double { k == .volume ? settings.volume : settings.squelch }
    func touch(_ k: RadioKnob) {
        if knob != k { knob = k }
        guard !holdsKnob else { return }
        knobTouches += 1; let mine = knobTouches, stays = UIAccessibility.isVoiceOverRunning ? 15 : knobStays
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(stays))
            if let self, self.knobTouches == mine { self.knob = nil }
        }
    }
    /// A second tap puts the setting away.
    func putKnobAway() { if !holdsKnob { knobTouches += 1; knob = nil } }
    func set(_ k: RadioKnob, _ v: Double) {
        let old = RadioKnob.step(setting(k))
        if k == .volume { settings.volume = v } else { settings.squelch = v }
        touch(k)
        guard RadioKnob.step(v) != old else { return }
        if settings.haptics { UISelectionFeedbackGenerator().selectionChanged() }
        if k == .volume, !settings.readsOnly { radio.soundLevel() }
    }

    // MARK: The big keys

    /// REPLY shows who is waiting for an answer, and a second press goes back. A plan being drawn is kept.
    func pressReply() { if screen == .reply { screen = base } else { showQuestion() } }
    /// The call whose answers are on the screen.
    @ObservationIgnored private var answering: Int?
    /// The question that was already waiting when ORDERS was opened.
    @ObservationIgnored private var askedBefore: Int?
    private func showQuestion() { answering = game?.question?.messageID; screen = .reply }
    /// ORDERS opens the list, and a second press goes back.
    func pressOrders() { if screen == .orders { screen = base } else { draft = nil; screen = .orders } }

    // MARK: Orders

    func perform(_ o: Order) {
        guard let game else { return }
        switch o {
        case .search: openPlanner()
        case .pattern: openPlanner(for: game.searchers.first { $0 != .boat })
        case .suspend: screen = .confirmSuspend
        case .medic, .recall:
            // Either may ask where to go first. If so, the places to choose from come up at once.
            let before = game.question
            game.send(o); wake(); noticeEvents(); beat += 1; save()
            if let p = game.question, p != before { showQuestion() } else { screen = base }
        default: game.send(o); wake(); noticeEvents(); screen = base; beat += 1; save()
        }
    }
    /// Orders that wait for the radio, while the station talks with somebody else.
    var heldOrders: [HeldOrder] { _ = beat; return hasCase ? game?.heldOrders ?? [] : [] }
    func sendHeldNow(_ i: Int) { game?.sendNow(i); wake(); noticeEvents(); beat += 1; save() }
    func dropHeld(_ i: Int) { game?.dropHeld(i); beat += 1; save() }
    func suspend() { game?.perform(.suspend); beat += 1; if game?.isClosed == true { finish() } }
    /// The question on the screen has been said to its end, so it can be answered (Heather: "Don't allow reply until message complete").
    private(set) var canReply = false
    private var isHeardOut: Bool {
        guard let g = game, let p = g.question else { return false }
        if hasVoices { return (isReplay || onAir?.id != p.messageID) && !waiting.contains(p.messageID) && g.state.messages.count <= spoken }
        return g.clock >= g.heard(through: p.messageID)
    }
    /// `early` is for tests, which don't wait for the voice.
    func reply(_ i: Int, early: Bool = false) { canReply = early || isHeardOut; guard canReply else { return }
        let replies = game?.state.prompt?.replies ?? [], opens = replies.indices.contains(i) && replies[i].promisesPlan
        game?.reply(i); wake(); noticeEvents(); screen = base; beat += 1; save()
        if opens, draft == nil, game?.available(.search).allowed == true { openPlanner() }       // "Give them the next search area"
    }
    func openMenu() { save(); rate = .paused; screen = .home }
    /// Speaking on the radio starts a paused clock, or the answer would never come.
    private func wake() { if rate == .paused { rate = .live } }
    func openPlanner(for who: Searcher? = nil) {
        guard let game else { return }
        planFor = who ?? .boat; isChoosing = false
        advice = game.suggestion(for: planFor)
        draft = advice?.plan ?? game.datum.map { planFor == .plane ? SearchPlan(kind: .parallelTrack, center: $0, reference: game.clock, heading: game.driftHeading, spacing: reach.lane, length: reach.lane * 8, width: reach.lane * 3) : SearchPlan(kind: .victorSierra, center: $0, reference: game.clock, heading: game.driftHeading, spacing: reach.radius) }
        if draft != nil { followed = nil; isFollowing = false; screen = .plan; introduce() }
    }
    /// Everyone who could be given a plan now. With only one there is nothing to pick.
    var searchers: [Searcher] { _ = beat; return game?.searchers ?? [] }
    /// The draft as whoever it is for would run it.
    func flown(_ d: SearchPlan) -> SearchPlan { game?.flown(d, for: planFor) ?? d }
    func track(_ d: SearchPlan) -> (points: [Vec], centers: [Vec]) { game?.groundTrack(d, for: planFor) ?? ([], []) }

    /// How finely a plan can be sized in this case. Off the breakwater everything is within a few hundred yards, and an overdue
    /// boat can be anywhere on a long route. All in meters.
    struct Reach { let radius, step, lane, laneStep, leastLane, least, long, wide: Double }
    var reach: Reach {
        let nm = Unit.nm
        // From the air the lanes lie farther apart and the area is bigger.
        // A plane needs room to turn, and its radar may see farther than the area is wide.
        if planFor == .plane, let lane = game?.laneWidth(.plane) {
            return Reach(radius: 5 * nm, step: nm, lane: min(max(lane, nm), 10 * nm), laneStep: 0.25 * nm, leastLane: nm, least: 2 * nm, long: 60 * nm, wide: 30 * nm)
        }
        if planFor == .aircraft, let lane = game?.laneWidth(.aircraft) {
            let big = game?.state.kind?.isClose != true
            return Reach(radius: big ? 2 * nm : 0.5 * nm, step: big ? 0.5 * nm : 0.1 * nm, lane: lane, laneStep: 0.05 * nm, leastLane: 0.05 * nm, least: big ? 0.5 * nm : 0.1 * nm, long: big ? 60 * nm : 4 * nm, wide: big ? 30 * nm : 3 * nm)
        }
        switch game?.state.kind ?? .kayak {
        case .breakwater, .pier: return Reach(radius: 0.2 * nm, step: 0.05 * nm, lane: 0.05 * nm, laneStep: 0.01 * nm, leastLane: 0.02 * nm, least: 0.1 * nm, long: 2 * nm, wide: nm)
        case .overdue, .overboard, .hoax: return Reach(radius: 2 * nm, step: 0.5 * nm, lane: 2 * nm, laneStep: 0.25 * nm, leastLane: 0.25 * nm, least: 0.5 * nm, long: 25 * nm, wide: 15 * nm)
        default: return Reach(radius: nm, step: 0.25 * nm, lane: 0.3 * nm, laneStep: 0.05 * nm, leastLane: 0.1 * nm, least: 0.25 * nm, long: 8 * nm, wide: 6 * nm)
        }
    }
    /// Turns the plan so its first leg points this way.
    func turn(to heading: Double) { guard var p = draft else { return }; p.heading = normalizedDegrees(heading.rounded()); draft = p }
    /// Places a plan can be centered on, all known to the station.
    var snapPoints: [Vec] { game.map { g in [SeaChart.now.contains(g.kayak.position) ? g.kayak.position : nil, g.datum, g.lastSeen?.position].compactMap { $0 } + g.contacts.map(\.position) } ?? [] }
    /// Moves the plan, catching on a known place within reach. True when it catches on one it was not on before.
    @discardableResult
    func movePlan(to p: Vec, reach: Double = 0) -> Bool {
        guard var d = draft, let game else { return false }
        let near = snapPoints.filter { $0.distance(to: p) <= reach }.min { $0.distance(to: p) < $1.distance(to: p) }, old = d.center
        d.center = near ?? p; d.reference = game.clock; draft = d
        return near.map { $0 != old } ?? false
    }
    /// Gives the aircraft the water around this plan, or takes that back.
    func toggleSplit() { guard var d = draft else { return }; aircraftLeft = nil; d.around = d.around == nil ? .zero : nil; draft = d }
    /// The aircraft's part of the draft, moved this far from where the station would put it.
    func moveAircraft(to shift: Vec) { guard var d = draft, d.around != nil else { return }; d.around = shift; draft = d }
    /// Where the finger is while it drags the aircraft's part.
    var aircraftHeld: Vec?
    /// Where the finger let go of it. The ring stays there as long as the aircraft's lanes do.
    var aircraftLeft: Vec?
    /// The aircraft's lanes around the draft, worked out again only when the plan changes or ten seconds have gone by.
    var aircraftDraft: [Vec] {
        guard let game, let d = draft, d.around != nil else { return [] }
        let t = Int(game.clock / 10); if let l = aircraftLanes, l.plan == d, l.time == t { return l.lanes }
        let lanes = game.aircraftLanes(around: d); aircraftLanes = (d, t, lanes); return lanes
    }
    @ObservationIgnored private var aircraftLanes: (plan: SearchPlan, time: Int, lanes: [Vec])?
    func dropPlan() { draft = nil; screen = radioIsAway ? .log : .orders }

    /// The draft stays on the chart during a lesson about it.
    var isPlanning: Bool { draft != nil && [.plan, .lesson, .lessons].contains(screen) }

    // MARK: Lessons

    /// The lesson on the screen, and which part of it.
    private(set) var lesson: Lesson?
    private(set) var step = 0
    @ObservationIgnored private var lessonFrom = Screen.log
    @ObservationIgnored private var lessonRate = Rate.live
    @ObservationIgnored var eventFromMap = false
    var heard: Set<String> { Set(career.heard ?? []) }
    /// The career page on the screen, or the one the instructor was asked from. The world map stays up behind both.
    var careerPage: CareerPage? {
        if case .career(let p) = screen { return p }
        if [.lesson, .lessons].contains(screen), case .career(let p) = lessonFrom { return p }
        return nil
    }
    /// Pages that belong to no case, and the instructor's talks there.
    var isAtMenu: Bool { screen.isMenu || careerPage != nil }
    var lessonList: [Lesson] { careerPage != nil ? Lesson.career.filter { !heard.contains($0.id) } + Lesson.career.filter { heard.contains($0.id) } : game?.lessons(for: draft, heard: heard) ?? [] }
    /// What a lesson says about the case or the career in front of the player.
    func note(_ l: Lesson) -> String? { careerPage != nil ? l.note(service) : game?.note(l, for: draft) }
    /// Opens a page about the career, putting away the instructor if they were talking.
    func openCareer(_ p: CareerPage) { eventFromMap = [.event, .special(.novemberStorm)].contains(p); if careerPage != nil, !screen.isCareer { closeLessons() }; screen = .career(p) }
    /// The case waits while the instructor talks.
    private func pauseForLesson() { if screen != .lesson, screen != .lessons { lessonFrom = screen; lessonRate = rate; rate = .paused; hold() } }
    /// The first time a pattern is on the chart, the instructor explains it, and the markings before that. It can be skipped.
    @ObservationIgnored private var coming: [Lesson] = []
    @ObservationIgnored private var wasAway = false
    private(set) var isIntroducing = false
    private func introduce() {
        guard screen == .plan, let k = draft?.kind else { return }
        coming = [Lesson.markings(for: game?.state.kind), Lesson.id(for: k)].filter { !heard.contains($0) && !($0 != Lesson.markings && $0.hasPrefix(Lesson.markings) && heard.contains(Lesson.markings)) }.compactMap(Lesson.byID)
        guard let first = coming.first else { return }
        isIntroducing = true; wasAway = radioAway; radioAway = false; open(first)
    }
    private func markHeard(_ ids: [String]) {
        let new = ids.filter { !heard.contains($0) }
        if !new.isEmpty { career.heard = (career.heard ?? []) + new; store.save(career) }
    }
    func openLessons() { pauseForLesson(); lesson = nil; screen = .lessons; radioAway = false }
    func open(_ l: Lesson) { pauseForLesson(); lesson = l; step = 0; screen = .lesson; teach() }
    /// The lesson that fits the plan on the chart.
    func openBestLesson() { if let l = lessonList.first { open(l) } }
    func nextStep() {
        guard let l = lesson else { return }
        if step + 1 < l.steps.count { step += 1; teach(); return }
        markHeard([l.id])
        if isIntroducing {
            coming.removeFirst()
            if let n = coming.first { lesson = n; step = 0; teach() } else { closeLessons() }
            return
        }
        radio.stop(); lesson = nil; screen = .lessons
    }
    func closeLessons() {
        if isIntroducing { markHeard(coming.map(\.id)); coming = []; isIntroducing = false; radioAway = wasAway }
        radio.stop(); lesson = nil; screen = lessonFrom; rate = lessonRate; release()
    }
    private func teach() { radio.stop(); if hasVoices, let l = lesson, !l.isUnvoiced { let m = l.message(step); replaying = m.id; radio.say([m]) } }
    func repeatStep() { teach() }

    func useAdvice() { advice = game?.suggestion(for: planFor); if let a = advice { draft = a.plan } }
    func setKind(_ k: PatternKind) {
        guard var p = draft, p.kind != k else { return }
        let r = reach, lane = r.lane
        switch k {
        case .victorSierra: p.spacing = r.radius; if let game { p.heading = game.driftHeading }
        case .expandingSquare: p.spacing = lane; p.width = lane * 4
        case .parallelTrack: p.spacing = lane; p.length = lane * 10; p.width = lane * 5
        }
        p.kind = k; draft = p; introduce()
    }
    /// Turns the first leg by tens of degrees. The draft is copied out and put back: reading it while changing it stops the app.
    func turnFirstLeg(_ by: Double) {
        guard var p = draft else { return }
        p.heading = normalizedDegrees(((p.heading / 10).rounded() + by) * 10); draft = p
    }
    func sendPlan() {
        guard let p = draft, let game else { return }
        _ = game.send(p, to: planFor); wake(); draft = nil; screen = .log; beat += 1; focus = .assigned; events += 1; save()
    }

    /// Night chart after dark in the case, unless the player picks a side.
    func isNight(system: Bool) -> Bool {
        switch settings.chart {
        case .followCase: game.map { $0.state.weather.isDark($0.clock) } ?? false
        case .day: false
        case .night: true
        case .phone: system
        }
    }

    #if DEBUG
    /// Opens straight to a screen, for the automatic screenshots.
    private func showScene(_ name: String) {
        defer { read = (0, 0); if game?.isClosed == false { noticeEvents() } }
        // Pictures of the planner are not covered by the first-time talks, except the one that shows them.
        if name != "intro" { career.heard = [Lesson.markings, "markings-other"] + PatternKind.allCases.map(Lesson.id) }
        if name == "home" { return }
        if showCareerScene(name) { return }
        if name == "record" { career.records = CaseRecord.samples; screen = .record; return }
        if name.hasPrefix("stats") {        // "stats" after a case of every kind that two stations have, "stats-none" before the first
            if name == "stats" { career.records = [(CaseKind.kayak, Coast.ID.ludington), (.sinking, .ludington), (.overboard, .ludington), (.squall, .littlecreek), (.truck, .littlecreek)].enumerated().map { i, k in
                let g = Game(seed: UInt64(i + 2), edition: AppInfo.edition, isFirst: false, kind: k.0, coast: k.1); _ = AutoPlay.run(g); return CaseRecord(game: g, review: g.review()!)
            }; Coast.goHome() }
            screen = .stats; return
        }
        if name == "settings" { screen = .settings; return }
        if name == "howto" { showHowFirst { self.playCareer() }; return }
        if name == "testers" { screen = .testers; return }
        if name == "about" { screen = .about; return }
        if name == "cases" { screen = .cases; return }
        if name.hasPrefix("past") {        // "past" is a case with its details, "past-old" one from before they were saved
            let g = Game(seed: 0, edition: AppInfo.edition, isFirst: true); _ = AutoPlay.run(g); let r = CaseRecord(game: g, review: g.review()!)
            career.records = CaseRecord.samples + [r]; past = (r, name == "past" ? CaseReport(game: g, review: g.review()!) : nil); screen = .past; return
        }
        if name.hasPrefix("case-") { showCase(name.split(separator: "-").dropFirst().map(String.init)); return }
        // "ferry-turn", "ferry-swing", "ferry-back", "ferry-dock" and "ferry-out": the Wolverine in the harbor. "ferry-run" plays her whole arrival, sped up.
        if name.hasPrefix("ferry-") {
            let want = ["ferry-turn": "Turning in", "ferry-swing": "Swinging on its anchor", "ferry-back": "Backing into its dock", "ferry-out": "Going out"][name]
            for seed in 0..<40 as Range<UInt64> {
                let g = Game(seed: seed, edition: AppInfo.edition, kind: .disabled); guard (6...8).contains(g.state.weather.month) else { continue }
                var docked = false
                for _ in 0..<5000 where !g.isClosed {
                    g.advance(10); guard let f = g.ferry else { break }
                    if name == "ferry-dock", docked, f.note == "At its dock" || f.speedKnots == 0 && f.note == "Backing into its dock" && f.position.distance(to: Place.ferryDocks[0]) < 5 { break }
                    docked = f.note == "Backing into its dock"
                    if name == "ferry-run", f.isInbound, f.note == "Coming in", f.position.distance(to: Place.ferryDocks[0]) < 900 { break }
                    if let want, f.note == want, f.position.distance(to: Place.ferryDocks[0]) < 900 { g.advance(want == "Turning in" ? 50 : want == "Swinging on its anchor" ? 130 : want == "Going out" ? 170 : 140); break }
                }
                guard !g.isClosed else { continue }
                start(g); screen = .log; rate = name == "ferry-run" ? .fast : .paused; return
            }
            return
        }
        if name.hasPrefix("bay-") { showCase(name.split(separator: "-").dropFirst().map(String.init), at: .littlecreek); return }        // Little Creek
        if name == "garbled" {
            start(Game(seed: 4, edition: .radio)); rate = .paused; screen = .reply; return
        }
        if name == "phone" || name == "call" {
            let g = Game(seed: 2, edition: .phone); start(g)
            g.reply(0); g.perform(.launch); g.perform(.county); g.perform(.broadcast)
            for _ in 0..<600 where !g.isClosed && !(name == "call" ? g.state.messages.last?.speaker == .caller && g.state.prompt != nil : g.phoneAreas.count >= 1 && g.state.prompt == nil) {
                g.advance(10); if name == "call", g.state.messages.last?.speaker == .caller, g.state.prompt != nil { break }
                if g.state.prompt != nil, name == "call" || g.phoneAreas.isEmpty { g.reply(0) } else if g.state.prompt != nil { break }
            }
            rate = .paused; if name == "call" { screen = .reply }
            return
        }
        if name == "bearings" || name == "ashore" {
            let g = Game(seed: name == "ashore" ? 52 : 14, edition: .radio); start(g)
            g.reply(0); g.perform(.launch); g.perform(.county); g.perform(.broadcast)
            for _ in 0..<240 where !g.isClosed && !(name == "bearings" && g.bearings.count >= 4) { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
            rate = .paused; if g.isClosed { finish() }
            return
        }
        let rough = name.hasPrefix("rough"); waterTime = 7
        let g = Game(seed: rough ? 42 : 0, edition: AppInfo.edition, isFirst: !rough); start(g)
        if name == "open" { rate = .paused; return }
        if name == "shipkayak" { rate = .paused; show(.kayak); return }
        g.reply(0); g.perform(.launch); g.perform(.county); g.perform(.broadcast)
        if name == "launch" { while (g.launchCountdown ?? 0) > 582 { g.advance(1) }; rate = .paused; return }
        if name == "clocks" { g.perform(.patrol); g.perform(.harborOne); for _ in 0..<12 where g.helperCountdowns.count < 2 { g.advance(10) }; rate = .paused; return }
        if name == "outbound" {
            for _ in 0..<60 where !g.state.boat.isOut { g.advance(30); if g.state.prompt != nil { g.reply(0) } }
            g.advance(240); rate = .paused; return
        }
        while g.state.boat.phase != .standingBy { g.advance(60); if g.state.prompt != nil { g.reply(0) } }
        if name == "homebound" { g.advance(480); g.perform(.recall); g.advance(60); rate = .paused; return }
        if name == "patrol" || name == "askpatrol" || name == "shippatrol" {
            g.perform(.patrol); for _ in 0..<6 where g.state.messages.last?.line != "patrolYes" { g.advance(10) }
            if name == "askpatrol" { rate = .paused; screen = .reply; return }
            g.perform(.harborOne)
            if let q = g.state.prompt, g.state.messages[q.messageID].line == "patrolYes" { g.reply(1) }
            if let p = g.suggestion() { g.order(p.plan) }
            for _ in 0..<400 where !g.isClosed && g.helpers.filter({ $0.phase == .searching }).count < 2 { g.advance(10); if g.state.prompt != nil { g.reply(0) } }
            for _ in 0..<60 where !g.isClosed { g.advance(10) }
            g.perform(.patrol); g.advance(10); rate = .paused; if name == "shippatrol" { show(.sheriff) }; return
        }
        rate = .paused; draft = nil
        // County has called back about the car.
        if name == "deputy" { for _ in 0..<400 where !g.isClosed && !g.landVehicles.contains(where: { $0.kind == .officers && $0.road.isEmpty }) { g.advance(10); if g.state.prompt != nil { g.reply(0) } }; return }
        if name == "orders" { screen = .orders; return }
        if name == "ship" { g.advance(300); show(.ours); return }
        if name == "plan" || name == "intro" { openPlanner(); return }
        if name == "lessons" { openPlanner(); openLessons(); return }
        if name == "lesson" { openPlanner(); open(Lesson.byID("pattern")!); return }
        if name == "lanes" { openPlanner(); setKind(.parallelTrack); return }
        if name == "planbar" { openPlanner(); setKind(.parallelTrack); toggleRadio(); return }
        var sent = g.suggestion()!.plan
        if name == "pass2" || name == "next" { sent.center += Vec(-5000, 0) }     // empty water, so the search runs its course
        if name == "transit" { sent.center += Vec(-2500, 0) }
        g.order(sent)
        if name == "transit" { g.advance(260); rate = .paused; return }
        while g.state.boat.phase != .searching { g.advance(30) }
        if rough {
            for _ in 0..<900 where !g.isClosed && !(g.state.weather.seasFeet(g.clock) > 4.8 && g.state.boat.phase == .searching) {
                g.advance(60); if g.state.prompt != nil { g.reply(0) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) }
            }
            settings.chart = name == "roughnight" ? .night : .day; return
        }
        if name == "pass2" || name == "next" {
            let line = name == "pass2" ? "secondPass" : "askNext"
            for _ in 0..<900 where !g.isClosed && !g.state.messages.contains(where: { $0.line == line }) { g.advance(10); if g.state.prompt != nil, g.state.messages.last?.line != line { g.reply(0) } }
            rate = .paused; screen = name == "next" ? .reply : .log; return
        }
        if name == "search" || name == "night" {
            for _ in 0..<22 where !g.isClosed { g.advance(60) }
            if name == "night" { settings.chart = .night }
            return
        }
        // A sighting being checked, somebody aboard, and the run in to the ambulance.
        if ["sighting", "aboard", "handover", "shipcall", "drive"].contains(name) {
            func done() -> Bool { name == "sighting" ? g.contacts.last.map { $0.what == nil } ?? false : g.state.handover != nil }
            for _ in 0..<5000 where !g.isClosed && !done() { g.advance(10); if g.state.prompt != nil, !done() { g.reply(0) }
                if g.state.boat.phase == .standingBy, g.state.plan == nil, let s = g.suggestion() { g.order(s.plan) } }
            if name == "aboard" { screen = .reply } else if name == "shipcall" { show(.ours) } else if name == "drive" { g.reply(0); for _ in 0..<600 where !g.isClosed && (g.ambulance.map { $0.due - g.clock > 150 } ?? true) { g.advance(10) } } else if name == "handover" { g.reply(0); for _ in 0..<600 where !g.isClosed && g.ambulance?.isThere != true { g.advance(10) } }
            rate = .paused; return
        }
        while !g.isClosed { g.advance(60); if g.state.prompt != nil { g.reply(0) }
            if g.state.boat.phase == .standingBy, g.state.plan == nil { if let s = g.suggestion() { g.order(s.plan) } else { g.perform(.recall) } }
            if g.clock > g.state.opened + 9 * 3600 { g.perform(.suspend) } }
        finish(); if name == "review" { screen = .review }
    }
    /// "case-ice" opens that kind of case. A third word goes further into it: "case-ice-orders", "-reply", "-out" once help is on the
    /// chart, "-with" once a crew is alongside, "-plan", "-end" and "-review".
    private func showCase(_ words: [String], at coast: Coast.ID = .ludington) {
        guard let kind = CaseKind(rawValue: words.first ?? "") else { return }
        let stage = words.count > 1 ? words[1] : "open", g = Game(seed: stage == "sighting" || stage == "lead" && kind == .sinking ? 2 : stage == "lead" && kind == .overboard ? 7 : stage == "next" ? 8 : kind == .disabled ? 3 : [.breakwater, .fire].contains(kind) ? 2 : kind == .hoax ? 4 : kind == .overdue ? 2 : 1, edition: AppInfo.edition, kind: kind, coast: coast)
        waterTime = 7; start(g); rate = .paused
        if stage == "open" { return }
        if stage == "reply" { screen = .reply; return }
        if stage == "orders" { screen = .orders; return }
        if stage == "weather" { screen = .weather; return }
        if stage.hasPrefix("plane") {     // the search plane: "-plane" while it searches, "-planecard" with its card, "-planeecho" on its way to an echo, "-planeover" over them, "-planeplan" planning for it
            func isThere(_ g: Game) -> Bool {
                guard let p = g.shownAssets.first(where: { $0.kind == .searchPlane }) else { return false }
                return stage == "planeover" ? g.note(p).hasPrefix("Over them") : stage == "planeecho" ? g.note(p) == "Checking a radar contact" : p.phase == .searching && g.canSearch(.plane)
            }
            for seed in 1..<40 as Range<UInt64> {
                let g = Game(seed: seed, edition: AppInfo.edition, kind: kind, coast: coast)
                for _ in 0..<2400 where !g.isClosed && !isThere(g) {
                    if g.state.prompt != nil { g.reply(0) }
                    for o in [Order.harborOffice, .searchPlane] where g.orders.contains(o) && g.available(o).allowed { g.perform(o) }
                    g.advance(10)
                }
                guard isThere(g) else { continue }
                start(g); rate = .paused; screen = .log
                if stage == "planecard" { show(.searchPlane) }; if stage == "planeplan" { openPlanner(for: .plane) }
                return
            }
            return
        }
        if stage.hasPrefix("near") {     // a boat from another station: "-nearask" when Sector offers it, "-nearready" in its harbor, "-near" while it searches, "-nearcard" with its card
            func isThere(_ g: Game) -> Bool {
                switch stage {
                case "nearask": g.state.prompt?.replies.contains { $0.label == "Search an area of their own" } == true
                case "nearready": g.neighbors.first?.phase == .preparing && g.state.prompt == nil && g.clock > g.state.opened + 420
                default: g.neighbors.contains { $0.phase == .searching } && g.state.boat.phase == .searching
                }
            }
            for seed in 1..<40 as Range<UInt64> {
                let g = Game(seed: seed, edition: AppInfo.edition, kind: kind, coast: coast)
                for _ in 0..<1800 where !g.isClosed && !isThere(g) {
                    if g.state.prompt != nil { g.reply(0) }
                    for o in [Order.nearby, .harborOffice, .launch] where (o != .nearby || g.neighbors.isEmpty) && g.orders.contains(o) && g.available(o).allowed { g.perform(o) }
                    if g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, let s = g.suggestion() { g.order(s.plan) }
                    g.advance(10)
                }
                guard isThere(g) else { continue }
                start(g); rate = .paused; screen = stage == "nearask" ? .reply : .log
                if stage == "nearcard", let a = g.shownAssets.first(where: { [.lifeboat47, .response45].contains($0.kind) }) { show(Ship(a.kind)) }
                return
            }
            return
        }
        if stage == "storm" { while !g.isClosed, g.clock < g.state.opened + 8 * 3600, !g.skyView.hasRain(at: g.clock, within: 70_000) { if g.state.prompt != nil { g.reply(0) }; g.advance(10) }; screen = .log; return }
        if stage == "dock" {      // the tow boat getting ready, wherever that is
            for _ in 0..<200 where !g.shownAssets.contains(where: { $0.kind == .towboat }) { if g.state.prompt != nil { g.reply(0) } else if g.available(.towboat).allowed { g.perform(.towboat) }; g.advance(10) }
            return
        }
        func play(until done: () -> Bool) {
            for _ in 0..<6000 where !g.isClosed && !done() {
                if let q = g.state.prompt { g.reply(stage == "lead" ? q.replies.firstIndex { $0.label.contains("for 29500") } ?? 0 : 0) }
                for o in [Order.launch, .helicopter, .towboat, .assist, .deputies, .airboat, .iceTeam, .harborOffice, .phoneCompany, .surgeon, .broadcast, .fireBoat, .retrace, .lookout, .county, .divers, .beachRescue, .beacon, .cutter, .tugs, .tide] where g.state.prompt == nil && g.orders.contains(o) && g.available(o).allowed {
                    if o != .helicopter || kind != .disabled && (kind != .overdue || g.clock > g.state.opened + 1500) { g.perform(o) }
                }
                if !["plan", "split"].contains(stage), g.state.boat.phase == .standingBy, g.state.plan == nil, g.available(.search).allowed, g.courseAhead.isEmpty, let s = g.suggestion() { g.order(s.plan) }
                g.advance(10); swing(g, 10)
            }
        }
        switch stage {
        case "out": play { !g.shownAssets.isEmpty && g.clock > g.state.opened + 1500 || kind == .squall && g.clock > g.state.opened + 600 }; screen = .log
        case "with": play { g.state.boat.phase == .assisting || g.state.handover != nil || g.contacts.contains { $0.isPaddler } }; screen = g.state.prompt == nil ? .log : .reply
        case "tow": play { g.tow != nil }; for _ in 0..<30 where !g.isClosed { g.advance(10) }; facing = [:]; swing(g, 10); screen = .log
        case "air":     // the aircraft at work, on its card
            play { g.shownAssets.contains { $0.kind == .helicopter && $0.phase == .searching || $0.kind == .helicopter && $0.phase == .working } }; facing = [:]; swing(g, 10); screen = .log; show(.helicopter)
        case "over":     // the aircraft over whoever it found
            play { g.heatSubject != nil }; facing = [:]; swing(g, 10); screen = .log; show(.helicopter)
        case "lit":     // our boat in the aircraft's searchlight, stopped where the sweep points at her. Best at zoom 3.2
            func off() -> Double? {
                guard let a = g.shownAssets.last(where: { $0.kind == .helicopter && $0.phase == .searching }), g.look(of: a)?.light == true else { return nil }
                let p = g.shownBoat.position, turn: Double = (a.position.bearing(to: p) - a.heading + 540).truncatingRemainder(dividingBy: 360) - 180
                return (500...1000).contains(a.position.distance(to: p)) && abs(turn) < 36 ? turn : nil
            }
            play { g.shownAssets.contains { $0.kind == .helicopter && $0.phase == .searching } }
            for _ in 0..<6000 where !g.isClosed && off() == nil { if g.state.prompt != nil { g.reply(0) }; g.advance(2); swing(g, 2) }
            if let o = off() { waterTime = 7 + 7 / (2 * .pi) * asin(o / 40) }
            facing = [:]; swing(g, 10); screen = .log; show(.ours)
        case "pumpask", "pumpdown", "pumpworks", "pumpbeside":     // the aircraft's pump: the question, on its way down, running, and offered to the crew alongside
            let p = Game(seed: 23, edition: AppInfo.edition, kind: .sinking); start(p); rate = .paused
            func said(_ l: String) -> Bool { p.state.messages.contains { $0.line == l } }
            for _ in 0..<3000 where !p.isClosed {
                if stage == "pumpask" && said("heloAskPump") || stage == "pumpworks" && said("heloPumpWorks") || stage == "pumpbeside" && said("skAlongside") { break }
                if stage == "pumpdown", said("airPumpSwimmer") { for _ in 0..<12 { p.advance(10); swing(p, 10) }; break }
                if let q = p.state.prompt { p.reply(q.replies.firstIndex { $0.label == "Lower the pump" } ?? p.soundReply) }
                p.perform(.helicopter); if p.clock > p.state.opened + (stage == "pumpbeside" ? 0 : 1200), p.state.boat.phase == .moored { p.perform(.launch) }
                p.advance(10); swing(p, 10)
            }
            facing = [:]; swing(p, 10); if stage == "pumpdown" { screen = .log; show(.helicopter) } else { screen = .reply }; return
        case "fuelask", "refueling", "fuelnone":     // the aircraft low on fuel: the question, on the ground at the airport, and nobody there to pump it
            for seed in 1...40 as ClosedRange<UInt64> {
                let p = Game(seed: seed, edition: AppInfo.edition, kind: .kayak), want = ["fuelask": "fuelAsk", "refueling": "fuelDown", "fuelnone": "fuelNone"][stage]!
                func said(_ l: String) -> Bool { p.state.messages.contains { $0.line == l } }
                for _ in 0..<1200 where !p.isClosed && !said(want) { if p.state.prompt != nil, !said("fuelAsk") || stage == "refueling" { p.reply(p.soundReply) }; p.perform(.helicopter); p.advance(20) }
                guard said(want), !p.isClosed else { continue }
                start(p); rate = .paused; facing = [:]; swing(p, 10); if stage == "fuelask" { screen = .reply } else { screen = .log; show(.helicopter) }; return
            }
        case "medask", "medcoming":     // someone in a bad way aboard the aircraft: the choice of a medical helicopter, and it on its way
            for seed in [8, 17, 18, 21, 25] as [UInt64] {
                let p = Game(seed: seed, edition: AppInfo.edition, kind: .kayak); func both() -> Int? { p.state.prompt?.replies.firstIndex { $0.label.contains("medical helicopter") } }
                func isThere() -> Bool { stage == "medask" ? both() != nil : p.landVehicles.contains { $0.kind == .medevac && $0.position.distance(to: Airfield.mason.position) < 12 * 1852 } }
                for _ in 0..<2500 where !p.isClosed && !isThere() {
                    if let q = p.state.prompt { p.reply(both() ?? q.replies.firstIndex { $0.label.contains("irport, ") } ?? p.soundReply) }
                    p.perform(.helicopter); p.advance(20)
                }
                guard isThere(), !p.isClosed else { continue }
                start(p); rate = .paused; facing = [:]; swing(p, 10); screen = stage == "medask" ? .reply : .log; return
            }
        case "sighting":     // another vessel's report, marked where she said, with her beside it
            play { g.contacts.contains { $0.isHearsay } }; screen = .log
        case "launch":     // the aircraft getting ready, with its countdown and orders
            play { g.assetCountdowns.contains { $0.kind == .helicopter } }; screen = .orders
        case "turn", "channel", "wharf":     // the Dorothy Kane sent in: coming round, in the channel, and tied up
            var sent: Double?
            for _ in 0..<4000 where !g.isClosed {
                if let p = g.state.prompt { let i = p.replies.firstIndex { $0.label == "Head for Ludington" }; if i != nil { sent = g.clock }; g.reply(i ?? 0) }
                if sent == nil, g.available(.meet).allowed { g.perform(.meet) }
                g.advance(10); swing(g, 10)
                if let at = sent, let t = g.tugOnChart, stage == "turn" ? g.clock > at + 150 : stage == "channel" ? t.speedKnots > 3.5 && t.speedKnots < 7.5 && g.clock > at + 600 : t.speedKnots == 0 { break }
            }
            facing = [:]; swing(g, 10); screen = .log
        case "plan": play { g.available(.search).allowed && g.state.prompt == nil }; if !g.isClosed { openPlanner() }
        case "pattern":   // a search for Rescue 6059, and with "-boat" for the boat from Manistee or Muskegon. "-who" opens the list, "-bar" puts the radio away
            let boats = words.contains("boat")
            play { if boats || words.contains("who"), g.orders.contains(.nearby), g.available(.nearby).allowed, g.neighbors.isEmpty { g.perform(.nearby) }; return g.state.prompt == nil && g.searchers.contains { boats ? ![.boat, .aircraft].contains($0) : $0 == .aircraft } && (!words.contains("who") || g.searchers.count > 2) }
            if let u = g.searchers.first(where: { boats ? ![.boat, .aircraft].contains($0) : $0 == .aircraft }) { openPlanner(for: u); if words.last == "bar" { toggleRadio() }; isChoosing = words.contains("who") }
        case "area":      // Marine Patrol says how it goes, and can be sent somewhere else
            play { for o in [Order.patrol] where g.state.patrol.map({ $0.phase == .searching }) ?? true && g.orders.contains(o) && g.available(o).allowed && g.state.prompt == nil { g.perform(o) }; return g.state.prompt?.replies.first?.label == "Carry on where they are" }; screen = .reply
        case "split":     // the water divided between 29500 and the aircraft, as the station suggests it. With "-bar" the radio is away
            play { g.canSplit && g.available(.search).allowed && g.state.prompt == nil }; if !g.isClosed { openPlanner(); if draft?.around == nil { toggleSplit() }; if words.last == "bar" { toggleRadio() } }
        case "lead": play { g.lead != nil }; facing = [:]; swing(g, 10); screen = .log      // the aircraft guiding 29500 in
        case "next": play { g.state.prompt?.replies.contains { $0.promisesPlan } == true }; screen = .reply      // 29500 finished first
        default: play { false }
        }
        rate = .paused
        if g.isClosed { finish(); if stage == "review" { screen = .review } }
    }
    #endif
}

enum AppInfo {
    static let edition = Edition.phone
    /// The recordings live in a private repository and are added when a TestFlight build is made.
    static let hasVoices = RadioVoice.hasRecordings
    /// The App Store name (Heather, December 30, 2026). Under the icon it stays "Victor Sierra", so it isn't cut off.
    static let storeName = "Victor Sierra: Adrift"
    /// THE ONE PLACE FOR THE GAME'S LINK, sent along with a shared picture. Leave it nil until the App Store page exists.
    static let gameLink: URL? = nil
    /// Apple asks for the policy inside the app too.
    static let privacy = URL(string: "https://github.com/thermitehash/victorsierra/blob/main/docs/PRIVACY.md")!
    /// A copy from TestFlight or Xcode, where a tester may pick the kind of case. Never true in the App Store version.
    static let isForTesting: Bool = {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }()
    static var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "0") (\(i?["CFBundleVersion"] as? String ?? "0"))"
    }
}
