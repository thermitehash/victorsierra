import SwiftUI
import StationCore

enum Panel {
    /// The panel is laid out at the size of the approved picture, then scaled to the phone.
    static let size = CGSize(width: 297, height: 393)
    static let display = CGRect(x: 12, y: 3, width: 228, height: 234)
    static let time = [CGRect(x: 15, y: 251, width: 70, height: 28), CGRect(x: 91, y: 251, width: 70, height: 28), CGRect(x: 167, y: 251, width: 70, height: 28)]
    static let primary = CGRect(x: 11, y: 292, width: 110, height: 59), secondary = CGRect(x: 132, y: 292, width: 109, height: 59)
    static let knobs = [CGPoint(x: 271.5, y: 35.5), CGPoint(x: 271.5, y: 104.5)]
    static let lamp = CGPoint(x: 265, y: 284)
}

/// Colors of the radio's screen.
struct Tone {
    let night: Bool
    var back: Color { night ? Color(red: 0.027, green: 0.024, blue: 0.02) : Color(red: 0.055, green: 0.075, blue: 0.09) }
    var text: Color { night ? Color(red: 0.88, green: 0.82, blue: 0.73) : Color(red: 0.92, green: 0.93, blue: 0.92) }
    var dim: Color { night ? Color(red: 0.64, green: 0.56, blue: 0.47) : Color(red: 0.64, green: 0.69, blue: 0.71) }
    var amber: Color { night ? Color(red: 0.94, green: 0.62, blue: 0.35) : Color(red: 0.96, green: 0.73, blue: 0.45) }
    var line: Color { night ? Color(red: 0.25, green: 0.21, blue: 0.17) : Color(red: 0.23, green: 0.29, blue: 0.32) }
    var key: Color { night ? Color(red: 0.11, green: 0.09, blue: 0.07) : Color(red: 0.12, green: 0.16, blue: 0.19) }
    var legend: Color { night ? Color(red: 0.94, green: 0.88, blue: 0.80) : Color(red: 0.92, green: 0.90, blue: 0.86) }
}

extension View { func place(_ r: CGRect) -> some View { frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY) } }

struct RadioPanel: View {
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var model = model
        let night = model.isNight(system: scheme == .dark), tone = Tone(night: night)
        ZStack(alignment: .topLeading) {
            Art.panel[night]!.resizable().frame(width: Panel.size.width, height: Panel.size.height).accessibilityHidden(true)
            Display(tone: tone).place(Panel.display).clipped()
            timeKey(0, "pause.fill", "Pause", model.rate == .paused, tone) { model.setRate(.paused) }
            timeKey(1, "play.fill", "Live speed", model.rate == .live, tone) { model.setRate(.live) }
            timeKey(2, "forward.fill", "Fast", model.rate.rawValue > 1, tone) { model.setRate(.fast) }
            bigKey(Panel.primary, primary, tone, id: "primary")
            bigKey(Panel.secondary, secondary, tone, id: "secondary")
            Knob(value: $model.settings.volume, name: "Volume", tone: tone).position(Panel.knobs[0])
            Knob(value: $model.settings.squelch, name: "Squelch", tone: tone).position(Panel.knobs[1])
            if model.transmitting {
                Circle().fill(Color(red: 1, green: 0.25, blue: 0.15)).frame(width: 6, height: 6).shadow(color: .red, radius: 5).position(Panel.lamp).allowsHitTesting(false)
            }
        }
        .frame(width: Panel.size.width, height: Panel.size.height)
    }

    private struct Key { let title: String; var enabled = true; var flashing = false; let action: () -> Void }
    private var primary: Key {
        switch model.screen {
        case .home: model.hasCase ? Key(title: "CONTINUE") { model.continueCase() } : Key(title: "NEW CASE") { model.newCase() }
        case .log:
            if model.review != nil { Key(title: "REVIEW", flashing: true) { model.screen = .review } }
            // Someone waiting for an answer comes first. Otherwise this key asks the instructor.
            else if model.game?.state.prompt != nil { Key(title: "REPLY", flashing: true) { model.screen = .reply } }
            else { Key(title: "INSTRUCTOR") { model.openLessons() } }
        case .plan: Key(title: "SEND", enabled: model.draft != nil) { model.sendPlan() }
        case .review: Key(title: "DONE") { model.putAwayReview() }
        case .confirmSuspend: Key(title: "SUSPEND") { model.suspend() }
        case .confirmClear: Key(title: "CLEAR ALL") { model.clearEverything() }
        case .settings, .record, .about: Key(title: "BACK") { model.screen = .home }
        case .reply, .orders: Key(title: "BACK") { model.screen = .log }
        case .lessons: Key(title: "BACK") { model.closeLessons() }
        case .lesson: Key(title: "NEXT") { model.nextStep() }
        }
    }
    private var secondary: Key {
        switch model.screen {
        case .home: Key(title: "SETTINGS") { model.screen = .settings }
        case .log: model.review != nil ? Key(title: "DONE") { model.putAwayReview() } : Key(title: "ORDERS") { model.screen = .orders }
        case .review: Key(title: "CHART") { model.screen = .log }
        case .plan: Key(title: "BACK") { model.dropPlan() }
        case .confirmSuspend: Key(title: "BACK") { model.screen = .orders; model.draft = nil }
        case .confirmClear: Key(title: "KEEP") { model.screen = .settings }
        case .settings: Key(title: "ABOUT") { model.screen = .about }
        case .record, .about: Key(title: "HOME") { model.screen = .home }
        case .reply: Key(title: "ORDERS") { model.screen = .orders }
        case .lessons: Key(title: "", enabled: false) {}
        case .lesson: Key(title: model.isIntroducing ? "SKIP" : "CLOSE") { model.closeLessons() }
        case .orders: Key(title: "MENU") { model.save(); model.rate = .paused; model.screen = .home }
        }
    }
    private func bigKey(_ r: CGRect, _ k: Key, _ tone: Tone, id: String) -> some View {
        Button(action: k.action) {
            Text(k.title).font(.radio(21, bold: true)).foregroundStyle(tone.legend.opacity(k.enabled ? 1 : 0.35))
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

/// Turn by dragging up and down.
struct Knob: View {
    @Binding var value: Double
    let name: String, tone: Tone
    @State private var start: Double?
    var body: some View {
        ZStack {
            Color.clear.frame(width: 50, height: 58).contentShape(Rectangle())
            Capsule().fill(tone.legend.opacity(0.85)).frame(width: 2, height: 8).offset(y: -9.5).rotationEffect(.degrees(-135 + 270 * value)).offset(y: -2)
        }
        .gesture(DragGesture(minimumDistance: 2).onChanged { g in
            if start == nil { start = value }
            value = min(max(start! - g.translation.height / 130 + g.translation.width / 260, 0), 1)
        }.onEnded { _ in start = nil })
        .accessibilityElement().accessibilityLabel(name).accessibilityValue("\(Int(value * 100)) percent")
        .accessibilityAdjustableAction { value = min(max(value + ($0 == .increment ? 0.1 : -0.1), 0), 1) }
    }
}
