import Foundation

// The car ferry Wolverine, which comes and goes at Ludington twice a day in season, whatever else is going on.
//
// SOURCE, timetable: ssbadger.com/schedule, 2027 season, read December 29, 2026. May 14 to October 10. Leaves Ludington at 9:00 AM and
// is back at 7:00 PM Eastern. From June 18 to August 20 it also leaves at 8:45 PM and is back at 6:30 AM. A crossing takes about four
// hours. The few dates with other times are left out, because a case has a day and a month but no year.
// SOURCE, who gives way: Inland Navigation Rule 9(b), 33 CFR 83.09. In a narrow channel a vessel under 20 metres must not get in the way of
// one that can only navigate safely inside the channel. 29500 is under nine metres.
// SOURCE, how it docks: Professional Mariner, "Last coal-fired ferry", on the real ship at this dock. It turns hard to starboard out of the
// channel with the port engine slow ahead and the starboard one slow astern, always drops the starboard anchor, swings on it, and backs in
// stern first. SOURCE, its path, speed and timing in and out: the real ship's recorded tracks, see `FerryTracks.swift`.
// SOURCE, where the terminal is: about a mile southeast of the harbor entrance (Coast Pilot 6, chapter 11).
// GUESSES: what its propellers do second by second, its speed out on the lake, the calls it makes and how long a crew stands clear.

/// What has been said to the Wolverine, and what it is doing about it. Optional in the save, so older saves still open.
struct FerryLog: Codable, Equatable {
    /// The movement last announced, by the time in the timetable.
    var called: Double, inbound: Bool, message: Int
    var asked = false, told = false, lookout = false, saw: Double?
    /// The player's request, until it is answered.
    var answerAt: Double?
    /// When it stopped to wait, and for how long.
    var holdFrom: Double?, hold = 0.0
    var saidClear = false
    /// Over the whole case, for the review.
    var agreed = false, refused = false, waited = 0.0, toldCrew = false
}

public enum FerryTimes {
    static let day = 86_400.0
    /// Seconds after midnight, and whether it is coming in.
    private static func trips(_ dayOfYear: Int) -> [(Double, Bool)] {
        guard (134...283).contains(dayOfYear) else { return [] }        // May 14 to October 10
        var all: [(Double, Bool)] = [(9 * 3600, false), (19 * 3600, true)]
        if (169...232).contains(dayOfYear) { all.append((20.75 * 3600, false)) }        // June 18 to August 20
        if (170...233).contains(dayOfYear) { all.insert((6.5 * 3600, true), at: 0) }        // the same crossings, back next morning
        return all
    }
    static func dayOfYear(month: Int, day: Int) -> Int { [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334][month - 1] + day }
    /// Every arrival and departure from midnight before the case to two days on.
    static func movements(month: Int, day d: Int) -> [(time: Double, inbound: Bool)] {
        (0...2).flatMap { n in trips(dayOfYear(month: month, day: d) + n).map { ($0.0 + Double(n) * day, $0.1) } }
    }

    private static let c = SeaChart.ludington
    private static let origin = c.position(latitude: 43.9490, longitude: -86.4516)
    static let manitowoc = c.position(latitude: 44.0920, longitude: -87.6440), mouth = c.position(latitude: 43.9525, longitude: -86.4745)
    static let dock = origin + Vec(inward.last!.0, inward.last!.1), dockHeading = inward.last!.2
    /// Out on the lake.
    static let fast = 14 * Unit.knot

    // MARK: Where it is

    /// Its middle, which way it points, how fast it goes ahead or astern in metres a second, and what its propellers do.
    struct Spot { var position: Vec, heading: Double, ahead = 0.0, port = 0.0, starboard = 0.0, note: String }
    /// How long the measured stretches take. The way in ends at the dock a little before the last row.
    static let inTime = 1120.0, outTime = Double(outward.count - 1) * beat
    /// A smooth curve through the measured rows.
    private static func track(_ rows: [(Double, Double, Double)], _ s: Double) -> (Vec, Double) {
        let x = min(max(s / beat, 0), Double(rows.count - 1)), i = min(Int(x), rows.count - 2), k = x - Double(i)
        let b = rows[i], c = rows[i + 1]
        // Past either end it keeps going the way it was.
        let a = i > 0 ? rows[i - 1] : (2 * b.0 - c.0, 2 * b.1 - c.1, 2 * b.2 - c.2), d = i + 2 < rows.count ? rows[i + 2] : (2 * c.0 - b.0, 2 * c.1 - b.1, 2 * c.2 - b.2)
        func curve(_ p: Double, _ q: Double, _ r: Double, _ t: Double) -> Double {
            let m = (r - p) / 2, n = (t - q) / 2, e = q - r
            return q + k * (m + k * (-3 * e - 2 * m - n + k * (2 * e + m + n)))
        }
        return (origin + Vec(curve(a.0, b.0, c.0, d.0), curve(a.1, b.1, c.1, d.1)), curve(a.2, b.2, c.2, d.2))
    }
    private static func spot(_ s: Double, inbound: Bool) -> (Vec, Double) {
        let rows = inbound ? inward : outward, past = inbound ? -s : s - outTime
        guard past > 0 else { return track(rows, s) }
        // Before the measured part, or after it, straight between there and Manitowoc.
        let e = track(rows, inbound ? 0 : outTime), d = manitowoc - e.0, near = track(rows, inbound ? beat : outTime - beat).0.distance(to: e.0) / beat
        // It changes speed over a minute or two, not at once.
        let gone = past * fast - (fast - near) * 40 * (1 - exp(-past / 40))
        return (e.0 + d * (min(gone, d.length) / d.length), e.1)
    }
    /// `s` seconds into the measured way in, which ends at `inTime`, or since it left the dock. Coming in, it can be less than nothing.
    static func at(_ s: Double, inbound: Bool) -> Spot {
        let here = spot(s, inbound: inbound), a = spot(s - 0.5, inbound: inbound).0, b = spot(s + 0.5, inbound: inbound).0, h = here.1 * .pi / 180, d = b - a
        var p = Spot(position: here.0, heading: normalizedDegrees(here.1), ahead: d.x * sin(h) + d.y * cos(h), note: inbound ? "Coming in" : "Going out")
        func ramp(_ a: Double, _ b: Double) -> Double { min(max((s - a) / (b - a), 0), 1) }
        if inbound {
            switch s {
            case ..<340: break
            case ..<455: p.note = "Turning in"
            case ..<510: p.note = "Dropping anchor to turn"
            case ..<710: p.note = "Swinging on its anchor"
            default: p.note = "Backing into its dock"
            }
            p.port = 0.6 * ramp(360, 400) * (1 - ramp(650, 700)) - 0.6 * ramp(720, 760) * (1 - ramp(980, 1040))
            p.starboard = -0.6 * ramp(360, 400) * (1 - ramp(980, 1040))
        } else { p.port = 0.7 * ramp(10, 40); p.starboard = p.port }
        return p
    }
    /// How long before the way in is over, or after leaving the dock, it passes a line this many metres west of its dock's middle.
    private static func passes(_ west: Double, inbound: Bool) -> Double {
        var a = inbound ? -3600.0 : 100, b = inbound ? 400.0 : 3600
        for _ in 0..<40 { let m = (a + b) / 2; if (at(m, inbound: inbound).position.x < origin.x - west) == inbound { a = m } else { b = m } }
        return inbound ? inTime - (a + b) / 2 : (a + b) / 2
    }
    /// The stretch small boats keep out of while it passes: the channel and the approach just outside.
    static let outChannel = passes(594, inbound: false)...passes(2438, inbound: false), inChannel = passes(594, inbound: true)...passes(2438, inbound: true)
    /// From dock to dock.
    static let crossing = outTime + at(outTime, inbound: false).position.distance(to: manitowoc) / fast + 10
}

/// The Wolverine as the chart draws it. It sends its position on AIS, so this is where it really is.
public struct Ferry: Equatable, Sendable {
    /// `speedKnots` is how fast it goes ahead or astern. Swinging on its anchor it does neither.
    public let position: Vec, heading: Double, speedKnots: Double, isInbound: Bool, note: String
    /// What each propeller is doing, from -1 astern to 1 ahead, while it docks.
    public var port = 0.0, starboard = 0.0
}

extension Game {
    private typealias F = FerryTimes
    /// Always there: at its dock here or in Manitowoc, under way between them, and laid up here out of season.
    public var ferry: Ferry? { isClosed ? nil : ferry(at: state.clock - Tuning.tick) }

    /// The Wolverine sails only from Ludington.
    private var movements: [(time: Double, inbound: Bool)] { Coast.now.id != .ludington ? [] : F.movements(month: state.weather.month, day: state.weather.day) }
    /// The time by its own clock, which stands still while it waits for you.
    private func own(_ m: (time: Double, inbound: Bool), _ t: Double) -> (time: Double, waits: Bool) {
        guard let f = state.ferry, f.called == m.time, let from = f.holdFrom, t > from else { return (t, false) }
        return (max(from, t - max(f.hold, 0)), t < from + f.hold)
    }
    private func ferry(at t: Double) -> Ferry? {
        guard Coast.now.id == .ludington else { return nil }
        for m in movements {
            let (now, waits) = own(m, t), s = now - m.time + (m.inbound ? F.inTime : 0)
            guard m.inbound ? s < F.inTime && s > F.inTime - F.crossing : s > 0 && s < F.crossing else { continue }
            let p = F.at(s, inbound: m.inbound)
            return Ferry(position: p.position, heading: p.heading, speedKnots: waits ? 0 : abs(p.ahead) / Unit.knot, isInbound: m.inbound, note: waits ? "Waiting for you" : p.note,
                         port: waits ? 0 : p.port, starboard: waits ? 0 : p.starboard)
        }
        // Tied up. If the next thing it does is come in, it is on the other side.
        let away = movements.first { $0.time + (state.ferry?.called == $0.time ? max(state.ferry!.hold, 0) : 0) - ($0.inbound ? 1 : 0) >= t }?.inbound == true
        return Ferry(position: away ? F.manitowoc : F.dock, heading: away ? 90 : F.dockHeading, speedKnots: 0, isInbound: false, note: away ? "At its dock in Manitowoc" : movements.isEmpty ? "Laid up for the winter" : "At its dock")
    }
    /// When it is in the channel, with any wait counted.
    private func channel(_ m: (time: Double, inbound: Bool)) -> ClosedRange<Double> {
        let wait = state.ferry?.called == m.time ? max(state.ferry!.hold, 0) : 0, c = m.inbound ? F.inChannel : F.outChannel
        return m.inbound ? (m.time - c.upperBound + wait)...(m.time - c.lowerBound + wait) : (m.time + c.lowerBound + wait)...(m.time + c.upperBound + wait)
    }
    private var inChannel: ClosedRange<Double>? { movements.map(channel).first { $0.contains(state.clock) } }

    /// Small boats stand clear of it. A boat already outside keeps going; one coming in waits, and so does a search in its way.
    func ferryStops(_ p: Vec, goingIn: Bool) -> Bool {
        guard inChannel != nil, !Harbor.contains(p) else { return false }      // inside, there is room to keep to the side
        if goingIn { let d = p.distance(to: Place.harborEntrance); return d < 1100 && d > 1 }
        return ferry(at: state.clock).map { $0.position.distance(to: p) < 450 } ?? false
    }
    /// The same for 29500, which says so once.
    func ferryStopsBoat() -> Bool {
        let b = state.boat, home = b.route.last.map(Harbor.isHome) ?? false
        guard ferryStops(b.position, goingIn: home) || ferryStops(b.position, goingIn: false) else { return false }
        state.boat.speedKnots = 0; state.ferry?.waited += Tuning.tick; sayClear("ferryClear"); return true
    }
    /// How much longer a crew ready to leave must stay at the dock.
    func ferryKeepsIn() -> Double? {
        guard let c = inChannel, state.ferry?.saidClear != true else { return nil }
        // A crew that wasn't told has to turn back to the dock first. GUESS.
        let wait = c.upperBound - state.clock + (state.ferry?.told == true ? 0 : 180)
        state.ferry?.waited += wait; sayClear("ferryInside"); return wait
    }
    private func sayClear(_ line: String) {
        guard state.ferry?.saidClear == false else { return }
        state.ferry!.saidClear = true; say(line)
    }

    // MARK: Its calls, and yours

    func moveFerry() {
        let t = state.clock
        guard !isClosed, t >= state.opened + 120 else { return }
        for m in movements {
            let c = channel(m), notice = m.inbound ? 12 * 60.0 : 10 * 60 + F.outChannel.lowerBound
            guard t >= c.lowerBound - notice, t < c.lowerBound - 60 else { continue }
            if state.ferry?.called != m.time {
                let old = state.ferry
                let minutes = max(1, Int(((m.inbound ? c.lowerBound : m.time) - t) / 60 + 0.5))
                guard m.inbound || t < m.time - 30 else { continue }
                let id = say(m.inbound ? "ferryIn" : "ferryOut", ["minutes": String(minutes)])
                state.ferry = FerryLog(called: m.time, inbound: m.inbound, message: id, agreed: old?.agreed ?? false, refused: old?.refused ?? false, waited: old?.waited ?? 0, toldCrew: old?.toldCrew ?? false)
            }
            offerFerry(c, m.inbound)
        }
        if let at = state.ferry?.answerAt, t >= at { state.ferry!.answerAt = nil; answerFerry() }
        lookout()
    }
    /// Someone is, or may be, in the water near the way it takes.
    private func someoneNear(_ p: Vec?) -> Bool {
        guard let p else { return false }
        let a = F.mouth, d = p - a, far = F.manitowoc - a, ab = far * (3 * Unit.nm / far.length)
        let k = min(max((d.x * ab.x + d.y * ab.y) / (ab.length * ab.length), 0), 1); return (a + ab * k).distance(to: p) < 900
    }
    private var personNear: Bool { (state.kind ?? .kayak).isOneSearch && state.handover == nil && !state.isRescued && (someoneNear(datum) || someoneNear(kayak.position)) }
    /// Whether 29500 will want the channel at the same time, or is working where the Wolverine has to pass.
    private func boatInTheWay(_ c: ClosedRange<Double>) -> Bool {
        let b = state.boat, near = (c.lowerBound - 180)...(c.upperBound + 60)
        switch b.phase {
        case .preparing: return c.contains(b.until)
        case .moored, .refueling: return false
        case .recovering where state.handover == nil: return false
        default:
            if let end = b.route.last, Harbor.isHome(end) {
                let knots = b.phase == .towing && story.choice?.isTow == true ? Tuning.towKnots(seasFeet: state.weather.seasFeet(state.clock)) : transitKnots(seasFeet: state.weather.seasFeet(state.clock))
                return near.contains(state.clock + Router.time(from: b.position, b.route, speed: knots * Unit.knot))
            }
            return [.searching, .standingBy, .investigating, .transit].contains(b.phase) && someoneNear(state.plan.map { frame($0, c.lowerBound) } ?? b.position)
        }
    }
    private func offerFerry(_ c: ClosedRange<Double>, _ inbound: Bool) {
        guard let f = state.ferry, !f.asked, state.clock < c.lowerBound - 150 else { return }
        let person = personNear, boat = boatInTheWay(c)
        guard person || boat else { return }
        state.ferry!.asked = true
        var r = [Reply(label: inbound ? "Ask the Wolverine to wait outside" : "Ask the Wolverine to wait at its dock", line: person ? "ferryAskPerson" : "ferryAskBoat", effect: .story, tag: "ferryWait")]
        if boat { r.append(Reply(label: "Tell 29500 to keep clear of it", line: "ferryTell", effect: .story, tag: "ferryTell")) }
        if person { r.append(Reply(label: "Let it come, and ask it to look", line: "ferryAskLook", effect: .story, tag: "ferryLook")) }
        r.append(Reply(label: "Thank them", line: "ferryThanks", effect: .none))
        ask(f.message, r)
    }
    func ferryReply(_ r: Reply) {
        say(r.line)
        guard state.ferry != nil else { return }
        switch r.tag {
        case "ferryTell": state.ferry!.told = true; state.ferry!.toldCrew = true
        case "ferryLook": state.ferry!.lookout = true; state.ferry!.answerAt = state.clock + 10
        default: state.ferry!.answerAt = state.clock + 15; state.ferry!.hold = -1        // asked, not answered yet
        }
    }
    private func answerFerry() {
        guard let f = state.ferry else { return }
        if f.hold >= 0 { say("ferryLooking"); return }
        state.ferry!.hold = 0
        let t = state.clock, c = channel((f.called, f.inbound))
        // At its dock it can simply stay. Coming in, it needs room to stop, and in a strong wind a ship with sides that high can't wait
        // off the breakwaters. For someone in the water the captain waits anyway. The limits are GUESSES.
        let late = f.inbound ? t > c.lowerBound - 90 : t >= f.called
        if late { say("ferryNoRoom"); state.ferry!.refused = true }
        else if f.inbound, !personNear, state.weather.windKnots(t) > 22 { say("ferryNoWind"); state.ferry!.refused = true }
        else { state.ferry!.holdFrom = f.inbound ? t : f.called; state.ferry!.hold = 20 * 60; state.ferry!.agreed = true; say(f.inbound ? "ferryWaits" : "ferryStays") }
    }

    /// Its lookouts see what any crew would, if they have been asked to watch, by you or by the broadcast.
    private func lookout() {
        guard let f = state.ferry, f.saw == nil, f.lookout || state.log.broadcast != nil, (state.kind ?? .kayak).isOneSearch, !state.isRescued, state.handover == nil else { return }
        let t = state.clock, v = state.truth
        guard v.fate == .inWater, v.onSurface(t), let s = ferry(at: t), s.speedKnots > 0 else { return }
        let d = v.position - s.position, run = s.speedKnots * Unit.knot * Tuning.tick
        let h = Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: run, sweep: Spotting.sweepWidth(state.weather, t, lifeJacket: v.lifeJacket ? 1 : 0))
        // Dice of its own, so the rest of the case is the same whether or not it passes.
        var r = SeededRandom(seed: state.seed ^ 0x4241_4447 &+ UInt64(t))
        guard h > 0, r.chance(1 - exp(-h)) else { return }
        let p = v.position + Vec(r.gaussian(0, 80), r.gaussian(0, 80))
        state.ferry!.saw = t
        state.contacts = contacts + [Contact(boat: 4, time: t, position: p, what: "a person in the water")]
        say("ferrySees", place(p))
        if state.kind != nil { story.known.append(.init(position: p, radius: 150, time: t)); rebuildBelief() } else { learn(.spotted(at: p, radius: 250, time: t)) }
        if state.boat.phase == .standingBy { headForKayak() }
    }

    #if DEBUG
    var ferryTimesForTesting: [Double] { movements.map(\.time) }
    /// The middle of each run through the channel.
    var ferryChannelForTesting: [Double] { movements.map(channel).map { ($0.lowerBound + $0.upperBound) / 2 } }
    #endif

    /// The grade, with a word about the Wolverine where it mattered. It never changes the points.
    public func review() -> Review? {
        guard var r = gradedReview() else { return nil }
        r.accounts = accounts()
        guard let f = state.ferry, let last = r.items.last else { return r }
        let minutes = Int((f.waited / 60).rounded())
        let word = f.agreed ? " The Wolverine waited so your crew could work." : minutes >= 1 ? " 29500 stood clear of the Wolverine for \(minutes) minute\(minutes == 1 ? "" : "s"), as a small boat must in a narrow channel." + (f.toldCrew ? "" : " It can be asked to wait.") : ""
        return Review(items: r.items.dropLast() + [.init(title: last.title, note: last.note + word, points: last.points, outOf: last.outOf)], accounts: r.accounts)
    }
}

extension Script {
    /// Calls to and from the Wolverine. 
    static let ferryLines: [Line] = [
        Line("ferryIn", .ferry, "Security call, security call, security call. This is the car ferry Wolverine, inbound for Ludington. We'll be in the channel in about {minutes:count} minutes. Concerned traffic, please keep clear. Wolverine, out."),
        Line("ferryOut", .ferry, "Security call, security call, security call. This is the car ferry Wolverine, leaving our dock at Ludington in about {minutes:count} minutes, outbound for Manitowoc. Concerned traffic, please keep clear. Wolverine, out."),
        Line("ferryAskBoat", .station, "Wolverine, this is Station Ludington. Our boat needs the channel on a rescue. Request you wait until it's through. Over."),
        Line("ferryAskPerson", .station, "Wolverine, this is Station Ludington. There may be a person in the water close to the entrance. Request you wait until we've looked. Over."),
        Line("ferryAskLook", .station, "Wolverine, this is Station Ludington. There may be a person in the water close to the entrance. Pass at slow speed, keep a sharp lookout, and report any sightings. Over."),
        Line("ferryThanks", .station, "Wolverine, Station Ludington, roger, thank you. Out."),
        Line("ferryTell", .station, "Five zero zero, Station Ludington. The Wolverine is using the channel. Keep clear until it has passed. Over."),
        Line("ferryWaits", .ferry, "Station Ludington, Wolverine, roger. We'll wait outside for twenty minutes. Over."),
        Line("ferryStays", .ferry, "Station Ludington, Wolverine, roger. We'll stay at the dock another twenty minutes. Over."),
        Line("ferryNoRoom", .ferry, "Station Ludington, Wolverine. We're too far along to stop. Please keep your boats clear of the channel. Over."),
        Line("ferryNoWind", .ferry, "Station Ludington, Wolverine. We can't wait off the breakwaters in this wind. We have to come in now. Please keep your boats clear of the channel. Over."),
        Line("ferryLooking", .ferry, "Station Ludington, Wolverine, roger. Extra lookouts are going up now. Over."),
        Line("ferrySees", .ferry, "Station Ludington, Wolverine. Our lookout sees a person in the water. Position {lat:#} north, {lon:#} west. We're keeping clear of them. Over."),
        Line("ferryClear", .rescue29, "Station, five zero zero. Standing clear until the Wolverine has passed. Over."),
        Line("ferryInside", .rescue29, "Station, five zero zero. The Wolverine is in the channel. Holding at the dock until it has passed. Over."),
    ]
}
