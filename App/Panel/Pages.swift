import SwiftUI
import StationCore

extension Outcome {
    var ending: String {
        switch self {
        case .foundWell: "The paddler is aboard, cold and talking."
        case .foundPoor: "The paddler is aboard, alive and on the way to the hospital."
        case .foundDeceased: "The paddler was recovered and did not survive."
        case .safeAshore: "The paddler made it ashore and is safe."
        case .neverLaunched: "Nobody was ever in the water. The kayak blew off a beach."
        case .suspended: "The search was suspended. The paddler was not found."
        }
    }
    var short: String {
        switch self {
        case .foundWell: "Found, talking"; case .foundPoor: "Found alive"; case .foundDeceased: "Recovered"; case .safeAshore: "Safe ashore"; case .neverLaunched: "Nobody aboard"; case .suspended: "Suspended"
        }
    }
}

struct Home: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("VICTOR SIERRA").font(.radio(30, bold: true)).foregroundStyle(tone.amber).accessibilityAddTraits(.isHeader)
            Text("Station Sable, Lake Michigan").font(.radio(15)).padding(.bottom, 6)
            Rectangle().fill(tone.line).frame(height: 1).padding(.bottom, 6)
            if model.hasCase, let g = model.game {
                Text("CASE IN PROGRESS").font(.radio(13, bold: true)).foregroundStyle(tone.amber); Text("Empty kayak adrift. It's \(Clock.text(g.clock)) and the search is still open.").font(.radio(15))
            } else if model.career.records.isEmpty {
                Text("YOUR FIRST WATCH").font(.radio(13, bold: true)).foregroundStyle(tone.amber); Text("You run the station. Work the radio, plan the search and send the crew.").font(.radio(15))
            } else {
                Text("READY FOR A CALL").font(.radio(13, bold: true)).foregroundStyle(tone.amber); Text("\(model.career.records.count) case\(model.career.records.count == 1 ? "" : "s") on your record.").font(.radio(15))
            }
            Spacer(minLength: 4)
            if !model.career.records.isEmpty { Row(title: "Case record", note: nil, tone: tone, id: "record") { model.screen = .record }.padding(.bottom, 5) }
            Text("A game with simulated radio. It never transmits. Not for navigation or real emergencies.").font(.radio(11)).foregroundStyle(tone.dim)
        }.padding(9).frame(maxHeight: .infinity, alignment: .top)
    }
}

struct ReviewView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    var body: some View {
        ScrollView {
            if let r = model.review, let g = model.game, let o = g.state.outcome {
                VStack(alignment: .leading, spacing: 7) {
                    Text(o.ending).font(.radio(15))
                    HStack(alignment: .firstTextBaseline) { Text("\(r.score)").font(.radio(30, bold: true)).foregroundStyle(tone.amber); Text("of 100. \(r.summary).").font(.radio(14, bold: true)) }
                    Text("Graded on your decisions, not on how it turned out.").font(.radio(12)).foregroundStyle(tone.dim)
                    ForEach(r.items, id: \.title) { i in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack { Text(i.title).font(.radio(14, bold: true)); Spacer(); Text("\(i.points)/\(i.outOf)").font(.radio(14, bold: true)).foregroundStyle(tone.amber) }
                            Text(i.note).font(.radio(13)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if let t = g.revealed { Text("What happened: they went into the water at \(Clock.text(t.separated)). The red line is their drift. The gold line is the kayak's.").font(.radio(13)).fixedSize(horizontal: false, vertical: true) }
                }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.accessibilityIdentifier("review")
    }
}

struct RecordView: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    private let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if model.career.records.isEmpty { Text("No cases yet.").font(.radio(15)).padding(.top, 10) }
                ForEach(model.career.records.reversed()) { r in
                    HStack {
                        VStack(alignment: .leading, spacing: 0) { Text("\(months[r.month - 1]) \(r.day), \(Clock.text(r.opened))").font(.radio(12)).foregroundStyle(tone.dim); Text(r.outcome.short).font(.radio(15, bold: true)) }
                        Spacer(); Text("\(r.score)").font(.radio(20, bold: true)).foregroundStyle(tone.amber).accessibilityLabel("Decision score \(r.score)")
                    }.padding(.vertical, 5)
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
                Row(title: "Vibration", note: model.settings.haptics ? "On for calls" : "Off", tone: tone, id: "haptics") { model.settings.haptics.toggle() }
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
                Text("The coastline is real. The station, crews, vessels and cases are fictional. This game is not affiliated with or endorsed by the United States Coast Guard or any agency.")
                if !AppInfo.hasVoices { Text("This copy has no voice recordings, so the radio is text only.").foregroundStyle(tone.amber) }
                Text("Radio traffic is simulated. The app has no transmitter and sends nothing over the air.")
                Text("DATA").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Depths: NOAA Office of Coast Survey, BlueTopo. Water temperature and currents: NOAA Lake Michigan-Huron forecast model. Terrain: Terrain Tiles, with data from USGS and others. Drift: A. Allen's leeway studies.")
                Text("VOICES").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Computer voices made with ElevenLabs and with Kokoro, an open model under the Apache License 2.0. No real person is speaking.")
                Text("TYPE").font(.radio(13, bold: true)).foregroundStyle(tone.amber)
                Text("Barlow, DINish and IM Fell, under the SIL Open Font License.")
            }.font(.radio(13.5)).padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
