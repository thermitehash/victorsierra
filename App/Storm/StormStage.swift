import SwiftUI
import StationCore

/// The November storm: its chart, and the radio on the right.
struct StormStage: View {
    let desk: StormDesk, size: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let scale = size.height / Panel.size.height, panel = Panel.size.width * scale, open = max(size.width - panel, 100), night = isNight, k = size.height / MenuStage.height
        ZStack(alignment: .topLeading) {
            StormChartView(desk: desk, size: CGSize(width: open, height: size.height), isNight: night)
            VStack(alignment: .leading, spacing: 8) {
                MenuBack(title: "MENU") { model.closeStorm() }
                StormSky(desk: desk, tone: Tone(night: night))
            }.scaleEffect(k, anchor: .topLeading).offset(x: 50 * k, y: 14 * k)
            StormPanel(desk: desk, tone: Tone(night: night)).frame(width: Panel.size.width, height: Panel.size.height).scaleEffect(scale, anchor: .topLeading)
                .frame(width: panel, height: size.height, alignment: .topLeading).offset(x: open)
        }.frame(width: size.width, height: size.height, alignment: .topLeading).clipped().accessibilityElement(children: .contain).accessibilityIdentifier("storm")
    }
    private var isNight: Bool { switch model.settings.chart { case .followCase: desk.isDark; case .day: false; case .night: true; case .phone: scheme == .dark } }
}

/// The wind, the waves and the water, as the desk would have them from its own reports.
private struct StormSky: View {
    let desk: StormDesk, tone: Tone
    var body: some View {
        let t = desk.clock, w = StormWeather.wind(t), knots = Int((w.knots / 5).rounded()) * 5, from = ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"][Int((w.from / 45).rounded()) % 8]
        VStack(alignment: .leading, spacing: 1) {
            Text(StormGame.words(t).date).foregroundStyle(tone.amber)
            Text("Wind \(knots) knots"); Text("from the \(from)"); Text("Waves \(Int(StormWeather.seasFeet(t).rounded())) feet"); Text("Water \(Int((StormWeather.waterC * 9 / 5 + 32).rounded()))°F").foregroundStyle(tone.dim)
        }.font(.radio(13)).foregroundStyle(tone.onChart).padding(.horizontal, 10).padding(.vertical, 6).background(RoundedRectangle(cornerRadius: 7).fill(tone.back.opacity(0.9)))
            .accessibilityElement(children: .combine).accessibilityIdentifier("storm-sky")
    }
}

/// The same radio as in every other case, with the storm's own pages on its screen.
private struct StormPanel: View {
    let desk: StormDesk, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let isOn = desk.review == nil && desk.page != .intro, waits = desk.prompt != nil
        ZStack(alignment: .topLeading) {
            Art.panel[tone.night]!.resizable().frame(width: Panel.size.width, height: Panel.size.height).accessibilityHidden(true)
            StormDisplay(desk: desk, tone: tone).place(Panel.display).clipped()
            time(0, "pause.fill", "Pause", desk.rate == .paused) { desk.setRate(.paused) }
            time(1, "play.fill", "Live speed", desk.rate == .live) { desk.setRate(.live) }
            time(2, "forward.fill", "Fast", desk.rate.rawValue > 1) { desk.setRate(.fast) }
            big(Panel.primary, "REPLY", id: "primary", enabled: isOn && (waits || desk.page == .reply), flashing: isOn && waits && ![.reply, .area].contains(desk.page)) { desk.pressReply() }
            big(Panel.secondary, "ORDERS", id: "secondary", enabled: isOn) { desk.pressOrders() }
            Knob(kind: .volume, tone: tone).position(Panel.knobs[0])
            Knob(kind: .squelch, tone: tone).position(Panel.knobs[1])
            if let k = model.knob { KnobReadout(kind: k, tone: tone).place(Panel.readout) }
        }
    }
    private func time(_ i: Int, _ symbol: String, _ name: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: symbol).font(.system(size: 12, weight: .bold)).foregroundStyle(on ? tone.amber : tone.legend.opacity(0.8)).frame(maxWidth: .infinity, maxHeight: .infinity) }
            .buttonStyle(Pressed(corner: 5)).place(Panel.time[i]).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("time\(i)")
    }
    private func big(_ r: CGRect, _ title: String, id: String, enabled: Bool, flashing: Bool = false, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(title).font(.radio(21, bold: true)).foregroundStyle(tone.legend.opacity(enabled ? 1 : 0.28)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 5).frame(maxWidth: .infinity, maxHeight: .infinity) }
            .buttonStyle(Pressed(corner: 7)).disabled(!enabled).overlay { if flashing { Glow(color: tone.amber).allowsHitTesting(false) } }.place(r).accessibilityIdentifier(id)
    }
}

private struct StormDisplay: View {
    let desk: StormDesk, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        VStack(spacing: 0) {
            switch desk.page {
            case .intro: title("THE NOVEMBER STORM", false); page { words(StormWords.disclaimer); words(StormWords.judged, tone.amber); words(StormWords.seat) }
            case .log: header; StormLog(desk: desk, tone: tone)
            case .reply: title("REPLY"); page { question }
            case .orders: title("ORDERS"); page { orders }
            case .area: title("SEARCH AREA"); page { area }
            case .suspend: title("SUSPEND THE SEARCH?"); page { words("Everyone goes home, and the case closes. You can't start the search again. It never proves that nobody is out there.") }
            case .review: title("CASE REVIEW", false); page { review }
            case .history: title("WHAT REALLY HAPPENED", false); StormHistory(tone: tone)
            }
            Spacer(minLength: 0)
            keys
        }.frame(width: Panel.display.width, height: Panel.display.height, alignment: .top).background(tone.back, ignoresSafeAreaEdges: []).foregroundStyle(tone.text)
    }

    private func title(_ t: String, _ hasClock: Bool = true) -> some View {
        VStack(spacing: 5) {
            HStack { Text(t).foregroundStyle(tone.amber).lineLimit(1).minimumScaleFactor(0.7); Spacer(); if hasClock { Text(StormGame.words(desk.clock).time).foregroundStyle(tone.dim) } }.font(.radio(15, bold: true))
            Rectangle().fill(tone.line).frame(height: 1)
        }.padding(.horizontal, 9).padding(.top, 8)
    }
    private func page(@ViewBuilder _ c: () -> some View) -> some View {
        ScrollView { VStack(alignment: .leading, spacing: 6) { c() }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading) }.modifier(MoreBelow())
    }
    private func words(_ t: String, _ c: Color? = nil) -> some View { Text(t).font(.radio(15)).foregroundStyle(c ?? tone.text).fixedSize(horizontal: false, vertical: true) }

    private var header: some View {
        VStack(spacing: 3) {
            HStack(alignment: .top, spacing: 7) {
                Text("16").font(.radio(36, bold: true)).foregroundStyle(tone.amber).frame(height: 32).accessibilityLabel("Channel 16")
                Text("SEARCH DESK\nSAULT STE. MARIE").font(.radio(11)).lineLimit(2).minimumScaleFactor(0.7).foregroundStyle(tone.dim).padding(.top, 3)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(StormGame.words(desk.clock).time).font(.radio(23, bold: true)).monospacedDigit().lineLimit(1).fixedSize().accessibilityIdentifier("clock")
                    Text("SIMULATED RADIO").font(.radio(11)).lineLimit(1).fixedSize().foregroundStyle(tone.dim)
                }
            }
            Rectangle().fill(tone.line).frame(height: 1)
        }.padding(.horizontal, 9).padding(.top, 6)
    }

    @ViewBuilder private var question: some View {
        if let p = desk.prompt {
            if desk.messages.indices.contains(p.message) {
                let m = desk.messages[p.message]
                Text(desk.game.name(m.speaker)).font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text(m.text).font(.radio(14)).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(p.replies.enumerated()), id: \.offset) { i, r in Row(title: r.label, note: nil, tone: tone, id: "reply-\(i)", isSnug: true) { desk.reply(i) } }
        } else { words("Nobody is waiting for an answer.", tone.dim) }
    }

    @ViewBuilder private var orders: some View {
        let _ = desk.beat
        let g = desk.game, all = g.orders
        ForEach(g.searchers, id: \.self) { u in
            Row(title: "Search area: \(g.name(u))", note: g.state.crews[u]?.area.map { "\(StormArea.miles($0)) miles on a side, \(StormGame.from(StormGame.lastKnown, $0.center))" } ?? "Not given yet", tone: tone, id: "area-\(u.rawValue)", isAir: u.isAircraft) { desk.pickArea(for: u) }
        }
        ForEach(all.filter(\.isOpen), id: \.order) { o in row(o) }
        ForEach(all.filter { !$0.isOpen }, id: \.order) { o in row(o) }
    }
    private func row(_ o: (order: StormOrder, isOpen: Bool, note: String)) -> some View {
        Row(title: o.order.title, note: o.note, tone: tone, id: "order-\(o.order.rawValue)", enabled: o.isOpen, mark: o.order == .suspend ? .stop : nil, isAir: o.order.unit?.isAircraft == true) { desk.give(o.order) }
    }

    @ViewBuilder private var area: some View {
        if let u = desk.draftFor, let d = desk.draft {
            Text(desk.game.name(u)).font(.radio(17, bold: true)).foregroundStyle(u.isAircraft ? Ink.air : tone.text)
            words("Drag the square on the chart, or tap where you want it.")
            HStack(spacing: 5) {
                ForEach(StormArea.sides, id: \.self) { s in
                    let on = abs(s - d.side) < 1
                    Button { desk.draft?.side = s } label: {
                        Text("\(Int((s / Unit.nm).rounded())) mi").font(.radio(15, bold: true)).frame(maxWidth: .infinity, minHeight: 34).background(RoundedRectangle(cornerRadius: 4).fill(on ? tone.amber : tone.key)).foregroundStyle(on ? tone.back : tone.text).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("\(Int((s / Unit.nm).rounded())) miles on a side").accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("side-\(Int((s / Unit.nm).rounded()))")
                }
            }
            Text("The center is \(StormGame.from(StormGame.lastKnown, d.center)). A small square is searched more thoroughly in the same time.").font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
            if !desk.canSendArea { Text("That center is on land.").font(.radio(13)).foregroundStyle(tone.amber) }
            if let w = desk.game.state.drift { Row(title: "Move it over the drift", note: "As worked out for \(StormGame.words(w.time).time)", tone: tone, id: "area-drift", isSnug: true) { desk.moveArea(to: w.center) } }
        }
    }

    @ViewBuilder private var review: some View {
        if let r = desk.review {
            words("The Aiden Marsh was lost with all 26 people aboard. Nothing you could have ordered would have reached them in time.")
            HStack(alignment: .firstTextBaseline) { Text("\(r.score)").font(.radio(30, bold: true)).foregroundStyle(tone.amber); Text("of 100. \(r.summary).").font(.radio(14, bold: true)) }.accessibilityIdentifier("storm-score")
            Text(desk.isScored ? StormWords.judged : "Practice, not scored. " + StormWords.judged).font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
            Grades(items: r.items, tone: tone)
            Accounts(all: r.accounts ?? [], tone: tone)
        }
    }

    private var keys: some View {
        HStack(spacing: 5) {
            switch desk.page {
            case .intro: key("go", "BEGIN", main: true) { desk.begin() }
            case .log: if desk.review != nil { key("history", "HISTORY") { desk.page = .history }; key("go", "SEE THE REVIEW", main: true) { desk.page = .review } }
            case .reply, .orders: key("back", "BACK") { desk.page = .log }
            case .area: key("back", "BACK") { desk.dropArea() }; key("go", "SEND", main: true, enabled: desk.canSendArea) { desk.sendArea() }
            case .suspend: key("back", "KEEP SEARCHING") { desk.page = .log }; key("go", "SUSPEND", main: true) { desk.give(.suspend) }
            case .review: key("history", "HISTORY") { desk.page = .history }; key("go", "FINISH", main: true) { model.closeStorm() }
            case .history: key("back", "REVIEW") { desk.page = .review }; key("go", "FINISH", main: true) { model.closeStorm() }
            }
        }.padding(.horizontal, 7).padding(.vertical, 4)
    }
    private func key(_ id: String, _ t: String, main: Bool = false, enabled: Bool = true, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(t).font(.radio(14, bold: true)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 32)
                .background(RoundedRectangle(cornerRadius: 4).fill(main ? tone.amber : tone.key)).foregroundStyle(main ? tone.back : tone.text).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.4).accessibilityIdentifier(id)
    }
}
extension StormArea { static func miles(_ a: StormArea) -> Int { Int((a.side / Unit.nm).rounded()) } }

/// Every call so far, newest at the bottom. It stays where the player scrolled to.
private struct StormLog: View {
    let desk: StormDesk, tone: Tone
    @State private var follows = true
    var body: some View {
        let all = desk.messages.suffix(80)
        ScrollViewReader { r in
            ScrollView {
                VStack(alignment: .leading, spacing: 7) { ForEach(all) { m in call(m) } }
                    .padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading).background(ScrollWatch { follows = $0 })
            }
            .onAppear { if let m = all.last { r.scrollTo(m.id, anchor: .bottom) } }
            .onChange(of: all.last?.id) { _, id in if follows, let id { r.scrollTo(id, anchor: .bottom) } }
        }.accessibilityIdentifier("storm-log")
    }
    @ViewBuilder private func call(_ m: StormMessage) -> some View {
        if m.speaker.isNote {
            Text("\(StormGame.words(m.time).time). \(m.text)").font(.radio(14)).italic().foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true).id(m.id)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) {
                    Text(desk.game.name(m.speaker)).lineLimit(1).minimumScaleFactor(0.75)
                    if m.speaker.isPhone { Image(systemName: "phone.fill").font(.system(size: 9)).accessibilityLabel("By telephone") }
                    Spacer(); Text(StormGame.words(m.time).time)
                }.font(.radio(13, bold: true)).foregroundStyle(m.speaker == .station ? tone.dim : [.plane, .helo1, .helo2, .c130].contains(m.speaker) ? Ink.air : tone.amber)
                Text(m.text).font(.radio(15)).fixedSize(horizontal: false, vertical: true)
            }.id(m.id).accessibilityElement(children: .combine)
        }
    }
}

/// The true history, apart from the case. It names no one who was aboard.
struct StormHistory: View {
    let tone: Tone
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text(StormWords.disclaimer).font(.radio(13)).foregroundStyle(tone.dim)
                ForEach(StormWords.history, id: \.title) { h in
                    VStack(alignment: .leading, spacing: 0) { Text(h.title).font(.radio(15, bold: true)).foregroundStyle(tone.amber).accessibilityAddTraits(.isHeader); Text(h.text).font(.radio(14.5)) }
                }
                Text("Sources: U.S. Marine Board of Investigation, 1977. National Transportation Safety Board, 1978. Hultquist and others, Bulletin of the American Meteorological Society, 2006.").font(.radio(12)).foregroundStyle(tone.dim)
            }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow()).accessibilityIdentifier("storm-history")
    }
}

/// A special event: what it is, and when it opens.
struct SpecialPage: View {
    let event: SpecialEvent, tone: Tone
    @Environment(GameModel.self) private var model
    @State private var showsHistory = false
    var body: some View {
        if showsHistory { StormHistory(tone: tone) } else { about }
        if model.knowsStorm { Row(title: showsHistory ? "Back to the event" : "What really happened", note: nil, tone: tone, id: "special-history", isSnug: true) { showsHistory.toggle() }.padding(.horizontal, 9).padding(.top, 4) }
    }
    private var about: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: -1) { Text(event.name).font(.radio(18, bold: true)); Text("\(event.place). Lake Superior, 1975.").font(.radio(13)).foregroundStyle(tone.dim) }
                Rectangle().fill(tone.line).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(says).font(.radio(15)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("special-says")
                    if model.isStorm(model.thisWeek), case .done(let n) = model.status(of: model.thisWeek) { Spacer(minLength: 8); Text("\(n)").font(.radio(28, bold: true)).accessibilityLabel("\(n) of 100") }
                }
                Text("A ship is taking water in a great storm, and you hold the search desk. \(StormWords.judged)").font(.radio(13.5)).fixedSize(horizontal: false, vertical: true)
                Text("\(event.season). Everyone gets the same case and plays it once for the week's leaderboard and flag.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                if AppInfo.isForTesting, !model.isStorm(model.thisWeek) { Text("Test copies can play it at any time. It isn't scored now, and there are no voices yet.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true) }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private var says: String {
        guard model.isStorm(model.thisWeek) else { return model.canPracticeStorm ? "Open for practice." : "Closed until November." }
        switch model.status(of: model.thisWeek) {
        case .playing: return "Your case is still open. \(model.weekLeft)."
        case .done: return "Your score this week"
        default: return "This week's event. \(model.weekLeft)."
        }
    }
}
