import Foundation

// The car ferry Wolverine, which comes and goes at Ludington twice a day in season, whatever else is going on.
//
// SOURCE, timetable: ssbadger.com/schedule, 2027 season, read December 29, 2026. May 14 to October 10. Leaves Ludington at 9:00 AM and
// is back at 7:00 PM Eastern. From June 18 to August 20 it also leaves at 8:45 PM and is back at 6:30 AM. A crossing takes about four
// hours. The few dates with other times are left out, because a case has a day and a month but no year.
// SOURCE, who gives way: Inland Navigation Rule 9(b), 33 CFR 83.09. In a narrow channel a vessel under 20 metres must not get in the way of
// one that can only navigate safely inside the channel. 29500 is under nine metres.
// SOURCE, the anchor turn: Professional Mariner, "Last coal-fired ferry", on the real ship at this dock. Inbound it slows below 10 knots,
// turns hard to starboard out of the channel, always drops the starboard anchor, swings 230 degrees on it, and backs in stern first.
// SOURCE, where the terminal is: about a mile southeast of the harbor entrance (Coast Pilot 6, chapter 11).
// GUESSES: the exact spot, how long the turn takes (nine minutes in all), its speeds, the calls it makes and how long a crew stands clear.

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

    // MARK: The way in

    private static let c = SeaChart.ludington
    /// From its dock in Pere Marquette Lake, out between the breakwaters, then straight for Manitowoc.
    static let route = [dock, at(43.9503, -86.4533), turnPoint, at(43.9524, -86.4590), at(43.9527, -86.4694), at(43.9525, -86.4745), at(44.0920, -87.6440)]
    private static func at(_ lat: Double, _ lon: Double) -> Vec { c.position(latitude: lat, longitude: lon) }
    static let dock = at(43.9490, -86.4516), turnPoint = at(43.95195, -86.4560), manitowoc = at(44.0920, -87.6440)
    /// Bow to the lake, stern to the shore.
    static let dockHeading = 320.0
    /// Coming in, the last part: seconds after it leaves the channel, where its middle is, its heading, and what it is doing.
    static let docking: [(at: Double, position: Vec, heading: Double, note: String)] = [
        (0, turnPoint, 100, "Turning in"), (120, at(43.9507, -86.4541), 150, "Dropping anchor to turn"), (390, at(43.9501, -86.4532), 320, "Backing into its dock"), (540, dock, 320, "At its dock")]
    static let dockingTime = docking.last!.at
    /// How much earlier than on the way out everything happens on the way in, for the turn.
    static let lead = dockingTime - seconds(to: lengths[0] + lengths[1])
    private static let lengths = zip(route, route.dropFirst()).map { $0.distance(to: $1) }
    static let channelStart = lengths[0] + lengths[1] + lengths[2], mouth = channelStart + lengths[3] + lengths[4], whole = lengths.reduce(0, +)
    /// The stretch small boats keep out of while it passes: the channel and the approach just outside.
    static let clearAt = mouth + 600
    static let turnAt = lengths[0] + lengths[1]
    static let slow = 7 * Unit.knot, fast = 14 * Unit.knot
    /// Metres along the way out, so long after leaving the dock. Coming in is the same run backward.
    static func along(_ seconds: Double) -> Double { let t = max(seconds, 0), k = clearAt / slow; return t < k ? t * slow : clearAt + (t - k) * fast }
    static func seconds(to along: Double) -> Double { along < clearAt ? along / slow : clearAt / slow + (along - clearAt) / fast }
    static func point(_ along: Double) -> (position: Vec, heading: Double) {
        var left = max(along, 0)
        for (i, l) in lengths.enumerated() {
            if left <= l || i == lengths.count - 1 { return (route[i] + (route[i + 1] - route[i]) * min(left / l, 1), route[i].bearing(to: route[i + 1])) }
            left -= l
        }
        return (route[0], 0)
    }
}

/// The Wolverine as the chart draws it. It sends its position on AIS, so this is where it really is.
public struct Ferry: Equatable, Sendable {
    public let position: Vec, heading: Double, speedKnots: Double, isInbound: Bool, note: String
}

extension Game {
    private typealias F = FerryTimes
    /// Always there: at its dock here or in Manitowoc, under way between them, and laid up here out of season.
    public var ferry: Ferry? { isClosed ? nil : ferry(at: state.clock - Tuning.tick) }

    /// The Wolverine sails only from Ludington.
    private var movements: [(time: Double, inbound: Bool)] { Coast.now.id != .ludington ? [] : F.movements(month: state.weather.month, day: state.weather.day) }
    /// Metres from its dock along its way, and whether it has stopped to wait.
    private func along(_ m: (time: Double, inbound: Bool), _ t: Double) -> (Double, Bool) {
        var t = t, waits = false
        if let f = state.ferry, f.called == m.time, let from = f.holdFrom, t > from { waits = t < from + f.hold; t = max(from, t - f.hold) }
        return (F.along(m.inbound ? m.time - t - F.lead : t - m.time), waits)
    }
    private func ferry(at t: Double) -> Ferry? {
        guard Coast.now.id == .ludington else { return nil }
        for m in movements {
            // The turn on its anchor.
            let wait = state.ferry?.called == m.time ? state.ferry!.hold : 0, u = t - (m.time + max(wait, 0) - F.dockingTime) + 1e-3
            if m.inbound, u >= 0, u < F.dockingTime, let i = F.docking.lastIndex(where: { $0.at <= u }) {
                let a = F.docking[i], b = F.docking[i + 1], k = (u - a.at) / (b.at - a.at)
                return Ferry(position: a.position + (b.position - a.position) * k, heading: a.heading + (b.heading - a.heading) * k, speedKnots: a.position.distance(to: b.position) / (b.at - a.at) / Unit.knot, isInbound: true, note: a.note)
            }
            let (s, waits) = along(m, t)
            guard s > (m.inbound ? F.turnAt : 0), s < F.whole else { continue }
            let p = F.point(s)
            return Ferry(position: p.position, heading: m.inbound ? normalizedDegrees(p.heading + 180) : p.heading, speedKnots: waits ? 0 : (s < F.clearAt ? F.slow : F.fast) / Unit.knot,
                         isInbound: m.inbound, note: waits ? "Waiting for you" : m.inbound ? "Coming in" : "Going out")
        }
        // Tied up. If the next thing it does is come in, it is on the other side.
        let away = movements.first { $0.time + (state.ferry?.called == $0.time ? max(state.ferry!.hold, 0) : 0) - ($0.inbound ? 1 : 0) >= t }?.inbound == true
        return Ferry(position: away ? F.manitowoc : F.dock, heading: away ? 90 : F.dockHeading, speedKnots: 0, isInbound: false, note: away ? "At its dock in Manitowoc" : movements.isEmpty ? "Laid up for the winter" : "At its dock")
    }
    /// When it is in the channel, with any wait counted.
    private func channel(_ m: (time: Double, inbound: Bool)) -> ClosedRange<Double> {
        let wait = state.ferry?.called == m.time ? state.ferry!.hold : 0, a = F.seconds(to: F.channelStart), b = F.seconds(to: F.clearAt)
        return m.inbound ? (m.time - F.lead - b + wait)...(m.time - F.lead - a + wait) : (m.time + a + wait)...(m.time + b + wait)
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
            let c = channel(m), notice = m.inbound ? 12 * 60.0 : 10 * 60 + F.seconds(to: F.channelStart)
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
        let a = F.point(F.mouth).position, b = F.point(F.mouth + 3 * Unit.nm).position, ab = b - a, d = p - a
        let k = min(max((d.x * ab.x + d.y * ab.y) / (ab.length * ab.length), 0), 1); return (a + ab * k).distance(to: p) < 900
    }
    private var personNear: Bool { [.kayak, .breakwater].contains(state.kind ?? .kayak) && state.handover == nil && !state.isRescued && (someoneNear(datum) || someoneNear(kayak.position)) }
    /// Whether 29500 will want the channel at the same time, or is working where the Wolverine has to pass.
    private func boatInTheWay(_ c: ClosedRange<Double>) -> Bool {
        let b = state.boat, near = (c.lowerBound - 180)...(c.upperBound + 60)
        switch b.phase {
        case .preparing: return c.contains(b.until)
        case .moored, .refueling: return false
        case .recovering where state.handover == nil: return false
        default:
            if let end = b.route.last, Harbor.isHome(end) {
                let knots = b.phase == .towing && story.choice?.isTow == true ? Tuning.towKnots(seasFeet: state.weather.seasFeet(state.clock)) : Tuning.transitKnots(seasFeet: state.weather.seasFeet(state.clock))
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
        guard let f = state.ferry, f.saw == nil, f.lookout || state.log.broadcast != nil, [.kayak, .breakwater].contains(state.kind ?? .kayak), !state.isRescued, state.handover == nil else { return }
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
        if state.kind == .breakwater { story.known.append(.init(position: p, radius: 150, time: t)); rebuildBelief() } else { learn(.spotted(at: p, radius: 250, time: t)) }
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
