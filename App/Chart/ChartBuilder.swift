import CoreGraphics
import Foundation
import OSLog
import StationCore

/// Keeps the drawn squares of the charts in play on the phone. The chart of the player's station is drawn once, when the station is chosen, and kept until
/// the station changes. A weekly event or a trial case at another place gets a chart of its own when it is loaded, beside the station's and never in its
/// place. What the window needs is drawn first, at once. The rest follows quietly, nearest the harbor first, and goes on where it stopped if the app is closed.
actor ChartBuilder {
    static let shared = ChartBuilder(root: URL.applicationSupportDirectory.appending(path: "Charts"))
    /// How long the last whole chart took, for testers.
    struct Report: Sendable, Equatable { let coast: Coast.ID, squares: Int, seconds: Double }

    private let shelf: ChartShelf, log = Logger(subsystem: "com.thermitehash.victorsierra", category: "chart")
    private var station: Coast.ID?, event: Coast.ID?
    private var folders: [Coast.ID: URL] = [:]
    private var inks: [Coast.ID: Task<ChartInk?, Never>] = [:]
    /// The squares being drawn just now. The picture is there first. Whether it could be kept is known a little later.
    private var making: [Tile: Making] = [:]
    private var filling: Task<Void, Never>?
    private(set) var reports: [Report] = []
    private var lastTurn = 0
    /// Goes up whenever the folders change. A square begun before that may have lost its folder, so the new round doesn't count on it.
    private var round = 0
    /// How many squares the window is waiting for. The quiet drawing holds back until there are none.
    private var rushing = 0
    /// Drawing and packing keep a core busy for long stretches, so they have threads of their own. On Swift's shared ones the window's squares, the coast's too, had to wait in line behind them.
    private static let quiet = DispatchQueue(label: "chart.quiet", qos: .default, attributes: .concurrent), quick = DispatchQueue(label: "chart.quick", qos: .userInitiated, attributes: .concurrent)
    private static func run<T: Sendable>(on q: DispatchQueue, _ work: @escaping @Sendable () -> T) async -> T { await withCheckedContinuation { c in q.async { c.resume(returning: autoreleasepool(invoking: work)) } } }
    private struct Making { let round: Int, drawn: Task<Picture?, Never>, kept: Task<Bool, Never> }
    /// `CGImage` never changes once it is made.
    struct Picture: @unchecked Sendable { let image: CGImage }

    init(root: URL) { shelf = ChartShelf(root: root) }

    // MARK: Which charts

    /// Says which charts are wanted: the station's, and that of the case being played. Safe to call again and again; only a change does anything.
    /// Calls can overtake each other on their way here. An older turn that comes in after a newer one is ignored.
    func want(station new: Coast.ID, playing: Coast.ID? = nil, turn: Int = .max) {
        guard turn >= lastTurn else { return }; lastTurn = turn == .max ? lastTurn : turn
        let away = playing == new ? nil : playing, isSame = station == new && (away == nil || event == away)
        // The event's chart stays after the event, because its page may well be opened again. Another place takes its room.
        if isSame, filling != nil || folders[new] != nil { return }
        station = new; if let away { event = away }; if event == new { event = nil }
        folders = [:]; round += 1
        for (c, use) in [(station, ChartShelf.Use.station), (event, .event)] { if let c, let s = Ground.sheets[c] { folders[c] = try? shelf.open(Ground.name(c), version: "\(s.version)-\(ChartInk.version)", use: use) } }
        fill([away, new].compactMap { $0 })
    }
    /// Draws all that is missing, one chart after the other. The one being played comes first.
    private func fill(_ coasts: [Coast.ID]) {
        let old = filling; old?.cancel()
        filling = Task(priority: .medium) {
            for c in coasts where !Task.isCancelled { await fill(c) }
            if !Task.isCancelled { inks = [:] }        // the curves aren't needed until a square is missing again
        }
    }
    private func fill(_ c: Coast.ID) async {
        guard let sheet = Ground.sheets[c], let folder = folders[c] else { return }
        let h = Coast.byID(c), at = Vec((h.entrance.x - h.chart.corner.x) * Viewport.base, (h.chart.corner.y - h.entrance.y) * Viewport.base)
        let todo = ChartShelf.missing(sheet.order(fromX: at.x, y: at.y), in: folder), start = ContinuousClock.now
        guard !todo.isEmpty else { return }
        // Three at a time leaves a core or more for the game. Saving battery, it draws one.
        let hands = ProcessInfo.processInfo.isLowPowerModeEnabled ? 1 : 3
        let done = await withTaskGroup(of: Bool.self) { g in
            var next = 0, isFine = true
            func more() { if next < todo.count, isFine, !Task.isCancelled { let t = Tile(coast: c, square: todo[next]); next += 1; g.addTask(priority: .medium) { await self.waitForWindow(); return await self.make(t, Self.quiet).kept.value } } }
            for _ in 0..<hands { more() }
            // When a square can't be kept, the phone is full. The window still gets its squares, and the rest waits for the next start.
            for await kept in g { if !kept { isFine = false }; more() }
            return isFine && next == todo.count
        }
        guard done, !Task.isCancelled else { return }
        let r = Report(coast: c, squares: todo.count, seconds: (ContinuousClock.now - start) / .seconds(1)); reports.append(r)
        log.notice("CHART \(c.rawValue, privacy: .public): \(r.squares) squares in \(r.seconds, format: .fixed(precision: 1)) s")
    }
    /// Waits while the window needs a square, or the phone is hot.
    private func waitForWindow() async {
        while rushing > 0, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(30)) }
        while ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue, !Task.isCancelled { try? await Task.sleep(for: .seconds(5)) }
    }
    /// For tests: stops as if the app were closed.
    func stop() async { filling?.cancel(); await filling?.value }
    /// For tests: until every chart asked for is whole.
    func finish() async { while let f = filling { await f.value; if f == filling { return } } }

    /// Throws the charts away and draws them again, for testers who want to see how long it takes.
    func redraw() async {
        filling?.cancel(); await filling?.value; filling = nil; for f in folders.values { try? FileManager.default.removeItem(at: f) }
        let (s, e) = (station, event); folders = [:]; if let s { want(station: s, playing: e) }; await finish()
    }

    // MARK: Squares

    /// One square for the window: from its file if it is there, and otherwise drawn now.
    func picture(_ t: Tile) async -> Picture? {
        rushing += 1; defer { rushing -= 1 }
        if let f = folders[t.coast] {
            let u = ChartShelf.file(t.square, in: f)
            if FileManager.default.fileExists(atPath: u.path) {
                if let i = await Self.run(on: Self.quick, { ChartShelf.isWhole(u) ? ChartInk.picture(u).map(Picture.init) : nil }), i.image.width == ChartSquare.pixels { return i }
                try? FileManager.default.removeItem(at: u)        // it can't be read or was cut off, so it is drawn again
            }
        }
        return await make(t, Self.quick).drawn.value        // the window doesn't wait for the file
    }
    /// One of the app's own picture squares.
    func picture(at u: URL) async -> Picture? {
        rushing += 1; defer { rushing -= 1 }; return await Self.run(on: Self.quick) { ChartInk.picture(u).map(Picture.init) }
    }
    /// Draws a square and keeps it, once, however many ask for it.
    private func make(_ t: Tile, _ queue: DispatchQueue) -> Making {
        if let m = making[t], m.round == round { return m }
        let ink = ink(t.coast), round = round, folder = folders[t.coast]
        let drawn = Task.detached { () -> Picture? in guard let ink = await ink.value else { return nil }; return await Self.run(on: queue) { ink.draw(t.square).map(Picture.init) } }
        let kept = Task.detached { () -> Bool in
            let i = await drawn.value; var isKept = false
            if let i, let folder { isKept = await Self.run(on: Self.quiet) { ChartInk.packed(i.image).map { (try? ChartShelf.save($0, as: t.square, in: folder)) != nil } ?? false } }
            await self.done(t, round); return isKept
        }
        let m = Making(round: round, drawn: drawn, kept: kept); making[t] = m; return m
    }
    private func done(_ t: Tile, _ r: Int) { if making[t]?.round == r { making[t] = nil } }
    private func ink(_ c: Coast.ID) -> Task<ChartInk?, Never> {
        if let i = inks[c] { return i }
        let i = Task.detached { () -> ChartInk? in
            let p = Ground.prefix(c); guard let s = Ground.sheets[c], let sea = Bundle.main.url(forResource: p + "sea", withExtension: "bin") else { return nil }
            let hills = Bundle.main.url(forResource: p + "hills", withExtension: "heic")        // none where no square of hills is drawn, as at Auckland
            return await Self.run(on: Self.quick) { ChartInk(s, sea: sea, hills: hills) }
        }
        inks[c] = i; return i
    }
}
