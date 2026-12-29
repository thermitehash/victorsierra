import Foundation

/// Every number that shapes the simulation, in one place.
/// SOURCE means a published source listed in docs/SOURCES.md. GUESS means a game estimate that playtesting may change.
public enum Tuning {
    // MARK: Lake

    /// Monthly water temperature at the Ludington buoy: mean, spread, lowest and highest, in °C, and mean wind in knots.
    /// SOURCE: sampled from the NOAA Lake Michigan-Huron forecast model, station 45024, 2025-26.
    static let climate: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (4.9, 1.2, 2.6, 7.2, 16.4), (3.0, 1.0, 1.3, 4.7, 15.0), (2.7, 0.4, 2.0, 3.5, 14.6), (4.0, 1.2, 2.5, 7.0, 13.4),
        (7.1, 2.1, 4.6, 11.8, 9.8), (14.2, 3.3, 6.1, 19.3, 8.2), (20.8, 1.6, 16.6, 23.4, 8.2), (19.8, 2.9, 12.5, 23.5, 8.9),
        (18.5, 2.5, 11.8, 22.2, 9.5), (15.7, 1.9, 12.2, 19.1, 12.6), (10.6, 1.8, 8.0, 14.3, 12.8), (7.1, 1.2, 5.3, 9.6, 14.5),
    ]
    /// Surface current as a share of wind speed, and how far right of the wind it runs.
    /// SOURCE: fitted to the same model files.
    static let currentShareOfWind = 0.0123
    static let currentDegreesRight = 16.0
    /// Leftover current the wind does not explain, per axis, m/s. SOURCE: same fit.
    static let currentResidual = 0.10

    // MARK: Survival

    /// Water °C, hours to exhaustion or unconsciousness, hours of expected survival.
    /// SOURCE, to be rechecked: the widely published US cold-water table. The 80 hour top is a GUESS because the table is open-ended.
    static let survival: [(c: Double, exhaustion: ClosedRange<Double>, survival: ClosedRange<Double>)] = [
        (0.0, 0.25...0.26, 0.25...0.75), (2.2, 0.25...0.5, 0.5...1.5), (7.2, 0.5...1, 1...3),
        (12.8, 1...2, 1...6), (18.3, 2...7, 2...40), (23.9, 3...12, 3...80),
    ]
    static let wetsuitFactor = 2.0          // GUESS
    static let drysuitFactor = 4.0          // GUESS

    // MARK: Spotting people from a small boat

    /// Sweep width for a person in the water by day, no life jacket, calm. SOURCE, to be rechecked: Coast Guard search planning tables.
    static let sweepPerson = 0.20 * Unit.nm
    static let sweepLifeJacket = 1.35        // GUESS
    static let sweepBrightClothing = 1.15   // GUESS
    static let sweepNight = 0.3             // GUESS, searchlight and night glasses together
    /// SOURCE, to be rechecked: wind over 15 kt or seas over 3 ft halve it; over 25 kt or 5 ft quarter it.
    static let sweepModerate = 0.5
    static let sweepRough = 0.25
    /// Chance of seeing someone the boat passes right over: 1 - exp(-this). GUESS.
    static let detectionPeak = 2.3
    /// False sightings an hour while searching. GUESS.
    static let falseSightingsPerHour = 0.45

    // MARK: The 29-foot boat

    /// SOURCE: Coast Guard fact sheet lists over 40 knots, and 6-foot seas as the limit.
    static let boatSeaLimitFeet = 6.0
    static let boatWindLimitKnots = 30.0    // GUESS
    /// SOURCE: Station Annapolis gives an average near 10 minutes from the call to launching (SpinSheet, node 120397). The limit
    /// is 30 minutes (Search and Rescue Manual Addendum, CI 16130.2G, PPO-7).
    static let launchMinutes = 10.0
    static let kayakCheckMinutes = 2.0      // GUESS: how long a boat takes to look over a kayak beside it
    static let enduranceHours = 6.0         // GUESS
    static let turnaroundMinutes = 45.0     // GUESS
    static let datumDriftLeadMinutes = 5.0
    /// The search that follows a Victor Sierra: lane width in sweep widths, and the largest expanding square.
    static let nextLanes = 1.0, squareLargestNM = 5.0   // GUESS
    static func transitKnots(seasFeet s: Double) -> Double { s < 2 ? 32 : s < 3 ? 26 : s < 4 ? 20 : s < 5 ? 15 : 11 }   // GUESS
    static func searchKnots(seasFeet s: Double) -> Double { s < 3 ? 12 : s < 4 ? 10 : 8 }                             // GUESS

    // MARK: Crew clothing, kept for when crews can be hurt. Nobody says what they wear.
    /// SOURCE, to be rechecked: the Rescue and Survival Systems Manual sets crew gear by water temperature.
    static let drysuitBelowF = 50.0
    static let coverallBelowF = 60.0

    // MARK: Direction finding
    /// SOURCE, to be rechecked: Rescue 21 bearings are quoted as good to about 2 degrees.
    static let bearingError = 2.0
    static let bearingErrorShortCall = 4.0  // GUESS
    /// Calls a cold swimmer manages on a handheld before going quiet. GUESS
    static let paddlerCalls = 4

    // MARK: Cell phones
    /// Share of paddlers with a marine radio, and with a phone that still works in the water. GUESS: no survey found.
    static let carriesRadio = 0.10
    static let phoneWorks = 0.60
    /// GUESS, for a phone held at the surface. SOURCE for the outer limit: the Coast Guard quotes 15 to 20 miles for its location link, from boats.
    static let cellReach = 12 * Unit.nm
    /// A tower side covers about a third of a circle. SOURCE: rule 47 CFR 9.10 asks only for the cell site on a basic location.
    public static let cellHalfWidth = 60.0
    /// Odds, added up, of a circle of 50 yards, 300 yards, half a mile and 2 miles, with a good signal; then of a tower alone. GUESS.
    /// The smallest is Heather's estimate from real calls, "like half a city block". The rule also names 50 meters for the better phones.
    static let phoneFixOdds = [0.30, 0.48, 0.60, 0.68]
    static let phoneTowerOdds = 0.92
    /// SOURCE: 47 CFR 9.10 has carriers report the radius at 90% confidence. For a round scatter that is 2.146 standard deviations.
    static let ninetyPercent = 2.146
    static let phoneCalls = 3               // GUESS
    /// How often a caller names the wrong lighthouse. GUESS
    static let wrongLight = 0.08

    // MARK: Simulation
    static let tick = 10.0
    static let particleCount = 2400
}

/// How an object is pushed by the wind: along the wind and across it.
/// SOURCE: Allen's leeway table (as shipped with OpenDrift). Slope is a share of wind speed, the rest is m/s.
public struct Leeway: Codable, Equatable, Sendable {
    var downSlope, downOffset, downSpread, crossSlope, crossSpread: Double
    /// PIW-1, person in the water, state unknown.
    static let person = Leeway(downSlope: 0.0096, downOffset: 0, downSpread: 0.12, crossSlope: 0.0054, crossSpread: 0.094)
    /// PIW-2, upright in a vest-style life jacket.
    static let personInJacket = Leeway(downSlope: 0.0048, downOffset: 0, downSpread: 0.083, crossSlope: 0.0015, crossSpread: 0.067)
    /// GUESS: the table has no empty kayak. With a paddler on deck it is 1.16% plus 0.11 m/s; an empty one rides higher.
    static let emptyKayak = Leeway(downSlope: 0.029, downOffset: 0.06, downSpread: 0.05, crossSlope: 0.006, crossSpread: 0.045)
}
