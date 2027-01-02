import Foundation

// The places that only weekly events use, one of them in each part of the world. Heather, January 1, 2027: "They should move around the globe each week."
//
// A new place needs: an ID in `Coast`, a chart (`SeaChart`, `tools/chart/add_place.sh`), marks and buoys, a sheet in `StationSheet`, the orders of its case in
// case-sheets.json, its days of weather (`tools/events/make_world_days.py`), a line in `WeeklyEvent.places`, and an entry here. Marquette came first and has
// its own in the older files.
//
// The player is an officer on exchange, at the radio of the real rescue service there. The people, the boats in trouble and the cases are invented.

struct EventCoast: Sendable {
    /// A part of the chart.
    struct Box: Sendable {
        let south: Double, north: Double, west: Double, east: Double
        func contains(_ c: (latitude: Double, longitude: Double)) -> Bool { c.latitude > south && c.latitude < north && c.longitude > west && c.longitude < east }
    }
    /// An airport where the aircraft can hand someone over. The first is the one nearest to the station.
    struct Airport: Sendable {
        let name: String, position: Vec
        /// Minutes for an ambulance from a few miles away.
        let driveMinutes: Double
        let hasJetFuel: Bool
        /// The hours someone is there to pump it.
        let hours: [ClosedRange<Double>]
    }

    /// What passes on an ordinary day. The lanes are laid along the deep water of the depth grid, not taken from a chart. How many pass is a GUESS, and every name is invented.
    struct Seaway: Sendable {
        let lanes: [(way: [Vec], gap: ClosedRange<Double>, knots: Double)], ships: [String], charters: [String], yachts: [String]
        /// The months that pleasure boats go out in.
        let months: Set<Int>
    }

    /// What its chart shows, in words.
    let waters: String
    // The harbor
    /// From open water to the station's dock, the docks' own speed limit, and the stretch a crew passes before it calls itself clear.
    let way: [Vec], inside: Box, gate: Box
    /// The way out to open water, one metre long.
    let out: Vec
    var walls: Place.Walls? = nil
    /// A place beside the breakwater: so far along it, and so far out to sea, or into the harbor when that is negative.
    var beside: (@Sendable (_ light: Vec, _ along: Double, _ out: Double) -> Vec)? = nil
    /// Two places a skipper gives a distance from, in the order of the word list "mark".
    let marks: [Vec]
    /// Where boats get into trouble: between two true bearings from the entrance, the compass points someone gives from one of `marks` (0 is north, 2 east),
    /// nautical miles from there, and metres from the nearest land.
    var offing: (arc: ClosedRange<Double>, points: [Int], miles: ClosedRange<Double>, clear: Double) = (0...90, [0, 1, 2], 4...13, 5500)
    let landings: [String]

    let seaway: Seaway
    /// Whether a tug may answer a call for a tow.
    var hasTug = false

    // Roads, and who comes by them
    let ambulance: [[Vec]], toAirport: [Vec]
    var siteRoads: [Vec] = [], beaches: [Vec] = []
    var toBreakwater: (road: [Vec], foot: [Vec])? = nil, besideBreakwater: [Vec]? = nil

    // The air
    let airStation: Vec, airports: [Airport], reports: [WeatherStation], radar: RadarSite
    /// Usual air temperature for each month, Celsius.
    let airC: [Double]
    let zone: String
    var towerFaces: [Double] = [45, 315]

    // Words
    /// What is said differently there, in order: each swap is made in the words the one before it left.
    let names: [(String, String)], lists: [String: [String]]

    static func of(_ c: Coast.ID) -> EventCoast? {
        switch c {
        case .ludington, .marquette, .littlecreek: nil
        case .sanjuan: sanjuan
        case .falmouth: falmouth
        case .auckland: auckland
        }
    }
}
