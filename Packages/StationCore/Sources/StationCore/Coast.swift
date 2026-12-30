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
    let landings: [Vec]
    /// What someone in the water can recognize: the far light and the breakwater light, in feet above the water, and high ground.
    let farLightFeet: Double, breakwaterFeet: Double, hill: Vec, hillFeet: Double
    /// Open water upwind, km, for every 30 degrees of wind direction from north.
    let fetch: [Double]
    let climate: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)]
    let latitude: Double, longitude: Double
    /// Which waypoints see each other. The first two are always joined, as they were before there were more.
    let joined: [[Bool]]

    /// The coast of the case being played. Only one case is open at a time, and opening or advancing it sets this.
    public internal(set) static var now = ludington
    public static func byID(_ id: ID) -> Coast { id == .ludington ? ludington : marquette }

    public static let ludington: Coast = {
        let c = SeaChart.ludington
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let entrance = p(43.9528, -86.4740), sable = p(44.0577, -86.5144), pier = p(43.9536, -86.4694)
        return Coast(id: .ludington, chart: c, entrance: entrance, station: p(43.9528, -86.4620), farLight: sable, breakwaterLight: pier,
                     // SOURCE for the last three: their Wikipedia pages, read December 29, 2026. Little Sable Point, Manistee North Pierhead, Manitowoc Breakwater.
                     lights: [sable, pier, p(43.65167, -86.53889), p(44.2517, -86.3464), p(44.09275, -87.64359)],
                     towers: [p(43.9560, -86.4400), p(44.1450, -86.4050)],
                     waypoints: [entrance, p(44.0610, -86.5480)],       // off Big Sable Point
                     sites: [p(44.0322, -86.5085), p(43.9600, -86.4640), p(43.9380, -86.4590)], siteOdds: [0, 0, 1, 1, 2], headings: [335, 180, 200, 270, 300, 240],
                     landings: [entrance, p(43.7822, -86.4475), p(44.2516, -86.3510)],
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
        let ways = [entrance, p(46.5950, -87.3550), p(46.6250, -87.4000), p(46.7000, -87.4700), p(46.8600, -87.6500)]      // Presque Isle, Partridge Island, Granite Point, Big Bay Point
        return Coast(id: .marquette, chart: c, entrance: entrance, station: p(46.5450, -87.3785), farLight: harborLight, breakwaterLight: breakwater,
                     lights: [harborLight, breakwater, p(46.57444, -87.37444), p(46.84333, -87.68333), p(46.72083, -87.41139), p(46.55972, -86.68)],
                     towers: [p(46.5300, -87.4300), p(46.7300, -87.6100)],
                     waypoints: ways,
                     // GUESS: McCarty's Cove, the beach by Presque Isle Park and Little Presque Isle are all used by paddlers. How often is invented.
                     sites: [p(46.5500, -87.3790), p(46.5760, -87.3920), p(46.6380, -87.4640)], siteOdds: [0, 0, 1, 1, 2], headings: [350, 20, 45, 70, 90, 120],
                     landings: [entrance, p(46.5740, -87.3790), p(46.8290, -87.7230)],
                     farLightFeet: 77, breakwaterFeet: 36, hill: p(46.6040, -87.4590), hillFeet: 450,      // Sugarloaf Mountain, GUESS from the elevation tiles
                     // Measured roughly on a map of Lake Superior (GUESS).
                     fetch: [230, 210, 190, 150, 40, 15, 10, 8, 8, 10, 25, 110],
                     climate: superior, latitude: 46.54, longitude: -87.38, joined: ways.map { a in ways.map { c.isClear(from: a, to: $0) } })
    }()
    /// Surface temperature of Lake Superior near shore, °C, and usual wind. GUESS: rounded from the well-known yearly run, 2 to 4 in spring and a peak near 15 in August.
    private static let superior: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (2.5, 0.8, 0.5, 4, 15), (1.2, 0.8, 0.2, 3, 14), (1.2, 0.8, 0.2, 3, 13), (2.2, 0.8, 1, 4, 12), (4.0, 1.2, 2.5, 7, 10), (7.5, 2.2, 4, 12.5, 8.5),
        (13.0, 2.8, 6.5, 18.5, 8), (15.5, 2.6, 8, 20, 8.5), (13.5, 2.2, 7.5, 17.5, 10.5), (9.5, 1.6, 6, 12.5, 13), (6.0, 1.2, 4, 8.5, 14.5), (4.0, 0.9, 2.5, 6, 15.5),
    ]
}
