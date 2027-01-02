import SwiftUI
import StationCore

/// The promotion board's answer. It always comes as a sealed letter, and the player opens it to see the decision and its reasons. Heather: "Rank up
/// should be a little more pompous with a pop up. Maybe always a pop up and then click to reveal board decisions with rationale."
/// A letter read before opens without the seal.
struct BoardStage: View {
    let letter: BoardLetter, size: CGSize, k: CGFloat
    @Environment(GameModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var lessMotion
    @State private var isSealed = true
    @State private var isIn = false

    var body: some View {
        let isShut = isSealed && model.career.unread == letter.atCase
        ZStack(alignment: .topLeading) {
            if isShut || letter.isPromoted { DressedShip(flags: isShut ? 0 : SignalFlag.all.count, scale: max(size.height / YearArt.size.height, size.width / YearArt.size.width)).frame(width: size.width, height: size.height, alignment: .topLeading).clipped().accessibilityHidden(true) }
            else { MenuStage.Sea(isDark: true, isNight: false, size: size) }
            if isShut { sealed.transition(.opacity) } else if letter.isPromoted { promoted.transition(.opacity) } else { notThisYear.transition(.opacity) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading).clipped()
        .onAppear { if !isShut { isIn = true } }
    }
    private func laid(_ v: some View) -> some View { v.frame(width: size.width / k, height: MenuStage.height).scaleEffect(k, anchor: .topLeading).frame(width: size.width, height: size.height, alignment: .topLeading) }
    private func open() {
        if model.settings.haptics { letter.isPromoted ? UINotificationFeedbackGenerator().notificationOccurred(.success) : UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
        withAnimation(lessMotion ? nil : .easeInOut(duration: 0.5)) { isSealed = false }
        withAnimation(lessMotion ? nil : .spring(duration: 0.9, bounce: 0.3).delay(0.35)) { isIn = true }
        model.readLetter(letter.atCase)
    }

    // MARK: The sealed letter

    private var sealed: some View {
        ZStack {
            RadialGradient(colors: [MenuStage.Sea.deep.opacity(0.5), MenuStage.Sea.deep.opacity(0.92)], center: .center, startRadius: 0, endRadius: size.width * 0.5)
            laid(VStack(spacing: 22) {
                Text("THE PROMOTION BOARD HAS MET").font(.radio(15, bold: true)).kerning(4).foregroundStyle(Tone.menu.amber)
                Button(action: open) { Envelope(station: Posting.byID(model.service.posting).name) }.buttonStyle(MenuPress()).accessibilityHidden(true)
                key("BREAK THE SEAL", main: true, id: "go", open)
            })
        }.frame(width: size.width, height: size.height)
    }

    // MARK: The answer

    private var promoted: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: [.init(color: MenuStage.Sea.deep.opacity(0), location: 0.28), .init(color: MenuStage.Sea.deep.opacity(0.9), location: 0.49), .init(color: MenuStage.Sea.deep.opacity(0.97), location: 0.6)], startPoint: .leading, endPoint: .trailing)
            laid(HStack(spacing: 24) {
                ZStack {
                    RadialGradient(colors: [MenuStage.Sea.deep.opacity(0.75), .clear], center: .center, startRadius: 0, endRadius: 150)
                    Insignia(rank: letter.rank, height: 180).shadow(color: MenuInk.sand.opacity(0.55), radius: 22).shadow(color: .black.opacity(0.5), radius: 6, y: 6).scaleEffect(isIn ? 1 : 1.6).opacity(isIn ? 1 : 0)
                }.frame(width: 300, height: 300)
                VStack(alignment: .leading, spacing: 0) {
                    Text("ATTENTION TO ORDERS").font(.radio(15, bold: true)).kerning(4).foregroundStyle(Tone.menu.amber)
                    // SOURCE: "Special trust and confidence" in someone's abilities is the wording of real certificates of appointment. The rest is ours.
                    Text("With special trust in your judgment and abilities, you are promoted to").font(.printed(17)).italic().foregroundStyle(MenuInk.sand).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
                    Text(letter.rank.name.uppercased()).font(.radio(36, bold: true)).kerning(0.6).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    Rectangle().fill(.white.opacity(0.25)).frame(height: 1).padding(.vertical, 7)
                    ScrollView { reasons(head: Tone.menu.amber, text: .white) }.scrollBounceBehavior(.basedOnSize).modifier(MoreBelow(top: 7))
                    HStack(spacing: 10) { key("WORLD MAP", main: true, id: "letter-map") { model.screen = .career(.map) }; key("DONE", main: false, id: "go", done) }.padding(.top, 8)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 24).opacity(isIn ? 1 : 0)
            }.padding(.leading, MenuStage.edge - 6).padding(.trailing, MenuStage.edge))
        }.accessibilityElement(children: .contain).accessibilityIdentifier("letter")
    }
    /// A no is told plainly, on paper, with the reason first.
    private var notThisYear: some View {
        laid(VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("FROM THE PROMOTION BOARD").font(.radio(12, bold: true)).kerning(3).foregroundStyle(LetterPaper.head)
                Text(letter.opening).font(.printed(22)).foregroundStyle(LetterPaper.ink).fixedSize(horizontal: false, vertical: true)
                ScrollView { reasons(head: LetterPaper.head, text: LetterPaper.ink) }.scrollBounceBehavior(.basedOnSize).modifier(MoreBelow(top: 7))
            }.padding(.horizontal, 32).padding(.top, 20).padding(.bottom, 8).frame(width: 540, height: 300, alignment: .topLeading).background(LetterPaper())
            key("DONE", main: true, id: "go", done)
        }).accessibilityElement(children: .contain).accessibilityIdentifier("letter")
    }
    private func reasons(head: Color, text: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if letter.isPromoted {
                part("WHY THE BOARD CHOSE YOU", ["It found you \(letter.rank.standard)."] + letter.strengths, head, text); part("KEEP WORKING ON", letter.faults + letter.advice, head, text); part("YOUR RANK IS NOW ENOUGH FOR", opened, head, text)
            } else {
                part("WHAT HELD YOU BACK", letter.faults, head, text); part("WHAT WOULD HELP", letter.advice, head, text); part("WHAT YOU DID WELL", letter.strengths, head, text)
            }
            Text(BoardLetter.closing).font(.radio(12.5)).foregroundStyle(text.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private func part(_ title: String, _ lines: [String], _ head: Color, _ text: Color) -> some View {
        if !lines.isEmpty { VStack(alignment: .leading, spacing: 1) { Text(title).font(.radio(12, bold: true)).kerning(1.2).foregroundStyle(head); ForEach(lines, id: \.self) { Text($0).font(.radio(14.5)).foregroundStyle(text).fixedSize(horizontal: false, vertical: true) } } }
    }
    private var opened: [String] {
        // What is still to come shares one line, so that the whole letter fits above the keys.
        let all = Posting.all.filter { $0.rank == letter.rank }, later = all.filter { !$0.isBuilt }.map(\.name)
        return all.filter(\.isBuilt).map(\.name) + (later.isEmpty ? [] : ["In later versions: \(later.count == 1 ? later[0] : later.dropLast().joined(separator: ", ") + " and " + later.last!)."])
    }
    private func done() { model.screen = model.afterReading }
    private func key(_ title: String, main: Bool, id: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(title).font(.radio(17, bold: true)).kerning(1).lineLimit(1).fixedSize().foregroundStyle(.white).padding(.horizontal, 24).frame(height: 40).background(RoundedRectangle(cornerRadius: 4).fill(main ? MenuInk.orange : Tone.menu.key)) }.buttonStyle(MenuPress()).accessibilityIdentifier(id)
    }
}

/// A sheet of the same paper as the world map.
private struct LetterPaper: View {
    static let head = Color(red: 0.44, green: 0.35, blue: 0.18), ink = Color(red: 0.17, green: 0.14, blue: 0.09)
    static let grain = Image(uiImage: Art.load("world-paper", "jpg"))
    var body: some View { Self.grain.resizable().scaledToFill().frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity).clipped().shadow(color: .black.opacity(0.6), radius: 18, y: 10) }
}

private struct Envelope: View {
    let station: String
    private let size = CGSize(width: 380, height: 214)
    var body: some View {
        let edge = Color(red: 0.62, green: 0.54, blue: 0.38), w = size.width, h = size.height
        ZStack {
            LetterPaper()
            Path { p in p.move(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: w * 0.395, y: h * 0.48)); p.move(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w * 0.605, y: h * 0.48)) }.stroke(edge, lineWidth: 1.1)
            Path { p in p.move(to: .zero); p.addLine(to: CGPoint(x: w / 2, y: h * 0.58)); p.addLine(to: CGPoint(x: w, y: 0)); p.closeSubpath() }.fill(Color(red: 0.94, green: 0.895, blue: 0.79)).shadow(color: .black.opacity(0.3), radius: 2, y: 2)
            Path { p in p.move(to: .zero); p.addLine(to: CGPoint(x: w / 2, y: h * 0.58)); p.addLine(to: CGPoint(x: w, y: 0)) }.stroke(edge, lineWidth: 1.1)
            Seal().position(x: w / 2, y: h * 0.55)
            // Two short lines, so that the words stand between the folds and never cross them.
            VStack(spacing: 0) { Text("To the officer in command"); Text(station) }.font(.printed(14.5)).italic().foregroundStyle(LetterPaper.ink.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.7).frame(width: 200)
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 9)
        }.frame(width: w, height: h)
    }
}
/// Red wax with the sector search pattern pressed into it, the same mark as the app's icon.
private struct Seal: View {
    var body: some View {
        let wax = [Color(red: 0.86, green: 0.36, blue: 0.24), Color(red: 0.65, green: 0.165, blue: 0.10), Color(red: 0.42, green: 0.085, blue: 0.055)]
        ZStack {
            Path { p in
                // Wax never spreads evenly.
                let n = 60; for i in 0...n { let a = Double(i) / Double(n) * 2 * .pi, r = 33 + 1.7 * sin(3 * a + 0.6) + 1.2 * sin(5 * a + 2), q = CGPoint(x: 38 + cos(a) * r, y: 38 + sin(a) * r); i == 0 ? p.move(to: q) : p.addLine(to: q) }
            }.fill(RadialGradient(colors: wax, center: UnitPoint(x: 0.36, y: 0.3), startRadius: 0, endRadius: 46)).shadow(color: .black.opacity(0.5), radius: 3, y: 3)
            Circle().stroke(wax[2], lineWidth: 1.6).frame(width: 47, height: 47); Circle().stroke(wax[0].opacity(0.8), lineWidth: 0.8).frame(width: 47, height: 47).offset(y: 1)
            Path { p in
                // Three triangles that meet in the middle.
                for t in 0..<3 { let a = Double(t) * 2 * .pi / 3 - .pi / 2; p.move(to: CGPoint(x: 38, y: 38)); for d in [-0.5236, 0.5236] { p.addLine(to: CGPoint(x: 38 + cos(a + d) * 17, y: 38 + sin(a + d) * 17)) }; p.closeSubpath() }
            }.stroke(Color(red: 0.95, green: 0.64, blue: 0.54), style: StrokeStyle(lineWidth: 1.7, lineJoin: .round))
        }.frame(width: 76, height: 76)
    }
}
