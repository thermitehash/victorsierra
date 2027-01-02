import SwiftUI
import StationCore

/// The station between cases: how far along it is, how well each case is known, and the next call. Heather: "Don't go back to main menu between missions.
/// Have station screen showing progress. Case scores. Type of case once run. Otherwise mystery."
struct StationStage: View {
    let size: CGSize, k: CGFloat
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let cases = model.stationCases, passed = cases.filter(\.isPassed).count, post = Posting.byID(model.service.posting)
        ZStack(alignment: .topLeading) {
            StationPicture(coast: model.coast, isNight: model.isNight(system: scheme == .dark), size: size)
            HStack(alignment: .top, spacing: 18) {
                // The strip of boats and aircraft needs a place of its own. Where the words leave none, a smaller one stands beside MENU.
                ViewThatFits(in: .vertical) {
                    side(post, cases, passed, isRoomy: true); side(post, cases, passed, isRoomy: false)
                }.shadow(color: .black.opacity(0.5), radius: 3).frame(width: 268, alignment: .leading)
                board(cases)
            }.padding(.horizontal, MenuStage.edge - 6).padding(.vertical, 14).scaled(size, k)
        }.accessibilityElement(children: .contain).accessibilityIdentifier("station")
    }

    private func side(_ post: Posting, _ cases: [StationCase], _ passed: Int, isRoomy: Bool) -> some View {
        func assets() { model.screen = .career(.assets(post.id, fromMap: false)) }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                MenuBack(title: "MENU") { model.screen = .home }
                if !isRoomy { AssetStrip(posting: post, isSmall: true, act: assets) }
            }
            Text(post.name).font(.radio(30, bold: true)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader).padding(.top, 9)
            Text(post.place).font(.printed(16)).italic().foregroundStyle(MenuInk.sand)
            progress(passed, of: cases.count).padding(.top, 9)
            HStack(alignment: .top, spacing: 8) {
                Insignia(rank: model.service.rank, height: 20)
                Text(model.boardAsks ?? model.service.nextBoard).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            }.font(.radio(12.5)).padding(.top, 10)
            if model.stationIsDone { Text(replays).font(.radio(12.5)).foregroundStyle(MenuInk.sand).fixedSize(horizontal: false, vertical: true).padding(.top, 8).accessibilityIdentifier("station-replays") }
            if isRoomy { AssetStrip(posting: post, act: assets).padding(.top, 9) }
            Spacer(minLength: 7)
            next
            HStack(spacing: 7) {
                key("WORLD MAP", id: "station-map") { model.screen = .career(.map) }
                key("SERVICE RECORD", id: "station-service") { model.screen = .career(.service) }
            }.padding(.top, 7)
        }
    }
    private func progress(_ n: Int, of all: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(n) of \(all) cases passed").font(.radio(15, bold: true)).foregroundStyle(.white)
            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.black.opacity(0.45)); Capsule().fill(n == all ? MenuInk.sand : MenuInk.orange).frame(width: g.size.width * CGFloat(n) / CGFloat(max(all, 1))) } }.frame(height: 7)
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(n) of \(all) cases passed").accessibilityIdentifier("station-progress")
    }
    private var replays: String {
        model.canReplay ? "All passed. Tap any case to play it again for practice." : model.canPractice ? "All passed. Finish the open case to replay another." : "All passed. Finish this week's event to replay a case."
    }
    /// The one big key. With every case passed there is no next call, so it leads to where the player can go instead.
    private var next: some View {
        let waits = model.careerCaseWaits, practices = model.isPractice && model.hasCase, isDone = model.stationIsDone && !waits
        return Button { if practices { model.continueCase() } else if isDone { model.screen = .career(.map) } else { model.playCareer() } } label: {
            Text(waits || practices ? "CONTINUE" : isDone ? "CHOOSE A POSTING" : "NEXT CASE").font(.radio(22, bold: true)).kerning(0.8).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 48).background(RoundedRectangle(cornerRadius: 6).fill(MenuInk.orange)).contentShape(Rectangle())
        }.buttonStyle(MenuPress()).accessibilityIdentifier("go")
    }
    private func key(_ t: String, id: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(t).font(.radio(14, bold: true)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(.white).padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 40).background(RoundedRectangle(cornerRadius: 6).fill(Tone.menu.key.opacity(0.94))).contentShape(Rectangle()) }.buttonStyle(MenuPress()).accessibilityIdentifier(id)
    }

    /// Heather picked "Cases on the right" from two drafts.
    private func board(_ cases: [StationCase]) -> some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 2), spacing: 7) {
                ForEach(cases) { c in
                    Group {
                        if let k = c.kind, model.canReplay { Button { model.replay(k) } label: { tile(c) }.buttonStyle(MenuPress()).accessibilityHint("Plays it again for practice") }
                        else if let k = c.kind, let r = model.latest(k) { Button { model.open(r) } label: { tile(c) }.buttonStyle(MenuPress()).accessibilityHint("Shows the review") }
                        else { tile(c).accessibilityElement(children: .ignore) }
                    }.accessibilityLabel(c.kind.map { "\($0.title). \(level(c)). \(note(c))" } ?? "Case \(c.number). Not played yet").accessibilityIdentifier("tile-\(c.number)")
                }
            }.padding(8)
        }.scrollBounceBehavior(.basedOnSize).background(Glass()).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func tile(_ c: StationCase) -> some View {
        let tone = Tone.menu, isPlayed = c.kind != nil
        return HStack(spacing: 7) {
            VStack(alignment: .leading, spacing: 1) {
                Text(c.kind?.title ?? "Case \(c.number)").font(.radio(14, bold: true)).foregroundStyle(isPlayed ? .white : tone.dim).lineLimit(2).minimumScaleFactor(0.8)
                // A small phone has no room for the longer notes, so it gets a shorter one instead of a cut one. The level's name is in all of them.
                let (long, short, name) = notes(c)
                ViewThatFits(in: .horizontal) { Text(long).lineLimit(1).fixedSize(); Text(short).lineLimit(1).fixedSize(); Text(name).lineLimit(1).fixedSize() }.font(.radio(11.5)).foregroundStyle(c.mastery?.ink ?? tone.dim)
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 2)
            if let m = c.mastery { MasteryMark(level: m) } else { Text("?").font(.printed(28)).foregroundStyle(tone.dim.opacity(0.75)) }
        }.padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 53)
            .background(RoundedRectangle(cornerRadius: 6).fill(tone.key.opacity(isPlayed ? 1 : 0.35)))
            .overlay { if !isPlayed { RoundedRectangle(cornerRadius: 6).strokeBorder(tone.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])) } }
            .contentShape(Rectangle())
    }
    private func level(_ c: StationCase) -> String { c.mastery.map { "\($0.name), level \($0.step) of \(Mastery.allCases.count)" } ?? "" }
    /// What a tile says under the case's name, the longest first. Two may be the same, which a `ForEach` inside `ViewThatFits` would crash on.
    private func notes(_ c: StationCase) -> (String, String, String) {
        guard let m = c.mastery else { return (note(c), note(c), note(c)) }
        let tries = c.tries > 1 ? ", \(c.tries) tries" : ""
        if c.isSentBack { return ("\(m.name). The board asks for it again", "\(m.name), asked for again", "Asked for again") }
        return c.isPassed ? (m.name + tries, m.name, m.name) : ("\(m.name), not passed\(tries)", "\(m.name), not passed", "Not passed")
    }
    private func note(_ c: StationCase) -> String {
        guard c.kind != nil else { return "Not called in yet" }
        return (c.isSentBack ? "The board asks for it again" : c.isPassed ? "Passed" : "Not passed yet") + (c.tries > 1 && !c.isSentBack ? ", \(c.tries) tries" : "")
    }
}

/// A photograph of the station's own waters. Sources and licenses are in ASSETS-LICENSES.md. None shows a boat's name.
struct StationPicture: View {
    let coast: Coast.ID, isNight: Bool, size: CGSize
    // Each is unpacked only when it is first shown. A station whose photograph isn't in the app yet has the menu's sea.
    private static let ludington = load("station-ludington"), littlecreek = load("station-littlecreek")
    private static func load(_ n: String) -> UIImage { Bundle.main.path(forResource: n, ofType: "jpg") == nil ? MenuStage.Sea.art : Art.load(n, "jpg") }
    static func picture(_ c: Coast.ID) -> UIImage { switch c { case .ludington: ludington; case .littlecreek: littlecreek; case .marquette: MenuStage.Sea.art } }
    var body: some View {
        Image(uiImage: Self.picture(coast)).resizable().scaledToFill().frame(width: size.width, height: size.height).clipped()
            .overlay { if isNight { Color(red: 0.42, green: 0.47, blue: 0.60).blendMode(.multiply) } }
            .overlay { LinearGradient(stops: [.init(color: MenuStage.Sea.deep.opacity(0.8), location: 0), .init(color: MenuStage.Sea.deep.opacity(0.5), location: 0.3), .init(color: MenuStage.Sea.deep.opacity(0.1), location: 0.55)], startPoint: .leading, endPoint: .trailing) }
            .accessibilityHidden(true)
    }
}
