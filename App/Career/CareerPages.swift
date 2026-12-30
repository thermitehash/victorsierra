import SwiftUI
import StationCore

/// The career pages on the radio's screen.
struct CareerPages: View {
    let page: CareerPage, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        switch page {
        case .map: head("CAREER", "Tap a place on the map"); Hub(tone: tone)
        case .posting(let id): head("POSTING", nil); PostingPage(posting: .byID(id), tone: tone)
        case .service: head("SERVICE RECORD", nil); ServicePage(tone: tone)
        case .letter(let n): head("FROM THE BOARD", nil); LetterPage(letter: model.service.letters.first { $0.atCase == n }, tone: tone).onAppear { model.readLetter(n) }
        case .event: head("THIS WEEK", model.weekLeft); EventPage(tone: tone)
        case .special(let id): head("SPECIAL EVENT", nil); SpecialPage(event: .byID(id), tone: tone)
        case .year(let y): head(y == model.thisYear ? "YOUR YEAR" : "YOUR YEAR, \(y)", flags(y)); YearPage(year: y, tone: tone)
        case .flags(let y): head("FLAGS EARNED", flags(y)); FlagsPage(year: y, tone: tone)
        }
    }
    private func flags(_ y: Int) -> String { "\(model.eventLog.year(y, now: model.thisWeek).flags.count) of \(SignalFlag.all.count) flags" }
    private func head(_ t: String, _ side: String?) -> some View {
        VStack(spacing: 5) {
            HStack { Text(t).foregroundStyle(tone.amber); Spacer(); if let side { Text(side).foregroundStyle(tone.dim) } }.font(.radio(15, bold: true)).lineLimit(1)
            Rectangle().fill(tone.line).frame(height: 1)
        }.padding(.horizontal, 9).padding(.top, 8)
    }
}

/// Fades the last lines and flashes the scroll bar, so it shows when there is more to read below.
struct MoreBelow: ViewModifier {
    func body(content: Content) -> some View {
        content.contentMargins(.bottom, 14, for: .scrollContent).scrollIndicatorsFlash(onAppear: true)
            .mask(VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 18) })
    }
}

private func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
extension ServiceRecord {
    var nextBoard: String {
        if let n = casesToBoard { return "The \(rank.next!.name.lowercased()) board meets in \(count(n, "case"))." }
        return rank.next == nil ? "You hold the highest rank in the game." : "The \(rank.next!.name.lowercased()) board comes in a later version. Your time in rank already counts."
    }
    /// The same in one sentence, for the first page.
    var nextBoardShort: String { nextBoard.replacingOccurrences(of: " Your time in rank already counts.", with: "") }
}

/// The metal device of a rank. Only ranks already earned are ever shown.
struct Insignia: View {
    let rank: Rank, height: CGFloat
    static let pictures: [Rank: Image] = Dictionary(uniqueKeysWithValues: Rank.allCases.map { ($0, Image(uiImage: Art.load("insignia-\($0)", "png"))) })
    var body: some View {
        // The eagle is wide, so it is drawn less tall to sit well beside the others.
        Self.pictures[rank]!.resizable().scaledToFit().frame(height: height * (rank == .captain ? 0.62 : 1)).frame(height: height)
            .accessibilityElement().accessibilityLabel(rank.insignia).accessibilityIdentifier("insignia-\(rank)")
    }
}

private struct Hub: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let s = model.service
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) { Insignia(rank: s.rank, height: 30); Text(s.rank.name).font(.radio(18, bold: true)).fixedSize(horizontal: false, vertical: true) }
                Text(s.nextBoard).font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                if let u = model.career.unread { Row(title: "Read the board's letter", note: "New", tone: tone, id: "hub-letter") { model.screen = .career(.letter(u)) } }
                Row(title: "This week: \(model.event.name)", note: note(model.status(of: model.thisWeek)), tone: tone, id: "hub-event") { model.screen = .career(.event) }
                Row(title: "Your year: \(model.eventLog.year(model.thisYear, now: model.thisWeek).flags.count) of \(SignalFlag.all.count) flags", note: "Every weekly case you finish adds a flag.", tone: tone, id: "hub-year") { model.screen = .career(.year(model.thisYear)) }
                Row(title: "Service record", note: s.average.map { "\(count(s.marks.count, "case")). This year's average is \($0)." } ?? "No cases yet", tone: tone, id: "hub-service") { model.screen = .career(.service) }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private func note(_ s: EventLog.Status) -> String {
        switch s { case .ready: "One case, one play."; case .playing: "Your case is waiting for you."; case .done(let n): "You scored \(n) of 100. A new case comes on Monday."; default: "" }
    }
}

private struct PostingPage: View {
    let posting: Posting, tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let s = model.service, status = s.status(of: posting)
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: -1) {
                    Text(posting.name).font(.radio(18, bold: true)).fixedSize(horizontal: false, vertical: true)
                    Text("\(posting.place). \(posting.isFinal ? "A final posting" : posting.isShip ? "Command of a ship" : "Command ashore").").font(.radio(13)).foregroundStyle(tone.dim)
                }
                Rectangle().fill(tone.line).frame(height: 1)
                line("Has", posting.assets); line("Work", posting.work); 
                HStack(spacing: 6) { Text("Needs").foregroundStyle(tone.dim); Spacer(minLength: 8); Insignia(rank: posting.rank, height: 20); Text(posting.rank.name).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }.font(.radio(14)).accessibilityElement(children: .combine)
                Rectangle().fill(tone.line).frame(height: 1)
                Text(says(status, s)).font(.radio(13)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("posting-says")
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private func line(_ a: String, _ b: String) -> some View {
        HStack(alignment: .firstTextBaseline) { Text(a).foregroundStyle(tone.dim); Spacer(minLength: 8); Text(b).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }.font(.radio(14)).accessibilityElement(children: .combine)
    }
    private func says(_ status: Posting.Status, _ s: ServiceRecord) -> String {
        switch status {
        case .here: "You command here."
        case .open: s.mayMove ? "Open to you now." : "Open to you when this tour ends."
        case .locked: "Locked. \(posting.isBuilt ? "" : "It also comes in a later version.")"
        case .later: "Your rank is enough. Coming later."
        }
    }
}

private struct ServicePage: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let s = model.service
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Insignia(rank: s.rank, height: 38)
                    VStack(alignment: .leading, spacing: -1) { Text(s.rank.name).font(.radio(18, bold: true)); Text("\(served(s.monthsServed)) served. \(Posting.byID(s.posting).name).").font(.radio(13)).foregroundStyle(tone.dim) }
                }
                Text(s.nextBoard).font(.radio(13)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true)
                Text("INSIGNIA EARNED").font(.radio(12, bold: true)).foregroundStyle(tone.dim)
                HStack(alignment: .top, spacing: 4) {
                    ForEach(s.earned, id: \.self) { r in
                        VStack(spacing: 2) { Insignia(rank: r, height: 34); Text(r.short).font(.radio(10.5)).foregroundStyle(tone.dim).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                            .frame(width: 62).accessibilityElement(children: .ignore).accessibilityLabel("\(r.name), \(r.insignia)")
                    }
                }.accessibilityElement(children: .contain).accessibilityIdentifier("earned")
                if !s.standing.isEmpty {
                    Text("THIS YEAR").font(.radio(12, bold: true)).foregroundStyle(tone.dim)
                    ForEach(s.standing, id: \.skill) { x in
                        VStack(spacing: 2) {
                            HStack { Text(x.skill.name); Spacer(); Text("\(Int((x.share * 100).rounded()))%").font(.radio(13.5, bold: true)) }.font(.radio(13.5))
                            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(tone.line); Capsule().fill(tone.amber).frame(width: g.size.width * x.share) } }.frame(height: 4)
                        }.accessibilityElement(children: .combine)
                    }
                }
                Row(title: "Past cases", note: count(model.career.records.count, "case"), tone: tone, id: "cases") { model.screen = .record }
                ForEach(s.letters.reversed()) { l in Row(title: l.isPromoted ? "Promoted to \(l.rank.name)" : "Not selected for \(l.rank.name)", note: "Board letter, after \(count(l.atCase, "case"))", tone: tone, id: "letter-\(l.atCase)") { model.screen = .career(.letter(l.atCase)) } }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private func served(_ months: Int) -> String {
        let y = months / 12, m = months % 12
        return y == 0 ? count(m, "month") : m == 0 ? count(y, "year") : "\(count(y, "year")), \(count(m, "month"))"
    }
}

private struct LetterPage: View {
    let letter: BoardLetter?, tone: Tone
    var body: some View {
        ScrollView {
            if let l = letter {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .center, spacing: 10) {
                        // Only a promotion shows the new insignia. A letter that says no doesn't dangle it.
                        if l.isPromoted { Insignia(rank: l.rank, height: 60) }
                        Text(l.opening).font(.radio(15.5)).fixedSize(horizontal: false, vertical: true)
                    }
                    // The reason comes first when the answer is no.
                    if l.isPromoted { part("WHAT HELPED", l.helped) }
                    part("WHAT HELD YOU BACK", l.heldBack); part("WHAT WOULD HELP", l.advice)
                    if !l.isPromoted { part("WHAT HELPED", l.helped) }
                    Text(BoardLetter.closing).font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                }.padding(.horizontal, 9).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.modifier(MoreBelow()).accessibilityIdentifier("letter")
    }
    @ViewBuilder private func part(_ title: String, _ lines: [String]) -> some View {
        if !lines.isEmpty { VStack(alignment: .leading, spacing: 1) { Text(title).font(.radio(12, bold: true)).foregroundStyle(tone.amber); ForEach(lines, id: \.self) { Text($0).font(.radio(14)).fixedSize(horizontal: false, vertical: true) } } }
    }
}

/// The week's case, and last week's to practice on.
private struct EventPage: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let e = model.event, last = model.thisWeek - 1
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: -1) { Text("\(e.name), Lake Superior").font(.radio(18, bold: true)); Text("Real wind from \(e.recorded). Invented people.").font(.radio(12.5)).foregroundStyle(tone.dim) }
                Rectangle().fill(tone.line).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(says(model.status(of: e.week))).font(.radio(15)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("event-says")
                    if case .done(let n) = model.status(of: e.week) { Spacer(minLength: 8); Text("\(n)").font(.radio(28, bold: true)).accessibilityLabel("\(n) of 100") }
                }
                Text("Everyone gets the same case. It closes \(e.closes.formatted(.dateTime.weekday(.wide).hour().minute())), and then a new one starts. Finishing it adds a flag to your year. Events don't count for promotion. Last week's case is below, for practice.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                if model.center.hasChallenge { Row(title: "Challenge friends", note: "They get the same case, and one try each", tone: tone, id: "event-challenge") { model.center.inviteFriends() } }
                Row(title: "Replay last week's case", note: (model.eventLog[last]?.score.map { "You scored \($0). " } ?? "") + (model.canPractice ? "For practice, not scored" : "Finish this week's case first"), tone: tone, id: "event-last", enabled: model.canPractice) { model.playEvent(last) }
                if AppInfo.isForTesting {
                    Row(title: "Test this week's case", note: model.canPractice ? "Test copies only. Not scored, and your one play stays." : "Finish this week's case first", tone: tone, id: "event-test", enabled: model.canPractice) { model.playEvent(e.week, isTest: true) }
                }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private func says(_ s: EventLog.Status) -> String {
        switch s {
        case .ready: "You play this case once. You can leave and come back to it."
        case .playing: "Your case is still open."
        case .done: "Your score this week"
        default: ""
        }
    }
}

/// The buttons under each career page.
extension GameModel {
    struct CareerKey { let id: String, title: String; var main = false, enabled = true; let act: () -> Void }
    func careerKeys(_ p: CareerPage) -> [CareerKey] {
        func back(_ to: Screen) -> CareerKey { CareerKey(id: "back", title: "BACK") { self.screen = to } }
        switch p {
        case .map: return [back(.home)]
        case .service: return [back(.career(.map)), CareerKey(id: "scores", title: "SCORES") { self.showScores(all: true) }]
        case .letter: return [CareerKey(id: "go", title: "DONE", main: true) { self.screen = .career(.map) }]
        case .posting(let id):
            let x = Posting.byID(id)
            switch service.status(of: x) {
            case .here: return [back(.career(.map)), CareerKey(id: "go", title: careerCaseWaits ? "CONTINUE" : "NEW CASE", main: true) { self.playCareer() }]
            case .open: return [back(.career(.map)), CareerKey(id: "go", title: "REQUEST IT", main: true, enabled: service.mayMove) { self.move(to: x) }]
            default: return [back(.career(.map))]
            }
        case .special: return [back(.career(.map))]
        case .year(let y):
            return [back(.career(y == thisYear ? .map : .year(thisYear))), CareerKey(id: "flags", title: "FLAGS") { self.screen = .career(.flags(y)) }]
                + (y == thisYear && canPlay(thisWeek) ? [CareerKey(id: "go", title: "PLAY", main: true) { self.screen = .career(.event) }] : [])
        case .flags(let y): return [back(.career(.year(y)))]
        case .event:
            let s = status(of: thisWeek)
            return [back(.career(.map)), CareerKey(id: "scores", title: "SCORES") { self.showScores() }]
                + (canPlay(thisWeek) ? [CareerKey(id: "go", title: s == .playing ? "CONTINUE" : "PLAY", main: true) { self.playEvent(self.thisWeek) }] : [])
        }
    }
    func showScores(all: Bool = false) { if !center.show(all: all) { needsGameCenter = true } }
}
