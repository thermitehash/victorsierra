import SwiftUI
import StationCore

/// The flags on the picture that `tools/flags/make_year.py` draws, cut out and packed by `tools/flags/pack_year.py`.
@MainActor struct YearArt {
    /// The size the places are measured in. The picture itself is finer.
    static let size = CGSize(width: 1600, height: 736)
    static let ship = Image(uiImage: Art.load("year-ship", "jpg"))
    /// Every flag's own small picture and where it hangs, in the order they are hoisted.
    static let flags: [(at: CGRect, image: Image)] = {
        guard let u = Bundle.main.url(forResource: "year-flags", withExtension: "json"), let d = try? Data(contentsOf: u), let all = try? JSONDecoder().decode([[Double]].self, from: d), let sheet = Art.load("year-flags", "png").cgImage else { return [] }
        return all.compactMap { n in
            guard n.count == 8, let c = sheet.cropping(to: CGRect(x: n[4], y: n[5], width: n[6], height: n[7])) else { return nil }
            return (CGRect(x: n[0], y: n[1], width: n[2], height: n[3]), Image(decorative: c, scale: 1))
        }
    }()
    /// Every nation's flag flying at the masthead, by region code, drawn by `tools/flags/nations.py`. The staff's foot stands at `mastTop`.
    static let nations: [String: Image] = {
        guard let u = Bundle.main.url(forResource: "nations", withExtension: "json"), let d = try? Data(contentsOf: u), let codes = try? JSONDecoder().decode([String].self, from: d) else { return [:] }
        return Dictionary(zip(codes, Art.frames("nations", 12, 16)), uniquingKeysWith: { a, _ in a })
    }()
    static let mastTop = CGPoint(x: 566.3, y: 211), nationSize = CGSize(width: 40, height: 38), staff = 37.3
    /// Heather: "Consider changing country flag based on player localization." The ship is American, so its own ensign stays at the stern.
    /// SOURCE: NTP 13(B), 602 and 603: a dressed ship flies the US ensign at the masthead, and a nation being honored has its ensign there instead.
    /// The region comes from the phone's settings, never from where the player is. Heather: "No flag at top if not part of un".
    static func masthead(_ region: String?) -> Image? { region.flatMap { nations[$0.lowercased()] } }
    /// The same flags lying flat, in a row, for the list.
    static let flat = Dictionary(uniqueKeysWithValues: zip(SignalFlag.all.map(\.id), Art.frames("signal-flags", 10, 4)))
}

/// The player's own ship, dressed with a flag for every week they took part. It fills the screen behind the yearly pages.
struct YearView: View {
    let year: EventYear, size: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack(alignment: .topLeading) {
            DressedShip(flags: year.weeks.count, scale: max(size.height / YearArt.size.height, size.width / YearArt.size.width))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "Dressing ship, \(year.year)").font(.printed(22)).foregroundStyle(Color(red: 0.12, green: 0.18, blue: 0.22))
                Text("One flag for each week you take part").font(.plot(11.5, bold: true)).foregroundStyle(Color(red: 0.18, green: 0.27, blue: 0.31))
            }.padding(.leading, 62).padding(.top, 18)
            if model.isNight(system: scheme == .dark) { Lamp(size: size, full: size) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading).clipped()
        .accessibilityElement(children: .contain).accessibilityIdentifier("year")
    }
}

/// The ship with the flags earned, in the order they were earned, from the bow. Heather: "Don't show greyed out flags."
struct DressedShip: View {
    let flags: Int, scale: CGFloat
    var region = Locale.current.region?.identifier
    var body: some View {
        let k = scale, size = CGSize(width: YearArt.size.width * k, height: YearArt.size.height * k)
        ZStack(alignment: .topLeading) {
            YearArt.ship.resizable()
            Canvas { c, _ in
                func draw(_ i: Image, _ r: CGRect) { c.draw(i, in: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)) }
                if let n = YearArt.masthead(region) { draw(n, CGRect(origin: CGPoint(x: YearArt.mastTop.x - YearArt.staff, y: YearArt.mastTop.y - YearArt.nationSize.height), size: YearArt.nationSize)) }
                for (i, f) in YearArt.flags.enumerated() where i < flags { draw(f.image, f.at) }
            }
        }.frame(width: size.width, height: size.height)
        .accessibilityElement(children: .ignore).accessibilityLabel("Your ship, with \(min(flags, SignalFlag.all.count)) of \(SignalFlag.all.count) signal flags flying")
    }
}

/// How the year is going.
struct YearPage: View {
    let year: Int, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let log = model.eventLog, y = log.year(year, now: model.thisWeek), isNow = year == EventLog.year(ofWeek: model.thisWeek)
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if let f = y.newest { FlagRow(flag: f, tone: tone, isNewest: true) } else {
                    Text("Play this week's case to hoist your first flag.").font(.radio(15)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true)
                }
                Rectangle().fill(tone.line).frame(height: 1)
                VStack(spacing: 1) {
                    if isNow {
                        line("This week", thisWeek, lit: model.canPlay(model.thisWeek))
                        line("Weeks in a row", "\(log.inARow(now: model.thisWeek))")
                    }
                    if let g = y.goal { if isNow, g.flags - y.weeks.count <= y.left { line("Next goal", "\(g.name), \(g.flags) flags") } } else { line(isNow ? "This year" : "That year", "Fully dressed", lit: true) }
                }
                Text(says(y, isNow)).font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("year-says")
                ForEach(log.years(now: model.thisWeek).filter { $0 != year }, id: \.self) { o in
                    Row(title: String(o), note: "\(log.year(o, now: model.thisWeek).flags.count) of \(SignalFlag.all.count) flags", tone: tone, id: "year-\(o)") { model.screen = .career(.year(o)) }
                }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private var thisWeek: String {
        switch model.status(of: model.thisWeek) { case .playing: "Case still open"; case .done: "Flag earned"; default: "Case waiting" }
    }
    private func line(_ a: String, _ b: String, lit: Bool = false) -> some View {
        HStack { Text(a).foregroundStyle(tone.dim); Spacer(minLength: 6); Text(b).foregroundStyle(lit ? tone.amber : tone.text) }.font(.radio(15)).lineLimit(1).minimumScaleFactor(0.8).accessibilityElement(children: .combine)
    }
    private func says(_ y: EventYear, _ isNow: Bool) -> String {
        let earns = "Any finished case earns its flag, whatever the score."
        if !isNow { return earns }
        let need = SignalFlag.all.count - y.weeks.count, spare = y.left - need
        if need <= 0 { return "The whole ship is dressed. Weeks you play from here still keep your row going." }
        if spare > 0 { return "\(earns) You can miss \(spare) more \(spare == 1 ? "week" : "weeks") and still dress the whole ship." }
        if spare == 0 { return "\(earns) Play every week from here to dress the whole ship." }
        if y.left == 0 { return "\(earns) A new line starts in January." }
        return "\(earns) \(y.left) \(y.left == 1 ? "week is" : "weeks are") left this year. A new line starts in January."
    }
}

/// The way to send the year to friends. It stands below the page, not in it, so it is always in sight.
struct YearShare: View {
    let year: Int
    @Environment(GameModel.self) private var model
    var body: some View {
        let log = model.eventLog, y = log.year(year, now: model.thisWeek)
        if !y.weeks.isEmpty { ShareRow(picture: YearPicture(year: y, inARow: year == model.thisYear ? log.inARow(now: model.thisWeek) : nil, rank: model.service.rank), tone: .menu) }
    }
}

/// Every flag earned this year, and what it says at sea.
struct FlagsPage: View {
    let year: Int, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let y = model.eventLog.year(year, now: model.thisWeek)
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text("Each flag means something when it flies alone. A dressed ship flies them all for show, so they spell nothing.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                if y.flags.isEmpty { Text("No flags yet.").font(.radio(15)) }
                ForEach(y.flags.reversed()) { FlagRow(flag: $0, tone: tone) }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
}
private struct FlagRow: View {
    let flag: SignalFlag, tone: Tone
    var isNewest = false
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            YearArt.flat[flag.id]?.resizable().scaledToFit().frame(width: 48, height: 29).padding(.top, 3).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: -1) {
                HStack(alignment: .firstTextBaseline) { Text(flag.name).font(.radio(17, bold: true)).lineLimit(1).minimumScaleFactor(0.75); Spacer(minLength: 4); if isNewest { Text("Newest").font(.radio(13)).foregroundStyle(tone.amber) } }
                Text(flag.meaning).font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
            }
        }.accessibilityElement(children: .combine).accessibilityIdentifier("flag-\(flag.id)")
    }
}

/// A special event: what it is, and when it opens.
struct SpecialPage: View {
    let event: SpecialEvent, tone: Tone
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: -1) { Text(event.name).font(.radio(18, bold: true)); Text(event.place).font(.radio(13)).foregroundStyle(tone.dim) }
                Rectangle().fill(tone.line).frame(height: 1)
                Text(event.isBuilt ? "\(event.season)." : "Still being made.").font(.radio(15)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("special-says")
                Text(event.isBuilt ? "Test copies can play it at any time." : "\(event.season). Only test copies show it on the map until its case is ready.").font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
}
