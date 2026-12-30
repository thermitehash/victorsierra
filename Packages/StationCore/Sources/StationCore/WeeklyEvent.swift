import Foundation

/// A week of shared cases at one place, a new one each day, the same for every player. All of it is in the app, so it works offline.
///
/// It is played at Marquette on Lake Superior, which is not a posting. The weather is a real week recorded there. The people and the case are invented.
public struct WeeklyEvent: Equatable, Sendable {
    /// Weeks since Monday, January 5, 1970.
    public let week: Int
    let record: Week

    struct Week: Codable, Equatable, Sendable { let year: Int, month: Int, day: Int, speed: [Int], angle: [Int], sight: [Int] }
    /// SOURCE: NOAA Integrated Surface Database. `tools/events/make_events.py` picks the weeks.
    static let weeks: [Week] = {
        guard let u = Bundle.module.url(forResource: "marquette-weeks", withExtension: "json"), let d = try? Data(contentsOf: u), let w = try? JSONDecoder().decode([Week].self, from: d) else { return [] }
        return w
    }()

    /// Every day changes at 08:00 UTC, 3 AM in Michigan in winter and 4 AM in summer. The leaderboards start and stop on the same hour.
    static let firstDay = Date(timeIntervalSince1970: 4 * 86400 + 8 * 3600)
    /// Days since that first Monday.
    public static func day(_ now: Date) -> Int { Int((now.timeIntervalSince(firstDay) / 86400).rounded(.down)) }
    public static func closes(_ day: Int) -> Date { firstDay.addingTimeInterval(Double(day + 1) * 86400) }
    public static func on(day: Int) -> WeeklyEvent { let w = Int((Double(day) / 7).rounded(.down)), n = weeks.count; return WeeklyEvent(week: w, record: weeks[((w % n) + n) % n]) }

    /// Heather: "Weekly events should typically not be at bases you can play."
    public let coast = Coast.ID.marquette
    public var name: String { "Marquette" }
    public var place: String { "Lake Superior, Michigan" }
    public var latitude: Double { Coast.byID(coast).latitude }
    public var longitude: Double { Coast.byID(coast).longitude }
    public var days: Range<Int> { week * 7 ..< (week + 1) * 7 }
    /// "July 2021", when the weather was recorded.
    public var recorded: String { "\(Self.months[record.month - 1]) \(record.year)" }
    /// "Tuesday, July 13, 2021", the date of that day's weather.
    public func date(_ day: Int) -> String { let d = real(day); return "\(Self.weekdays[day - days.lowerBound]), \(Self.months[d.month - 1]) \(d.day), \(record.year)" }
    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    public static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    private func real(_ day: Int) -> (month: Int, day: Int) {
        // Weeks are all inside May to October, so only those month lengths matter.
        let n = record.day + day - days.lowerBound, long = record.month == 6 || record.month == 9 ? 30 : 31
        return n > long ? (record.month + 1, n - long) : (record.month, n)
    }

    /// The weather that was recorded, from midnight on the day.
    func weather(_ day: Int) -> Weather {
        let d = day - days.lowerBound, hours = d * 24 ... d * 24 + 48, date = real(day)
        // GUESS: no water temperature was recorded there, so it is the usual one for the middle or the edge of that month.
        let climate = Coast.byID(coast).climate, here = climate[date.month - 1].mean, beside = climate[date.day < 16 ? date.month - 2 : date.month].mean
        let water = here + (beside - here) * abs(Double(date.day) - 15.5) / 31
        return Weather(month: date.month, day: date.day, speedKnots: hours.map { Double(record.speed[$0]) / 10 / Unit.knot }, fromDegrees: hours.map { Double(record.angle[$0]) },
                       waterC: (water * 10).rounded() / 10, visibilityNM: Double(record.sight[d]))
    }
    /// The day's case. The same day always gives the same one. Changing how cases are made changes this, so scores from
    /// different versions of the app would no longer compare: start new leaderboards when that happens.
    public func game(_ day: Int) -> Game {
        var r = SeededRandom(seed: 0x5653_0000 &+ UInt64(bitPattern: Int64(day)))
        return Game(seed: r.next() >> 32, edition: .phone, weather: weather(day), coast: coast)
    }
}

/// A player's tries at the daily cases. One scored try a day.
public struct EventLog: Codable, Equatable, Sendable {
    public struct Try: Codable, Equatable, Sendable {
        public let day: Int
        public internal(set) var score: Int?
        /// Finished before the day closed, so it counts for the week.
        public internal(set) var isInTime = false
        /// Leaderboards that have it.
        public internal(set) var sentDaily = false, sentWeekly = false
    }
    public internal(set) var tries: [Try] = []
    public init() {}
    public subscript(day: Int) -> Try? { tries.first { $0.day == day } }

    public enum Status: Equatable, Sendable { case ready, playing, done(Int), missed, replay, ahead }
    public func status(of day: Int, today: Int) -> Status {
        if day > today { return .ahead }
        let t = self[day]
        if day == today { return t == nil ? .ready : t!.score.map(Status.done) ?? .playing }
        return .replay
    }
    /// Uses up the day's try. False when there isn't one to use.
    public mutating func start(_ day: Int, today: Int) -> Bool {
        guard status(of: day, today: today) == .ready else { return false }
        tries.append(Try(day: day)); return true
    }
    /// With whatever another copy of the log knows and this one doesn't: whole days, and scores of days that are still open here.
    public func adding(_ other: EventLog) -> EventLog {
        var all = self
        for t in other.tries { if let i = all.tries.firstIndex(where: { $0.day == t.day }) { if all.tries[i].score == nil, t.score != nil { all.tries[i] = t } } else { all.tries.append(t) } }
        all.tries.sort { $0.day < $1.day }; return all
    }
    /// The first score stands.
    public mutating func finish(_ day: Int, score: Int, today: Int) {
        guard let i = tries.firstIndex(where: { $0.day == day }), tries[i].score == nil else { return }
        tries[i].score = score; tries[i].isInTime = day == today
    }
    public func total(week: Int) -> Int { tries.filter { Int((Double($0.day) / 7).rounded(.down)) == week && $0.isInTime }.reduce(0) { $0 + ($1.score ?? 0) } }

    /// What the leaderboards still need. A board only takes scores for the day or week it is showing now, so an old day is never sent.
    public func unsent(today: Int) -> (daily: Int?, weekly: Int?) {
        let week = Int((Double(today) / 7).rounded(.down)), t = self[today]
        let waits = tries.contains { Int((Double($0.day) / 7).rounded(.down)) == week && $0.isInTime && !$0.sentWeekly }
        return (t?.isInTime == true && t?.sentDaily == false ? t?.score : nil, waits ? total(week: week) : nil)
    }
    public mutating func markSent(daily day: Int) { if let i = tries.firstIndex(where: { $0.day == day }) { tries[i].sentDaily = true } }
    public mutating func markSent(weekly total: Int, today: Int) {
        let week = Int((Double(today) / 7).rounded(.down))
        // Another day may have been finished while this one was on its way.
        guard total == self.total(week: week) else { return }
        for i in tries.indices where Int((Double(tries[i].day) / 7).rounded(.down)) == week && tries[i].isInTime { tries[i].sentWeekly = true }
    }
}
