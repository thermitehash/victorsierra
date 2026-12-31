import SwiftUI
import StationCore

/// The station between cases: how far along it is, what each case scored, and the next call. Heather: "Don't go back to main menu between missions.
/// Have station screen showing progress. Case scores. Type of case once run. Otherwise mystery."
struct StationStage: View {
    let size: CGSize, k: CGFloat
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let cases = model.stationCases, passed = cases.filter(\.isPassed).count, post = Posting.byID(model.service.posting)
        ZStack(alignment: .topLeading) {
            StationPicture(coast: model.coast, isNight: model.isNight(system: scheme == .dark), size: size)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 18) {
                    MenuBack(title: "MENU") { model.screen = .home }
                    VStack(alignment: .leading, spacing: -1) {
                        Text(post.name).font(.radio(28, bold: true)).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                        Text(post.place).font(.printed(16)).italic().foregroundStyle(MenuInk.sand)
                    }.lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    progress(passed, of: cases.count).frame(width: 190)
                }.shadow(color: .black.opacity(0.5), radius: 3)
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 9) {
                    HStack(spacing: 8) {
                        Insignia(rank: model.service.rank, height: 20)
                        Text(model.boardAsks ?? model.service.nextBoard).font(.radio(12.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    }.shadow(color: .black, radius: 3).frame(maxWidth: 270, alignment: .leading)
                    Spacer(minLength: 0)
                    key("WORLD MAP", id: "station-map") { model.screen = .career(.map) }
                    key("SERVICE RECORD", id: "station-service") { model.screen = .career(.service) }
                    next
                }.padding(.bottom, 9)
                board(cases)
            }.padding(.horizontal, MenuStage.edge - 6).padding(.vertical, 14).scaled(size, k)
        }.accessibilityElement(children: .contain).accessibilityIdentifier("station")
    }

    private func progress(_ n: Int, of all: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(n) of \(all) cases passed").font(.radio(15, bold: true)).foregroundStyle(.white)
            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.black.opacity(0.45)); Capsule().fill(n == all ? MenuInk.sand : MenuInk.orange).frame(width: g.size.width * CGFloat(n) / CGFloat(max(all, 1))) } }.frame(height: 7)
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(n) of \(all) cases passed").accessibilityIdentifier("station-progress")
    }
    /// The one big key. With every case passed there is no next call, so it leads to where the player can go instead.
    private var next: some View {
        let waits = model.careerCaseWaits, isDone = model.stationIsDone && !waits
        return Button { if isDone { model.screen = .career(.map) } else { model.playCareer() } } label: {
            Text(waits ? "CONTINUE" : isDone ? "CHOOSE A POSTING" : "NEXT CASE").font(.radio(22, bold: true)).kerning(0.8).foregroundStyle(.white).lineLimit(1).fixedSize().padding(.horizontal, 24).frame(height: 48).background(RoundedRectangle(cornerRadius: 6).fill(MenuInk.orange)).contentShape(Rectangle())
        }.buttonStyle(MenuPress()).accessibilityIdentifier("go")
    }
    private func key(_ t: String, id: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(t).font(.radio(14, bold: true)).lineLimit(1).fixedSize().foregroundStyle(.white).padding(.horizontal, 12).frame(height: 40).background(RoundedRectangle(cornerRadius: 6).fill(Tone.menu.key.opacity(0.94))).contentShape(Rectangle()) }.buttonStyle(MenuPress()).accessibilityIdentifier(id)
    }

    /// Two rows, so that the picture has the rest of the screen.
    private func board(_ cases: [StationCase]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: (cases.count + 1) / 2), spacing: 7) {
            ForEach(cases) { c in
                Group {
                    if let k = c.kind, let r = model.latest(k) { Button { model.open(r) } label: { tile(c) }.buttonStyle(MenuPress()).accessibilityHint("Shows the review and the radio log") } else { tile(c).accessibilityElement(children: .ignore) }
                }.accessibilityLabel(c.kind.map { "\($0.title). Best score \(c.best ?? 0) of 100. \(note(c))" } ?? "Case \(c.number). Not played yet").accessibilityIdentifier("tile-\(c.number)")
            }
        }.padding(8).background(Glass())
    }
    private func tile(_ c: StationCase) -> some View {
        let tone = Tone.menu, isPlayed = c.kind != nil, needsWork = isPlayed && (!c.isPassed || c.isSentBack)
        return VStack(alignment: .leading, spacing: 0) {
            Text(c.kind?.title ?? "Case \(c.number)").font(.radio(12.5, bold: true)).foregroundStyle(isPlayed ? .white : tone.dim).multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(isPlayed ? note(c) : "").font(.radio(10.5)).foregroundStyle(needsWork ? tone.amber : tone.dim).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if let n = c.best { Text("\(n)").font(.radio(25, bold: true)).foregroundStyle(needsWork ? tone.amber : .white).fixedSize() } else { Text("?").font(.printed(29)).foregroundStyle(tone.dim.opacity(0.75)) }
            }
        }.padding(.horizontal, 8).padding(.top, 7).padding(.bottom, 3).frame(maxWidth: .infinity, alignment: .leading).frame(height: 84)
            .background(RoundedRectangle(cornerRadius: 6).fill(tone.key.opacity(isPlayed ? 1 : 0.35)))
            .overlay { if !isPlayed { RoundedRectangle(cornerRadius: 6).strokeBorder(tone.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])) } }
            .contentShape(Rectangle())
    }
    private func note(_ c: StationCase) -> String { c.isSentBack ? "Asked for again" : c.isPassed ? (c.tries == 1 ? "Passed" : "\(c.tries) tries") : "Not passed" }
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
            .overlay { LinearGradient(stops: [.init(color: MenuStage.Sea.deep.opacity(0.7), location: 0), .init(color: MenuStage.Sea.deep.opacity(0.05), location: 0.4), .init(color: MenuStage.Sea.deep.opacity(0.75), location: 0.62)], startPoint: .top, endPoint: .bottom) }
            .accessibilityHidden(true)
    }
}
