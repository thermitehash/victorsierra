import SwiftUI
import StationCore

/// The weather, opened by tapping the strip under the channel number: what it is doing now, and the latest forecast that was out.
struct WeatherPage: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        if let g = model.game {
            let _ = model.beat, now = g.conditions, f = g.forecast
            ScrollView {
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
                    Text("Read at the harbor. It can differ where your boat is. A forecast can be wrong. Simulated, not for navigation.").font(.radio(11.5)).foregroundStyle(tone.dim)
                }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 9).padding(.vertical, 3)
            }.accessibilityIdentifier("weather")
        }
    }
    private var rule: some View { Rectangle().fill(tone.line).frame(height: 1) }
    private func cell(_ a: String, _ b: String, _ c: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(a).font(.radio(10.5)).foregroundStyle(tone.dim); Text(b).font(.radio(14, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
            if !c.isEmpty, c != "steady" { Text(c).font(.radio(11)).foregroundStyle(tone.dim) }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}
