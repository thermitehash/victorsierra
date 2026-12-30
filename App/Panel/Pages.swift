import SwiftUI
import StationCore

struct Home: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("VICTOR SIERRA").font(.radio(30, bold: true)).foregroundStyle(tone.amber).accessibilityAddTraits(.isHeader)
            Text("Station Ludington, Lake Michigan").font(.radio(15)).padding(.bottom, 6)
            Rectangle().fill(tone.line).frame(height: 1).padding(.bottom, 6)
            if model.hasCase, let g = model.game {
                Text(model.isEvent ? "THIS WEEK'S EVENT" : "CASE IN PROGRESS").font(.radio(13, bold: true)).foregroundStyle(tone.amber); Text("\(g.headline). It's \(Clock.text(g.clock)) and the case is still open.").font(.radio(15))
            } else if model.career.records.isEmpty {
                Text("YOUR FIRST WATCH").font(.radio(13, bold: true)).foregroundStyle(tone.amber); Text("You run the station. Work the radio, plan the search and send the crew.").font(.radio(15))
            } else {
                Text("READY FOR A CALL").font(.radio(13, bold: true)).foregroundStyle(tone.amber); HStack(spacing: 7) { Insignia(rank: model.service.rank, height: 22); Text(model.service.rank.name).font(.radio(16, bold: true)) }.accessibilityElement(children: .combine)
                Text(model.career.unread != nil ? "The promotion board has written to you. Open CAREER to read it." : model.service.nextBoardShort).font(.radio(15))
            }
            Spacer(minLength: 4)
            Text("A game with simulated radio. It never transmits. Not for navigation or real emergencies.").font(.radio(11)).foregroundStyle(tone.dim)
        }.padding(9).frame(maxHeight: .infinity, alignment: .top)
    }
}

/// The parts of a review, with their points.
struct Grades: View {
    let items: [Review.Item], tone: Tone
    var body: some View {
        ForEach(items, id: \.title) { i in
            VStack(alignment: .leading, spacing: 0) {
                HStack { Text(i.title).font(.radio(14, bold: true)); Spacer(); Text("\(i.points)/\(i.outOf)").font(.radio(14, bold: true)).foregroundStyle(tone.amber) }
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
                    Text("Graded on your decisions, not on how it turned out.").font(.radio(12)).foregroundStyle(tone.dim)
                    Grades(items: r.items, tone: tone)
                    if g.revealed != nil || g.state.kind == .overdue { Text(g.endStory).font(.radio(13)).fixedSize(horizontal: false, vertical: true) }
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
            }.padding(.horizontal, 9).padding(.vertical, 5)
        }
    }
}

extension CaseRecord {
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    var date: String { "\(Self.months[min(max(month, 1), 12) - 1]) \(day)" }
    var length: String { let m = Int(minutes.rounded()), h = m / 60; return h == 0 ? "\(m) min" : "\(h) h \(m % 60) min" }
}

/// One finished case from the record: how it ended, the review and every call. A case from before build 11 has only the first part.
struct PastView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    @State private var showsCalls = false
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
                        Row(title: showsCalls ? "Hide the radio log" : "Show the radio log", note: "\(report.calls.count) entries", tone: tone, id: "pastCalls") { showsCalls.toggle() }
                        if showsCalls {
                            ForEach(Array(report.calls.enumerated()), id: \.offset) { _, c in
                                VStack(alignment: .leading, spacing: 0) {
                                    HStack { Text(c.name); Spacer(); Text(Clock.text(c.time)) }.font(.radio(12, bold: true)).foregroundStyle(c.isOurs ? tone.dim : tone.amber)
                                    Text(c.text).font(.radio(14)).fixedSize(horizontal: false, vertical: true)
                                }.accessibilityElement(children: .combine)
                            }
                        }
                    } else {
                        Text("Only this much was saved for this case. Cases you finish from now on keep their review and radio log.").font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("pastShort")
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
                Row(title: "Chart light", note: model.settings.chart.name, tone: tone, id: "chartLight") {
                    let all = Settings.ChartLight.allCases; model.settings.chart = all[(all.firstIndex(of: model.settings.chart)! + 1) % all.count]
                }
                if AppInfo.hasVoices {
                    Row(title: "Voices", note: model.settings.readsOnly ? "Off. Every call is there to read" : "On. Other audio pauses while someone speaks", tone: tone, id: "voices") { model.settings.readsOnly.toggle() }
                }
                Row(title: "Vibration", note: model.settings.haptics ? "On for calls" : "Off", tone: tone, id: "haptics") { model.settings.haptics.toggle() }
                if AppInfo.isForTesting {
                    Row(title: "Pick a case", note: model.hasCase ? "Finish the open case first" : "For testing. Not in the App Store version", tone: tone, id: "pickCase", enabled: !model.hasCase) { model.screen = .cases }
                }
                Row(title: "Clear all progress", note: "Start your career over", tone: tone, id: "clear") { model.screen = .confirmClear }
            }.padding(.horizontal, 9).padding(.vertical, 6)
        }
    }
}

struct AboutView: View {
    let tone: Tone
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text("Version \(AppInfo.version)").foregroundStyle(tone.dim)
                Text("Victor Sierra is a game. Its chart and advice are simplified and must never be used for navigation or in a real emergency. In an emergency on the water, call on VHF channel 16 or dial 911.")
                Text("Station Ludington, its waters and its type of boat are real. The vessels, the people and the cases are fictional. The car ferry Wolverine is invented too, but keeps a real ferry's timetable. The weekly events are played on the real waters off Station Marquette, on Lake Superior. The real station has had no crew since 2022. A new ensign would rarely be given a station, and this one lets you rise faster than real life. This game is not affiliated with or endorsed by any government agency or ferry company.")
                if !AppInfo.hasVoices { Text("This copy has no voice recordings, so the radio is text only.").foregroundStyle(tone.amber) }
                Text("Radio traffic is simulated. The app has no transmitter and sends nothing over the air.")
                Text("DATA").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Depths: NOAA Office of Coast Survey, BlueTopo. Roads: U.S. Geological Survey. Water temperature and currents: NOAA Lake Michigan-Huron forecast model, and NOAA daily sea surface temperature for Lake Superior. Terrain: Terrain Tiles, with data from USGS and others. Drift: A. Allen's leeway studies. World map: Natural Earth. Weather of the weekly events: NOAA Integrated Surface Database.")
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
