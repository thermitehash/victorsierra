import Foundation

/// Everything about one coast that the rules need: its chart, harbor, lights, weather and launch sites.
/// Ludington's numbers must not change, or saved cases there would no longer match.
public struct Coast: @unchecked Sendable {
    public enum ID: String, Codable, Sendable { case ludington, marquette }
    public let id: ID
    public let chart: SeaChart
    public let entrance: Vec, station: Vec, farLight: Vec, breakwaterLight: Vec
    /// The lights printed on the chart.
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
    /// 1 where the lake lies to the east of the harbor, -1 where it lies to the west.
    public var seaward: Double { id == .ludington ? -1 : 1 }
    /// Back to the player's own coast, for when no case is open.
    public static func goHome() { now = ludington }
    /// Which waypoints see each other. The first two are always joined, as they were before there were more.
    let joined: [[Bool]]

    /// The coast of the case being played. Only one case is open at a time, and opening or advancing it sets this.
    public internal(set) static var now = ludington
    public static func byID(_ id: ID) -> Coast { id == .ludington ? ludington : marquette }

    public static let ludington: Coast = {
        let c = SeaChart.ludington
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let entrance = p(43.9528, -86.4740), sable = p(44.0577, -86.5144), pier = p(43.95355, -86.46955)
        return Coast(id: .ludington, chart: c, entrance: entrance, station: p(43.9528, -86.4620), farLight: sable, breakwaterLight: pier,
                     // SOURCE for the last three: their Wikipedia pages, read December 29, 2026. Little Sable Point, Manistee North Pierhead, Manitowoc Breakwater.
                     // SOURCE for Muskegon, Point Betsie and Frankfort: Coast Pilot 6, chapter 11. For the rest: Wikipedia's lists of lighthouses in
                     // Michigan and Wisconsin, which take them from the Light List: Grand Haven, Holland, White River, South Manitou, Mission Point,
                     // Milwaukee, Port Washington, Sheboygan, Kewaunee, Algoma, Sturgeon Bay canal and Green Bay.
                     lights: [sable, pier, p(43.65167, -86.53889), p(44.2517, -86.3464), p(44.09275, -87.64359),
                              p(43.22417, -86.34694), p(44.69139, -86.25528), p(44.63083, -86.25222), p(43.05694, -86.25583), p(42.77278, -86.2125), p(43.37472, -86.42444), p(45.00778, -86.09389), p(45.01833, -85.50611),
                              p(43.02694, -87.88194), p(43.38528, -87.85972), p(43.74944, -87.69278), p(44.4575, -87.49278), p(44.60694, -87.42917), p(44.79194, -87.30944), p(44.65306, -87.90139)],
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
                     lights: [harborLight, breakwater, p(46.57444, -87.37444), p(46.84333, -87.68333), p(46.72083, -87.41139), p(46.55972, -86.68)],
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
    /// Surface temperature off Marquette, °C: mean, spread, lowest and highest. SOURCE: NOAA daily OISST v2.1 (public domain), the cell at 46.625 N
    /// 87.375 W, four days a month from 2016 to 2025. The winds are a GUESS, and events use the recorded weather instead.
    private static let superior: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (2.2, 0.9, 0.2, 4.3, 15), (1.6, 0.9, 0.4, 3.9, 14), (1.3, 0.7, 0.4, 3.0, 13), (1.6, 0.7, 0.2, 2.8, 12), (3.6, 1.1, 1.6, 6.0, 10), (7.5, 2.5, 4.0, 12.6, 8.5),
        (15.9, 2.5, 8.6, 19.6, 8), (18.2, 1.3, 15.6, 21.0, 8.5), (15.9, 1.7, 10.5, 19.2, 10.5), (12.0, 2.6, 6.2, 16.8, 13), (7.4, 2.1, 2.3, 11.8, 14.5), (3.9, 1.1, 1.9, 6.3, 15.5),
    ]
}
