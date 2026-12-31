import Foundation

/// Real roads that land vehicles drive.
/// SOURCE: USGS National Transportation Dataset, Michigan, 12 February 2026 (public domain; roads from the US Census Bureau),
/// prd-tnm.s3.amazonaws.com/StagedProducts/Tran/Shape. Fastest way by road class. Where a vehicle starts from is a GUESS.
enum Roads {
    /// To each landing, in the order of `Landing`, on the coast being played.
    static var ambulance: [[Vec]] { switch Coast.now.id { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek } }
    private static let ludington = [
        way([(43.96738, -86.42990), (43.96425, -86.42993), (43.96334, -86.42930), (43.95951, -86.42921), (43.95932, -86.42866), (43.95863, -86.42845), (43.95766, -86.42849), (43.95695, -86.42934), (43.95610, -86.42935), (43.95603, -86.43411), (43.95569, -86.43650), (43.95557, -86.45906), (43.95551, -86.45924), (43.95325, -86.45920)]),
        way([(43.69780, -86.36392), (43.69996, -86.36381), (43.70002, -86.36498), (43.70093, -86.36497), (43.70095, -86.36614), (43.70321, -86.36606), (43.70377, -86.39282), (43.72432, -86.39665), (43.72768, -86.39674), (43.72981, -86.39629), (43.73219, -86.39527), (43.74609, -86.38627), (43.74919, -86.38461), (43.75126, -86.38388), (43.75403, -86.38341), (43.75933, -86.38333), (43.76147, -86.38348), (43.76153, -86.38987), (43.76186, -86.39139), (43.76295, -86.39362), (43.76341, -86.39516), (43.76354, -86.39640), (43.76320, -86.39996), (43.76321, -86.40113), (43.76383, -86.40386), (43.76733, -86.41074), (43.76885, -86.41310), (43.77044, -86.41399), (43.77083, -86.41438), (43.77149, -86.41632), (43.77320, -86.41837), (43.77352, -86.41859), (43.77552, -86.41857), (43.77611, -86.41920), (43.77638, -86.43274), (43.78087, -86.43313), (43.78086, -86.43471), (43.78124, -86.43470), (43.78124, -86.43685), (43.78065, -86.43729), (43.78102, -86.43828)]),
        way([(44.26314, -86.29454), (44.26796, -86.29857), (44.26823, -86.29898), (44.26752, -86.30325), (44.26539, -86.31247), (44.26308, -86.31605), (44.26260, -86.31616), (44.26042, -86.31596), (44.25879, -86.31720), (44.25612, -86.31832), (44.25509, -86.31946), (44.25438, -86.31972), (44.25072, -86.31982), (44.25001, -86.32057), (44.24962, -86.32149), (44.24947, -86.32249), (44.24986, -86.33868)]),
    ]
    /// From the hospital on West Baraga Avenue. The harbor road stops where it passes the boat basin.
    private static let marquette = [
        way([(46.53989, -87.40729), (46.53963, -87.40718), (46.53995, -87.40656), (46.53897, -87.40504), (46.53842, -87.40320), (46.53822, -87.39862), (46.53767, -87.39614), (46.53785, -87.39539), (46.53864, -87.39433), (46.54321, -87.39285), (46.54298, -87.39149), (46.54359, -87.39110), (46.54410, -87.39006), (46.54448, -87.38299), (46.54492, -87.38036), (46.54531, -87.38007), (46.54524, -87.37959)], on: .marquette),
        way([(46.53989, -87.40729), (46.53963, -87.40718), (46.54058, -87.40527), (46.54144, -87.40500), (46.54116, -87.40313), (46.54209, -87.40282), (46.54179, -87.40065), (46.54425, -87.39987), (46.54392, -87.39757), (46.54582, -87.39695), (46.55315, -87.39683), (46.55413, -87.39633), (46.57127, -87.39614), (46.57129, -87.39339), (46.57329, -87.39349), (46.57547, -87.39320)], on: .marquette),
        way([(46.53989, -87.40729), (46.54058, -87.40527), (46.54144, -87.40500), (46.54116, -87.40313), (46.54209, -87.40282), (46.54179, -87.40065), (46.54425, -87.39987), (46.54485, -87.40402), (46.54683, -87.40334), (46.55692, -87.40334), (46.55786, -87.40267), (46.56025, -87.40561), (46.56300, -87.40527), (46.56736, -87.40575), (46.56914, -87.40651), (46.56913, -87.40959), (46.56972, -87.41068), (46.57004, -87.41090), (46.57031, -87.40990), (46.57181, -87.40883), (46.57384, -87.42100), (46.57752, -87.42356), (46.57871, -87.42602), (46.58044, -87.42754), (46.58344, -87.43330), (46.58543, -87.44036), (46.58969, -87.44575), (46.59147, -87.44998), (46.59332, -87.45258), (46.59752, -87.45641), (46.60153, -87.45813), (46.60490, -87.46260), (46.60741, -87.46816), (46.61111, -87.47042), (46.61232, -87.47045), (46.61833, -87.46630), (46.62398, -87.46965), (46.62869, -87.46969), (46.63127, -87.47235), (46.63490, -87.47971), (46.63936, -87.49363), (46.64229, -87.50018), (46.65307, -87.51580), (46.66884, -87.53220), (46.67199, -87.53703), (46.67434, -87.54263), (46.67497, -87.54998), (46.67924, -87.56625), (46.68026, -87.56849), (46.68458, -87.57053), (46.69206, -87.57663), (46.70384, -87.59417), (46.70627, -87.59640), (46.71134, -87.59867), (46.72222, -87.61410), (46.73229, -87.62521), (46.75507, -87.65852), (46.76846, -87.68234), (46.77071, -87.68413), (46.78462, -87.69110), (46.78716, -87.69396), (46.79398, -87.70533), (46.79409, -87.71506), (46.79544, -87.72645), (46.79630, -87.72881), (46.79847, -87.73006), (46.80491, -87.72852), (46.81560, -87.72849), (46.81582, -87.73007), (46.82201, -87.73055), (46.82499, -87.72909), (46.82687, -87.72620)], on: .marquette),
    ]
    /// SOURCE: the same dataset, Virginia, 12 February 2026. From the hospital on Independence Boulevard, and from Cheriton for Cape Charles. GUESS for where they start.
    private static let littlecreek = [
        way([(36.86543, -76.13127), (36.86598, -76.13145), (36.86581, -76.13218), (36.87417, -76.13446), (36.87928, -76.13310), (36.88245, -76.13315), (36.89202, -76.13936), (36.89568, -76.14411), (36.90164, -76.14516), (36.90598, -76.14705), (36.90709, -76.15550), (36.90705, -76.16192), (36.90846, -76.16246), (36.91631, -76.16212), (36.91747, -76.16907), (36.91699, -76.17318), (36.91728, -76.17502), (36.91681, -76.17500)], on: .littlecreek),
        way([(36.86543, -76.13127), (36.86598, -76.13145), (36.86581, -76.13218), (36.87417, -76.13446), (36.87928, -76.13310), (36.88226, -76.13308), (36.89138, -76.13888), (36.89298, -76.14029), (36.89419, -76.14205), (36.89449, -76.14180), (36.89696, -76.13882), (36.89897, -76.13763), (36.89990, -76.13288), (36.90097, -76.13074), (36.90217, -76.12960), (36.90388, -76.12887), (36.90717, -76.11193), (36.90810, -76.10034), (36.90773, -76.09404)], on: .littlecreek),
        way([(37.28725, -75.97045), (37.28724, -75.97096), (37.28046, -75.97160), (37.27310, -75.97408), (37.27236, -75.97477), (37.27137, -75.97706), (37.26917, -76.00108), (37.26828, -76.00710), (37.26819, -76.01081), (37.26723, -76.01090), (37.26704, -76.02224)], on: .littlecreek),
    ]
    /// From the hospital along Lakeshore Drive and the state park road, which follow the beach north of the harbor to its end.
    private static let shore = way([(43.96738, -86.42990), (43.96868, -86.43006), (43.96908, -86.43054), (43.96918, -86.43118), (43.97054, -86.43110), (43.97047, -86.43935), (43.96992, -86.45944), (43.98894, -86.45938), (43.99025, -86.45971), (43.99100, -86.46015), (43.99238, -86.46156), (43.99308, -86.46278), (43.99362, -86.46427), (43.99383, -86.46734), (43.99296, -86.47252), (43.99288, -86.47417), (43.99326, -86.47607), (43.99428, -86.47787), (43.99554, -86.47884), (43.99963, -86.48031), (44.00180, -86.48173), (44.01039, -86.48918), (44.01641, -86.49596), (44.01978, -86.49922), (44.02408, -86.50259), (44.02622, -86.50398), (44.02859, -86.50495), (44.03210, -86.50576), (44.03217, -86.50674), (44.03257, -86.50740)])
    /// From the hospital to the wharf where the Dorothy Kane ties up, about four minutes.
    static let wharf = way([(43.96738, -86.42990), (43.96425, -86.42993), (43.96334, -86.42930), (43.95951, -86.42921), (43.95932, -86.42866), (43.95907, -86.42849), (43.95766, -86.42849), (43.95695, -86.42934), (43.95610, -86.42935), (43.95603, -86.43411), (43.95569, -86.43650), (43.95565, -86.43940), (43.94300, -86.43917), (43.94291, -86.44111)])
    /// The whole of it takes about ten minutes.
    static let shoreMinutes = 9.9
    /// The way to the place on it nearest to `p`, and how many minutes that takes.
    static func beach(near p: Vec) -> (road: [Vec], minutes: Double) {
        let all = length(shore), best = (20...200).min { along(shore, Double($0) / 200).distance(to: p) < along(shore, Double($1) / 200).distance(to: p) }!, share = Double(best) / 200
        var road = [shore[0]], gone = 0.0
        for (a, b) in zip(shore, shore.dropFirst()) { gone += a.distance(to: b); if gone >= share * all { break }; road.append(b) }
        return (road + [along(shore, share)], shoreMinutes * share)
    }
    /// To the airfields. Those off the edge of the data that was read are only a place.
    static func airfield(_ f: Airfield) -> [Vec] {
        switch (f, Coast.now.id) {
        case (.mason, .ludington): masonCounty
        case (.manistee, _): blacker
        case (.mason, .marquette): sawyer
        default: [f.position]
        }
    }
    private static let masonCounty = way([(43.96738, -86.42990), (43.96868, -86.43006), (43.96908, -86.43054), (43.96918, -86.43118), (43.97054, -86.43110), (43.97064, -86.41914), (43.97428, -86.41914), (43.97424, -86.39988), (43.96452, -86.39995), (43.96339, -86.40183), (43.96337, -86.40807)])
    private static let blacker = way([(44.26314, -86.29454), (44.26823, -86.29898), (44.27264, -86.27170), (44.27468, -86.26191), (44.27520, -86.25996), (44.27599, -86.25807), (44.27863, -86.25350), (44.27565, -86.24891), (44.27541, -86.24809), (44.27527, -86.24611)])
    private static let sawyer = way([(46.53989, -87.40729), (46.53963, -87.40718), (46.53738, -87.41165), (46.53656, -87.41582), (46.53652, -87.41707), (46.53517, -87.41712), (46.53252, -87.41815), (46.53162, -87.41809), (46.52924, -87.41692), (46.52817, -87.41668), (46.52451, -87.41710), (46.52335, -87.41687), (46.51570, -87.41323), (46.51311, -87.41328), (46.51172, -87.41378), (46.51083, -87.41467), (46.51013, -87.41581), (46.50868, -87.42011), (46.50713, -87.42589), (46.50637, -87.42700), (46.50564, -87.42740), (46.50472, -87.42737), (46.50413, -87.42704), (46.50073, -87.42400), (46.49994, -87.42303), (46.49755, -87.41744), (46.49476, -87.41378), (46.49318, -87.41299), (46.48802, -87.41495), (46.47928, -87.41755), (46.47404, -87.42232), (46.46924, -87.42461), (46.46330, -87.42548), (46.45443, -87.42562), (46.45226, -87.42526), (46.44998, -87.42445), (46.42332, -87.41102), (46.41506, -87.40712), (46.41229, -87.40679), (46.39059, -87.40714), (46.37611, -87.40793), (46.35544, -87.40741), (46.35488, -87.40205), (46.35414, -87.40035), (46.35404, -87.39924)], on: .marquette)
    /// The parking places at the launch sites, in the order the cases use.
    static var sites: [Vec] { switch Coast.now.id { case .ludington: ludingtonSites; case .marquette: marquetteSites; case .littlecreek: littlecreekSites } }
    private static let littlecreekSites = way([(36.91130, -76.08298), (36.91697, -76.12492), (36.95420, -76.25136)], on: .littlecreek)
    private static let marquetteSites = way([(46.54927, -87.38107), (46.52670, -87.39150), (46.63127, -87.47235)], on: .marquette)
    private static let ludingtonSites = way([(44.03209, -86.50614), (43.95979, -86.46004), (43.93849, -86.45249)])
    private static func way(_ p: [(Double, Double)], on coast: Coast.ID = .ludington) -> [Vec] { let c = Coast.byID(coast).chart; return p.map { c.position(latitude: $0.0, longitude: $0.1) } }
    static func length(_ p: [Vec]) -> Double { zip(p, p.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }
    /// The place a share of the way along.
    static func along(_ p: [Vec], _ share: Double) -> Vec {
        var left = length(p) * min(max(share, 0), 1)
        for (a, b) in zip(p, p.dropFirst()) { let d = a.distance(to: b); if left <= d, d > 0 { return a + (b - a) * (left / d) }; left -= d }
        return p.last!
    }
}

/// Something on land the station has been told about. It is drawn where it should be by now, not where it is.
public struct LandVehicle: Equatable, Sendable {
    public enum Kind: Sendable { case ambulance, deputy }
    public let kind: Kind, position: Vec, road: [Vec], title: String, second: String
}

extension Game {
    /// From County's calls only.
    public var landVehicles: [LandVehicle] {
        guard !isClosed else { return [] }
        var all: [LandVehicle] = []
        /// One on its way, or there. The last stretch before the due time is the drive.
        func add(_ road: [Vec], _ due: Double, _ minutes: Double, there: Bool? = nil, two: Bool = false, _ place: String) {
            let isThere = there ?? (state.clock >= due), who = two ? "2 AMBULANCES" : "AMBULANCE"
            all.append(LandVehicle(kind: .ambulance, position: isThere ? road.last! : Roads.along(road, 1 - (due - state.clock) / (minutes * 60)), road: road, title: isThere ? "\(who) WAITING" : "\(who) DUE \(Clock.text(due))", second: place))
        }
        func heard(_ lines: String..., since: Double = 0) -> Bool { state.messages.contains { $0.time >= since && lines.contains($0.line) } }
        let s = state.flight, home = Landing.ludington
        if let a = ambulance {
            if heard("medicYes", "medicThere", "staged") { add(Roads.ambulance[a.landing.rawValue], a.due, a.landing.driveMinutes, there: a.isThere, a.landing.name) }
        } else if state.kind == .ice {
            // County sends two to the beach, as near as the road goes to where the ice was first reported.
            if let at = s?.staged, heard("staged"), let p = s?.known.first?.position { let b = Roads.beach(near: p); add(b.road, at + (5.5 + b.minutes) * 60, b.minutes, two: true, "At the beach") }
        } else if let due = s?.early {
            if heard("medicYes", "staged") || s!.used.contains("noAmbulance") { let atWharf = state.kind == .tug; add(atWharf ? Roads.wharf : Roads.ambulance[0], due, home.driveMinutes, atWharf ? "At the wharf" : home.name) }
        } else if let q = state.queue.first(where: { $0.tag == "docked" }), heard("medicYes") {
            // 29500 is at the dock with the first ones found, waiting for it.
            add(Roads.ambulance[0], q.time - 120, home.driveMinutes, home.name)
        }
        if let l = s?.lift, let f = l.goal, let due = l.medic, heard("liftCountyYes", "liftSectorYes", "liftWaits", since: due - (f.ambulanceMinutes + 0.6) * 60) { add(Roads.airfield(f), due, f.driveMinutes, f.name) }
        // Nobody tells the station where the deputy is until County calls back about the car.
        if let site = launchSite, !state.messages.contains(where: { ["family", "safe", "wasHome"].contains($0.line) }) {
            all.append(LandVehicle(kind: .deputy, position: Roads.sites[site], road: [], title: "DEPUTY", second: "Found the car here"))
        }
        return all
    }
    /// The launch site County named, once it has.
    private var launchSite: Int? { state.evidence.lazy.compactMap { e -> Int? in if case .launched(let at, _) = e { return Truth.sites.firstIndex(of: at) }; return nil }.last }
}
