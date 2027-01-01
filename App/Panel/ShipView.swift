import SwiftUI
import StationCore

/// What is known about the boat that was tapped, on the radio's screen, with any call coming in under it.
struct ShipView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        if let c = model.card {
            VStack(alignment: .leading, spacing: 5) {
                HStack { Text(c.name).foregroundStyle(tone.name(c.name)).accessibilityIdentifier("ship-name"); Spacer(); Text(Clock.text(model.game?.clock ?? 0)).foregroundStyle(tone.dim) }.font(.radio(15, bold: true)).padding(.top, 8)
                rule
                HStack(spacing: 8) {
                    if let heat { heat.frame(width: model.callNow == nil ? 82 : 74, height: model.callNow == nil ? 52 : 42) }
                    else if hasPicture(c.ship) { picture(c.ship).frame(width: 74, height: model.callNow == nil ? 60 : 42).background(Color(red: 0.15, green: 0.22, blue: 0.26), in: RoundedRectangle(cornerRadius: 4)).accessibilityHidden(true) }
                    VStack(alignment: .leading, spacing: 2) {
                        // A call coming in needs the room below, so what kind of boat it is steps aside.
                        if model.callNow == nil { Text(c.kind).font(.radio(12)).foregroundStyle(tone.dim).lineLimit(heat == nil ? 1 : 2).minimumScaleFactor(0.75) }
                        Text(c.state).font(.radio(15, bold: true)).lineLimit(2).minimumScaleFactor(0.8)
                    }.fixedSize(horizontal: false, vertical: true)
                }
                if c.speedKnots != nil || c.heading != nil {
                    rule
                    HStack(spacing: 0) {
                        cell("SPEED", c.speedKnots.map { "\(Int($0.rounded())) kn" }); cell("HEADING", c.heading.map { String(format: "%03d°", Int($0.rounded()) % 360) })
                        cell("FUEL", c.fuel.map { "\(Int(($0 * 100).rounded()))%" }); cell("CREW", c.crewHours.map { String(format: "%.1f h", $0) })
                    }
                }
                if let m = model.callNow { call(m) } else {
                    if let look = c.look { Text(look).font(.radio(12)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("ship-look") }
                    Text(c.source).font(.radio(12)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                }
            }.padding(.horizontal, 9).accessibilityElement(children: .contain).accessibilityIdentifier("ship")
        }
    }
    @Environment(\.accessibilityReduceMotion) private var still
    /// The aircraft's own camera takes the place of its portrait while it is looking.
    private var heat: HeatPicture? {
        guard model.card?.ship == .helicopter, let g = model.game, let a = g.shownAssets.last(where: { $0.kind == .helicopter }), let look = g.look(of: a) else { return nil }
        _ = model.beat
        return HeatPicture(subject: g.heatSubject, look: look, seasFeet: g.state.weather.seasFeet(g.clock), time: still ? 0 : model.waterTime)
    }
    private var rule: some View { Rectangle().fill(tone.line).frame(height: 1) }
    @ViewBuilder private func cell(_ a: String, _ b: String?) -> some View {
        if let b { VStack(alignment: .leading, spacing: 0) { Text(a).font(.radio(10.5)).foregroundStyle(tone.dim); Text(b).font(.radio(17, bold: true)).monospacedDigit() }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine) }
    }
    /// The words follow the voice, as in the log.
    private func call(_ m: Message) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Rectangle().fill(tone.name(m.speaker.name)).frame(width: 3)
            VStack(alignment: .leading, spacing: 0) {
                Text(m.speaker.name).font(.radio(12.5, bold: true)).foregroundStyle(tone.name(m.speaker.name))
                ScrollViewReader { r in ScrollView { Spoken(text: m.text, said: model.onAir?.id == m.id ? model.wordsSaid : nil, ahead: .clear).font(.radio(13)) }
                    .onChange(of: model.wordsSaid) { if model.wordsSaid > 0 { withAnimation(.linear(duration: 0.15)) { r.scrollTo(Spoken.here, anchor: .bottom) } } } }
            }
        }.accessibilityIdentifier("ship-call")
    }
    private var isKayak: Bool { (model.game?.state.kind ?? .kayak) == .kayak }
    /// There is art for boats and for the kayak. A cutter, a crew on foot or an ice floe goes without rather than show the wrong thing.
    private func hasPicture(_ s: Ship) -> Bool {
        if [.iceTeam, .airboat, .tug, .ferry, .searchShip, .cutter].contains(s) { return false }
        if case .passing(let i) = s { return model.game?.passing.first { $0.id == i }?.kind == .charter }
        return s != .kayak || isKayak || [.disabled, .sinking, .fire].contains(model.game?.state.kind)
    }
    @ViewBuilder private func picture(_ s: Ship) -> some View {
        (s == .helicopter ? Art.cardAircraft : s == .kayak && isKayak ? Art.cardKayak : Art.cardBoat).resizable().scaledToFit().padding(4).saturation(s == .ours || s == .helicopter || s == .kayak && isKayak ? 1 : 0)
    }
}
