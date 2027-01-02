import SwiftUI
import StationCore

/// What the career pages say.
struct CareerPages: View {
    let page: CareerPage, tone: Tone
    /// Off where the page's name stands beside it.
    var hasHead = true
    @Environment(GameModel.self) private var model
    var body: some View {
        switch page {
        case .station, .map, .letter, .assets: EmptyView()        // `StationStage`, the map by itself, `BoardStage` and `AssetsStage`
        case .posting(let id): head("POSTING", nil); PostingPage(posting: .byID(id), tone: tone)
        case .service: head("SERVICE RECORD", nil); ServicePage(tone: tone)
        case .event: head("THIS WEEK", model.weekLeft); EventPage(tone: tone)
        case .special(let id): head("SPECIAL EVENT", nil); SpecialPage(event: .byID(id), tone: tone)
        case .year(let y): head(y == model.thisYear ? "YOUR YEAR" : "YOUR YEAR, \(y)", flags(y)); YearPage(year: y, tone: tone)
        case .flags(let y): head("FLAGS EARNED", flags(y)); FlagsPage(year: y, tone: tone)
        }
    }
    private func flags(_ y: Int) -> String { "\(model.eventLog.year(y, now: model.thisWeek).flags.count) of \(SignalFlag.all.count) flags" }
    @ViewBuilder private func head(_ t: String, _ side: String?) -> some View {
        if hasHead { VStack(spacing: 5) {
            HStack { Text(t).foregroundStyle(tone.amber); Spacer(); if let side { Text(side).foregroundStyle(tone.dim) } }.font(.radio(15, bold: true)).lineLimit(1)
            Rectangle().fill(tone.line).frame(height: 1)
        }.padding(.horizontal, 9).padding(.top, 8) }
    }
}

/// Fades the last lines and flashes the scroll bar, so it shows when there is more to read below.
struct MoreBelow: ViewModifier {
    /// How high the lines fade under what stands above them, once scrolled.
    var top: CGFloat = 0
    func body(content: Content) -> some View {
        content.contentMargins(.bottom, 14, for: .scrollContent).contentMargins(.top, top, for: .scrollContent).scrollIndicatorsFlash(onAppear: true)
            .mask(VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: top); Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 18) })
    }
}

func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
extension ServiceRecord {
    var nextBoard: String {
        if !sentBack.isEmpty { return "The \(rank.next!.name.lowercased()) board meets again when you have passed \(sentBack.map { "“\($0.title)”" }.joined(separator: " and "))." }
        guard let n = casesToBoard else { return "You hold the highest rank in the game." }
        return "The \(rank.next!.name.lowercased()) board meets when you have passed \(n) more case\(n == 1 ? "" : "s")." + (waitsForStations ? " There \(casesLeft == 1 ? "is" : "are") \(casesLeft == 0 ? "none" : "\(casesLeft)") left for now. More come with new stations, and every case you pass counts." : "")
    }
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
                if posting.fleet.isEmpty { line("Has", posting.assets) } else { AssetStrip(posting: posting) { model.screen = .career(.assets(posting.id, fromMap: true)) } }
                line("Work", posting.work)
                HStack(spacing: 6) { Text("Needs").foregroundStyle(tone.dim); Spacer(minLength: 8); Insignia(rank: posting.rank, height: 20); Text(posting.rank.name).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }.font(.radio(14)).accessibilityElement(children: .combine)
                Rectangle().fill(tone.line).frame(height: 1)
                Text(says(status, s)).font(.radio(13)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("posting-says")
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private func line(_ a: String, _ b: String) -> some View {
        HStack(alignment: .firstTextBaseline) { Text(a).foregroundStyle(tone.dim); Spacer(minLength: 8); Text(b).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }.font(.radio(14)).accessibilityElement(children: .combine)
    }
    private var isMastered: Bool { model.career.isMastered(posting) }
    private func says(_ status: Posting.Status, _ s: ServiceRecord) -> String {
        switch status {
        case .here: isMastered ? "You command here, and you have passed every case." : model.career.passed(posting).map { "You command here. \($0) of \(posting.cases.count) cases passed." } ?? "You command here."
        case .open: model.mayMove ? (model.careerCaseWaits ? "Open to you. Finish your open case first." : "Open to you now.") : !s.sentBack.isEmpty ? "Open to you once you have passed what the board sent back." : "Open to you when you have passed every case at your station, or are promoted."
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
                            HStack { Text(x.skill.name); Spacer(); Text(Verdict(x.share).rawValue).font(.radio(13.5, bold: true)) }.font(.radio(13.5))
                            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(tone.line); Capsule().fill(tone.amber).frame(width: g.size.width * x.share) } }.frame(height: 4)
                        }.accessibilityElement(children: .combine)
                    }
                }
                Row(title: "Your year of flags", note: "\(model.eventLog.year(model.thisYear, now: model.thisWeek).flags.count) of \(SignalFlag.all.count) flags, one for each weekly event you finish", tone: tone, id: "service-year") { model.screen = .career(.year(model.thisYear)) }
                Row(title: "Past cases", note: count(model.career.records.count, "case"), tone: tone, id: "cases") { model.screen = .record }
                Row(title: "Your orders", note: "How soon you give each one, by case and station", tone: tone, id: "orderStats") { model.screen = .stats }
                ForEach(s.letters.reversed()) { l in Row(title: l.isPromoted ? "Promoted to \(l.rank.name)" : "Not selected for \(l.rank.name)", note: "Board letter, after \(count(l.atCase, "case"))", tone: tone, id: "letter-\(l.atCase)") { model.screen = .career(.letter(l.atCase)) } }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow())
    }
    private func served(_ months: Int) -> String {
        let y = months / 12, m = months % 12
        return y == 0 ? count(m, "month") : m == 0 ? count(y, "year") : "\(count(y, "year")), \(count(m, "month"))"
    }
}

/// The week's case, and last week's to practice on.
private struct EventPage: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        let e = model.event, last = model.thisWeek - 1, wasStorm = model.isStorm(last)
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: -1) { Text("\(e.name), Lake Superior").font(.radio(18, bold: true)); Text("\(e.kind.title). Real wind from \(e.recorded). Invented people.").font(.radio(12.5)).foregroundStyle(tone.dim) }
                Rectangle().fill(tone.line).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(says(model.status(of: e.week))).font(.radio(15)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("event-says")
                    if case .done(let n) = model.status(of: e.week) { Spacer(minLength: 8); Text("\(n)").font(.radio(28, bold: true)).accessibilityLabel("\(n) of 100") }
                }
                Text("Everyone gets the same case. It closes \(e.closes.formatted(.dateTime.weekday(.wide).hour().minute())), and then a new one starts. Finishing it adds a flag to your year. Events don't count for promotion. Last week's case is below, for practice.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                if model.center.hasChallenge { Row(title: "Challenge friends", note: "They get the same case, and one try each", tone: tone, id: "event-challenge") { model.center.inviteFriends() } }
                if wasStorm { Row(title: "Replay the November storm", note: (model.eventLog[last]?.score.map { "You scored \($0). " } ?? "") + "For practice, not scored", tone: tone, id: "event-last", enabled: model.canPracticeStorm) { model.playStorm(isScored: false) } } else { Row(title: "Replay last week's case", note: (model.eventLog[last]?.score.map { "You scored \($0). " } ?? "") + (model.canPractice ? "For practice, not scored" : "Finish this week's case first"), tone: tone, id: "event-last", enabled: model.canPractice) { model.playEvent(last) } }
                if AppInfo.isForTesting {
                    Row(title: "Test this week's case", note: model.canPractice ? "Test copies only. Not scored, and your one play stays." : "Finish this week's case first", tone: tone, id: "event-test", enabled: model.canPractice) { model.playEvent(e.week, isTest: true) }
                    // Heather, January 1, 2027: "All weekly events stay unlocked for now." Four kinds take turns, and the two rows above have only this week's and last week's.
                    ForEach([e.week - 2, e.week - 3], id: \.self) { w in
                        Row(title: "Test: \(WeeklyEvent.on(week: w).kind.title)", note: model.canPractice ? "Test copies only. Not scored." : "Finish this week's case first", tone: tone, id: "event-test-\(e.week - w)", enabled: model.canPractice) { model.playEvent(w) }
                    }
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
        case .station: return []        // `StationStage` has its own keys
        case .map: return [back(hub)]
        case .assets(let id, let fromMap): return [CareerKey(id: "back", title: fromMap ? "BACK" : "STATION") { self.screen = .career(fromMap ? .posting(id) : .station) }]        // `AssetsStage` has its own key
        case .service: return [back(hub), CareerKey(id: "scores", title: "SCORES") { self.showScores(all: true) }]
        case .letter: return [back(.career(.service))]        // `BoardStage` has its own keys
        case .posting(let id):
            let x = Posting.byID(id)
            return [back(.career(.map))] + (service.status(of: x) == .open ? [CareerKey(id: "go", title: "REQUEST IT", main: true, enabled: mayMove && !careerCaseWaits) { self.move(to: x) }] : [])
        case .special: return [back(eventFromMap ? .career(.map) : hub)] + stormKeys
        case .year(let y): return [back(y == thisYear ? afterReading : .career(.year(thisYear))), CareerKey(id: "flags", title: "FLAGS") { self.screen = .career(.flags(y)) }]
        case .flags(let y): return [back(.career(.year(y)))]
        case .event:
            let s = status(of: thisWeek)
            return [back(eventFromMap ? .career(.map) : hub), CareerKey(id: "scores", title: "SCORES") { self.showScores() }]
                + (canPlay(thisWeek) ? [CareerKey(id: "go", title: s == .playing ? "CONTINUE" : "PLAY", main: true) { self.showHowFirst { self.playEvent(self.thisWeek) } }] : [])
        }
    }
    func showScores(all: Bool = false) { if !center.show(all: all) { needsGameCenter = true } }
}
