import SwiftUI
import StationCore

/// The weather radar and the clouds, laid over the chart under its lettering. The rules make both out of the case's own weather, see `SkyPicture`.
struct WeatherLayer: View {
    let model: GameModel, view: Viewport, size: CGSize, full: CGSize

    var body: some View {
        let _ = model.beat, ask = model.skyWanted(around: view.position(CGPoint(x: full.width / 2, y: full.height / 2), size), across: max(full.width, full.height) / view.scale)
        ZStack(alignment: .topLeading) {
            ForEach([SkyPicture.Layer.clouds, .radar], id: \.self) { l in
                if ask[l] != nil, let s = model.sky.ready[l] {
                    let side = s.ask.area.side * view.scale, a = view.point(s.ask.area.middle, size)
                    // A radar's picture is made of blocks, and so it is shown.
                    s.image.resizable().interpolation(l == .radar ? .none : .medium).frame(width: side, height: side).offset(x: a.x - side / 2, y: a.y - side / 2)
                }
            }
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading).clipped()
        .transaction { $0.animation = nil }        // the sheet already works out every step of a slide
        .onChange(of: ask, initial: true) { model.sky.want(ask, from: model.game?.skyView) }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The latest picture of each layer. They are worked out away from the main thread, one at a time, and the old one stays up until the new one is ready.
@Observable @MainActor
final class SkyPictures {
    struct Ask: Hashable, Sendable { let layer: SkyPicture.Layer, area: SkyPicture.Area, time: Double, seed: UInt64 }
    struct Shown { let ask: Ask, image: Image, hasRain: Bool }
    private(set) var ready: [SkyPicture.Layer: Shown] = [:]
    @ObservationIgnored private var wanted: [SkyPicture.Layer: (ask: Ask, sky: SkyView)] = [:]
    @ObservationIgnored private var busy: Set<SkyPicture.Layer> = []

    func want(_ asks: [SkyPicture.Layer: Ask], from sky: SkyView?) {
        for l in SkyPicture.Layer.allCases {
            guard let a = asks[l], let sky else { wanted[l] = nil; if ready[l] != nil { ready[l] = nil }; continue }
            if let r = ready[l], r.ask.seed != a.seed { ready[l] = nil }        // another case's weather
            wanted[l] = (a, sky)
            if !busy.contains(l) { busy.insert(l); Task { await work(l) } }
        }
    }
    private func work(_ l: SkyPicture.Layer) async {
        while let (ask, sky) = wanted[l], ready[l]?.ask != ask {
            let (p, rain) = await Task.detached(priority: .userInitiated) { (sky.picture(l, ask.area, taken: ask.time), l == .radar && sky.hasRain(taken: ask.time)) }.value
            guard let i = Self.image(p) else { break }
            if wanted[l]?.ask.seed == ask.seed { ready[l] = Shown(ask: ask, image: Image(decorative: i, scale: 1), hasRain: rain) }
        }
        busy.remove(l)
    }
    static func image(_ p: SkyPicture) -> CGImage? {
        let n = SkyPicture.pixels
        guard let d = CGDataProvider(data: Data(p.bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: d, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// What the layers on the chart are, how old they are and what their colors stand for.
struct WeatherLegend: View {
    @Environment(GameModel.self) private var model
    static let width: CGFloat = 178
    /// How tall it is with these layers on.
    static func height(radar: Bool, clouds: Bool) -> CGFloat { (radar ? 62 : 0) + (clouds ? 34 : 0) + 12 }

    var body: some View {
        let _ = model.beat
        if let g = model.game, model.showsRadar || model.showsClouds {
            VStack(alignment: .leading, spacing: 4) {
                if model.showsRadar {
                    let s = model.sky.ready[.radar], site = RadarSite.of(g.state.coast ?? .ludington)
                    part("RADAR", s, g.clock, s?.hasRain == false ? "\(site.name). No rain seen" : site.name).frame(height: 30)
                    VStack(spacing: 1) {
                        HStack(spacing: 0) { ForEach(SkyView.colors, id: \.from) { c in Color(red: Double(c.red) / 255, green: Double(c.green) / 255, blue: Double(c.blue) / 255) } }.frame(height: 8)
                        HStack { Text("LIGHT"); Spacer(); Text("HEAVY") }.font(.radio(10)).opacity(0.8)
                    }.frame(height: 24)
                }
                if model.showsClouds { let s = model.sky.ready[.clouds]; part("CLOUDS", s, g.clock, "Satellite, by \(g.skyView.isByWarmth(s?.ask.time ?? g.clock) ? "heat" : "daylight")").frame(height: 30) }
            }
            .foregroundStyle(.white).padding(.horizontal, 9).padding(.vertical, 6)
            .frame(width: Self.width, height: Self.height(radar: model.showsRadar, clouds: model.showsClouds), alignment: .topLeading)
            .background(Color(red: 0.085, green: 0.09, blue: 0.095).opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
            .allowsHitTesting(false).accessibilityElement(children: .combine).accessibilityIdentifier("weather-legend")
        }
    }
    private func part(_ name: String, _ s: SkyPictures.Shown?, _ now: Double, _ from: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(s.map { "\(name) \(Clock.text($0.ask.time))" } ?? name).font(.radio(14, bold: true)).foregroundStyle(Tone(night: false).amber)
                Spacer(minLength: 4)
                if let s { Text("\(max(Int((now - s.ask.time) / 60), 0)) min old").font(.radio(11)).opacity(0.85) }
            }
            Text(from).font(.radio(12)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

extension Metar.Category {
    /// The colors pilots know them by. The last is a deep pink, because violet belongs to the aircraft.
    var color: Color {
        switch self {
        case .vfr: Color(red: 0.13, green: 0.55, blue: 0.2)
        case .mvfr: Color(red: 0.16, green: 0.36, blue: 0.86)
        case .ifr: Color(red: 0.85, green: 0.1, blue: 0.1)
        case .lifr: Color(red: 0.84, green: 0.08, blue: 0.47)
        }
    }
    var words: String { switch self { case .vfr: "good for flying by sight"; case .mvfr: "marginal for flying by sight"; case .ifr: "instruments only"; case .lifr: "very low, instruments only" } }
}
