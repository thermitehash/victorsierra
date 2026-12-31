import Foundation

/// Something printed on the chart besides the ground and the depths: a light or a name. Each is kept as data, with its place, what is known about it
/// and where that comes from, in `<coast>-marks.json`. The app draws them, always at one size. A new coast needs only its own file.
public struct ChartMark: Decodable, Sendable, Identifiable, Equatable {
    /// `town`, `point` and `area` are names, and an `airport` has a small sign of its own before its name. A name stands beside its place, but an area's is centered on it.
    public enum Kind: String, Decodable, Sendable { case light, town, point, area, airport }
    public let id: String, kind: Kind
    /// What it is called in full.
    public let name: String
    /// What the chart says, if anything. It can have two lines.
    public let label: String?
    public let latitude: Double, longitude: Double
    /// The zoom from which a name shows.
    public let zoom: Double?
    /// "left" when the name ends at the place, not begins there.
    public let side: String?
    /// Where the name starts, right and down from the place, when it isn't the usual spot.
    public let offset: [Double]?
    /// A light's height above the water, and what it looks like by day.
    public let feet: Double?, looks: String?
    public let source: String

    private struct File: Decodable { let marks: [ChartMark] }
    private static let ludington = read(.ludington), marquette = read(.marquette), littlecreek = read(.littlecreek)
    private static func read(_ c: Coast.ID) -> [ChartMark] {
        guard let u = Bundle.module.url(forResource: "\(c.rawValue)-marks", withExtension: "json"), let d = try? Data(contentsOf: u) else { fatalError("The marks of \(c.rawValue) are missing from the app") }
        do { return try JSONDecoder().decode(File.self, from: d).marks } catch { fatalError("The marks of \(c.rawValue) can't be read: \(error)") }
    }
    public static func all(_ c: Coast.ID) -> [ChartMark] { switch c { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek } }
    /// The places of a coast's lights on its chart.
    static func lights(_ c: Coast.ID, on chart: SeaChart) -> [Vec] { all(c).filter { $0.kind == .light }.map { chart.position(latitude: $0.latitude, longitude: $0.longitude) } }
}
