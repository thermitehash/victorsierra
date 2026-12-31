import SwiftUI
import StationCore

/// The weather, opened by tapping the strip under the channel number: what it is doing now, and the latest forecast that was out.
struct WeatherPage: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        if let g = model.game {
            let _ = model.beat, now = g.conditions, f = g.forecast
            ScrollViewReader { reader in ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 6) { cell("WIND", now.wind, now.windTrend); cell("WAVES", now.waves, now.wavesTrend); cell("WATER", now.water, "") }
                    // One line, so that the forecast shows without scrolling.
                    Text("Visibility \(now.visibility). \(now.light).").font(.radio(12.5)).lineLimit(1).minimumScaleFactor(0.7)
                    if let t = g.tide { Text("Tide at \(t.place): \(t.words)").font(.radio(12.5, bold: true)).accessibilityIdentifier("tide") }
                    rule
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("FORECAST").font(.radio(14, bold: true)).foregroundStyle(tone.amber).fixedSize()
                        Text("\(f.zone). Issued \(f.stamp)").font(.radio(12)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(tone.dim).accessibilityIdentifier("forecast-issued")
                    }
                    if let h = f.headline { Text(h.uppercased()).font(.radio(13, bold: true)).foregroundStyle(tone.amber).accessibilityIdentifier("forecast-headline") }
                    ForEach(Array(f.periods.enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 0) { Text(p.name.uppercased()).font(.radio(12.5, bold: true)); Text(p.text).font(.radio(13)) }.accessibilityElement(children: .combine)
                    }
                    if let s = g.stormWord { rule; Text(s).font(.radio(13, bold: true)).foregroundStyle(tone.amber).accessibilityIdentifier("storm-word") }
                    rule
                    HStack(spacing: 6) {
                        Text("ON THE CHART").font(.radio(14, bold: true)).foregroundStyle(tone.amber).fixedSize(); Spacer(minLength: 2)
                        onChart("RADAR", model.showsRadar) { model.showsRadar.toggle(); model.weatherKeysOpen = true }
                        onChart("CLOUDS", model.showsClouds) { model.showsClouds.toggle(); model.weatherKeysOpen = true }
                    }
                    let site = RadarSite.of(g.state.coast ?? .ludington), high = Int((site.beamFeet(over: Coast.now.entrance, on: SeaChart.now) / 500).rounded()) * 500
                    Text(high < 500 ? "The radar is at \(site.name). Its picture is a few minutes old." : "The radar is at \(site.name). Over this harbor the middle of its beam is about \(high.formatted(.number.locale(Locale(identifier: "en_US")))) ft up, so low rain can be missed. Fog doesn't show on it.").font(.radio(12.5))
                    rule
                    Text("AIRPORTS").font(.radio(14, bold: true)).foregroundStyle(tone.amber).id("airports")
                    ForEach(model.metars) { m in
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Circle().fill(m.category.color).overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 0.8)).frame(width: 9, height: 9)
                                Text("\(m.station.name), \(Clock.text(m.time))").font(.radio(13, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            Text("\(m.category.rawValue), \(m.category.words).").font(.radio(12.5))
                            Text("\(m.wind). \(m.sky). \(m.sight). \(m.temperature).").font(.radio(12.5))
                            Text(m.raw).font(.radio(12.5, bold: true)).foregroundStyle(tone.dim)
                        }.accessibilityElement(children: .combine).accessibilityIdentifier("metar-\(m.station.code)").padding(.bottom, 3)
                    }
                    Text("The numbers at the top are read at the harbor. It can differ where your boat is. A forecast can be wrong. Simulated, not for navigation.").font(.radio(11.5)).foregroundStyle(tone.dim)
                }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 9).padding(.vertical, 3)
            }.accessibilityIdentifier("weather")
            .onAppear { if model.startsAtAirports { model.startsAtAirports = false; reader.scrollTo("airports", anchor: .top) } }
            .onChange(of: model.startsAtAirports) { _, on in if on { model.startsAtAirports = false; reader.scrollTo("airports", anchor: .top) } }
            }
        }
    }
    private func onChart(_ t: String, _ isOn: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(t).font(.radio(13, bold: true)).foregroundStyle(isOn ? tone.back : tone.text).frame(width: 64, height: 32).background(isOn ? tone.amber : tone.key, ignoresSafeAreaEdges: []) }
            .buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : []).accessibilityIdentifier("page-\(t.lowercased())")
    }
    private var rule: some View { Rectangle().fill(tone.line).frame(height: 1) }
    private func cell(_ a: String, _ b: String, _ c: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(a).font(.radio(10.5)).foregroundStyle(tone.dim); Text(b).font(.radio(14, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
            if !c.isEmpty, c != "steady" { Text(c).font(.radio(11)).foregroundStyle(tone.dim) }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}
