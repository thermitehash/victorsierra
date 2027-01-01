import SwiftUI
import StationCore

/// The rubber keys on the chart's right edge: slide the radio away or back, return to the last event, lay the weather over the chart, and ask the instructor.
struct ChartKeys: View {
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let tone = Tone(night: model.isNight(system: scheme == .dark)), call = model.missedCall
        if model.canPutRadioAway {
            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 6) {
                    if let call { callTag(call, tone) }
                    key(model.radioIsAway ? "chevron.left" : "chevron.right", tone, lit: call != nil, id: "radio", name: model.radioIsAway ? "Bring the radio back" : "Slide the radio away") { model.toggleRadio() }
                }
                key("scope", tone, lit: !model.centered, id: "recenter", name: model.centered ? "Show the whole search" : "Return to the last event") { model.recenter() }
                HStack(spacing: 6) {
                    if model.weatherKeysOpen {
                        layer("RADAR", tone, isOn: model.showsRadar, id: "radar", name: "Weather radar on the chart") { model.showsRadar.toggle() }
                        layer("CLOUDS", tone, isOn: model.showsClouds, id: "clouds", name: "Clouds on the chart") { model.showsClouds.toggle() }
                    }
                    key("cloud.rain.fill", tone, lit: model.showsWeather, id: "weather-layers", name: model.weatherKeysOpen ? "Put the radar and cloud keys away" : "Radar, clouds and airport weather") { model.weatherKeysOpen.toggle() }
                }
                HStack(spacing: 6) {
                    if model.weatherKeysOpen, model.canShowForecast { layer("FORECAST", tone, isOn: model.screen == .weather, id: "forecast", name: "The weather now and the forecast", wide: 126) { model.showForecast() } }
                    if [.lesson, .lessons].contains(model.screen) { Color.clear.frame(width: 44, height: 44).allowsHitTesting(false) } else { key("graduationcap.fill", tone, lit: false, id: "instructor", name: "Ask your instructor. Time stops") { model.openLessons() } }
                }
                // What the water shows in place of the depths.
                if model.weatherKeysOpen, model.showsWeather {
                    HStack(spacing: 6) {
                        layer("WIND", tone, isOn: !model.showsSeas, id: "wind", name: "Wind on the water") { model.showsSeas = false }
                        layer("SEAS", tone, isOn: model.showsSeas, id: "seas", name: "Wave height on the water") { model.showsSeas = true }
                    }.padding(.trailing, 50)
                }
            }
            .padding(.top, 14).padding(.trailing, 10)
        }
    }
    private func key(_ symbol: String, _ tone: Tone, lit: Bool, id: String, name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(lit ? tone.amber : tone.legend.opacity(0.85)).frame(width: 40, height: 40)
        }
        .buttonStyle(Pressed(corner: 8)).background(rubber).frame(width: 44, height: 44)
        .accessibilityLabel(name).accessibilityIdentifier(id)
    }
    /// A switch for one layer of the weather, amber while it is on.
    private func layer(_ text: String, _ tone: Tone, isOn: Bool, id: String, name: String, wide: CGFloat = 60, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(text).font(.radio(14, bold: true)).foregroundStyle(isOn ? tone.amber : tone.legend).frame(width: wide, height: 40) }
            .buttonStyle(Pressed(corner: 8)).background(rubber)
            .overlay { if isOn { RoundedRectangle(cornerRadius: 8).strokeBorder(tone.amber, lineWidth: 1.4).allowsHitTesting(false) } }.frame(height: 44)
            .accessibilityLabel(name).accessibilityAddTraits(isOn ? .isSelected : []).accessibilityIdentifier(id)
    }
    /// A small sign that somebody is on the radio. A tap brings it back.
    private func callTag(_ who: String, _ tone: Tone) -> some View {
        Button { model.toggleRadio() } label: {
            VStack(alignment: .trailing, spacing: 0) {
                Text("CALL").font(.radio(11, bold: true)).foregroundStyle(tone.amber)
                Text(who).font(.radio(14, bold: true)).foregroundStyle(who == StationCore.Speaker.helo.name ? Ink.air : tone.legend).lineLimit(1)
            }
            .padding(.horizontal, 10).frame(height: 40)
        }
        .buttonStyle(Pressed(corner: 8)).background(rubber)
        .overlay { Glow(color: tone.amber).allowsHitTesting(false) }
        .accessibilityLabel("Call from \(who.capitalized). Bring the radio back").accessibilityIdentifier("call")
    }
    private var rubber: some View {
        RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.085, green: 0.09, blue: 0.095))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.13), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.35), radius: 3, x: 1, y: 2)
    }
}
