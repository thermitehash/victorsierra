import Foundation

/// Everything about one coast that the rules need: its chart, harbor, lights, weather and launch sites.
/// Ludington's numbers must not change, or saved cases there would no longer match.
public struct Coast: @unchecked Sendable {
    public enum ID: String, Codable, CaseIterable, Sendable { case ludington, marquette, littlecreek, sanjuan, falmouth, auckland }
    public let id: ID
    public let chart: SeaChart
    public let entrance: Vec, station: Vec, farLight: Vec, breakwaterLight: Vec
    /// The lights printed on the chart, from its marks (`ChartMark`).
    public let lights: [Vec]
    /// Radio towers with direction finding, which carry cell phones too. Positions are invented for the game.
    let towers: [Vec]
    /// Open water off the headlands, used to route boats around them. The harbor entrance comes first.
    let waypoints: [Vec]
    /// Where kayaks set out, as often as each is listed, and the ways people paddle from there.
    let sites: [Vec], siteOdds: [Int], headings: [Double]
    let landings: [Vec], driveMinutes: [Double]
    /// What someone in the water can recognize: the far light and the breakwater light, in feet above the water, and high ground.
    let farLightFeet: Double, breakwaterFeet: Double, hill: Vec, hillFeet: Double
    /// Open water upwind, km, for every 30 degrees of wind direction from north.
    let fetch: [Double]
    let climate: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)]
    let latitude: Double, longitude: Double
    /// The tide, where there is one, the place its state is told for, and the way it runs there when it floods, as a true bearing.
    var tide: Tide? = nil, tidePlace: (name: String, position: Vec) = ("", .zero)
    public var floodToward = 0.0
    public var hasTide: Bool { tide != nil }
    /// Bridges on piles. Water and people in it pass between them, and so do boats under way. A boat adrift is held against them.
    public var trestles: [[Vec]] = []
    /// Where the pile bridges stop a boat adrift that went from one place to another, or nil.
    func trestle(from a: Vec, to b: Vec) -> Vec? {
        for (c, d) in trestles.flatMap({ zip($0, $0.dropFirst()) }) {
            let u = b - a, v = d - c, w = c - a, k = u.x * v.y - u.y * v.x; guard abs(k) > 1e-9 else { continue }
            let s = (w.x * v.y - w.y * v.x) / k, q = (w.x * u.y - w.y * u.x) / k
            if (0...1).contains(s), (0...1).contains(q) { return a + u * s }
        }
        return nil
    }
    /// 1 where the lake lies to the east of the harbor, -1 where it lies to the west.
    public var seaward: Double { id == .ludington ? -1 : 1 }
    /// Abroad, where a marine radio is set to the international channels instead of the American ones.
    public var isAbroad: Bool { Script.isAbroad(id) }
    public var isLake: Bool { id == .ludington || id == .marquette }
    /// What its chart shows, in words.
    public var waters: String {
        switch id { case .ludington: "Lake Michigan off Ludington"; case .marquette: "Lake Superior off Marquette"; case .littlecreek: "the mouth of Chesapeake Bay"; default: event?.waters ?? "" }
    }
    /// The way out to open water, one metre long.
    var out: Vec { event?.out ?? Vec(seaward, 0) }
    /// What a place that only weekly events use needs besides. Nil at the stations, and at Marquette, which came before there were more.
    var event: EventCoast? { EventCoast.of(id) }
    /// How many hours the clocks there are ahead of universal time in a month. Near enough to the days the clocks change.
    var utc: @Sendable (_ month: Int) -> Double = Coast.eastern
    static let eastern: @Sendable (Int) -> Double = { $0 < 4 || $0 > 10 ? -5 : -4 }
    /// Back to the player's own coast, for when no case is open.
    public static func goHome() { now = ludington }
    /// Which waypoints see each other. The first two are always joined, as they were before there were more.
    let joined: [[Bool]]

    /// The coast of the case being played. Only one case is open at a time, and opening or advancing it sets this.
    public internal(set) static var now = ludington
    public static func byID(_ id: ID) -> Coast { switch id { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; case .sanjuan: sanjuan; case .falmouth: falmouth; case .auckland: auckland } }

    public static let ludington: Coast = {
        let c = SeaChart.ludington
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let entrance = p(43.9528, -86.4740), sable = p(44.0577, -86.5144), pier = p(43.95355, -86.46955)
        return Coast(id: .ludington, chart: c, entrance: entrance, station: p(43.9528, -86.4620), farLight: sable, breakwaterLight: pier,
                     lights: ChartMark.lights(.ludington, on: c),
                     towers: [p(43.9560, -86.4400), p(44.1450, -86.4050)],
                     waypoints: [entrance, p(44.0610, -86.5480)],       // off Big Sable Point
                     sites: [p(44.0322, -86.5085), p(43.9600, -86.4640), p(43.9380, -86.4590)], siteOdds: [0, 0, 1, 1, 2], headings: [335, 180, 200, 270, 300, 240],
                     landings: [entrance, p(43.7822, -86.4475), p(44.2516, -86.3510)], driveMinutes: [4, 12, 5],
                     // SOURCE: heights above water from Coast Pilot 6, chapter 11, in feet. The bluffs south of the city run 150 to 250, roughly placed.
                     farLightFeet: 106, breakwaterFeet: 55, hill: p(43.900, -86.450), hillFeet: 200,
                     // Measured roughly on a map of Lake Michigan (GUESS).
                     fetch: [110, 40, 9, 8, 9, 60, 170, 200, 110, 100, 130, 150], climate: Tuning.climate, latitude: 43.95, longitude: -86.47, joined: [[true, true], [true, true]])
    }()

    /// Lake Superior. Only weekly events are played here.
    /// SOURCE: Coast Pilot 6, chapter 13, for the lights, their heights, the station's place and Presque Isle Harbor.
    public static let marquette: Coast = {
        let c = SeaChart.marquette
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let entrance = p(46.5318, -87.3700), breakwater = p(46.53389, -87.37472), harborLight = p(46.54667, -87.37611)
        let ways = [entrance, p(46.5950, -87.3550), p(46.6250, -87.4000), p(46.7000, -87.4700), p(46.8600, -87.6500), p(46.5325, -87.3765)]      // Presque Isle, Partridge Island, Granite Point, Big Bay Point, and inside the breakwater
        return Coast(id: .marquette, chart: c, entrance: entrance, station: p(46.5450, -87.3785), farLight: harborLight, breakwaterLight: breakwater,
                     lights: ChartMark.lights(.marquette, on: c),
                     towers: [p(46.5300, -87.4300), p(46.7300, -87.6100)],
                     waypoints: ways,
                     // GUESS: McCarty's Cove, South Beach and Little Presque Isle are all used by paddlers. How often is invented.
                     sites: [p(46.5500, -87.3790), p(46.5270, -87.3900), p(46.6380, -87.4640)], siteOdds: [0, 0, 1, 1, 2], headings: [350, 20, 45, 70, 90, 120],
                     landings: [entrance, p(46.5740, -87.3790), p(46.8290, -87.7230)], driveMinutes: [4, 7, 41],       // GUESS: the road lengths over a speed for each class of road
                     farLightFeet: 77, breakwaterFeet: 36, hill: p(46.6040, -87.4590), hillFeet: 450,      // Sugarloaf Mountain, GUESS from the elevation tiles
                     // Measured roughly on a map of Lake Superior (GUESS).
                     fetch: [230, 210, 190, 150, 40, 15, 10, 8, 8, 10, 25, 110],
                     climate: superior, latitude: 46.54, longitude: -87.38, joined: ways.map { a in ways.map { c.isClear(from: a, to: $0) } })
    }()
    /// The mouth of Chesapeake Bay. The first coast with a tide.
    /// SOURCE: Coast Pilot 3, chapter 9, for the lights, Little Creek, Lynnhaven Inlet and the bridge-tunnel. The bridge's line is from the USGS National
    /// Transportation Dataset, Virginia (public domain). Little Creek's jetties and docks are placed from the depth survey, which is a GUESS to about 100 yards.
    public static let littlecreek: Coast = {
        let c = SeaChart.littlecreek
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let entrance = p(36.9345, -76.1785), henry = p(36.92639, -76.00722), thimble = p(37.01444, -76.23972)
        // Off Cape Henry, out at sea, down the ocean beach, the middle of the bay, off Hampton Roads, off Cape Charles, the foot of its harbor channel, and off Lynnhaven.
        let ways = [entrance, p(36.955, -75.985), p(36.915, -75.930), p(36.800, -75.900), p(37.100, -76.120), p(37.005, -76.290), p(37.255, -76.070), p(37.2500, -76.0330), p(36.935, -76.090)]
        return Coast(id: .littlecreek, chart: c, entrance: entrance, station: p(36.9150, -76.1740), farLight: henry, breakwaterLight: thimble,
                     lights: ChartMark.lights(.littlecreek, on: c),
                     towers: [p(36.9080, -76.1000), p(37.2600, -75.9900)],                  // GUESS
                     waypoints: ways,
                     // GUESS: Lynnhaven Inlet, Chic's Beach and Ocean View are all used by paddlers. How often is invented.
                     sites: [p(36.9170, -76.0890), p(36.9215, -76.1260), p(36.9575, -76.2480)], siteOdds: [0, 0, 0, 1, 2], headings: [350, 20, 45, 330, 300],
                     landings: [entrance, p(36.9176, -76.0905), p(37.2630, -76.0287)], driveMinutes: [10, 9, 6],       // GUESS: road lengths over a speed for each class of road
                     // SOURCE: Coast Pilot 3, chapter 9: Cape Henry Light stands 164 feet above the water. Thimble Shoal Light: 55 feet (Light List, through its Wikipedia page).
                     // High ground: the dunes at Cape Henry. GUESS.
                     farLightFeet: 164, breakwaterFeet: 55, hill: p(36.9200, -76.0200), hillFeet: 80,
                     // Measured roughly on a map from the middle of the entrance (GUESS). The ocean is counted as 300 km.
                     fetch: [110, 25, 20, 300, 60, 8, 6, 6, 10, 30, 35, 50],
                     climate: bayMouth, latitude: 36.93, longitude: -76.18,
                     // SOURCE for the way it floods: the long axis of the fitted currents there runs 119 to 299 degrees.
                     tide: Tide("littlecreek-tide", on: c), tidePlace: ("Thimble Shoal Channel", p(36.9747, -76.1092)), floodToward: 299,
                     trestles: [[(36.9190, -76.1297), (36.9447, -76.1214), (36.9592, -76.1161), (36.9648, -76.1132)],
                                [(36.9837, -76.1054), (36.9885, -76.1043), (37.0001, -76.0995), (37.0277, -76.0881), (37.0304, -76.0862)],
                                [(37.0474, -76.0608), (37.0567, -76.0488), (37.0820, -76.0110), (37.0877, -75.9997), (37.0924, -75.9750)]].map { $0.map { p($0.0, $0.1) } },
                     joined: ways.map { a in ways.map { c.isClear(from: a, to: $0) } })
    }()
    /// Surface temperature by the bridge-tunnel, °C: mean, spread, lowest and highest, then the mean wind in knots. SOURCE: NOAA CBOFS nowcasts, 4 to 11 days a
    /// month from 2024 to 2026, at 36.96 N 76.09 W; and the wind at Norfolk naval station, every hour of 2019 to 2024 in NOAA's Integrated Surface Database.
    private static let bayMouth: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (5.4, 1.8, 1.9, 7.3, 8.5), (3.7, 1.8, 0.6, 5.8, 8.4), (7.9, 1.7, 5.1, 9.7, 8.8), (14.9, 1.5, 12.6, 16.4, 8.7), (18.4, 1.5, 16.5, 20.7, 8.1), (24.0, 1.5, 20.9, 25.4, 7.0),
        (27.0, 1.2, 24.6, 28.0, 6.5), (27.4, 0.8, 25.9, 28.5, 6.0), (26.2, 1.6, 23.5, 28.3, 7.5), (20.8, 2.1, 17.2, 22.3, 7.1), (14.7, 1.4, 11.8, 16.2, 7.6), (11.4, 0.6, 10.8, 12.3, 7.3),
    ]
    /// Surface temperature off Marquette, °C: mean, spread, lowest and highest. SOURCE: NOAA daily OISST v2.1 (public domain), the cell at 46.625 N
    /// 87.375 W, four days a month from 2016 to 2025. The winds are a GUESS, and events use the recorded weather instead.
    private static let superior: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (2.2, 0.9, 0.2, 4.3, 15), (1.6, 0.9, 0.4, 3.9, 14), (1.3, 0.7, 0.4, 3.0, 13), (1.6, 0.7, 0.2, 2.8, 12), (3.6, 1.1, 1.6, 6.0, 10), (7.5, 2.5, 4.0, 12.6, 8.5),
        (15.9, 2.5, 8.6, 19.6, 8), (18.2, 1.3, 15.6, 21.0, 8.5), (15.9, 1.7, 10.5, 19.2, 10.5), (12.0, 2.6, 6.2, 16.8, 13), (7.4, 2.1, 2.3, 11.8, 14.5), (3.9, 1.1, 1.9, 6.3, 15.5),
    ]
}
