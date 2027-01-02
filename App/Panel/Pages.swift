import SwiftUI
import StationCore

/// The parts of a review, each with a word for how well it went and a bar for how much of it was earned.
struct Grades: View {
    let items: [Review.Item], tone: Tone
    var body: some View {
        ForEach(items, id: \.title) { i in
            let share = Double(i.points) / Double(max(i.outOf, 1))
            VStack(alignment: .leading, spacing: 0) {
                HStack { Text(i.title).font(.radio(14, bold: true)); Spacer(); Text(Verdict(share).rawValue).font(.radio(14, bold: true)).foregroundStyle(tone.amber) }
                GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(tone.line); Capsule().fill(tone.amber).frame(width: g.size.width * share) } }.frame(height: 3).padding(.vertical, 2).accessibilityHidden(true)
                Text(i.note).font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// What became of every boat, raft and aircraft, so nothing in the case is left hanging.
struct Accounts: View {
    let all: [Review.Account], tone: Tone
    var body: some View {
        if !all.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text("WHERE EVERYTHING ENDED UP").font(.radio(12, bold: true)).foregroundStyle(tone.dim)
                ForEach(all, id: \.who) { a in
                    VStack(alignment: .leading, spacing: 0) { Text(a.who).font(.radio(13, bold: true)); Text(a.what).font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine)
                }
            }.accessibilityIdentifier("accounts")
        }
    }
}

struct ReviewView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            if let r = model.review, let g = model.game, let o = g.state.outcome {
                VStack(alignment: .leading, spacing: 7) {
                    Text(o.ending(g.state.kind)).font(.radio(15))
                    Accounts(all: r.accounts ?? [], tone: tone)
                    HStack(alignment: .firstTextBaseline) { Text("\(r.score)").font(.radio(30, bold: true)).foregroundStyle(tone.amber); Text("of 100. \(r.summary).").font(.radio(14, bold: true)) }
                    if model.isPractice { Text("Practice. It counts toward your level for this case, not your rank or the leaderboards.").font(.radio(14)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true) }
                    if !model.isEvent { Text(NextCase.isPassed(r.score) ? model.boardAsks.map { "Passed. " + $0 } ?? (model.stationIsDone ? "Passed. That was the last case at this station." : r.verdict) : r.verdict).font(.radio(14)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("verdict") }
                    Text("Graded on your decisions, not on how it turned out.").font(.radio(12)).foregroundStyle(tone.dim)
                    Grades(items: r.items, tone: tone)
                    if g.revealed != nil || [.overdue, .hoax].contains(g.state.kind) { Text(g.endStory).font(.radio(13)).fixedSize(horizontal: false, vertical: true) }
                }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.accessibilityIdentifier("review")
    }
}

/// Every kind of case, easiest first, for testers only. Players take what comes in.
struct CasesView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                ForEach(CaseKind.allCases, id: \.self) { k in
                    Row(title: k.title, note: k.about + (model.career.best(k).map { " Best so far: \($0)." } ?? ""), tone: tone, id: "case-\(k.rawValue)") { model.newCase(k) }
                }
                Text("STATION LITTLE CREEK, CHESAPEAKE BAY").font(.radio(13, bold: true)).foregroundStyle(tone.amber).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                Text(model.coast == .littlecreek ? "You command here, so these go on your record." : model.canPractice ? "You don't command here yet, so these are for trying out. Nothing goes on your record." : "Finish this week's event first.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(CaseKind.littleCreek, id: \.self) { k in
                    Row(title: k.title, note: k.about + (model.career.best(k, at: .littlecreek).map { " Best so far: \($0)." } ?? ""), tone: tone, id: "bay-\(k.rawValue)", enabled: model.canPick(at: .littlecreek)) { model.pick(k, at: .littlecreek) }
                }
            }.padding(.horizontal, 9).padding(.vertical, 5)
        }
    }
}

extension CaseRecord {
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    var date: String { "\(Self.months[min(max(month, 1), 12) - 1]) \(day)" }
    var length: String { let m = Int(minutes.rounded()), h = m / 60; return h == 0 ? "\(m) min" : "\(h) h \(m % 60) min" }
}

/// One finished case from the record: how it ended and the review. A case from before build 11 has only the first part.
struct PastView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            if let (r, report) = model.past {
                VStack(alignment: .leading, spacing: 7) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text((r.kind ?? .kayak).title).font(.radio(17, bold: true))
                        Text("\(r.date), \(Clock.text(r.opened)). It took \(r.length).").font(.radio(12.5)).foregroundStyle(tone.dim)
                    }
                    Text(r.outcome.ending(r.kind)).font(.radio(15)).fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .firstTextBaseline) { Text("\(r.score)").font(.radio(30, bold: true)).foregroundStyle(tone.amber); Text("of 100. \(Review.summary(r.score)).").font(.radio(14, bold: true)) }
                    if let report {
                        Text("Wind \(Int(report.windKnots.rounded())) knots, waves \(Int(report.seasFeet.rounded())) feet, water \(Int((report.waterC * 9 / 5 + 32).rounded()))°F at the first call.").font(.radio(13)).fixedSize(horizontal: false, vertical: true)
                        Grades(items: report.items, tone: tone)
                        if let story = report.story, let end = story.range(of: " The red line") { Text(story[..<end.lowerBound]).font(.radio(13)).fixedSize(horizontal: false, vertical: true) }
                        Accounts(all: report.accounts ?? [], tone: tone)
                    } else {
                        Text("Only this much was saved for this case. Cases you finish from now on keep their review.").font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("pastShort")
                    }
                }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.accessibilityIdentifier("past")
    }
}

struct RecordView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if model.career.records.isEmpty { Text("No cases yet.").font(.radio(15)).padding(.top, 10) }
                ForEach(model.career.records.reversed()) { r in
                    Button { model.open(r) } label: { HStack {
                        VStack(alignment: .leading, spacing: 0) { Text("\(r.date), \(Clock.text(r.opened))").font(.radio(12)).foregroundStyle(tone.dim); Text((r.kind ?? .kayak).title).font(.radio(15, bold: true)); Text(r.outcome.short(r.kind)).font(.radio(12.5)) }
                        Spacer(); Text("\(r.score)").font(.radio(20, bold: true)).foregroundStyle(tone.amber).accessibilityLabel("Decision score \(r.score)")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(tone.dim).accessibilityHidden(true)
                    }.padding(.vertical, 5).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityIdentifier("past-\(r.id.uuidString)").accessibilityHint("Shows the details")
                    Rectangle().fill(tone.line).frame(height: 1)
                }
            }.padding(.horizontal, 9)
        }
    }
}

struct SettingsView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(spacing: 5) {
                if AppInfo.isForTesting { Row(title: "For testers", note: "How to send a note, and what isn't finished yet", tone: tone, id: "testers") { model.screen = .testers } }
                Row(title: "How to play", note: "The controls on one page", tone: tone, id: "howTo") { model.openHow() }
                Row(title: "Chart light", note: model.settings.chart.name, tone: tone, id: "chartLight") {
                    let all = Settings.ChartLight.allCases; model.settings.chart = all[(all.firstIndex(of: model.settings.chart)! + 1) % all.count]
                }
                if AppInfo.hasVoices {
                    Row(title: "Voices", note: model.settings.readsOnly ? "Off. Every call is there to read" : "On. Other audio pauses while someone speaks", tone: tone, id: "voices") { model.settings.readsOnly.toggle() }
                }
                Row(title: "Vibration", note: model.settings.haptics ? "On for calls" : "Off", tone: tone, id: "haptics") { model.settings.haptics.toggle() }
                if AppInfo.isForTesting {
                    Row(title: "Pick a case", note: model.hasCase ? "Finish the open case first" : "For testing. Not in the App Store version", tone: tone, id: "pickCase", enabled: !model.hasCase) { model.screen = .cases }
                    ChartTimer(tone: tone)
                }
                Row(title: "Clear all progress", note: "Start your career over", tone: tone, id: "clear") { model.screen = .confirmClear }
            }.padding(.horizontal, 9).padding(.vertical, 6)
        }
    }
}

/// For testers: draws the chart again and says how long it took on this phone.
private struct ChartTimer: View {
    let tone: Tone
    @State private var isDrawing = false
    @State private var last: ChartBuilder.Report?
    var body: some View {
        Row(title: "Draw the chart again", note: isDrawing ? "Drawing" : last.map { "\($0.squares) squares took \(String(format: "%.1f", $0.seconds)) seconds" } ?? "For testing. Shows how long this phone takes", tone: tone, id: "redraw", enabled: !isDrawing) {
            isDrawing = true; Task { await ChartBuilder.shared.redraw(); last = await ChartBuilder.shared.reports.last; isDrawing = false }
        }.task { last = await ChartBuilder.shared.reports.last }
    }
}

struct AboutView: View {
    let tone: Tone
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text("Version \(AppInfo.version)").foregroundStyle(tone.dim)
                Text("Victor Sierra is a game. Its chart and advice are simplified and must never be used for navigation or in a real emergency. In an emergency on the water, call on VHF channel 16 or dial 911.")
                Text("Station Ludington, Station Little Creek, their waters and their types of boat are real. The vessels, the people and the cases are fictional. The car ferry Wolverine is invented too, but keeps a real ferry's timetable. The weekly events move around the world, on the real waters off Marquette, San Juan, Falmouth and Auckland. The rescue crews there are fictional, and no rescue service abroad has any part in this game. The real Station Ludington has had no crew since 2022. A new ensign would rarely be given a station, and this one lets you rise faster than real life. This game is not affiliated with or endorsed by any government agency or ferry company.")
                if !AppInfo.hasVoices { Text("This copy has no voice recordings, so the radio is text only.").foregroundStyle(tone.amber) }
                Text("Radio traffic is simulated. The app has no transmitter and sends nothing over the air.")
                Text("No ads, no tracking and no account. Your progress stays on this phone. Only your scores leave it, for Game Center, and only if you are signed in there.")
                Link("Read the privacy policy", destination: AppInfo.privacy).font(.radio(14, bold: true)).underline().foregroundStyle(tone.amber).frame(minHeight: 30).accessibilityIdentifier("privacy")
                Text("DATA").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Depths: NOAA Office of Coast Survey, BlueTopo. Roads: U.S. Geological Survey. Water temperature and currents: NOAA Lake Michigan-Huron forecast model, NOAA Chesapeake Bay forecast system for the tides, and NOAA daily sea surface temperature for Lake Superior. Terrain: Terrain Tiles, with data from USGS and others. Drift: A. Allen's leeway studies. World map: Natural Earth. Photographs: B. Halchishak, U.S. Fish and Wildlife Service (Ludington), and N. Littlejohn, DVIDS (Cape Henry). Weather of the weekly events: NOAA Integrated Surface Database at Marquette. At the other places, contains modified Copernicus Climate Change Service information (ERA5, 2004 to 2023, CC BY 4.0). Neither the European Commission nor ECMWF is responsible for any use of it. Depths at Falmouth: this data product was created by EMODnet (emodnet.ec.europa.eu), is owned by the EU and licensed CC BY 4.0. It is simplified here. Depths at Auckland: GEBCO Compilation Group (2024) GEBCO 2024 Grid. Shores at both: © ESA WorldCover project 2021, contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium, CC BY 4.0. Water temperature there: NOAA daily sea surface temperature. Tides there: NOAA global tide forecast system. Roads abroad are drawn by hand.")
                Text("VOICES").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Computer voices made with ElevenLabs. No real person is speaking.")
                Text("FLAGS").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("National flags: flag-icons, MIT License, copyright 2013 Panayiotis Lipiridis. Signal flags: NGA Pub. 102.")
                Text("TYPE").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Barlow, DINish and IM Fell, under the SIL Open Font License.")
            }.font(.radio(13.5)).padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
