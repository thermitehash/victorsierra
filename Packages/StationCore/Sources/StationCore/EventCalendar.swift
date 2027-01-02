import Foundation

/// When each special event is open. THIS IS THE ONE PLACE TO SET THE DATES: change `opens` in the list below.
///
/// The App Store version always keeps to these dates. Copies from TestFlight and Xcode ignore them, so testers can play every event at any time.
/// To try the locks on a test copy, set `locksTestCopies` to true. Every day starts at 08:00 UTC, as the weekly event does.
public struct SpecialEvent: Identifiable, Equatable, Sendable {
    public static let locksTestCopies = false

    public enum ID: String, CaseIterable, Codable, Sendable { case novemberStorm }
    public enum Opens: Equatable, Sendable {
        case always
        /// Every year, for the Monday-to-Sunday week that holds this date.
        case yearly(month: Int, day: Int)
        /// Once, with both days included, written as "2027-06-01".
        case between(String, String)
    }
    public let id: ID, name: String, place: String, latitude: Double, longitude: Double, opens: Opens
    /// Whether its case exists yet. One that isn't built never shows in the App Store version.
    public let isBuilt: Bool

    public static let all: [SpecialEvent] = [
        // The marker is at Sault Ste. Marie, where the player's desk will be. The game never marks the real wreck.
        .init(id: .novemberStorm, name: "November storm", place: "Sault Ste. Marie, Michigan", latitude: 46.50, longitude: -84.35, opens: .yearly(month: 11, day: 10), isBuilt: true),
    ]
    public static func byID(_ id: ID) -> SpecialEvent { all.first { $0.id == id }! }
    /// The ones the world map shows.
    public static func onMap(isTestCopy: Bool) -> [SpecialEvent] { all.filter { $0.isBuilt || isTestCopy } }

    /// The special event that takes the place of the week's own case, if one does. It has the week's one play, its flag and its leaderboard.
    public static func takes(week w: Int) -> ID? { all.first { e in if case .yearly = e.opens { return e.isBuilt && e.isInSeason(w * 7) }; return false }?.id }

    /// Whether its dates hold today, by the events' calendar.
    public func isInSeason(_ day: Int) -> Bool {
        switch opens {
        case .always: true
        case .yearly(let m, let d): Self.dates(ofWeek: WeeklyEvent.week(day: day)).contains { $0 == (m, d) }
        case .between(let a, let b): (Self.dayNumber(a) ?? .max) <= day && day <= (Self.dayNumber(b) ?? .min)
        }
    }
    public func isOpen(_ day: Int, isTestCopy: Bool) -> Bool { isBuilt && (isInSeason(day) || (isTestCopy && !Self.locksTestCopies)) }
    /// "Every year, the week of November 10"
    public var season: String {
        func words(_ s: String) -> String { let p = s.split(separator: "-").compactMap { Int($0) }; return p.count == 3 ? "\(WeeklyEvent.months[p[1] - 1]) \(p[2]), \(p[0])" : s }
        return switch opens {
        case .always: "Open all year"
        case .yearly(let m, let d): "Every year, the week of \(WeeklyEvent.months[m - 1]) \(d)"
        case .between(let a, let b): "\(words(a)) to \(words(b))"
        }
    }
    private static func dates(ofWeek w: Int) -> [(Int, Int)] {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        return (0..<7).map { let d = c.dateComponents([.month, .day], from: WeeklyEvent.firstDay.addingTimeInterval((Double(w * 7 + $0) + 0.2) * 86400)); return (d.month!, d.day!) }
    }
    static func dayNumber(_ y: Int, _ m: Int, _ d: Int) -> Int {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        return WeeklyEvent.day(c.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!)
    }
    static func dayNumber(_ s: String) -> Int? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 && (1...12).contains(p[1]) && (1...31).contains(p[2]) ? dayNumber(p[0], p[1], p[2]) : nil
    }
}
