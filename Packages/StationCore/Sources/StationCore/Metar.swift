import Foundation

/// An airport's weather report, made by a machine beside its runway. It tells what the weather was there, at that minute.
///
/// SOURCE for the form, the steps each number is rounded to and when a special report goes out: Federal Meteorological Handbook No. 1 (FCM-H1-2019).
/// SOURCE for AO2, and for what an automated station can't tell: FAA Order JO 7900.5E.
public struct Metar: Equatable, Sendable, Identifiable {
    public enum Category: String, Sendable { case vfr = "VFR", mvfr = "MVFR", ifr = "IFR", lifr = "LIFR" }
    public let station: WeatherStation
    /// Seconds after midnight on the day of the case.
    public let time: Double
    /// "KLDM 141855Z AUTO 24012KT 8SM SCT045 24/17 A2994 RMK AO2"
    public let raw: String
    /// The same in plain words.
    public let wind: String, sky: String, sight: String, temperature: String
    /// The short form for the chart: "OVC003 1/2SM".
    public let short: String
    public let category: Category
    public var id: String { station.code }
}

public struct WeatherStation: Equatable, Sendable {
    public let code: String, name: String, latitude: Double, longitude: Double
    /// Minutes past the hour when it reports.
    let minutes: [Int]
    /// One that reports once an hour sends a special report when the weather changes a lot. The others report often enough.
    var isHourly: Bool { minutes.count == 1 }
    /// It can tell a thunderstorm.
    let hearsThunder: Bool, isAuto: Bool
    /// Whether this is the airport that low cloud closes in the sick sailor's case.
    let isNearHarbor: Bool
    public var position: Vec { SeaChart.now.position(latitude: latitude, longitude: longitude) }

    /// SOURCES: places from airnav.com. Mason County has an AWOS-3P, which can't tell thunder, and Manistee an AWOS-3PT, which can (airnav.com/airport/KLDM).
    /// Mason County's reports come at 15, 35 and 55 past (flightaware.com, December 31, 2026). Manistee's, Sawyer's and Norfolk's minutes are each read
    /// from one real report at tgftp.ncep.noaa.gov: 1756Z, 0638Z and 1651Z. GUESS: Sawyer's come every 20 minutes, and it can't tell thunder.
    static let ludington = [WeatherStation(code: "KLDM", name: "Mason County Airport", latitude: 43.9625, longitude: -86.4079, minutes: [15, 35, 55], hearsThunder: false, isAuto: true, isNearHarbor: true),
                            WeatherStation(code: "KMBL", name: "Manistee Airport", latitude: 44.2725, longitude: -86.2469, minutes: [56], hearsThunder: true, isAuto: true, isNearHarbor: false)]
    static let marquette = [WeatherStation(code: "KSAW", name: "Sawyer Airport", latitude: 46.3536, longitude: -87.3954, minutes: [18, 38, 58], hearsThunder: false, isAuto: true, isNearHarbor: false)]
    static let littlecreek = [WeatherStation(code: "KORF", name: "Norfolk Airport", latitude: 36.8946, longitude: -76.2012, minutes: [51], hearsThunder: true, isAuto: false, isNearHarbor: false)]
    public static func all(_ c: Coast.ID) -> [WeatherStation] { switch c { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; default: Coast.byID(c).event!.reports } }
}

extension Game {
    /// The newest report from each airport on this chart. GUESS: it takes two minutes to come out.
    public var metars: [Metar] { metars(by: clock) }
    /// The newest that were out at some moment, now or in the past.
    public func metars(by t: Double) -> [Metar] { let s = sky; return WeatherStation.all(state.coast ?? .ludington).map { metar($0, s, by: min(t, clock) - 120) } }

    private func metar(_ a: WeatherStation, _ sky: Sky, by t: Double) -> Metar {
        let hour = (t / 3600).rounded(.down) * 3600
        let times = [hour - 3600, hour].flatMap { h in a.minutes.map { h + Double($0) * 60 } }.filter { $0 <= t }, due = times.last!
        var last = Air(a, sky, due), at = due, isSpecial = false
        if a.isHourly { for m in stride(from: due + 300, through: t, by: 300) { let n = Air(a, sky, m); if n.isNews(after: last) { last = n; at = m; isSpecial = true } } }
        return last.report(a, state.weather, at, isSpecial: isSpecial)
    }
}

/// The air over one airport at one moment, as its instruments measure it.
struct Air {
    let knots: Double, from: Double, miles: Double, rain: Int, isThunder: Bool, isSnow: Bool, layers: [(cover: String, feet: Int)], isFog: Bool, celsius: Double, dew: Double, inches: Double

    /// Usual air temperature for each month, Celsius. GUESS, near the published normals.
    private static let usual: [Coast.ID: [Double]] = [.ludington: [-4, -3.5, 1, 7, 13, 18.5, 21, 20.5, 16.5, 10, 4, -1.5], .marquette: [-8, -7.5, -3, 4, 11.5, 17, 19.5, 18.5, 14, 7, 0.5, -5],
                                                      .littlecreek: [5.5, 6.5, 10, 15.5, 20, 24.5, 27, 26, 23, 17, 12, 7.5]]

    init(_ a: WeatherStation, _ sky: Sky, _ t: Double) {
        let p = Coast.byID(sky.coast).chart.position(latitude: a.latitude, longitude: a.longitude), w = sky.weather, day = Double(w.day) + 40 * Double(w.month)
        // A small wobble of its own for every report.
        func wobble(_ k: Double) -> Double { sky.noise(Vec(t / 5400 + k * 37, a.latitude * 91 + k)) * 2 - 1 }
        let when = sky.when(p, t); var thunder = false, dBZ = sky.rain(p, t).dBZ, low: Int?, sight = w.visibilityNM * Unit.nm / 1609.344
        if case .line(let at) = sky.scene {
            let x = sky.ahead(p, t, of: at); thunder = x < 3000 && x > -25_000 && dBZ > 35
        }
        if case .lowCloud(let closes) = sky.scene {
            // SOURCE: Sector says the one by the harbor goes below minimums then, and that the other stays open. GUESS for the heights before it.
            let left = (closes - t) / 60
            low = a.isNearHarbor ? (left <= 0 ? 200 : Int(300 + min(left, 90) * 12)) : Int(1100 + 200 * wobble(1)); if a.isNearHarbor, left <= 0 { sight = 0.5; dBZ = max(dBZ, 22) } else if a.isNearHarbor, left < 30 { sight = min(sight, 2) }
        }
        // GUESS: over land the wind is a fifth weaker than out on the water.
        knots = max(w.windKnots(when) * 0.8 + wobble(2) * 1.5, 0); from = w.windFrom(when) + wobble(3) * 12
        let g = sky.fog(p); isFog = g > 0.5 || low == 200
        if g > 0.5 { sight = min(sight, sight * (2 - g)); low = 100 } else if sky.scene == .fog { sight = 3 + 7 * (1 - g) }
        // SOURCE: FMH-1, table 8-1: light to 0.10 inch an hour and heavy past 0.30. NOAA JetStream: about 30 and 38 dBZ.
        rain = dBZ < 18 ? 0 : dBZ < 30 ? 1 : dBZ < 38 ? 2 : 3; isThunder = thunder
        if rain == 3 { sight = min(sight, 1.5) } else if rain == 2 { sight = min(sight, 4) }
        miles = sight
        let hour = (t / 3600).truncatingRemainder(dividingBy: 24)
        // Warmest about four in the afternoon. GUESS.
        var c = (Self.usual[sky.coast] ?? Coast.byID(sky.coast).event!.airC)[w.month - 1] + 5 * (sky.scene == .fair ? 1 : 0.5) * cos((hour - 16) / 24 * 2 * .pi) + sky.noise(Vec(day, 3)) * 5 - 2.5
        if thunder { c -= 7 }
        celsius = c; isSnow = c <= 0.5
        dew = isFog ? c : rain > 0 ? c - 1.2 : low != nil ? c - 2 : c - 2 - min(sight, 10) * 0.7 - 1.5 * (1 + wobble(4))
        // GUESS: lower with bad weather.
        inches = (sky.scene == .fair ? 30.12 : sky.scene == .fog ? 30.05 : 29.78) + 0.12 * (sky.noise(Vec(day, 9)) * 2 - 1) + 0.03 * wobble(5)

        // An automated station looks straight up with a laser, and no higher than 12,000 feet.
        let seen = sky.cloud(p, t); var l: [(String, Int)] = []
        if let low { l = [(isFog && g > 0.5 ? "VV" : "OVC", low)] }
        else if isThunder || rain == 3 { l = [("BKN", 2500), ("OVC", 5000)] }
        else if seen.top < 7000 || rain > 0, seen.amount > 0.08 || rain > 0 {
            let k = max(seen.amount, rain > 0 ? 0.7 : 0), base = 3500 + 1500 * sky.noise(Vec(day, 5)) - (rain > 0 ? 1200 : 0); l = [(k < 0.3 ? "FEW" : k < 0.55 ? "SCT" : k < 0.9 ? "BKN" : "OVC", Int(base))]
        }
        layers = l.map { (cover: $0.0, feet: Self.height($0.1)) }
    }

    /// SOURCE: FMH-1, table 9-7.
    private static func height(_ f: Int) -> Int { let s = f <= 5000 ? 100 : f <= 10_000 ? 500 : 1000; return Int((Double(f) / Double(s)).rounded()) * s }
    /// SOURCE: FMH-1, table 6-1, with the 10 that real reports give for anything farther. Between two steps the lower one is told.
    private static let steps: [(Double, String)] = [(0.25, "1/4"), (0.5, "1/2"), (0.75, "3/4"), (1, "1"), (1.25, "1 1/4"), (1.5, "1 1/2"), (1.75, "1 3/4"), (2, "2"), (2.5, "2 1/2"), (3, "3"), (4, "4"), (5, "5"), (6, "6"), (7, "7"), (8, "8"), (10, "10")]
    private var step: (Double, String) { Self.steps.last { $0.0 <= miles + 0.01 } ?? (0, "M1/4") }
    var ceiling: Int? { layers.first { ["BKN", "OVC", "VV"].contains($0.cover) }?.feet }

    /// How far one sees, as airports outside the United States tell it: in metres, and 9999 from 10 km. SOURCE: docs.mavis.metoffice.gov.uk/guidance/metar-decode.
    /// GUESS for the steps, which that page doesn't give: 50 metres up to 800, 100 up to 5,000, then whole kilometres, always down.
    private var metres: Int { let m = Int(step.0 * 1609.344), s = m < 800 ? 50 : m < 5000 ? 100 : 1000; return m >= 10_000 ? 9999 : m / s * s }
    /// SOURCE: weather.gov/zme/safety_cigvis.
    var category: Metar.Category {
        let c = ceiling ?? 99_999, m = step.0
        return c < 500 || m < 1 ? .lifr : c < 1000 || m < 3 ? .ifr : c <= 3000 || m <= 5 ? .mvfr : .vfr
    }
    /// SOURCE: FMH-1, 2.5.2: thunder starting or ending, sight passing 3, 2 or 1 miles, a ceiling passing 3,000, 1,500, 1,000 or 500 feet, and a wind shift.
    func isNews(after b: Air) -> Bool {
        func past(_ marks: [Double], _ x: Double, _ y: Double) -> Bool { marks.contains { (x < $0) != (y < $0) } }
        return isThunder != b.isThunder || past([3, 2, 1], step.0, b.step.0) || past([3000, 1500, 1000, 500], Double(ceiling ?? 99_999), Double(b.ceiling ?? 99_999))
            || knots >= 10 && b.knots >= 10 && abs(angleDifference(from, b.from)) >= 45
    }

    func report(_ a: WeatherStation, _ w: Weather, _ t: Double, isSpecial: Bool) -> Metar {
        func two(_ n: Int) -> String { String(format: "%02d", n) }
        // Local time there is four hours behind in summer and five in winter, as in `Weather.daylight`.
        let utc = t + (-Coast.now.utc(w.month)) * 3600, days = Int((utc / 86400).rounded(.down)), stamp = "\(two(Game.date(w, days).day))\(Clock.text(utc - Double(days) * 86400))Z"
        let speed = Int(knots.rounded()), isCalm = speed < 3, gust = Int((knots * 1.45).rounded()), gusts = speed >= 14 && gust - speed >= 6
        let ten = Int((normalizedDegrees(from) / 10).rounded()) * 10, way = ten == 0 ? 360 : ten
        let blow = isCalm ? "00000KT" : "\(String(format: "%03d", way))\(two(speed))\(gusts ? "G\(gust)" : "")KT"
        let abroad = Script.isAbroad(Coast.now.id), sees = abroad ? String(format: "%04d", metres) : "\(step.1)SM"
        var weather: [String] = []
        if rain > 0 { weather.append(["", "-", "", "+"][rain] + (isThunder && a.hearsThunder ? "TS" : "") + (isSnow ? "SN" : "RA")) } else if isThunder, a.hearsThunder { weather.append("TS") }
        // SOURCE: FMH-1, 8.3.2: fog under five eighths of a mile, and mist from there to seven.
        // Outside the United States fog is less than 1,000 metres, and mist up to 5,000. GUESS, from memory of the international rules.
        if abroad { if metres < 1000 { weather.append("FG") } else if metres <= 5000, rain < 3 { weather.append(celsius - dew < 3 ? "BR" : "HZ") } } else if step.0 < 0.625 { weather.append("FG") } else if step.0 < 7, rain < 3 { weather.append(celsius - dew < 3 ? "BR" : "HZ") }
        let clouds = layers.map { "\($0.cover)\(String(format: "%03d", $0.feet / 100))" }, sky = clouds.isEmpty ? (abroad ? "NSC" : "CLR") : clouds.joined(separator: " ")
        func degrees(_ c: Double) -> String { let n = Int(c.rounded()); return (c < 0 && (n < 0 || c > -0.5) ? "M" : "") + two(abs(n)) }
        var parts: [String] = isSpecial ? ["SPECI", a.code, stamp] : [a.code, stamp]; if a.isAuto { parts.append("AUTO") }
        parts += [blow, sees]; parts += weather; parts += [sky, degrees(celsius) + "/" + degrees(min(dew, celsius)), abroad ? String(format: "Q%04d", Int(inches * 33.8639)) : "A\(Int((inches * 100).rounded()))"]; if !abroad { parts.append("RMK AO2") }
        let raw = parts.joined(separator: " ")

        let named = Game.points[Game.point(Double(way))], names = ["FEW": "A few clouds at", "SCT": "Scattered clouds at", "BKN": "Broken clouds at", "OVC": "Overcast at", "VV": "Sky hidden. You can see up"]
        func comma(_ n: Int) -> String { n >= 1000 ? "\(n / 1000),\(String(format: "%03d", n % 1000))" : "\(n)" }
        let falls: String? = rain > 0 ? ["", "Light ", "", "Heavy "][rain] + (isSnow ? "snow" : "rain") : nil
        let seen = abroad ? (metres == 9999 ? "10 km or more" : metres < 1000 ? "\(metres) metres" : "\(String(format: metres % 1000 == 0 ? "%.0f" : "%.1f", Double(metres) / 1000)) km") : step.0 == 0 ? "less than 1/4 mile" : "\(step.1) mile\(step.0 > 1 ? "s" : "")" + (step.0 == 10 ? " or more" : "")
        var extra: [String] = isThunder && a.hearsThunder ? ["Thunderstorm"] : []; if let falls { extra.append(falls) }
        if weather.last == "FG" { extra.append("Fog") } else if weather.last == "BR" { extra.append("Mist") } else if weather.last == "HZ" { extra.append("Haze") }
        let list = extra.enumerated().map { i, s in i == 0 ? s.prefix(1).uppercased() + s.dropFirst() : s.lowercased() }.joined(separator: ", ")
        return Metar(station: a, time: t, raw: raw, wind: isCalm ? "Calm" : "\(named) \(speed) kt" + (gusts ? ", gusts \(gust)" : ""),
                     sky: layers.isEmpty ? "No cloud below 12,000 feet" : layers.map { names[$0.cover]! + " \(comma($0.feet)) feet" }.joined(separator: ". "),
                     sight: "Visibility \(seen)" + (list.isEmpty ? "" : ". \(list)"), temperature: abroad ? "\(Int(celsius.rounded()))°C" : "\(Int((celsius * 9 / 5 + 32).rounded()))°F",
                     short: "\(clouds.first { !$0.hasPrefix("FEW") && !$0.hasPrefix("SCT") } ?? clouds.first ?? (abroad ? "NSC" : "CLR")) \(sees)", category: category)
    }
}
