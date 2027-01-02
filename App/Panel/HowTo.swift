import SwiftUI
import StationCore

extension GameModel {
    /// Someone who has never played gets one page about the controls before the first call comes in. Anyone with a case, open or finished, goes straight on.
    func showHowFirst(_ go: @escaping () -> Void) {
        guard !settings.knowsHow, career.records.isEmpty, !hasCase, !careerCaseWaits else { go(); return }
        howFrom = screen; afterHow = go; screen = .howTo
    }
    func startAfterHow() { settings.knowsHow = true; let go = afterHow; afterHow = nil; go?() }
    func closeHow() { afterHow = nil; screen = howFrom }
    func openHow() { howFrom = screen; afterHow = nil; screen = .howTo }
}

/// What a first-time player needs to answer the first call. The rest is taught inside the cases.
struct HowToView: View {
    let tone: Tone
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                Text("You run the station. You answer the radio, plan the search and give the orders. Your crews do the steering.").font(.radio(15.5, bold: true)).fixedSize(horizontal: false, vertical: true)
                Text("This is a game. In a real emergency on the water, call on VHF channel 16 or dial 911.").font(.radio(13.5)).foregroundStyle(tone.amber).fixedSize(horizontal: false, vertical: true)
                line("REPLY", "It glows once they have finished and wait for your answer. Tap it and choose what to say.")
                line("ORDERS", "Launch the boat, ask others for help, plan a search.")
                line(symbols: ["pause.fill", "play.fill", "forward.fill"], "Pause, live and fast. Fast waits while you are talking with someone.")
                line(symbols: ["hand.draw.fill"], "Drag and pinch the chart. Tap a boat to see what is known about it.")
                line(symbols: ["cloud.rain.fill"], "Radar, clouds and the forecast.")
                line(symbols: ["chevron.right"], "Slides the radio away for more chart, and back again.")
                line(symbols: ["graduationcap.fill"], "Your instructor. Time stops while they explain.")
                Text("A case takes about 10 to 20 minutes. It's saved as you go, so you can leave at any time.").font(.radio(13.5)).fixedSize(horizontal: false, vertical: true)
            }.padding(.horizontal, 9).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
        }.accessibilityIdentifier("howTo")
    }
    private func line(_ key: String? = nil, symbols: [String] = [], _ says: String) -> some View {
        HStack(alignment: .center, spacing: 11) {
            HStack(spacing: 9) {
                if let key { Text(key).font(.radio(15, bold: true)) }
                ForEach(symbols, id: \.self) { Image(systemName: $0).font(.system(size: 13, weight: .bold)) }
            }.frame(width: 84, height: 30).background(RoundedRectangle(cornerRadius: 5).fill(tone.key)).accessibilityHidden(key == nil)
            Text(says).font(.radio(14)).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine)
    }
}

/// For test copies only: how to send a note, and what is known to be unfinished, so nobody has to report it.
struct TestersView: View {
    let tone: Tone
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text("Thank you for testing. Every note helps, small ones too.").font(.radio(15.5, bold: true))
                head("SEND A NOTE")
                // SOURCE: Apple, testflight.apple.com, "Sending feedback".
                Text("1. Take a screenshot where it happened.\n2. Tap the small picture in the corner, then Done.\n3. Tap Share Beta Feedback, write your note and tap Submit.")
                Text("Or open the TestFlight app, tap Victor Sierra, then Send Beta Feedback. If the game closes by itself, TestFlight asks whether to send a report. Please say yes.")
                head("MOST USEFUL TO KNOW")
                Text("Where you didn't know what to do next. A call that came late, or made no sense. Words too small to read. Anything that made you stop playing.")
                head("NOT FINISHED YET")
                Text("The weekly events, each at another place around the globe, are text only. So are the newest radio calls, such as the aircraft's about fuel, and some of the instructor's newer talks. The November storm and some places on the world map can't be played yet. Scores on the leaderboards are for testing and will be cleared before the game comes out.")
                head("ONLY IN TEST COPIES")
                Text("Pick a case, in SETTINGS, starts any case you like. It skips ahead of the usual order, so play the first few cases as they come.")
            }.font(.radio(14)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 9).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
        }.accessibilityIdentifier("testers")
    }
    private func head(_ t: String) -> some View { Text(t).font(.radio(13, bold: true)).foregroundStyle(tone.amber).padding(.top, 2) }
}
