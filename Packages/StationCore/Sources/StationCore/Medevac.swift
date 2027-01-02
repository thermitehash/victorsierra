import Foundation

// A civilian medical helicopter that comes to the airport for one badly hurt survivor and takes them on to the region's big hospital.
//
// Heather, January 1, 2027: "Could potentially even meet civilian MedEvac", and then "Add it as a rare option".
//
// SOURCES, all in docs/SOURCES.md under "Civilian medical helicopters". It does happen: a crew landed at North Bend, Oregon, and a Life Flight Network crew flew the
// patient on to a hospital in Springfield. Nearly everything about how it is asked for here is a GUESS. No company is named.

extension Airfield {
    /// Where the medical helicopter for this airport stands, and the hospital it flies to. Nil where a big hospital is a short drive away, or where none was found.
    var medevac: (base: Vec, hospital: Vec)? {
        switch self {
        // SOURCE: one is based at Traverse City's airport (munsonhealthcare.org). Muskegon has large hospitals of its own, and Manitowoc's are in another state.
        case .mason where Coast.now.id == .ludington, .manistee, .frankfort: (Place.airStation, Place.airStation)
        // SOURCE: the one that serves Marquette stands at Escanaba (miningjournal.net, September 2018). Airport: airnav.com/airport/KESC.
        case .munising: (Self.escanaba, Self.marquetteHospital)
        // SOURCE: one stands at the hospital in Norfolk (sentara.com). Pad: airnav.com/airport/VA88.
        case .accomack: (Self.norfolkHospital, Self.norfolkHospital)
        default: nil
        }
    }
    private static let escanaba = SeaChart.marquette.position(latitude: 45.7227, longitude: -87.0937), marquetteHospital = SeaChart.marquette.position(latitude: 46.5399, longitude: -87.4073)
    private static let norfolkHospital = SeaChart.littlecreek.position(latitude: 36.8617, longitude: -76.3048)
}

extension Story {
    /// The medical helicopter the station asked for. Added after build 23.
    struct Medevac: Codable, Equatable {
        var field: Airfield, asked: Double
        /// When it took off and when it lands. Nil until somebody says it is coming.
        var left: Double?, due: Double?
        /// It couldn't come.
        var refused: Bool?
        /// When it left the airport again with the survivor.
        var taken: Double?
    }
}

extension Tuning {
    /// SOURCE: "generally 5 to 10 minutes" to warm up (StatPearls, NBK518986), and 133 knots as the usual speed (PMC8008477).
    static let medevacReady = 10.0, medevacKnots = 133.0
    /// How often it is away on another flight. GUESS. And how long it takes to load someone. GUESS.
    static let medevacBusy = 0.25, medevacLoading = 10 * 60.0
    /// SOURCE: 14 CFR 135.609, outside a program's own area and not among mountains: 800 feet by day and 1,000 by night, and three miles with night vision goggles.
    static let medevacCeiling = (day: 800, night: 1000), medevacMiles = 3.0
}

extension Game {
    private func flight(_ a: Vec, _ b: Vec) -> Double { a.distance(to: b) / (Tuning.medevacKnots * Unit.knot) }
    /// It is offered only for someone alive and in a bad way, once in a case, and only where it would save a long drive.
    func offersMedevac(_ f: Airfield) -> Bool { state.kind != .tug && story.lift?.worst == 1 && story.medevac == nil && f.medevac != nil }
    /// Whether it may fly there by sight.
    private func canFly(_ f: Airfield, _ t: Double) -> Bool {
        let p = SeaChart.now.coordinate(f.position), at = WeatherStation(code: "", name: "", latitude: p.latitude, longitude: p.longitude, minutes: [0], hearsThunder: true, isAuto: true, isNearHarbor: false)
        let air = Air(at, sky, t), low = state.weather.isDark(t) ? Tuning.medevacCeiling.night : Tuning.medevacCeiling.day
        return !air.isThunder && air.miles >= Tuning.medevacMiles && (air.ceiling ?? 99_999) >= low
    }
    func askMedevac(_ f: Airfield) { story.medevac = .init(field: f, asked: state.clock); later("flyAsk", in: 60) }
    func medevacEvent(_ tag: String) {
        guard let m = story.medevac, let way = m.field.medevac else { return }
        switch tag {
        // Sector telephones around first. GUESS: two minutes.
        case "flyAsk": say(tag, ["airport": m.field.spoken]); later("flyAnswer", in: 120)
        case "flyAnswer":
            let t = state.clock, left = t + Tuning.medevacReady * 60, due = left + flight(way.base, m.field.position)
            guard canFly(m.field, t), canFly(m.field, due) else { story.medevac!.refused = true; say("flyWeather"); return }
            guard !r("medevac").chance(Tuning.medevacBusy) else { story.medevac!.refused = true; say("flyBusy"); return }
            say("flyYes", ["eta": Self.longEta(due - t)]); story.medevac!.left = left; story.medevac!.due = due
        default: break
        }
    }
    /// Asked for, and it may still come or is on its way.
    var awaitsMedevac: Bool { state.flight?.medevac.map { $0.refused == nil && $0.taken == nil } ?? false }
    /// One tick. Once it is there and the survivor is off the aircraft, it loads them and goes.
    func moveMedevac() {
        guard let m = state.flight?.medevac, let due = m.due, m.taken == nil, story.lift == nil || story.lift?.handed != nil, let at = story.air?.at, state.clock >= max(at, due) + Tuning.medevacLoading else { return }
        story.medevac!.taken = state.clock; say("flyHas", ["hospital": Script.list("hospital")[0]])
    }
    /// Where it should be by now, for the chart. The station knows only what it was told.
    var medevacShown: LandVehicle? {
        guard !isClosed, let m = state.flight?.medevac, let left = m.left, let due = m.due, let way = m.field.medevac else { return nil }
        let t = state.clock, f = m.field.position
        func show(_ p: Vec, _ s: String) -> LandVehicle { LandVehicle(kind: .medevac, position: p, road: [], title: "MEDICAL HELICOPTER", second: s) }
        if let out = m.taken { let k = (t - out) / flight(f, way.hospital); return k < 1 ? show(f + (way.hospital - f) * k, "Going to the hospital") : nil }
        if t >= due { return show(f, "At \(m.field.name)") }
        return t < left ? nil : show(way.base + (f - way.base) * ((t - left) / (due - left)), "Lands at \(Clock.text(due))")
    }
    /// For the list at the end of the review.
    var medevacFate: String? {
        guard let m = state.flight?.medevac, m.due != nil else { return nil }
        let to = "the hospital in \(Script.list("hospital")[0])"
        return m.taken != nil ? "Took one survivor from \(m.field.name) to \(to)." : "Called to \(m.field.name), to take one survivor to \(to)."
    }
}
