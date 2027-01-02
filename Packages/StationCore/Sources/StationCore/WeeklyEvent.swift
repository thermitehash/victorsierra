import Foundation

/// One shared case a week at one place, the same for every player. All of it is in the app, so it works offline.
///
/// Heather, January 1, 2027: "Why does Marquette have so many weekly events? They should move around the globe each week." So the places take turns, and each
/// has a kind of case of its own. None of them is a posting. The weather is a real day there. The people and the cases are invented.
public struct WeeklyEvent: Equatable, Sendable {
    /// Weeks since Monday, January 5, 1970.
    public let week: Int
    public let kind: CaseKind
    let record: Day
    let stop: Stop

    /// One place in the round.
    struct Stop: Equatable, Sendable { let coast: Coast.ID, kind: CaseKind, name: String, place: String }
    /// In the order they come. A place may be added at any time, but that changes which week each one has.
    static let stops = [
        Stop(coast: .marquette, kind: .kayak, name: "Marquette", place: "Lake Superior, Michigan"),
        Stop(coast: .sanjuan, kind: .breakwater, name: "San Juan", place: "Puerto Rico"),
        Stop(coast: .falmouth, kind: .sinking, name: "Falmouth", place: "Cornwall, England"),
        Stop(coast: .auckland, kind: .disabled, name: "Auckland", place: "New Zealand"),
    ]
    /// Every place there are events at, for the world map.
    public static var coasts: [Coast.ID] { stops.map(\.coast) }

    /// One recorded day and the night after it, by the hour from midnight, in tenths of a metre a second.
    struct Day: Codable, Equatable, Sendable { let year: Int, month: Int, day: Int, speed: [Int], angle: [Int], sight: Int }
    /// The days of each place but Marquette's kayak weeks. SOURCE: at Marquette, NOAA's Integrated Surface Database (`tools/events/make_days.py`, kinds that no week
    /// uses now). Elsewhere ERA5, modified Copernicus Climate Change Service information (`tools/events/make_world_days.py`).
    static let days: [Coast.ID: [String: [Day]]] = Dictionary(uniqueKeysWithValues: Set(stops.map(\.coast)).map { c in
        guard let u = Bundle.module.url(forResource: "\(c.rawValue)-days", withExtension: "json"), let d = try? Data(contentsOf: u), let w = try? JSONDecoder().decode([String: [Day]].self, from: d) else { return (c, [:]) }
        return (c, w)
    })

    struct Week: Codable, Equatable, Sendable {
        let year: Int, month: Int, day: Int, speed: [Int], angle: [Int], sight: [Int]
        func on(_ pick: Int) -> Day {
            // Weeks are all inside May to October, so only those month lengths matter.
            let n = day + pick, long = month == 6 || month == 9 ? 30 : 31, hours = pick * 24 ... pick * 24 + 48
            return Day(year: year, month: n > long ? month + 1 : month, day: n > long ? n - long : n, speed: Array(speed[hours]), angle: Array(angle[hours]), sight: sight[pick])
        }
    }
    /// SOURCE: NOAA Integrated Surface Database. `tools/events/make_events.py` picks the weeks.
    static let weeks: [Week] = {
        guard let u = Bundle.module.url(forResource: "marquette-weeks", withExtension: "json"), let d = try? Data(contentsOf: u), let w = try? JSONDecoder().decode([Week].self, from: d) else { return [] }
        return w
    }()

    /// Every week changes on Monday at 08:00 UTC, 3 AM in Michigan in winter and 4 AM in summer. The leaderboard starts over on the same hour.
    static let firstDay = Date(timeIntervalSince1970: 4 * 86400 + 8 * 3600)
    /// Days since that first Monday.
    public static func day(_ now: Date) -> Int { Int((now.timeIntervalSince(firstDay) / 86400).rounded(.down)) }
    public static func week(day: Int) -> Int { Int((Double(day) / 7).rounded(.down)) }
    public static func on(week w: Int) -> WeeklyEvent {
        func turn(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
        return on(stops[turn(w, stops.count)], week: w, round: Int((Double(w) / Double(stops.count)).rounded(.down)))
    }
    /// A place's case, where `round` counts the times it has had its turn.
    static func on(_ s: Stop, week w: Int, round n: Int) -> WeeklyEvent {
        func turn(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
        if let all = days[s.coast]?[s.kind.rawValue], !all.isEmpty { return WeeklyEvent(week: w, kind: s.kind, record: all[turn(n, all.count)], stop: s) }
        // The day of the recorded week moves on by one each time, so a recorded week that comes around again brings other weather.
        return WeeklyEvent(week: w, kind: .kayak, record: weeks[turn(n, weeks.count)].on(turn(n, 7)), stop: s)
    }
    /// A place's turn number `n` with any kind of case that has days there, for tests and practice runs. Nil when there are none.
    public static func sample(_ c: Coast.ID, _ k: CaseKind, _ n: Int) -> WeeklyEvent? {
        guard let s = stops.first(where: { $0.coast == c }), c == .marquette && k == .kayak || days[c]?[k.rawValue]?.isEmpty == false else { return nil }
        return on(Stop(coast: c, kind: k, name: s.name, place: s.place), week: 2974 + n * stops.count, round: n)
    }
    public var closes: Date { Self.firstDay.addingTimeInterval(Double(week + 1) * 7 * 86400) }

    /// Heather: "Weekly events should typically not be at bases you can play."
    public var coast: Coast.ID { stop.coast }
    public var name: String { stop.name }
    public var place: String { stop.place }
    public var latitude: Double { Coast.byID(coast).latitude }
    public var longitude: Double { Coast.byID(coast).longitude }
    /// "July 2021", when the weather was recorded.
    public var recorded: String { "\(Self.months[record.month - 1]) \(record.year)" }
    static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    /// The weather that was recorded, from midnight on the day.
    var weather: Weather {
        let date = record
        // GUESS: no water temperature was recorded there, so it is the usual one for the middle or the edge of that month.
        let climate = Coast.byID(coast).climate, here = climate[date.month - 1].mean, beside = climate[(date.day < 16 ? date.month + 10 : date.month) % 12].mean
        let water = here + (beside - here) * abs(Double(date.day) - 15.5) / 31
        return Weather(month: date.month, day: date.day, speedKnots: record.speed.map { Double($0) / 10 / Unit.knot }, fromDegrees: record.angle.map(Double.init),
                       waterC: (water * 10).rounded() / 10, visibilityNM: Double(record.sight))
    }
    /// The week's case. The same week always gives the same one. Changing how cases are made changes this, so scores from
    /// different versions of the app would no longer compare: start a new leaderboard when that happens.
    public func game() -> Game {
        var r = SeededRandom(seed: 0x5653_0000 &+ UInt64(bitPattern: Int64(week)))
        return Game(seed: r.next() >> 32, edition: .phone, kind: kind, weather: weather, coast: coast)
    }
}

/// A player's plays of the weekly cases. Heather: "All event leaderboards should be weekly for weekly events. One play."
public struct EventLog: Codable, Equatable, Sendable {
    public struct Try: Codable, Equatable, Sendable {
        public let week: Int
        public internal(set) var score: Int?
        /// Finished before the week closed, so it can go to the leaderboard.
        public internal(set) var isInTime = false
        /// The leaderboard has it.
        public internal(set) var isSent = false
    }
    public internal(set) var tries: [Try] = []
    public init() {}
    public subscript(week: Int) -> Try? { tries.first { $0.week == week } }

    public enum Status: Equatable, Sendable { case ready, playing, done(Int), replay, ahead }
    public func status(of week: Int, now: Int) -> Status {
        if week != now { return week > now ? .ahead : .replay }
        guard let t = self[week] else { return .ready }
        return t.score.map(Status.done) ?? .playing
    }
    /// Uses up the week's play. False when there isn't one to use.
    public mutating func start(_ week: Int, now: Int) -> Bool {
        guard status(of: week, now: now) == .ready else { return false }
        tries.append(Try(week: week)); return true
    }
    /// With whatever another copy of the log knows and this one doesn't: whole weeks, and scores of weeks that are still open here.
    public func adding(_ other: EventLog) -> EventLog {
        var all = self
        for t in other.tries { if let i = all.tries.firstIndex(where: { $0.week == t.week }) { if all.tries[i].score == nil, t.score != nil { all.tries[i] = t } } else { all.tries.append(t) } }
        all.tries.sort { $0.week < $1.week }; return all
    }
    /// The first score stands.
    public mutating func finish(_ week: Int, score: Int, now: Int) {
        guard let i = tries.firstIndex(where: { $0.week == week }), tries[i].score == nil else { return }
        tries[i].score = score; tries[i].isInTime = week == now
    }
    /// What the leaderboard still needs. It only takes scores for the week it is showing now, so an old one is never sent.
    public func unsent(now: Int) -> Int? { self[now].flatMap { $0.isInTime && !$0.isSent ? $0.score : nil } }
    public mutating func markSent(_ week: Int) { if let i = tries.firstIndex(where: { $0.week == week }) { tries[i].isSent = true } }
}
