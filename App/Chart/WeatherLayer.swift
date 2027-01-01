import SwiftUI
import StationCore

/// The weather radar and the clouds, laid over the chart under its lettering. The rules make both out of the case's own weather, see `SkyPicture`.
struct WeatherLayer: View {
    let model: GameModel, view: Viewport, size: CGSize, full: CGSize

    var body: some View {
        let _ = model.beat, wish = model.skyWish(around: view.position(CGPoint(x: full.width / 2, y: full.height / 2), size), across: max(full.width, full.height) / view.scale)
        ZStack(alignment: .topLeading) {
            ForEach([SkyPicture.Layer.clouds, .radar], id: \.self) { l in
                if wish.now[l] != nil, let s = model.sky.ready[l] {
                    let side = s.ask.area.side * view.scale, a = view.point(s.ask.area.middle, size)
                    // A radar's picture is made of blocks, and so it is shown.
                    s.image.resizable().interpolation(l == .radar ? .none : .high).frame(width: side, height: side).offset(x: a.x - side / 2, y: a.y - side / 2)
                }
            }
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading).clipped()
        .transaction { $0.animation = nil }        // the sheet already works out every step of a slide
        .onChange(of: wish, initial: true) { model.sky.want(wish, from: model.game?.skyView) }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The pictures of each layer. They are worked out away from the main thread, one at a time, and the old one stays up until the new one is ready.
@Observable @MainActor
final class SkyPictures {
    struct Ask: Hashable, Sendable { let layer: SkyPicture.Layer, area: SkyPicture.Area, time: Double, seed: UInt64 }
    /// The pictures to show now, and those to have ready for the time slider.
    struct Wish: Equatable { var now: [SkyPicture.Layer: Ask] = [:], soon: [Ask] = [] }
    struct Shown { let ask: Ask, image: Image, hasRain: Bool }
    private(set) var ready: [SkyPicture.Layer: Shown] = [:]
    @ObservationIgnored private var kept: [Ask: Shown] = [:]
    @ObservationIgnored private var wish = Wish()
    @ObservationIgnored private var sky: SkyView?
    @ObservationIgnored private var isBusy = false

    func has(_ a: Ask) -> Bool { kept[a] != nil }
    func want(_ w: Wish, from s: SkyView?) {
        wish = s == nil ? Wish() : w; sky = s
        let use = Set(wish.now.values).union(wish.soon); kept = kept.filter { use.contains($0.key) }
        show(); if !isBusy { isBusy = true; Task { await work() } }
    }
    private func show() {
        for l in SkyPicture.Layer.allCases {
            guard let a = wish.now[l] else { if ready[l] != nil { ready[l] = nil }; continue }
            if let k = kept[a] { if ready[l]?.ask != a { ready[l] = k } } else if let r = ready[l], r.ask.seed != a.seed { ready[l] = nil }        // another case's weather
        }
    }
    private func work() async {
        while let sky, let ask = (SkyPicture.Layer.allCases.compactMap { wish.now[$0] } + wish.soon).first(where: { kept[$0] == nil }) {
            let (p, rain) = await Task.detached(priority: .userInitiated) { (sky.picture(ask.layer, ask.area, taken: ask.time), ask.layer == .radar && sky.hasRain(taken: ask.time)) }.value
            guard let i = Self.image(p) else { break }
            if wish.now[ask.layer] == ask || wish.soon.contains(ask) { kept[ask] = Shown(ask: ask, image: Image(decorative: i, scale: 1), hasRain: rain); show() }
        }
        isBusy = false
    }
    static func image(_ p: SkyPicture) -> CGImage? {
        let n = SkyPicture.pixels
        guard let d = CGDataProvider(data: Data(p.bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: d, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// What the layers on the chart are, how old they are and what their colors stand for.
struct WeatherLegend: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    static let width: CGFloat = 178
    /// Where it starts. On a small phone it makes room for the weather keys across from it.
    static func left(_ open: CGFloat, keys: Bool) -> CGFloat { keys && open < 64 + width + 200 ? 8 : 64 }
    /// How tall it is with these layers on.
    static func height(radar: Bool, clouds: Bool) -> CGFloat { (radar ? 62 : 0) + (clouds ? 34 : 0) + 34 + 12 }

    var body: some View {
        let _ = model.beat
        if let g = model.game, model.showsRadar || model.showsClouds {
            VStack(alignment: .leading, spacing: 4) {
                if model.showsRadar {
                    let s = model.sky.ready[.radar]
                    part("RADAR", s?.ask.time, g.clock, s.map { $0.hasRain ? "Rain within 100 nm" : "No rain within 100 nm" } ?? "Waiting for a picture").frame(height: 30)
                    VStack(spacing: 1) {
                        HStack(spacing: 0) { ForEach(SkyView.colors, id: \.from) { c in Color(red: Double(c.red) / 255, green: Double(c.green) / 255, blue: Double(c.blue) / 255) } }.frame(height: 8)
                        HStack { Text("LIGHT"); Spacer(); Text("HEAVY") }.font(.radio(10)).opacity(0.8)
                    }.frame(height: 24)
                }
                if model.showsClouds { let s = model.sky.ready[.clouds]; part("CLOUDS", s?.ask.time, g.clock, "Satellite, by \(g.skyView.isByWarmth(s?.ask.time ?? g.clock) ? "heat" : "daylight")").frame(height: 30) }
                if let w = model.chartWind { part(w.isSeas ? "SEAS" : "WIND", w.time, g.clock, !w.isSeas ? "Short line 5 kt, long line 10" : w.sky.isIced ? "No waves. Ice cover" : "Wave height in feet").frame(height: 30) }
            }
            .foregroundStyle(tone.onChart).padding(.horizontal, 9).padding(.vertical, 6)
            .frame(width: Self.width, height: Self.height(radar: model.showsRadar, clouds: model.showsClouds), alignment: .topLeading)
            .background(Color(red: 0.085, green: 0.09, blue: 0.095).opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
            .allowsHitTesting(false).accessibilityElement(children: .combine).accessibilityIdentifier("weather-legend")
        }
    }
    private func part(_ name: String, _ made: Double?, _ now: Double, _ from: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(made.map { "\(name) \(Clock.text($0))" } ?? name).font(.radio(14, bold: true)).foregroundStyle(tone.amber)
                Spacer(minLength: 4)
                if let made { Text("\(max(Int((now - made) / 60), 0)) min old").font(.radio(11)).opacity(0.85) }
            }
            Text(from).font(.radio(12)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

/// Slides the weather on the chart from two hours ago up to now, or plays it. It never goes past now.
struct WeatherTime: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    /// Above the line that says the chart isn't for navigation.
    static let height: CGFloat = 44, foot: CGFloat = 26

    var body: some View {
        let _ = model.beat, times = model.skyTimes, last = Double(max(times.count - 1, 1)), back = min(model.skyBack, times.count - 1)
        if back >= 0, let g = model.game {
            let t = times[back], old = Int(((g.clock - t) / 60).rounded())
            HStack(spacing: 8) {
                Button { model.playSky() } label: { Image(systemName: model.playsSky ? "pause.fill" : "play.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(tone.amber).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel(model.playsSky ? "Stop the weather" : "Play the last two hours of weather").accessibilityIdentifier("sky-play")
                Slider(value: Binding(get: { last - Double(back) }, set: { model.slideSky(to: Int((last - $0).rounded())) }), in: 0...last, step: 1).tint(tone.amber)
                    .accessibilityLabel("Time of the weather").accessibilityValue(back == 0 ? "Newest, \(Clock.text(t))" : "\(Clock.text(t)), \(old) minutes ago").accessibilityIdentifier("sky-time")
                VStack(alignment: .trailing, spacing: -1) {
                    Text(Clock.text(t)).font(.radio(15, bold: true)).foregroundStyle(back == 0 ? tone.amber : tone.onChart)
                    Text(back == 0 ? "NEWEST" : "\(old) min ago").font(.radio(10.5)).foregroundStyle(tone.onChart.opacity(0.85))
                }.monospacedDigit().frame(width: 60, alignment: .trailing).accessibilityHidden(true)
            }
            .padding(.trailing, 10).frame(height: Self.height)
            .background(Color(red: 0.085, green: 0.09, blue: 0.095).opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.13), lineWidth: 0.8))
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
