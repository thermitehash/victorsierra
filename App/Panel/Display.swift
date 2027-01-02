import SwiftUI
import StationCore

/// The radio's screen, 228 by 234 points.
struct Display: View {
    let tone: Tone
    @Environment(GameModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            switch model.screen {
            case .log: header; rule; LogView(tone: tone); if model.review == nil { if !model.heldOrders.isEmpty { HeldOrders(tone: tone) }; speeds }
            case .ship: ShipView(tone: tone)
            case .weather: title("WEATHER"); WeatherPage(tone: tone)
            case .reply: title(answering); replies; if !model.heldOrders.isEmpty { HeldOrders(tone: tone) }
            case .orders: title("ORDERS"); OrdersList(tone: tone)
            case .plan: Planner(tone: tone)
            case .confirmSuspend: title("SUSPEND THE SEARCH?"); suspendText
            case .lessons: title("YOUR INSTRUCTOR"); LessonList(tone: tone)
            case .lesson: LessonView(tone: tone)
            case .review: title("CASE REVIEW"); ReviewView(tone: tone)
            default: EmptyView()        // the menu's pages are in `MenuStage`
            }
            Spacer(minLength: 0)
            SoftKeys(tone: tone)
        }
        .frame(width: Panel.display.width, height: Panel.display.height, alignment: .top)
        // Without this, a plain color spreads to the edge of the phone and covers the knobs.
        .background(tone.back, ignoresSafeAreaEdges: []).foregroundStyle(tone.text)
    }

    private var rule: some View { Rectangle().fill(tone.line).frame(height: 1).padding(.horizontal, 9) }
    private func title(_ t: String) -> some View {
        VStack(spacing: 5) {
            HStack { Text(t).foregroundStyle(tone.name(t)).lineLimit(1).minimumScaleFactor(0.7); Spacer(); if let g = model.game, !g.isClosed { Text(Clock.text(g.clock)).foregroundStyle(tone.dim) } }.font(.radio(15, bold: true))
            Rectangle().fill(tone.line).frame(height: 1)
        }.padding(.horizontal, 9).padding(.top, 8)
    }
    private func paragraph(_ t: String) -> some View { Text(t).font(.radio(15)).lineSpacing(1).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 9).padding(.top, 8) }

    private var header: some View {
        HStack(alignment: .top, spacing: 7) {
            Text("16").font(.radio(40, bold: true)).foregroundStyle(tone.amber).frame(height: 36).accessibilityLabel("Channel 16")
            VStack(alignment: .leading, spacing: 1) {
                Text(Coast.now.isAbroad ? "25W  INT" : "25W  USA").foregroundStyle(tone.dim)
                HStack(spacing: 4) { Text("RX"); SignalBars(quality: model.signal, tone: tone) }
                // The wind and the waves are on the chart's weather layers. The tide has no other place that is always in sight.
                if let tide { Text("TIDE  " + tide).font(.radio(11)).foregroundStyle(tone.amber).lineLimit(1).accessibilityIdentifier("tide") }
            }.font(.radio(12)).padding(.top, 3)
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                Text(clock).font(.radio(26, bold: true)).monospacedDigit().accessibilityIdentifier("clock")
                Text("SIMULATED RADIO").font(.radio(11)).foregroundStyle(tone.dim)
            }
        }.padding(.horizontal, 9).padding(.top, 6).padding(.bottom, 3)
    }
    private var tide: String? { _ = model.beat; return model.game?.tide?.text }
    private var clock: String { _ = model.beat; let t = Clock.text(model.game?.clock ?? 0); return t.prefix(2) + ":" + t.suffix(2) }

    private var speeds: some View {
        HStack(spacing: 1) {
            soft("PAUSE", model.rate == .paused); soft("LIVE", model.pace == .live); soft((model.rate == .faster ? "FAST 240×" : model.rate == .fast ? "FAST 60×" : "FAST"), model.rate.rawValue > 1, held: model.rate.rawValue > 1 && model.isSlowed)
        }.frame(height: 21).accessibilityHidden(true)
    }
    /// A speed that is waiting for a call to end keeps its outline, so it's plain which one comes back.
    private func soft(_ t: String, _ on: Bool, held: Bool = false) -> some View {
        Text(t).font(.radio(12.5, bold: true)).foregroundStyle(held ? tone.amber : on ? tone.back : tone.text).frame(maxWidth: .infinity, maxHeight: .infinity).background(on && !held ? tone.amber : tone.key, ignoresSafeAreaEdges: []).overlay { if held { Rectangle().strokeBorder(tone.amber, lineWidth: 1) } }
    }

    /// Who the answer goes to.
    private var answering: String { model.game.flatMap { g in g.question.map { "REPLY TO " + g.state.messages[$0.messageID].speaker.name } } ?? "REPLY" }
    @ViewBuilder private var replies: some View {
        if let g = model.game, let p = g.question {
            let isSnug = p.replies.count > 2 || g.state.messages[p.messageID].text.count > 110        // a long call needs the room too
            ScrollView {
                VStack(spacing: isSnug ? 4 : 5) {
                    if !g.waitingCalls.isEmpty { Text("WAITING: " + g.waitingCalls.joined(separator: ", ")).font(.radio(12, bold: true)).foregroundStyle(tone.amber).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("waitingCalls") }
                    Text(g.state.messages[p.messageID].text).font(.radio(12.5)).foregroundStyle(tone.dim).lineLimit(p.replies.count > 2 && !["dzAlongside", "odAlongside", "skAlongside", "lcxAlongside", "lcqAlongside"].contains(g.state.messages[p.messageID].line) ? 2 : nil).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(p.replies.enumerated()), id: \.offset) { i, r in
                        // "Ambulance to Pentwater, boat there in 20 min" goes on two lines, the second one small.
                        let part = r.label.split(separator: ", ", maxSplits: 1).map(String.init)
                        Row(title: part[0], note: part.count > 1 ? part[1].prefix(1).uppercased() + part[1].dropFirst() : nil, tone: tone, id: "reply\(i)", enabled: model.canReply, isSnug: isSnug) { model.reply(i) }
                    }
                }.padding(.horizontal, 9).padding(.top, 5).modifier(GoesOn.Foot())
            }.modifier(GoesOn(tone: tone))
        } else {
            paragraph("Nobody is waiting for an answer.")
            if let back = model.game?.callingBack, !back.isEmpty { paragraph("CALLING BACK\n" + back.joined(separator: "\n")).accessibilityIdentifier("callingBack") }
            Spacer()
        }
    }
    @ViewBuilder private var suspendText: some View {
        if let g = model.game {
            let w = g.survivalWindow
            VStack(alignment: .leading, spacing: 7) {
                Text("Active searching stops and the case closes.")
                Text(g.state.track.isEmpty ? "The boat hasn't searched any water yet." : "The blue lines on the chart show where the boat has searched.").foregroundStyle(tone.amber)
                if g.state.kind == .hoax { Text("You may never learn if anyone was there. What counts is what you have checked, and how much of the likely water has been searched.") }
                if g.state.kind == .overdue { Text("They should still be aboard the boat, so what counts most is how much of the likely water has been searched.") }
                else { Text("In the water: \(hours(w.hoursInWater)). Published survival at \(Int(g.state.weather.waterF.rounded()))°F: \(hours(w.survival)).") }
                Text("Searched water is never proven empty.").foregroundStyle(tone.dim)
            }.font(.radio(14)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 9).padding(.top, 8)
        }
    }
}

/// A strip that says MORE while a list of answers goes on below the screen. `Foot` goes on what scrolls.
struct GoesOn: ViewModifier {
    struct End: PreferenceKey { static let defaultValue: CGFloat = 0; static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) } }
    struct Foot: ViewModifier { func body(content: Content) -> some View { content.background(GeometryReader { g in Color.clear.preference(key: End.self, value: g.frame(in: .named("answers")).maxY) }) } }
    let tone: Tone
    @State private var end: CGFloat = 0
    func body(content: Content) -> some View {
        content.coordinateSpace(.named("answers")).scrollIndicatorsFlash(onAppear: true).onPreferenceChange(End.self) { end = $0 }
            .overlay { GeometryReader { g in
                if end > g.size.height + 8 {
                    HStack(spacing: 5) { Text("MORE"); Image(systemName: "chevron.down") }.font(.radio(11, bold: true)).foregroundStyle(tone.amber)
                        .frame(maxWidth: .infinity).frame(height: 19).background(tone.back, ignoresSafeAreaEdges: []).padding(.bottom, -2)        // on the screen only, down to BACK
                        .frame(maxHeight: .infinity, alignment: .bottom).accessibilityHidden(true)
                }
            }.allowsHitTesting(false) }
    }
}

/// "2 to 6 hours", in whole or half hours.
func hours(_ r: ClosedRange<Double>) -> String {
    func f(_ h: Double) -> String { let q = (max(h, 0) * 2).rounded() / 2; return q >= 10 || q == q.rounded() ? "\(Int(q))" : String(format: "%.1f", q) }
    let a = f(r.lowerBound), b = f(r.upperBound); return a == b ? "about \(a) hours" : "\(a) to \(b) hours"
}

/// The buttons along the bottom of the radio's screen, for what can be done on this page. Back is always on the left and the
/// way forward always on the right, in amber.
struct SoftKeys: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    struct Soft: Identifiable { let id: String, title: String; var main = false, enabled = true; let act: () -> Void }
    var body: some View {
        let keys = Self.keys(model)
        if !keys.isEmpty {
            HStack(spacing: 5) {
                ForEach(keys) { k in
                    Button(action: k.act) {
                        Text(k.title).font(.radio(14, bold: true)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 32)
                            .background(RoundedRectangle(cornerRadius: 4).fill(k.main ? (tone.isMenu ? MenuInk.orange : tone.amber) : tone.key)).foregroundStyle(k.main && !tone.isMenu ? tone.back : tone.text).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(!k.enabled).opacity(k.enabled ? 1 : 0.4).accessibilityIdentifier(k.id)
                }
            }.padding(.horizontal, 7).padding(.vertical, 4)
        }
    }
    static func keys(_ model: GameModel) -> [Soft] {
        func back(_ t: String = "BACK", _ act: @escaping () -> Void) -> Soft { Soft(id: "back", title: t, act: act) }
        func go(_ t: String, enabled: Bool = true, _ act: @escaping () -> Void) -> Soft { Soft(id: "go", title: t, main: true, enabled: enabled, act: act) }
        switch model.screen {
        case .home: return []
        case .career(let p): return model.careerKeys(p).map { Soft(id: $0.id, title: $0.title, main: $0.main, enabled: $0.enabled, act: $0.act) }
        case .cases: return [back { model.screen = .settings }]
        case .log: return model.review == nil ? [] : [back("FINISH") { model.putAwayReview() }, go("SEE THE REVIEW") { model.screen = .review }]
        case .review: return [back("CHART") { model.screen = .log }, go("FINISH") { model.putAwayReview() }]
        case .ship: return [back("CLOSE") { model.closeShip() }, model.followed.flatMap(Searcher.init).flatMap { u in u != .boat && model.game?.canSearch(u) == true ? Soft(id: "plan", title: "SEARCH") { model.openPlanner(for: u) } : nil }, model.isFollowing ? nil : go("FOLLOW") { model.isFollowing = true }].compactMap { $0 }
        case .weather: return [back { model.screen = .log }]
        case .reply: return [back { model.pressReply() }]
        case .orders: return [back { model.pressOrders() }, Soft(id: "menu", title: "MENU") { model.openMenu() }]
        case .plan: return [back { model.dropPlan() }, go("SEND", enabled: model.draft != nil && !model.isChoosing) { model.sendPlan() }]
        case .confirmSuspend: return [back { model.screen = .orders }, go("SUSPEND") { model.suspend() }]
        case .lessons: return [back { model.closeLessons() }]
        case .lesson: return [back(model.isIntroducing ? "SKIP" : "CLOSE") { model.closeLessons() }, go("NEXT") { model.nextStep() }]
        case .settings: return [back { model.screen = .home }, Soft(id: "about", title: "ABOUT") { model.screen = .about }]
        case .record, .stats: return [back { model.screen = .career(.service) }]
        case .past: return [back { model.closePast() }]
        case .about, .testers: return [back { model.screen = .settings }]
        case .howTo: return [back { model.closeHow() }, model.afterHow == nil ? nil : go("START") { model.startAfterHow() }].compactMap { $0 }
        case .confirmClear: return [back("KEEP") { model.screen = .settings }, go("CLEAR ALL") { model.clearEverything() }]
        }
    }
}

struct SignalBars: View {
    let quality: Double, tone: Tone
    var body: some View {
        HStack(alignment: .bottom, spacing: 2) { ForEach(0..<5) { i in Rectangle().fill(quality * 5 > Double(i) + 0.2 ? tone.amber : tone.line).frame(width: 3, height: 4 + CGFloat(i) * 2) } }
            .accessibilityElement().accessibilityLabel("Signal \(Int((quality * 5).rounded())) of 5")
    }
}

struct Row: View {
    let title: String, note: String?, tone: Tone, id: String
    var enabled = true
    /// Orders that end something. Each has a color of its own, and a picture for anyone who can't tell the colors apart.
    enum Mark {
        case home, stop
        var color: Color { self == .home ? Color(red: 0.16, green: 0.48, blue: 0.33) : Color(red: 0.62, green: 0.14, blue: 0.12) }
        var symbol: String { self == .home ? "house.fill" : "stop.circle.fill" }
    }
    var mark: Mark?
    /// Words to the rescue aircraft, in the color of its timer and its tracks.
    var isAir = false
    /// A little lower, so that a call and three answers fit without scrolling.
    var isSnug = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
            if let mark { Image(systemName: mark.symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(enabled || mark == .stop ? Color.white : tone.dim).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.radio(15, bold: true)).foregroundStyle(!enabled ? tone.dim.opacity(0.8) : isAir ? Ink.air : mark == nil ? tone.text : .white)
                if let note { Text(note).font(.radio(11.5)).foregroundStyle(enabled && mark != nil ? .white.opacity(0.85) : tone.dim.opacity(enabled ? 1 : 0.8)).lineLimit(2) }
            }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: isSnug ? 32 : 34, alignment: .leading).padding(.horizontal, 8).padding(.vertical, isSnug ? 2 : 3)
            .background(RoundedRectangle(cornerRadius: 3).fill((mark?.color ?? tone.key).opacity(enabled ? 1 : 0.45)))
            .overlay(alignment: .leading) { if isAir { RoundedRectangle(cornerRadius: 1.5).fill(Ink.air.opacity(enabled ? 1 : 0.45)).frame(width: 3).padding(.vertical, 3) } }
        }.buttonStyle(.plain).disabled(!enabled).accessibilityIdentifier(id)
    }
}

/// Words that appear as the voice says them. The ones ahead are hidden the first time and faint on a repeat. They still take
/// up their space, so no line jumps, and `here` marks the line being said for the page to follow.
struct Spoken: View {
    static let here = "spoken"
    /// `said` is nil when nobody is saying this.
    let text: String, said: Int?, ahead: Color
    var body: some View {
        if let said {
            let words = text.split(separator: " "), done = words.prefix(said).joined(separator: " "), rest = words.dropFirst(said).joined(separator: " ")
            ZStack(alignment: .topLeading) {
                (Text(done) + Text(done.isEmpty || rest.isEmpty ? "" : " ") + Text(rest).foregroundStyle(ahead)).fixedSize(horizontal: false, vertical: true)
                Text(done.isEmpty ? " " : done).fixedSize(horizontal: false, vertical: true).hidden().accessibilityHidden(true).id(Self.here)
            }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .ignore).accessibilityLabel(text)
        } else { Text(text).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
    }
}

/// Tells whether the player's own finger has left a list at its end. Scrolling that the game does by itself is not reported.
struct ScrollWatch: UIViewRepresentable {
    let moved: (Bool) -> Void
    func makeUIView(context: Context) -> Watcher { let w = Watcher(); w.isUserInteractionEnabled = false; w.moved = moved; return w }
    func updateUIView(_ w: Watcher, context: Context) { w.moved = moved }
    final class Watcher: UIView {
        var moved: (Bool) -> Void = { _ in }
        private var watch: NSKeyValueObservation?
        override func didMoveToWindow() {
            super.didMoveToWindow(); watch = nil
            guard window != nil else { return }
            var v = superview; while let u = v, !(u is UIScrollView) { v = u.superview }
            watch = (v as? UIScrollView)?.observe(\.contentOffset) { [weak self] s, _ in
                MainActor.assumeIsolated {
                    guard s.isTracking || s.isDragging || s.isDecelerating else { return }
                    let left = s.contentSize.height + s.adjustedContentInset.bottom - s.bounds.height - s.contentOffset.y
                    self?.moved(left < 24)
                }
            }
        }
    }
}

/// The radio log, newest at the bottom.
struct LogView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    /// New calls pull the log down only while the player is at the end of it. Heather: "It keeps knocking me back down."
    @State private var follows = true
    /// How many calls there were when the player scrolled away.
    @State private var seen = 0
    /// One conversation stays in one piece, with a bar beside it that is lit while it has the radio.
    private func talk(_ e: Exchange, _ all: [Message]) -> some View {
        let isOn = e.with == model.game?.onTheRadio
        return VStack(alignment: .leading, spacing: 5) { ForEach(e.calls.filter(all.indices.contains), id: \.self) { i in call(all[i], e) } }
            .padding(.leading, 7)
            .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 1).fill(isOn ? tone.name(e.title) : tone.line).frame(width: 2.5) }
            .padding(.bottom, 3)
    }
    private func call(_ m: Message, _ e: Exchange) -> some View {
        let isOurs = m.speaker == .station, isPlaying = model.onAir?.id == m.id
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text(isOurs ? "STATION TO " + e.title : m.speaker.name).lineLimit(1).minimumScaleFactor(0.75)
                if isPlaying { Image(systemName: "speaker.wave.2.fill").font(.system(size: 9)).accessibilityLabel("Playing") }
                Spacer(); Text(Clock.text(m.time))
            }.font(.radio(13, bold: true)).foregroundStyle(isOurs ? tone.dim : tone.name(m.speaker.name))
            Spoken(text: m.text, said: isPlaying ? model.wordsSaid : nil, ahead: model.isReplay ? tone.dim.opacity(0.7) : .clear).font(.radio(15))
        }
        .id(m.id).contentShape(Rectangle()).onTapGesture { model.hear(m) }.accessibilityElement(children: .combine).accessibilityAction(named: "Hear again") { model.hear(m) }
    }
    var body: some View {
        let _ = model.beat
        let all = model.game?.state.messages ?? [], shown = all.suffix(60).filter { !model.waiting.contains($0.id) }
        ScrollViewReader { r in
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Exchange.sorted(shown)) { e in talk(e, all) }
                    if let r = model.review, let o = model.game?.state.outcome {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("CASE CLOSED").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                            Text(o.ending(model.game?.state.kind)).font(.radio(15)); Text("\(r.summary): \(r.score) of 100").font(.radio(15, bold: true)); Text("The chart now shows what really happened.").font(.radio(13)).foregroundStyle(tone.dim)
                        }.id("end").frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("closed")
                    }
                }.padding(.horizontal, 9).padding(.vertical, 4)
                .background(ScrollWatch { end in if follows, !end { seen = all.count }; if follows != end { follows = end } })
            }
            .padding(.bottom, 5)        // the last line scrolls to this edge, clear of the keys below
            .accessibilityIdentifier("log")         // on the list itself, or the key below it is called "log" too
            .overlay(alignment: .bottom) {
                if !follows {
                    let new = all.count - seen
                    Button { follows = true; withAnimation { r.scrollTo(model.review == nil ? AnyHashable(all.last?.id) : AnyHashable("end"), anchor: .bottom) } } label: {
                        Label(new > 0 ? "\(new) NEW CALL\(new == 1 ? "" : "S")" : "LATEST", systemImage: "arrow.down").font(.radio(12.5, bold: true)).foregroundStyle(new > 0 ? tone.back : tone.text)
                            .padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(new > 0 ? tone.amber : tone.key)).overlay(Capsule().strokeBorder(tone.line, lineWidth: 1)).frame(minWidth: 90, minHeight: 36).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("newCalls")
                }
            }
            .onAppear { r.scrollTo(all.last?.id, anchor: .bottom); if model.review != nil { r.scrollTo("end", anchor: .bottom) } }
            .onChange(of: all.count) { if follows, model.onAir == nil { withAnimation { r.scrollTo(all.last?.id, anchor: .bottom) } } }
            .onChange(of: model.wordsSaid) { if follows, model.onAir != nil { withAnimation(.linear(duration: 0.15)) { r.scrollTo(Spoken.here, anchor: .bottom) } } }
            .onChange(of: model.onAir?.id) { if follows, model.onAir == nil, !model.isReplay { r.scrollTo(model.review == nil ? AnyHashable(all.last?.id) : AnyHashable("end"), anchor: .bottom) } }
            .onChange(of: model.review) { follows = true; r.scrollTo("end", anchor: .bottom) }
        }
    }
}

/// Orders that wait until the station has finished talking with somebody else.
struct HeldOrders: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let held = model.heldOrders
        if let h = held.first, let g = model.game {
            HStack(spacing: 5) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("NEXT: \(h.to.name)" + (held.count > 1 ? ", \(held.count - 1) MORE" : "")).font(.radio(10.5)).foregroundStyle(tone.name(h.to.name))
                    Text(g.title(of: h)).font(.radio(13.5, bold: true))
                }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                Button { model.sendHeldNow(0) } label: { Text("SEND NOW").font(.radio(12, bold: true)).foregroundStyle(tone.back).padding(.horizontal, 7).frame(height: 30).background(tone.amber, in: RoundedRectangle(cornerRadius: 4)).contentShape(Rectangle()) }.accessibilityIdentifier("sendNow")
                Button { model.dropHeld(0) } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(tone.text).frame(width: 30, height: 30).background(tone.back, in: RoundedRectangle(cornerRadius: 4)).contentShape(Rectangle()) }.accessibilityLabel("Take this order back").accessibilityIdentifier("dropHeld")
            }
            .buttonStyle(.plain).padding(.horizontal, 7).padding(.vertical, 3).background(RoundedRectangle(cornerRadius: 4).fill(tone.key)).padding(.horizontal, 4).padding(.bottom, 4)
            .accessibilityElement(children: .contain).accessibilityIdentifier("held")
        }
    }
}

struct OrdersList: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let _ = model.beat
        ScrollView {
            VStack(spacing: 4) {
                if let g = model.game { ForEach(g.orders, id: \.self) { o in
                    let a = g.available(o), held = model.heldOrders.first { $0.isFor(o) }
                    Row(title: g.title(of: o), note: held.map { "Waiting to send to \($0.to.name). Tap to send it now." } ?? a.note, tone: tone, id: "order-\(o.rawValue)", enabled: a.allowed, mark: o == .recall || o == .recall2 ? .home : o == .suspend ? .stop : nil, isAir: o.isForAircraft) { model.perform(o) }
                } }
            }.padding(.horizontal, 9).padding(.vertical, 5)
        }
    }
}

/// The instructor's lessons for this moment.
struct LessonList: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                ForEach(model.lessonList) { l in
                    Row(title: l.title, note: model.heard.contains(l.id) ? "Heard. Tap to hear it again." : model.note(l), tone: tone, id: "lesson-\(l.id)") { model.open(l) }
                }
            }.padding(.horizontal, 9).padding(.vertical, 5)
        }
    }
}

/// One part of a lesson: the instructor's words, then this case's numbers.
struct LessonView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        if let l = model.lesson {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text(l.title.uppercased()).foregroundStyle(tone.amber).lineLimit(1).minimumScaleFactor(0.8); Spacer(); Text("\(model.step + 1) of \(l.steps.count)").foregroundStyle(tone.dim) }.font(.radio(14, bold: true)).padding(.top, 8)
                Rectangle().fill(tone.line).frame(height: 1)
                ScrollViewReader { r in ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        Spoken(text: l.steps[model.step], said: model.onAir?.speaker == .instructor ? model.wordsSaid : nil, ahead: tone.dim.opacity(0.7)).font(.radio(15.5)).lineSpacing(1).accessibilityIdentifier("lessonText")
                        if let n = model.note(l) {
                            VStack(alignment: .leading, spacing: 0) { Text(model.careerPage != nil ? "YOUR CAREER" : "THIS CASE").font(.radio(11, bold: true)).foregroundStyle(tone.dim); Text(n).font(.radio(13)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true) }
                        }
                        if model.hasVoices, !l.isUnvoiced { Button { model.repeatStep() } label: { Label("Hear it again", systemImage: "speaker.wave.2.fill") }.font(.radio(13, bold: true)).foregroundStyle(tone.text).buttonStyle(.plain) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.onChange(of: model.wordsSaid) { if model.wordsSaid > 0 { withAnimation(.linear(duration: 0.15)) { r.scrollTo(Spoken.here, anchor: .bottom) } } } }
            }.padding(.horizontal, 9)
        }
    }
}

/// Search planning: the station suggests, the player adjusts and sends.
struct Planner: View {
    let tone: Tone
    /// The same controls over the chart, for when the radio is away: keys along the top, words along the bottom.
    var isBar = false
    @Environment(GameModel.self) private var model
    var body: some View {
        if isBar { bar } else if let g = model.game, let d = model.draft {
            let u = model.planFor, e = g.estimate(d, for: u), objection = g.objection(to: d, for: u), caution = g.caution(d, for: u), picks = model.searchers.count > 1
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 10) { if picks || u != .boat { who(u) } else { Text("SEARCH PLAN").foregroundStyle(tone.amber).lineLimit(1) }; Spacer(minLength: 0); Button { model.openBestLesson() } label: { Label("Learn", systemImage: "graduationcap.fill").labelStyle(Brief(isShort: picks || u != .boat)).lineLimit(1).fixedSize() }.foregroundStyle(tone.text).accessibilityIdentifier("learn").accessibilityHint("A short lesson from your instructor. Time stops."); if model.advice != nil, model.draft != model.advice?.plan { Button("Advice") { model.useAdvice() }.foregroundStyle(tone.amber).accessibilityIdentifier("useAdvice") } }.font(.radio(14, bold: true)).buttonStyle(.plain).padding(.top, 6)
                if model.isChoosing { choices(g) } else {
                PatternPicker(tone: tone, kind: d.kind)
                sizes(d)
                if u == .boat, g.canSplit { split(d) }
                // A crew that can't do it has no time on scene, and what they say needs the room.
                if objection == nil { Text("On scene \(Clock.text(e.onScene)), \(length(e, d))." + (u == .boat ? " Fuel \(Int((g.fuelLeft * 100).rounded()))%, crew \(String(format: "%.1f", g.crewHoursLeft)) h." : "")).font(.radio(12)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("onScene") }
                ScrollView {
                    Text(objection ?? (caution.map { $0 + " " } ?? "") + (model.advice?.plan == d ? "Why: \(model.advice!.why)" : "\(d.kind.use) Drag the ring on the chart to move it, or a corner to turn it.\(d.around == nil ? "" : " The violet ring moves the aircraft's water.")")).font(.radio(12)).foregroundStyle(objection == nil && caution == nil ? tone.dim : tone.amber).frame(maxWidth: .infinity, alignment: .leading)
                }
                }
            }.padding(.horizontal, 9)
        } else {
            Text("No useful search is possible right now. The likely area may be ashore, or the boat may need fuel.").font(.radio(15)).padding(9)
        }
    }
    @ViewBuilder private var bar: some View {
        if let g = model.game, let d = model.draft {
            let u = model.planFor, e = g.estimate(d, for: u), objection = g.objection(to: d, for: u), caution = g.caution(d, for: u), picks = model.searchers.count > 1 || u != .boat, splits = u == .boat && g.canSplit
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        PatternPicker(tone: tone, kind: d.kind).frame(width: 232)
                        if SeaChart.now.contains(g.kayak.position) { word("On \(g.sceneName)", "center-kayak") { model.movePlan(to: g.kayak.position) } }
                        if let c = g.datum { word("On datum", "center-datum") { model.movePlan(to: c) } }
                        if model.advice != nil { word("Advice", "bar-advice") { model.useAdvice() } }
                        Button { model.dropPlan() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(tone.text).frame(width: 40, height: 40).background(tone.key, ignoresSafeAreaEdges: []) }.buttonStyle(.plain).accessibilityLabel("Drop this plan")
                    }
                    HStack(spacing: 6) {
                        sizes(d).environment(\.stepperHeight, 40)
                        Button { model.sendPlan() } label: { Text("SEND").font(.radio(16, bold: true)).foregroundStyle(tone.back).frame(width: 74, height: 40).background(tone.amber, ignoresSafeAreaEdges: []) }.buttonStyle(.plain).disabled(model.isChoosing).opacity(model.isChoosing ? 0.4 : 1).accessibilityIdentifier("bar-send")
                    }
                }
                .modifier(Slab(tone: tone))
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    if model.isChoosing { chips } else {
                    if picks { who(u).frame(maxWidth: 126, minHeight: 32).padding(.horizontal, 6).background(tone.key, ignoresSafeAreaEdges: []) }
                    Text(objection ?? "On scene \(Clock.text(e.onScene)), \(length(e, d)). \(caution ?? (picks ? "Drag the ring or a corner." : "Drag the ring to move it, or a corner to turn it."))").font(.radio(12)).foregroundStyle(objection == nil && caution == nil ? tone.dim : tone.amber).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("bar-text")
                    if splits { split(d).frame(width: picks ? 150 : 190) }
                    }
                }.modifier(Slab(tone: tone))
            }.padding(.vertical, 12)
        }
    }
    /// Whom the plan is for. A tap shows everyone who could have one.
    private func who(_ u: Searcher) -> some View {
        Button { model.isChoosing.toggle() } label: {
            HStack(spacing: 4) { Text(Script.shown(u.name).uppercased()).font(.radio(14, bold: true)).lineLimit(1).minimumScaleFactor(0.7); if model.searchers.count > 1 { Image(systemName: model.isChoosing ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .bold)) } }
                .foregroundStyle(u == .aircraft ? Ink.air : tone.amber).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(model.searchers.count < 2).accessibilityIdentifier("planFor").accessibilityLabel("Plan for \(Script.shown(u.name))").accessibilityHint("Pick another crew to plan for")
    }
    private func choices(_ g: Game) -> some View {
        ScrollView { VStack(spacing: 4) { ForEach(model.searchers, id: \.self) { u in
            Row(title: Script.shown(u.name), note: u == model.planFor ? "You're planning for them now." : g.pattern(of: u) == nil ? "No pattern from you yet." : "Replaces the pattern you gave them.", tone: tone, id: "for-\(u.rawValue)", isAir: u == .aircraft) { model.openPlanner(for: u) }
        } } }
    }
    private var chips: some View {
        HStack(spacing: 6) { ForEach(model.searchers, id: \.self) { u in
            Button { model.openPlanner(for: u) } label: { Text(Script.shown(u.name)).font(.radio(12, bold: true)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(u == model.planFor ? tone.back : u == .aircraft ? Ink.air : tone.text).frame(maxWidth: .infinity, minHeight: 34).background(u == model.planFor ? tone.amber : tone.key, ignoresSafeAreaEdges: []).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityIdentifier("for-\(u.rawValue)")
        } }
    }
    /// Without its word where the crew's name needs the room.
    private struct Brief: LabelStyle {
        let isShort: Bool
        func makeBody(configuration: Configuration) -> some View { HStack(spacing: 4) { configuration.icon; if !isShort { configuration.title } }.accessibilityElement(children: .combine) }
    }
    /// How much of the chart each bar covers, with its margin.
    static let topBar: CGFloat = 124, bottomBar: CGFloat = 62
    private struct Slab: ViewModifier {
        let tone: Tone
        func body(content: Content) -> some View {
            content.padding(9).frame(width: 520).background(tone.back.opacity(0.95), in: RoundedRectangle(cornerRadius: 9)).foregroundStyle(tone.text)
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.13), lineWidth: 0.8)).contentShape(Rectangle())
        }
    }
    private func length(_ e: (chance: Double, onScene: Double, minutes: Double, passes: Int), _ d: SearchPlan) -> String {
        let m = Int(e.minutes.rounded())
        return d.kind != .victorSierra ? "takes \(m) min" : e.passes == 2 ? "\(m) min a pass, run twice" : "\(m) min, one pass only"
    }
    private func word(_ t: String, _ id: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(t).font(.radio(12, bold: true)).foregroundStyle(tone.amber).frame(maxWidth: .infinity, minHeight: 40).background(tone.key, ignoresSafeAreaEdges: []) }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
    @ViewBuilder private func sizes(_ d: SearchPlan) -> some View {
        let r = model.reach
        HStack(spacing: 5) {
            switch d.kind {
            case .victorSierra: Stepper2(name: "RADIUS", text: miles(d.spacing), tone: tone) { step(\.spacing, r.step * $0, r.step, max(3 * Unit.nm, r.radius * 2)) }; turn(d)
            case .expandingSquare: Stepper2(name: "LANES", text: miles(d.spacing), tone: tone) { step(\.spacing, r.laneStep * $0, r.leastLane, max(Unit.nm, 3 * r.lane)) }; Stepper2(name: "SIZE", text: miles(d.width), tone: tone) { step(\.width, r.step * $0, r.least, r.wide) }
            case .parallelTrack: Stepper2(name: "LANES", text: short(d.spacing), tone: tone) { step(\.spacing, r.laneStep * $0, r.leastLane, max(Unit.nm, 3 * r.lane)) }; Stepper2(name: "LONG", text: short(d.length), tone: tone) { step(\.length, r.step * $0, 2 * r.least, r.long) }; Stepper2(name: "WIDE", text: short(d.width), tone: tone) { step(\.width, r.step * $0, r.least, r.wide) }
            }
        }
        if d.kind != .victorSierra { HStack(spacing: 5) { turn(d) }.frame(maxWidth: isBar ? 105 : .infinity) }
    }
    /// The aircraft takes the water around this plan, or searches the whole area as before.
    private func split(_ d: SearchPlan) -> some View {
        let isOn = d.around != nil
        return Button { model.toggleSplit() } label: {
            HStack(spacing: 7) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square").font(.system(size: 14, weight: .bold)).foregroundStyle(isOn ? Ink.air : tone.dim)
                Text(isBar && model.searchers.count > 1 ? "Aircraft around it" : "Aircraft searches around it").font(.radio(12, bold: true)).foregroundStyle(tone.text).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0)
            }.padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 32).background(tone.key, ignoresSafeAreaEdges: []).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("split").accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func turn(_ d: SearchPlan) -> some View {
        Stepper2(name: "FIRST LEG", text: String(format: "%03d°", Int(d.heading.rounded()) % 360), tone: tone) { model.turnFirstLeg($0) }
    }
    private func miles(_ m: Double) -> String {
        if m >= 9.95 * Unit.nm { return String(format: "%.1f", m / Unit.nm).replacingOccurrences(of: ".0", with: "") + " nm" }       // short enough for its box
        return String(format: "%.2f", m / Unit.nm).replacingOccurrences(of: #"0$"#, with: "", options: .regularExpression) + " nm"
    }
    /// Three boxes share a row, so a number with two decimals goes without its unit there.
    private func short(_ m: Double) -> String { let t = miles(m); return t.count > 6 ? t.replacingOccurrences(of: " nm", with: "") : t }
    private func step(_ k: WritableKeyPath<SearchPlan, Double>, _ by: Double, _ low: Double, _ high: Double) { guard var d = model.draft else { return }; d[keyPath: k] = min(max(d[keyPath: k] + by, low), high); model.draft = d }
}
struct PatternPicker: View {
    let tone: Tone, kind: PatternKind
    @Environment(GameModel.self) private var model
    var body: some View {
        HStack(spacing: 1) {
            ForEach(PatternKind.allCases, id: \.self) { k in
                Button { model.setKind(k) } label: {
                    Text(k == .victorSierra ? "Victor\nSierra" : k == .expandingSquare ? "Expanding\nsquare" : "Parallel\ntracks").font(.radio(12, bold: true)).multilineTextAlignment(.center).lineSpacing(-2)
                        .frame(maxWidth: .infinity, minHeight: 34).background(kind == k ? tone.amber : tone.key, ignoresSafeAreaEdges: []).foregroundStyle(kind == k ? tone.back : tone.text)
                }.buttonStyle(.plain).accessibilityLabel(k.name).accessibilityAddTraits(kind == k ? .isSelected : [])
            }
        }
    }
}
struct Stepper2: View {
    let name: String, text: String, tone: Tone
    @Environment(\.stepperHeight) private var height
    let change: (Double) -> Void
    var body: some View {
        HStack(spacing: 0) {
            key("minus", -1); VStack(spacing: -1) { Text(name).font(.radio(8.5)).foregroundStyle(tone.dim); Text(text).font(.radio(12, bold: true)).minimumScaleFactor(0.7).lineLimit(1) }.frame(maxWidth: .infinity); key("plus", 1)
        }.frame(height: height).background(tone.key, ignoresSafeAreaEdges: [])
        .accessibilityElement().accessibilityIdentifier("step-\(name)").accessibilityLabel(name.capitalized).accessibilityValue(text.contains(".") && !text.contains("nm") ? text + " nm" : text).accessibilityAdjustableAction { change($0 == .increment ? 1 : -1) }
    }
    private func key(_ s: String, _ v: Double) -> some View { Button { change(v) } label: { Image(systemName: s).font(.system(size: 10, weight: .bold)).foregroundStyle(tone.amber).frame(width: height > 30 ? 30 : 21, height: height).contentShape(Rectangle()) }.buttonStyle(.plain).buttonRepeatBehavior(.enabled) }
}
/// Stepper keys are bigger on the chart, where there is room for a thumb.
private struct StepperHeight: EnvironmentKey { static let defaultValue: CGFloat = 29 }
extension EnvironmentValues { var stepperHeight: CGFloat { get { self[StepperHeight.self] } set { self[StepperHeight.self] = newValue } } }
