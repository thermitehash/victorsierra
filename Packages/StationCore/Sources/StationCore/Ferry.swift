import Foundation

// The car ferry Wolverine, which comes and goes at Ludington twice a day in season, whatever else is going on.
//
// SOURCE, timetable: ssbadger.com/schedule, 2027 season, read December 29, 2026. May 14 to October 10. Leaves Ludington at 9:00 AM and
// is back at 7:00 PM Eastern. From June 18 to August 20 it also leaves at 8:45 PM and is back at 6:30 AM. A crossing takes about four
// hours. The few dates with other times are left out, because a case has a day and a month but no year.
// SOURCE, who gives way: Inland Navigation Rule 9(b), 33 CFR 83.09. In a narrow channel a vessel under 20 metres must not get in the way of
// one that can only navigate safely inside the channel. 29500 is under nine metres.
// SOURCE, the anchor turn: Professional Mariner, "Last coal-fired ferry", on the real ship at this dock. Inbound it slows below 10 knots,
// turns hard to starboard out of the channel with the port engine slow ahead and the starboard one slow astern, always drops the starboard
// anchor, swings 230 degrees on it, and backs in stern first. SOURCE, how long: 10 to 15 minutes from the anchor to the dock (Mason County
// Press, "?p=2793"). It has no bow thruster, and one rudder between two propellers (Mason County Press, September 19, 2025).
// SOURCE, where the terminal is: about a mile southeast of the harbor entrance (Coast Pilot 6, chapter 11).
// GUESSES: the exact spots, its speeds and how fast it turns, how it leaves (straight ahead, then round to port), the calls it makes and how
// long a crew stands clear. The path was fitted to the surveyed shore, and the hull stays five metres clear of it or more.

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
    private static func at(_ lat: Double, _ lon: Double) -> Vec { c.position(latitude: lat, longitude: lon) }
    private static func way(_ h: Double) -> Vec { Vec(sin(h * .pi / 180), cos(h * .pi / 180)) }
    /// From its dock in Pere Marquette Lake, straight ahead, round to port and out between the breakwaters, then straight for Manitowoc.
    static let route = [dock, corner, inner, at(43.9527, -86.4694), at(43.9525, -86.4745), at(44.0920, -87.6440)]
    static let dock = at(43.9490, -86.4516), manitowoc = at(44.0920, -87.6440)
    /// The inner end of the channel, and where its line meets the one the ship backs in on.
    private static let inner = at(43.9524, -86.4590), corner = dock + Vec(-305.8, 364.5)
    /// Bow to the lake, stern to the shore.
    static let dockHeading = 320.0

    // MARK: The turn on its anchor

    /// Where it is at one moment of docking: its middle, which way it points, how fast it goes ahead or astern, and what its propellers do.
    struct Docking { let position: Vec, heading: Double, ahead: Double, port: Double, starboard: Double, note: String }
    /// The anchor lies this far ahead of its middle, close under the bow, and the ship swings about it.
    static let arm = 46.0
    static let anchor = dock + way(dockHeading) * (backing + arm)
    /// How far it backs, and the heading it comes in on.
    private static let backing = 225.0, channelHeading = 92.67
    /// Coming in, second by second from where it starts to turn until it is fast. It turns in to starboard while it loses its way, lets go the
    /// anchor, swings on it until its stern points at the dock, and backs in. Worked out back from the dock, so it always ends there.
    static let docking: [Docking] = {
        func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }
        // In seconds: turning in, all way off, the anchor takes hold, and the swing dies away. 0.55 degrees a second at most.
        let turnIn = 80.0, stopped = 140.0, holds = 80.0, slows = 80.0, swing = 0.55, steady = 160.0, rest = 30
        let end = holds + (dockHeading - steady) / swing + (stopped - holds + slows) / 2, n = Int(end.rounded())
        func rate(_ t: Double) -> Double {
            let half = turnIn / 2, toward: Double = (steady - channelHeading) / half * smooth(0, half, t) * (1 - smooth(half, turnIn, t))
            let round: Double = swing * smooth(holds, stopped, t) * (1 - smooth(end - slows, end, t))
            return toward + round
        }
        func ahead(_ t: Double) -> Double { slow * (1 - smooth(0, stopped, t)) }
        var h = [Double](repeating: dockHeading, count: n + 1), p = [Vec](repeating: anchor - way(dockHeading) * arm, count: n + 1)
        for i in (0..<n).reversed() {
            let t = Double(i) + 0.5; h[i] = h[i + 1] - rate(t)
            if t > stopped { p[i] = anchor - way(h[i]) * arm; continue }
            // Under way it pivots a little ahead of its middle, so the stern swings wide. On the anchor it pivots there.
            let m = (h[i] + h[i + 1]) / 2, a = 15 + (arm - 15) * smooth(holds, stopped, t)
            let made = way(m) * ahead(t), swung = way(m + 90) * (a * rate(t) * .pi / 180)
            p[i] = p[i + 1] - made + swung
        }
        var all = (0...n).map { i -> Docking in
            let t = Double(i), note = t < stopped - 45 ? "Turning in" : t < stopped + 20 ? "Dropping anchor to turn" : "Swinging on its anchor"
            return Docking(position: p[i], heading: h[i], ahead: ahead(t), port: 1, starboard: -1, note: note)
        }
        // The captain walks aft to the other pilothouse, and backs it in at two knots.
        all += (0..<rest).map { _ in Docking(position: p[n], heading: dockHeading, ahead: 0, port: 0, starboard: 0, note: "Backing into its dock") }
        let up = 60.0, down = 90.0, long = backing + (up + down) / 2
        let speeds: [Double] = (1...Int(long)).map { i in let t = Double(i) - 0.5; return smooth(0, up, t) * (1 - smooth(long - down, long, t)) }
        let fit = backing / speeds.reduce(0, +); var gone = 0.0
        for (i, v) in speeds.enumerated() {
            let push = Double(i) < long - down ? -1.0 : 0.6; gone += v * fit
            let last = i == speeds.count - 1
            all.append(Docking(position: last ? dock : p[n] - way(dockHeading) * gone, heading: dockHeading, ahead: -v * fit, port: push, starboard: push, note: "Backing into its dock"))
        }
        return all
    }()
    static let turnPoint = docking[0].position, dockingTime = Double(docking.count - 1)
    static func docking(_ seconds: Double) -> Docking {
        let i = min(max(Int(seconds), 0), docking.count - 2), a = docking[i], b = docking[i + 1], k = min(max(seconds - Double(i), 0), 1)
        return Docking(position: a.position + (b.position - a.position) * k, heading: a.heading + (b.heading - a.heading) * k, ahead: a.ahead + (b.ahead - a.ahead) * k, port: a.port, starboard: a.starboard, note: a.note)
    }

    // MARK: The way in and out

    /// How much earlier than on the way out everything happens on the way in, for the turn.
    static let lead = dockingTime - seconds(to: turnAt)
    private static let lengths = zip(route, route.dropFirst()).map { $0.distance(to: $1) }
    static let channelStart = lengths[0] + lengths[1], mouth = channelStart + lengths[2] + lengths[3], whole = lengths.reduce(0, +)
    /// The stretch small boats keep out of while it passes: the channel and the approach just outside.
    static let clearAt = mouth + 600
    static let turnAt = lengths[0] + corner.distance(to: turnPoint)
    static let slow = 7 * Unit.knot, fast = 14 * Unit.knot
    /// It takes three minutes to gather way from the dock. GUESS.
    private static let gather = 180.0
    static let gathered = slow * gather / 2
    /// Metres along the way out, so long after leaving the dock. Coming in is the same run backward, as far as the turn.
    static func along(_ seconds: Double) -> Double {
        let t = max(seconds, 0), k = self.seconds(to: clearAt)
        return t < gather ? slow * t * t / (2 * gather) : t < k ? (t - gather / 2) * slow : clearAt + (t - k) * fast
    }
    static func seconds(to along: Double) -> Double {
        along < slow * gather / 2 ? (2 * gather * max(along, 0) / slow).squareRoot() : min(along, clearAt) / slow + gather / 2 + max(along - clearAt, 0) / fast
    }
    /// Its place and heading, rounding each bend as a long ship does. Coming in, the last bend is left out: the anchor turn starts before it.
    static func point(_ along: Double, inbound: Bool = false) -> (position: Vec, heading: Double) {
        var start = 0.0
        for (i, l) in lengths.enumerated() {
            let s = along - start, a = route[i], b = route[i + 1], u = (b - a) * (1 / l)
            func bend(_ v: Int) -> Double { v == 0 || v == route.count - 1 || inbound && v == 1 ? 0 : min(150, lengths[v - 1] * 0.45, lengths[v] * 0.45) }
            func round(_ v: Int, _ k: Double) -> (Vec, Double) {
                let e = bend(v), q = route[v], p0 = q + (route[v - 1] - q) * (e / lengths[v - 1]), p2 = q + (route[v + 1] - q) * (e / lengths[v])
                return (p0 * ((1 - k) * (1 - k)) + q * (2 * k * (1 - k)) + p2 * (k * k), Vec.zero.bearing(to: (q - p0) * (1 - k) + (p2 - q) * k))
            }
            if s <= l || i == lengths.count - 1 {
                let s = min(max(s, 0), l), e0 = bend(i), e1 = bend(i + 1)
                if s < e0 { return round(i, 0.5 + s / (2 * e0)) }
                if s > l - e1 { return round(i + 1, (s - (l - e1)) / (2 * e1)) }
                return (a + u * s, a.bearing(to: b))
            }
            start += l
        }
        return (route[0], dockHeading)
    }
}

/// The Wolverine as the chart draws it. It sends its position on AIS, so this is where it really is.
public struct Ferry: Equatable, Sendable {
    /// `speedKnots` is how fast it goes ahead or astern. Swinging on its anchor it does neither.
    public let position: Vec, heading: Double, speedKnots: Double, isInbound: Bool, note: String
    /// What each propeller is doing, from -1 astern to 1 ahead, while it docks.
    public var port = 0.0, starboard = 0.0
    /// Where its anchor lies, while it swings on it.
    public var anchor: Vec?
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
            if m.inbound, u >= 0, u < F.dockingTime {
                let d = F.docking(u)
                return Ferry(position: d.position, heading: normalizedDegrees(d.heading), speedKnots: abs(d.ahead) / Unit.knot, isInbound: true, note: d.note, port: d.port, starboard: d.starboard, anchor: d.note.contains("anchor") ? F.anchor : nil)
            }
            let (s, waits) = along(m, t)
            guard s > (m.inbound ? F.turnAt : 0), s < F.whole else { continue }
            let p = F.point(s, inbound: m.inbound)
            let speed = waits ? 0 : !m.inbound && s < F.gathered ? F.slow * (s / F.gathered).squareRoot() : s < F.clearAt ? F.slow : F.fast
            return Ferry(position: p.position, heading: m.inbound ? normalizedDegrees(p.heading + 180) : p.heading, speedKnots: speed / Unit.knot,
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
