import Foundation

/// Real roads that land vehicles drive.
/// SOURCE: USGS National Transportation Dataset, Michigan, 12 February 2026 (public domain; roads from the US Census Bureau),
/// prd-tnm.s3.amazonaws.com/StagedProducts/Tran/Shape. Fastest way by road class. Where a vehicle starts from is a GUESS.
enum Roads {
    /// To each landing, in the order of `Landing`.
    static let ambulance = [
        way([(43.96738, -86.42990), (43.96425, -86.42993), (43.96334, -86.42930), (43.95951, -86.42921), (43.95932, -86.42866), (43.95863, -86.42845), (43.95766, -86.42849), (43.95695, -86.42934), (43.95610, -86.42935), (43.95603, -86.43411), (43.95569, -86.43650), (43.95557, -86.45906), (43.95551, -86.45924), (43.95325, -86.45920)]),
        way([(43.69780, -86.36392), (43.69996, -86.36381), (43.70002, -86.36498), (43.70093, -86.36497), (43.70095, -86.36614), (43.70321, -86.36606), (43.70377, -86.39282), (43.72432, -86.39665), (43.72768, -86.39674), (43.72981, -86.39629), (43.73219, -86.39527), (43.74609, -86.38627), (43.74919, -86.38461), (43.75126, -86.38388), (43.75403, -86.38341), (43.75933, -86.38333), (43.76147, -86.38348), (43.76153, -86.38987), (43.76186, -86.39139), (43.76295, -86.39362), (43.76341, -86.39516), (43.76354, -86.39640), (43.76320, -86.39996), (43.76321, -86.40113), (43.76383, -86.40386), (43.76733, -86.41074), (43.76885, -86.41310), (43.77044, -86.41399), (43.77083, -86.41438), (43.77149, -86.41632), (43.77320, -86.41837), (43.77352, -86.41859), (43.77552, -86.41857), (43.77611, -86.41920), (43.77638, -86.43274), (43.78087, -86.43313), (43.78086, -86.43471), (43.78124, -86.43470), (43.78124, -86.43685), (43.78065, -86.43729), (43.78102, -86.43828)]),
        way([(44.26314, -86.29454), (44.26796, -86.29857), (44.26823, -86.29898), (44.26752, -86.30325), (44.26539, -86.31247), (44.26308, -86.31605), (44.26260, -86.31616), (44.26042, -86.31596), (44.25879, -86.31720), (44.25612, -86.31832), (44.25509, -86.31946), (44.25438, -86.31972), (44.25072, -86.31982), (44.25001, -86.32057), (44.24962, -86.32149), (44.24947, -86.32249), (44.24986, -86.33868)]),
    ]
    /// The parking places at the launch sites, in the order the cases use.
    static let sites = way([(44.03209, -86.50614), (43.95979, -86.46004), (43.93849, -86.45249)])
    private static func way(_ p: [(Double, Double)]) -> [Vec] { p.map { Place.c.position(latitude: $0.0, longitude: $0.1) } }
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
        if let a = ambulance, state.messages.contains(where: { $0.line == "medicYes" || $0.line == "medicThere" }) {
            // The last stretch before the due time is the drive.
            let road = Roads.ambulance[a.landing.rawValue], drive = a.landing.driveMinutes * 60
            all.append(LandVehicle(kind: .ambulance, position: a.isThere ? road.last! : Roads.along(road, 1 - (a.due - state.clock) / drive), road: road, title: a.isThere ? "AMBULANCE WAITING" : "AMBULANCE DUE \(Clock.text(a.due))", second: a.landing.name))
        }
        // Nobody tells the station where the deputy is until County calls back about the car.
        if let site = launchSite, !state.messages.contains(where: { ["family", "safe", "wasHome"].contains($0.line) }) {
            all.append(LandVehicle(kind: .deputy, position: Roads.sites[site], road: [], title: "DEPUTY", second: "Found the car here"))
        }
        return all
    }
    /// The launch site County named, once it has.
    private var launchSite: Int? { state.evidence.lazy.compactMap { e -> Int? in if case .launched(let at, _) = e { return Truth.sites.firstIndex(of: at) }; return nil }.last }
}
