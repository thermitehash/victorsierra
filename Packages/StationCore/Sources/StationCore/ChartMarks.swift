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
    /// The zoom from which a name shows, or the lettering of a small light.
    public let zoom: Double?
    /// "left" when the name ends at the place, not begins there.
    public let side: String?
    /// Where the name starts, right and down from the place, when it isn't the usual spot.
    public let offset: [Double]?
    /// A light's height above the water, and what it looks like by day.
    public let feet: Double?, looks: String?
    /// What a light shows. A lighthouse that has none stands dark.
    public let lamp: Lamp?, horn: Horn?
    /// True where only the printed mark is drawn, because the tower isn't there.
    public let isAway: Bool?
    /// True where a point's own name is printed at the same spot, so only what the light shows is added.
    public let isNamed: Bool?
    /// The picture a small light on a breakwater, pier or jetty shares with others that look like it.
    public let tower: String?
    public let source: String

    /// A small light stands close to others, so it glows less, and its flare and lettering come in closer. SOURCE: most are seen from 4 to 7 nautical miles (Light List).
    public var isSmall: Bool { tower != nil }

    /// The lettering beside the mark, and the zoom from which it shows. A light's is its name and what it shows, in the short form of a printed chart.
    public var lettering: String? {
        guard kind == .light else { return label }
        let lines = [isNamed == true ? nil : name.hasSuffix(" Light") ? String(name.dropLast(6)) : name, short].compactMap { $0 }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
    public var showsFrom: Double? { kind == .light && !isSmall ? 2.5 : zoom }
    /// "Iso G 6s 55ft HORN". Nil when the tower is dark.
    public var short: String? { lamp.map { l in [l.short, feet.map { "\(Int($0))ft" }, horn == nil ? nil : "HORN"].compactMap { $0 }.joined(separator: " ") } }

    private struct File: Decodable { let marks: [ChartMark] }
    private static let ludington = read(.ludington), marquette = read(.marquette), littlecreek = read(.littlecreek), sanjuan = read(.sanjuan), falmouth = read(.falmouth), auckland = read(.auckland)
    private static func read(_ c: Coast.ID) -> [ChartMark] {
        guard let u = Bundle.module.url(forResource: "\(c.rawValue)-marks", withExtension: "json"), let d = try? Data(contentsOf: u) else { fatalError("The marks of \(c.rawValue) are missing from the app") }
        do { return try JSONDecoder().decode(File.self, from: d).marks } catch { fatalError("The marks of \(c.rawValue) can't be read: \(error)") }
    }
    public static func all(_ c: Coast.ID) -> [ChartMark] { switch c { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; case .sanjuan: sanjuan; case .falmouth: falmouth; case .auckland: auckland } }
    /// The places of a coast's lights on its chart.
    static func lights(_ c: Coast.ID, on chart: SeaChart) -> [Vec] { all(c).filter { $0.kind == .light }.map { chart.position(latitude: $0.latitude, longitude: $0.longitude) } }
}
