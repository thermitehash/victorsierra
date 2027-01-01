import SwiftUI
import StationCore

enum Panel {
    /// The panel is laid out at the size of the approved picture, then scaled to the phone.
    static let size = CGSize(width: 297, height: 393)
    static let display = CGRect(x: 12, y: 3, width: 228, height: 234)
    static let time = [CGRect(x: 15, y: 251, width: 70, height: 28), CGRect(x: 91, y: 251, width: 70, height: 28), CGRect(x: 167, y: 251, width: 70, height: 28)]
    static let primary = CGRect(x: 11, y: 292, width: 110, height: 59), secondary = CGRect(x: 132, y: 292, width: 109, height: 59)
    static let knobs = [CGPoint(x: 271.5, y: 35.5), CGPoint(x: 271.5, y: 104.5)]
    /// Where a knob's setting shows, over the top of the radio's screen. The log and the keys below stay in view.
    static let readout = CGRect(x: 12, y: 3, width: 228, height: 88)
    static let lamp = CGPoint(x: 265, y: 284)
}

/// Colors of the radio's screen.
struct Tone {
    let night: Bool
    /// White on dark glass over the sea, for everything outside a case. It is the same by day and night.
    static let menu = Tone(night: false, isMenu: true)
    var isMenu = false
    var back: Color { isMenu ? Color(red: 0.012, green: 0.075, blue: 0.115) : night ? Color(red: 0.027, green: 0.024, blue: 0.02) : Color(red: 0.055, green: 0.075, blue: 0.09) }
    var text: Color { isMenu ? Color(red: 1, green: 1, blue: 1) : night ? Color(red: 0.88, green: 0.82, blue: 0.73) : Color(red: 0.92, green: 0.93, blue: 0.92) }
    /// White by day on the small dark panels that lie on the chart, and softer at night.
    var onChart: Color { night ? text : Color(red: 1, green: 1, blue: 1) }
    var dim: Color { isMenu ? Color(red: 0.70, green: 0.79, blue: 0.83) : night ? Color(red: 0.64, green: 0.56, blue: 0.47) : Color(red: 0.64, green: 0.69, blue: 0.71) }
    var amber: Color { isMenu ? Color(red: 1, green: 0.76, blue: 0.52) : night ? Color(red: 0.94, green: 0.62, blue: 0.35) : Color(red: 0.96, green: 0.73, blue: 0.45) }
    /// A caller's name, or a heading that ends with one: violet for the aircraft, like everything else about it, and amber for the rest.
    func name(_ t: String) -> Color { t.hasSuffix(StationCore.Speaker.helo.name) ? Ink.air : amber }
    var line: Color { isMenu ? Color(red: 0.25, green: 0.36, blue: 0.42) : night ? Color(red: 0.25, green: 0.21, blue: 0.17) : Color(red: 0.23, green: 0.29, blue: 0.32) }
    var key: Color { isMenu ? Color(red: 0.09, green: 0.20, blue: 0.26) : night ? Color(red: 0.11, green: 0.09, blue: 0.07) : Color(red: 0.12, green: 0.16, blue: 0.19) }
    var legend: Color { night ? Color(red: 0.94, green: 0.88, blue: 0.80) : Color(red: 0.92, green: 0.90, blue: 0.86) }
}

extension View { func place(_ r: CGRect) -> some View { frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY) } }

struct RadioPanel: View {
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let night = model.isNight(system: scheme == .dark), tone = Tone(night: night)
        ZStack(alignment: .topLeading) {
            Art.panel[night]!.resizable().frame(width: Panel.size.width, height: Panel.size.height).accessibilityHidden(true)
            Display(tone: tone).place(Panel.display).clipped()
            timeKey(0, "pause.fill", "Pause", model.rate == .paused, tone) { model.setRate(.paused) }
            timeKey(1, "play.fill", "Live speed", model.rate == .live, tone) { model.setRate(.live) }
            timeKey(2, "forward.fill", "Fast", model.rate.rawValue > 1, tone) { model.setRate(.fast) }
            bigKey(Panel.primary, primary, tone, id: "primary")
            bigKey(Panel.secondary, secondary, tone, id: "secondary")
            Knob(kind: .volume, tone: tone).position(Panel.knobs[0])
            Knob(kind: .squelch, tone: tone).position(Panel.knobs[1])
            if let k = model.knob { KnobReadout(kind: k, tone: tone).place(Panel.readout) }
            if model.transmitting {
                Circle().fill(Color(red: 1, green: 0.25, blue: 0.15)).frame(width: 6, height: 6).shadow(color: .red, radius: 5).position(Panel.lamp).allowsHitTesting(false)
            }
        }
        .frame(width: Panel.size.width, height: Panel.size.height)
    }

    /// The two big keys never change their names or what they do. Everything else is a button on the screen. See `SoftKeys`.
    private struct Key { let title: String; var enabled = true; var flashing = false; let action: () -> Void }
    private var isWorking: Bool { model.hasCase && !model.screen.isMenu && ![.lesson, .lessons].contains(model.screen) }
    private var primary: Key {
        // Dark until they have finished speaking.
        let waits = isWorking && model.game?.question != nil && model.canReply
        return Key(title: "REPLY", enabled: waits || isWorking && model.screen == .reply, flashing: waits && model.screen != .reply) { model.pressReply() }
    }
    private var secondary: Key { Key(title: "ORDERS", enabled: isWorking) { model.pressOrders() } }
    private func bigKey(_ r: CGRect, _ k: Key, _ tone: Tone, id: String) -> some View {
        Button(action: k.action) {
            Text(k.title).font(.radio(21, bold: true)).foregroundStyle(tone.legend.opacity(k.enabled ? 1 : 0.28))
                .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 5).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(Pressed(corner: 7)).disabled(!k.enabled)
        .overlay { if k.flashing { Glow(color: tone.amber).allowsHitTesting(false) } }
        .place(r).accessibilityIdentifier(id)
    }
    private func timeKey(_ i: Int, _ symbol: String, _ name: String, _ on: Bool, _ tone: Tone, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold)).foregroundStyle(on ? tone.amber : tone.legend.opacity(0.8)).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(Pressed(corner: 5)).place(Panel.time[i]).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("time\(i)")
    }
}

/// A rubber key: it sinks and darkens under your thumb.
struct Pressed: ButtonStyle {
    let corner: CGFloat
    func makeBody(configuration c: Configuration) -> some View {
        c.label.offset(y: c.isPressed ? 1.5 : 0)
            .background(RoundedRectangle(cornerRadius: corner).fill(.black.opacity(c.isPressed ? 0.35 : 0.001)))
            .contentShape(Rectangle())
            .onChange(of: c.isPressed) { _, down in if down { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.6) } }
    }
}
struct Glow: View {
    let color: Color
    @State private var on = false
    var body: some View {
        RoundedRectangle(cornerRadius: 7).strokeBorder(color, lineWidth: 2).opacity(on ? 0.95 : 0.15)
            .onAppear { withAnimation(.easeInOut(duration: 0.7).repeatForever()) { on = true } }
    }
}

/// Tap to see the setting and again to put it away, or turn by dragging up and down.
struct Knob: View {
    let kind: RadioKnob, tone: Tone
    @Environment(GameModel.self) private var model
    @State private var start: Double?
    /// A finger is on the knob, and the setting was already showing when it came down.
    @State private var isPressed = false
    @State private var wasShown = false
    @GestureState private var isDown = false
    var body: some View {
        let value = model.setting(kind)
        ZStack {
            Color.clear.frame(width: 50, height: 58).contentShape(Rectangle())
            Capsule().fill(model.knob == kind ? tone.amber : tone.legend.opacity(0.85)).frame(width: 2, height: 8).offset(y: -9.5).rotationEffect(.degrees(-135 + 270 * value)).offset(y: -2)
        }
        .gesture(DragGesture(minimumDistance: 0).onChanged { g in
            if start == nil {
                if !isPressed { isPressed = true; wasShown = model.knob == kind }
                model.touch(kind)
                guard abs(g.translation.height) + abs(g.translation.width) > 3 else { return }        // still only a tap
                start = value
            }
            model.set(kind, RadioKnob.turned(start!, right: g.translation.width, down: g.translation.height))
        }.onEnded { _ in if start == nil, wasShown { model.putKnobAway() }; start = nil; isPressed = false }
            .updating($isDown) { _, down, _ in down = true })
        .onChange(of: isDown) { if !isDown { start = nil; isPressed = false } }        // also when the phone takes the touch away
        .accessibilityElement().accessibilityLabel(kind.name).accessibilityValue(kind.spoken(value)).accessibilityIdentifier("knob-\(kind.rawValue)")
        .accessibilityAddTraits(.isButton).accessibilityAction { if model.knob == kind { model.putKnobAway() } else { model.touch(kind) } }
        .accessibilityAdjustableAction { model.set(kind, RadioKnob.moved(value, by: $0 == .increment ? 1 : -1)) }
    }
}

/// The setting of the knob that was just touched, with a minus and a plus for those who would rather not turn it.
struct KnobReadout: View {
    let kind: RadioKnob, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let value = model.setting(kind), n = RadioKnob.step(value)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                key("minus", "Turn \(kind.name.lowercased()) down", -1, n > 0)
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(kind.mark).font(.radio(15, bold: true)).foregroundStyle(tone.dim)
                        Text("\(n)").font(.radio(26, bold: true)).monospacedDigit().foregroundStyle(tone.amber)
                    }.frame(height: 26)
                    HStack(spacing: 2.5) {
                        ForEach(1...RadioKnob.steps, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 1).fill(i <= n ? tone.amber : tone.line).frame(width: 8, height: 8)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore).accessibilityLabel(kind.name).accessibilityValue(kind.spoken(value)).accessibilityIdentifier("knobReadout")
                key("plus", "Turn \(kind.name.lowercased()) up", 1, n < RadioKnob.steps)
            }.frame(height: 48)
            Text(kind.note(value)).font(.radio(12.5)).foregroundStyle(tone.text).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 9).padding(.bottom, 3).accessibilityHidden(true)
        }
        .frame(width: Panel.readout.width, height: Panel.readout.height)
        .background(tone.back, ignoresSafeAreaEdges: [])
        .overlay(alignment: .bottom) { Rectangle().fill(tone.amber).frame(height: 1) }
        .contentShape(Rectangle())
    }
    private func key(_ symbol: String, _ name: String, _ by: Int, _ on: Bool) -> some View {
        Button { model.set(kind, RadioKnob.moved(model.setting(kind), by: by)) } label: {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold)).foregroundStyle(tone.text.opacity(on ? 1 : 0.3))
                .frame(width: 40, height: 40).background(tone.key, in: RoundedRectangle(cornerRadius: 6)).frame(width: 52, height: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!on).accessibilityLabel(name).accessibilityIdentifier("knob-\(symbol)")
    }
}
