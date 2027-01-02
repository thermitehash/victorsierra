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
    /// At Little Creek it is what the tide's fit leaves over: 0.12 to 0.19 from hour to hour, taken lower because part of that is the wind. GUESS.
    static var currentResidual: Double { Coast.now.tide == nil ? 0.10 : 0.12 }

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

    /// Sweep width for a person in the water by day, from a small boat, calm: 0.2 miles in 1 to 3 miles of visibility, 0.3 in 5 or more.
    /// SOURCE: SAR Addendum M16130.2D, table H-19.
    static func sweepPerson(visibilityNM v: Double) -> Double { (0.2 + 0.1 * min(max((v - 3) / 2, 0), 1)) * Unit.nm }
    static let sweepLifeJacket = 1.35        // GUESS
    static let sweepBrightClothing = 1.15   // GUESS
    static let sweepNight = 0.3             // GUESS, searchlight and night glasses together
    /// SOURCE: the same manual, table H-10: wind over 15 kt or seas over 3 ft halve it; over 25 kt or 5 ft quarter it.
    static let sweepModerate = 0.5
    static let sweepRough = 0.25
    /// Chance of seeing someone the boat passes right over: 1 - exp(-this). GUESS.
    static let detectionPeak = 2.3
    /// How far off a crew says something is. Lookouts report the bearing and the range in yards (Boat Crew Seamanship Manual).
    static let sightingYards = [100.0, 200, 300, 400, 500, 700, 1000]
    /// False sightings an hour while searching. GUESS. It was 0.45 up to build 22. Heather, January 1: "Feels too often".
    static let falseSightingsPerHour = 0.22
    /// The least time between two of them, in seconds. GUESS. Three came within 80 minutes in build 21.
    static let falseSightingGap = 3600.0

    // MARK: The 29-foot boat

    /// SOURCE: data sheet "Nominal 29 Ft RB-S II Information": 6-foot seas, 25 knots of wind, 45 knots at most, 25 cruising.
    /// Marquette's is a 45-foot boat, and so is Little Creek's (uscg.mil, article 1825025). SOURCE: its operator's manual, general description (wow.uscgaux.info, 070-13-08): 8-foot seas and 30 knots of wind for
    /// operations, 30 knots cruising, 520 gallons of which 495 can be used, and 250 miles at 30 knots.
    private static var hull: StationSheet.Hull? { StationSheet.here.asset(.boat1)?.hull }
    /// The lifeboat at Falmouth and the police launch at Auckland are bigger still, and share these numbers but for their speed. GUESS.
    private static var isBig: Bool { hull == .response45 || isSlower }
    /// SOURCES: 25 knots for both, in EventFalmouth.swift and EventAuckland.swift.
    private static var isSlower: Bool { hull == .allWeather || hull == .launch18 }
    static var boatSeaLimitFeet: Double { isBig ? 8 : 6 }
    static var boatWindLimitKnots: Double { isBig ? 30 : 25 }
    /// Those figures are what the boats are rated for, and a commander can allow more (BOAT Manual volume I, CI 16114.32F, part 4, C.2, "Operational
    /// Parameters Waiver"). Heather: "Coast guard shouldn't often refused due to weather. It's kind of what they're known for."
    /// SOURCE for the most: the same manual, table 3-2: 10 feet for a coxswain, 20 feet and 50 knots for a heavy weather coxswain. Which of these a crew at
    /// Ludington would hold isn't published, so 10 and 12 feet, and 40 and 45 knots, are GUESSES between the two.
    static var boatSeaMostFeet: Double { isBig ? 12 : 10 }
    static var boatWindMostKnots: Double { isBig ? 45 : 40 }
    static let roughLaunchMinutes = 4.0     // GUESS: asking Sector, and getting into heavy weather gear
    /// What the sheriff's boat goes out in, taken to be the same as for the 29-foot boat. GUESS.
    static let patrolSeaLimitFeet = 6.0
    /// The wind a storm brings, that ends an easy tow with any boat. GUESS.
    static let stormKnots = 25.0
    /// SOURCE: Station Annapolis gives an average near 10 minutes from the call to launching (SpinSheet, node 120397). The limit
    /// is 30 minutes (Search and Rescue Manual Addendum, CI 16130.2G, PPO-7).
    static let launchMinutes = 10.0
    /// GUESS: a boat that has just called itself refueled and its fresh crew ready only has to cast off, for this long after the call.
    static let readyLaunchMinutes = 2.0, readyFor = 30.0
    static let kayakCheckMinutes = 2.0      // GUESS: how long a boat takes to look over a kayak beside it
    /// Hours a crew may stay out in a day. SOURCE: BOAT Manual volume I, M16114.32A, page 2-50, boats under 30 feet.
    /// Two hours more for the 45-foot boat. SOURCE: the same table as crew study cards give it, boats of 40 feet and over (docs/SOURCES.md).
    static func crewHours(seasFeet s: Double) -> Double { (s < 4 ? 8 : 6) + (isBig ? 2 : 0) }
    /// Gallons aboard. SOURCE: the same data sheet: 110-gallon tanks and 200 nautical miles at 25 knots. Tanks are kept near 95 percent
    /// (BOAT Manual volume II, M16114.33, engineer tasks for other boats).
    static var fuelGallons: Double { isBig ? 495 : 105 }
    static let fuelReserve = 0.2            // GUESS: share of the tank kept back
    /// Gallons an hour by speed. The 25-knot figure follows from the range above. The others are GUESSES around it.
    static func gallonsPerHour(_ knots: Double) -> Double { isBig ? bigGallonsPerHour(knots) : gallons(knots, small) }
    static func bigGallonsPerHour(_ knots: Double) -> Double { gallons(knots, [(0, 4), (8, 14), (12, 24), (30, 59.4), (40, 92)]) }
    static func patrolGallonsPerHour(_ knots: Double) -> Double { gallons(knots, small) }
    private static let small: [(Double, Double)] = [(0, 1.5), (6, 3.5), (10, 7), (12, 8), (25, 13.1), (32, 20), (40, 32)]
    static func gallons(_ knots: Double, _ table: [(Double, Double)]) -> Double {
        guard let i = table.indices.dropLast().first(where: { knots <= table[$0 + 1].0 }) else { return table.last!.1 }
        let (a, b) = (table[i], table[i + 1]); return a.1 + (b.1 - a.1) * (knots - a.0) / (b.0 - a.0)
    }
    static let lowWarningMinutes = 30.0     // GUESS: how long before turning back the crew says so
    static let turnaroundMinutes = 45.0     // GUESS

    /// A deputy past every launch site: what County says it takes. By the roads alone it is 24 to 29 minutes at Ludington and Little Creek, and 21 at Marquette, with guessed speeds.
    static let beachesMinutes = 20.0
    /// The ambulance to Ocean View, by the roads in `Roads`.
    static let oceanViewMinutes = 13.0
    // MARK: The sheriff's Marine Patrol, and the city's Harbor One
    // SOURCE: Mason County Press, June 13 and July 5, 2025, and May 11, 2026: a 25-foot boat for Lake Michigan, one full-time and
    // five seasonal deputies, two aboard on a patrol, June to August busiest, and a night rescue. No published hours, limits, tank or call sign.
    /// Chance a crew is free, by month and by day or night. Off the water from October to April. GUESS.
    static func patrolFree(month m: Int, dark: Bool) -> Double {
        // Summer is half a year away south of the equator, and never ends in the tropics.
        let month = Coast.now.latitude < 0 ? (m + 5) % 12 + 1 : Coast.now.latitude < 24 ? 7 : m
        return (6...8).contains(month) ? (dark ? 0.5 : 0.85) : month == 5 || month == 9 ? (dark ? 0.3 : 0.6) : 0
    }
    static let patrolMinutes = 10.0         // GUESS: from the harbor, with the crew nearby
    static let patrolGallons = 100.0        // GUESS
    /// SOURCE for Harbor One: city of Ludington, Marine Patrol page: a 26-foot fire and police boat with twin 225s that works in and
    /// around the harbor. Its limits, tank and hours aren't published, so it shares the numbers here. GUESS.
    /// SOURCE for Marquette's jet ski: the fire department has reached people on Lake Superior with one (wnmufm.org, October 3, 2025). That it goes only by day is a GUESS.
    static let harborSeaLimitFeet = 4.0
    static let patrolLookout = 0.8          // GUESS: two people watch less water than four

    static let datumDriftLeadMinutes = 5.0
    /// The search that follows a Victor Sierra: lane width in sweep widths, and the largest expanding square.
    static let nextLanes = 1.0, squareLargestNM = 5.0   // GUESS
    static func transitKnots(seasFeet s: Double) -> Double { isBig ? min(bigKnots(seasFeet: s), isSlower ? 25 : 99) : smallKnots(seasFeet: s) }
    static func bigKnots(seasFeet s: Double) -> Double { s < 3 ? 30 : s < 4 ? 26 : s < 5 ? 21 : s < 6 ? 17 : s < 8 ? 13 : 10 }   // GUESS beyond the cruising speed
    static func smallKnots(seasFeet s: Double) -> Double { s < 2 ? 32 : s < 3 ? 26 : s < 4 ? 20 : s < 5 ? 15 : s < 6 ? 11 : 9 }   // GUESS
    static func searchKnots(seasFeet s: Double) -> Double { s < 3 ? 12 : s < 4 ? 10 : 8 }                             // GUESS

    // MARK: Thick fog
    /// SOURCE: Navigation Rule 6 (33 CFR 83.06): every vessel goes at a speed at which she can stop in time for what she can see, and a boat with
    /// radar counts on small things being missed. Rule 19 (83.19) asks the same again of everyone in fog. Neither names a speed. GUESSES: the
    /// figures, which let each boat stop well within half of an eighth of a mile, and where thick fog begins.
    static let thickFog = 0.5, fogTransitKnots = 10.0, fogSmallKnots = 8.0, fogSearchKnots = 6.0, fogCharterKnots = 7.0
    /// How often Harbor One's crew keeps its boat in then, and how often a charter captain stays in port. GUESSES. That a sheriff's boat does go
    /// out is from Racine County, which brought in a 17-foot boat from a mile off in fog with under 30 feet of sight (patch.com, Mount Pleasant).
    /// How long a small boat would be on the way in fog and still be worth sending for, and how near a boat has to be for a relay to concern it. GUESSES.
    static let fogWorthIt = 40.0 * 60, relayReach = 6.0 * Unit.nm
    static let harborStaysIn = 0.35, charterStaysIn = 0.5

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
