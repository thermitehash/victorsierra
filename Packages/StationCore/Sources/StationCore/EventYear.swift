import Foundation

/// One flag or pennant of the International Code of Signals.
///
/// SOURCE: NGA Pub. 102, International Code of Signals: letters page 17, figures page 18, single letter signals page 21, substitutes and
/// the answering pennant page 8. The meanings are shortened.
public struct SignalFlag: Identifiable, Equatable, Sendable {
    public let id: String, name: String, meaning: String
    public static let all: [SignalFlag] = [
        .init(id: "A", name: "Alfa", meaning: "I have a diver down. Keep well clear at slow speed."),
        .init(id: "B", name: "Bravo", meaning: "I am carrying dangerous goods, or loading or unloading them."),
        .init(id: "C", name: "Charlie", meaning: "Yes."),
        .init(id: "D", name: "Delta", meaning: "Keep clear of me. I am maneuvering with difficulty."),
        .init(id: "E", name: "Echo", meaning: "I am altering my course to starboard."),
        .init(id: "F", name: "Foxtrot", meaning: "I am disabled. Communicate with me."),
        .init(id: "G", name: "Golf", meaning: "I require a pilot."),
        .init(id: "H", name: "Hotel", meaning: "I have a pilot on board."),
        .init(id: "I", name: "India", meaning: "I am altering my course to port."),
        .init(id: "J", name: "Juliett", meaning: "I am on fire and have dangerous cargo. Keep well clear of me."),
        .init(id: "K", name: "Kilo", meaning: "I wish to communicate with you."),
        .init(id: "L", name: "Lima", meaning: "You should stop your vessel instantly."),
        .init(id: "M", name: "Mike", meaning: "My vessel is stopped and making no way through the water."),
        .init(id: "N", name: "November", meaning: "No."),
        .init(id: "O", name: "Oscar", meaning: "Man overboard."),
        .init(id: "P", name: "Papa", meaning: "In harbor: everyone report on board. We are about to sail."),
        .init(id: "Q", name: "Quebec", meaning: "My vessel is healthy, and I ask to enter port."),
        .init(id: "R", name: "Romeo", meaning: "It has no meaning by itself today."),
        .init(id: "S", name: "Sierra", meaning: "My engines are going astern."),
        .init(id: "T", name: "Tango", meaning: "Keep clear of me. I am pair trawling."),
        .init(id: "U", name: "Uniform", meaning: "You are running into danger."),
        .init(id: "V", name: "Victor", meaning: "I require assistance."),
        .init(id: "W", name: "Whiskey", meaning: "I require medical assistance."),
        .init(id: "X", name: "X-ray", meaning: "Stop what you intend to do, and watch for my signals."),
        .init(id: "Y", name: "Yankee", meaning: "I am dragging my anchor."),
        .init(id: "Z", name: "Zulu", meaning: "I require a tug."),
        .init(id: "1", name: "Unaone", meaning: "The number 1, as said between ships that share no language."),
        .init(id: "2", name: "Bissotwo", meaning: "The number 2, as said between ships that share no language."),
        .init(id: "3", name: "Terrathree", meaning: "The number 3, as said between ships that share no language."),
        .init(id: "4", name: "Kartefour", meaning: "The number 4, as said between ships that share no language."),
        .init(id: "5", name: "Pantafive", meaning: "The number 5, as said between ships that share no language."),
        .init(id: "6", name: "Soxisix", meaning: "The number 6, as said between ships that share no language."),
        .init(id: "7", name: "Setteseven", meaning: "The number 7, as said between ships that share no language."),
        .init(id: "8", name: "Oktoeight", meaning: "The number 8, as said between ships that share no language."),
        .init(id: "9", name: "Novenine", meaning: "The number 9, as said between ships that share no language."),
        .init(id: "0", name: "Nadazero", meaning: "The number 0, as said between ships that share no language."),
        .init(id: "sub1", name: "First substitute", meaning: "It repeats the first flag of its group, so one set of flags is enough."),
        .init(id: "sub2", name: "Second substitute", meaning: "It repeats the second flag of its group."),
        .init(id: "sub3", name: "Third substitute", meaning: "It repeats the third flag of its group."),
        .init(id: "code", name: "Answering pennant", meaning: "Halfway up: I see your signal. All the way up: I understand it."),
    ]
}

/// A year of weekly events. Every week the player takes part, their ship hoists one more signal flag, until it is dressed from bow to stern.
///
/// Rule 14: a flag is for taking part. The score and how the case ended make no difference. It is all counted from the saved plays, so there is
/// nothing else to save or lose.
public struct EventYear: Equatable, Sendable {
    public let year: Int
    /// The weeks taken part in, and how many weeks of the year can still be played, this one included if it hasn't been.
    public let weeks: [Int], left: Int
    public init(year: Int, weeks: [Int], left: Int) { self.year = year; self.weeks = weeks; self.left = left }
    public var flags: ArraySlice<SignalFlag> { SignalFlag.all.prefix(weeks.count) }
    public var newest: SignalFlag? { flags.last }
    public var isDressed: Bool { weeks.count >= SignalFlag.all.count }
    /// The flag the next case earns.
    public var next: SignalFlag? { isDressed ? nil : SignalFlag.all[weeks.count] }

    /// Where the line of flags reaches something. The numbers must match the picture `tools/flags/make_year.py` draws.
    public static let goals: [(flags: Int, name: String)] = [(7, "Gun"), (17, "Masthead"), (28, "Hangar"), (40, "Stern")]
    public var goal: (flags: Int, name: String)? { Self.goals.first { $0.flags > weeks.count } }
}
extension EventLog {
    /// The year its Thursday is in, so each week belongs to one year, and a year has 52 or 53.
    public static func year(ofWeek w: Int) -> Int {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        return c.component(.year, from: WeeklyEvent.on(week: w).closes.addingTimeInterval(-3.5 * 86400))
    }
    /// Weeks whose one play was finished. Finishing it after the week closed still counts as taking part.
    private var done: Set<Int> { Set(tries.filter { $0.score != nil }.map(\.week)) }
    public func year(_ y: Int, now: Int) -> EventYear {
        let d = done
        return EventYear(year: y, weeks: d.filter { Self.year(ofWeek: $0) == y }.sorted(), left: (now...now + 53).filter { Self.year(ofWeek: $0) == y && !d.contains($0) }.count)
    }
    /// Every year with a flag, and this one, newest first.
    public func years(now: Int) -> [Int] { Set(done.map(Self.year(ofWeek:)) + [Self.year(ofWeek: now)]).sorted(by: >) }
    /// Weeks one after another up to now. This week doesn't break the row while it can still be played.
    public func inARow(now: Int) -> Int {
        let d = done; var w = d.contains(now) ? now : now - 1, n = 0
        while d.contains(w) { n += 1; w -= 1 }
        return n
    }
}
