import SwiftUI
import StationCore

/// Everything outside a case: no radio, only the menu over the sea and its pages. Heather picked "At sea" from three drafts.
/// Each thing has one home: the station's case, the week's event, the world map, the service record and the settings.
struct MenuStage: View {
    let size: CGSize
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    /// Everything but the pictures is laid out for this height, then scaled to the phone.
    static let height: CGFloat = 402
    /// Clear of the phone's camera, on whichever side it is.
    static let edge: CGFloat = 62

    var body: some View {
        let k = size.height / Self.height, page = model.careerPage, isTeaching = [.lesson, .lessons].contains(model.screen)
        ZStack(alignment: .topLeading) {
            if case .letter(let n)? = page, let l = model.service.letters.first(where: { $0.atCase == n }) {
                BoardStage(letter: l, size: size, k: k).id(n)
            } else if page == .station, !isTeaching {
                StationStage(size: size, k: k)
            } else if case .assets(let id, _)? = page, !isTeaching {
                AssetsStage(posting: .byID(id), size: size, k: k)
            } else if let y = model.yearShown {
                YearView(year: y, size: size)
                SidePanel().scaled(size, k)
            } else if let page, page.isOnMap {
                let isOpen = page != .map || isTeaching
                WorldMap(size: size, aside: isOpen ? SidePanel.taken * k : 0)
                if isOpen { SidePanel().scaled(size, k).transition(.opacity) } else {
                    HStack(alignment: .top) { MenuBack(title: model.hub == .home ? "MENU" : "STATION") { model.screen = model.hub }; Spacer(); InstructorKey() }.padding(.horizontal, Self.edge - 8).padding(.top, 14).scaled(size, k)
                }
            } else {
                Sea(isDark: model.screen != .home, isNight: model.isNight(system: scheme == .dark), size: size)
                Group { if model.screen == .home { MainMenu() } else { MenuPage() } }.scaled(size, k)
            }
        }.frame(width: size.width, height: size.height, alignment: .topLeading).clipped()
    }

    /// The picture that `tools/menu` draws. It is darker where words stand on it.
    struct Sea: View {
        let isDark: Bool, isNight: Bool, size: CGSize
        static let art = Art.load("menu-sea", "jpg"), picture = Image(uiImage: art), deep = Color(red: 0.008, green: 0.078, blue: 0.125)
        var body: some View {
            // A narrower phone loses more on the right, so the kayak stays clear of the words and the boat stays whole.
            let ratio = Self.art.size.width / Self.art.size.height, w = max(size.width, size.height * ratio), h = w / ratio
            Self.picture.resizable().frame(width: w, height: h).offset(x: (size.width - w) * 0.3, y: (size.height - h) / 2).frame(width: size.width, height: size.height, alignment: .topLeading).clipped()
                .overlay { if isNight { Color(red: 0.42, green: 0.47, blue: 0.60).blendMode(.multiply) } }
                .overlay {
                    if isDark { Self.deep.opacity(0.62) }
                    LinearGradient(stops: [.init(color: Self.deep.opacity(0.9), location: 0), .init(color: Self.deep.opacity(0.6), location: 0.27), .init(color: Self.deep.opacity(0), location: 0.5)], startPoint: .leading, endPoint: .trailing)
                }.accessibilityHidden(true)
        }
    }
}
extension CareerPage {
    /// Pages about a place, which open beside the map.
    var isOnMap: Bool { switch self { case .map, .posting, .event, .special: true; default: false } }
}
extension View {
    /// Lays out at the menu's own height and scales the result to the phone.
    func scaled(_ s: CGSize, _ k: CGFloat) -> some View {
        frame(width: s.width / k, height: MenuStage.height, alignment: .topLeading).scaleEffect(k, anchor: .topLeading).frame(width: s.width, height: s.height, alignment: .topLeading)
    }
}
enum MenuInk {
    static let orange = Color(red: 0.84, green: 0.32, blue: 0.12), sand = Color(red: 1, green: 0.85, blue: 0.69)
}

/// The first page.
struct MainMenu: View {
    @Environment(GameModel.self) private var model
    private struct Entry { let id: String, title: String, note: String; var rank: Rank?, isNew = false; let act: () -> Void }

    var body: some View {
        let all = entries
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("VICTOR SIERRA").font(.radio(44, bold: true)).kerning(1.5).foregroundStyle(.white).frame(height: 44)
                    Text("Adrift").font(.printed(21)).italic().foregroundStyle(MenuInk.sand).padding(.leading, 2).frame(height: 24)
                }.accessibilityElement(children: .ignore).accessibilityLabel(AppInfo.storeName).accessibilityAddTraits(.isHeader)
                first(all[0]).padding(.top, 18)
                ForEach(all.dropFirst(), id: \.id) { row($0) }
            }.frame(width: 310, alignment: .leading).padding(.leading, MenuStage.edge).padding(.top, 28)
            Text("A game with simulated radio. It never transmits.\nNot for navigation or real emergencies.").font(.radio(11)).multilineTextAlignment(.trailing).foregroundStyle(.white.opacity(0.8)).shadow(color: .black.opacity(0.6), radius: 3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, MenuStage.edge).padding(.bottom, 18).allowsHitTesting(false)
        }
    }

    /// The case that is open comes first, whichever it is.
    private var entries: [Entry] {
        let s = model.service, e = model.event, place = Posting.byID(s.posting).name, eventIsOpen = model.isEvent && model.hasCase
        let open = model.hasCase ? model.game.map { "\($0.headline). It's \(Clock.text($0.clock))." } : nil
        let stationNote = model.careerCaseWaits ? (eventIsOpen ? nil : open) ?? "\(place). Your case is still open." : model.career.records.isEmpty ? "\(place). Your first watch." : model.boardAsks ?? (model.stationIsDone ? "\(place). All passed. More cases are on the way." : "\(place). Your crew is ready.")
        // Once there is something to show, the station comes before its next case.
        let isResting = !model.careerCaseWaits && !model.career.past(at: model.coast).isEmpty
        let station = isResting ? Entry(id: eventIsOpen ? "menu-station" : "go", title: "YOUR STATION", note: stationNote) { model.screen = .career(.station) } : Entry(id: eventIsOpen ? "menu-station" : "go", title: model.careerCaseWaits ? (eventIsOpen ? "STATION CASE" : "CONTINUE") : "NEW CASE", note: stationNote) { model.showHowFirst { model.playCareer() } }
        let event = eventIsOpen
            ? Entry(id: "go", title: "CONTINUE", note: open.map { (model.isTrial ? "Trial case. " : model.isPractice ? "Practice. " : "This week's event. ") + $0 } ?? "This week's event") { model.continueCase() }
            : Entry(id: "menu-event", title: "THIS WEEK'S EVENT", note: note(model.status(of: model.thisWeek), e)) { model.openEvent() }
        let unread = model.career.unread
        return (eventIsOpen ? [event, station] : [station, event]) + [
            Entry(id: "menu-map", title: "WORLD MAP", note: model.mayMove && Posting.all.contains { s.status(of: $0) == .open } ? "Choose your next posting" : "Stations, ships and events") { model.screen = .career(.map) },
            Entry(id: "menu-service", title: "SERVICE RECORD", note: unread != nil ? "A letter from the promotion board" : s.rank.name, rank: unread != nil ? nil : s.rank, isNew: unread != nil) { model.screen = .career(unread.map { .letter($0) } ?? .service) },
            Entry(id: "menu-settings", title: "SETTINGS", note: AppInfo.isForTesting ? "How to play, send a note, voices" : "How to play, chart light, voices") { model.screen = .settings }
        ]
    }
    private func note(_ s: EventLog.Status, _ e: WeeklyEvent) -> String {
        switch s {
        case .playing: "\(model.weekEventName). Your case is waiting. \(model.weekLeft)."
        case .done(let n): "You scored \(n) of 100. A new case comes on Monday."
        default: "\(model.weekEventName). \(model.weekLeft)."
        }
    }
    private func first(_ e: Entry) -> some View {
        Button(action: e.act) {
            words(e, 30).frame(height: 58).padding(.leading, MenuStage.edge).frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(stops: [.init(color: MenuInk.orange.opacity(0.94), location: 0.68), .init(color: MenuInk.orange.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing)).contentShape(Rectangle())
        }.buttonStyle(MenuPress()).padding(.leading, -MenuStage.edge).modifier(Spoken(entry: e))
    }
    private func row(_ e: Entry) -> some View {
        Button(action: e.act) { words(e, 20).frame(height: 45).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(MenuPress())
            .overlay(alignment: .top) { LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0)], startPoint: .leading, endPoint: .trailing).frame(height: 1).allowsHitTesting(false) }
            .modifier(Spoken(entry: e))
    }
    private func words(_ e: Entry, _ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(e.title).font(.radio(size, bold: true)).kerning(0.8).foregroundStyle(.white)
            HStack(spacing: 5) {
                if let r = e.rank { Insignia(rank: r, height: 14) }
                if e.isNew { Circle().fill(MenuInk.orange).frame(width: 7, height: 7) }
                Text(e.note).font(.radio(12, bold: e.isNew)).foregroundStyle(e.isNew ? MenuInk.sand : .white.opacity(0.84))
            }
        }.lineLimit(1).shadow(color: .black.opacity(0.35), radius: 2)
    }
    private struct Spoken: ViewModifier {
        let entry: Entry
        func body(content: Content) -> some View { content.accessibilityElement(children: .ignore).accessibilityLabel(entry.title).accessibilityValue(entry.note).accessibilityAddTraits(.isButton).accessibilityIdentifier(entry.id).accessibilityAction { entry.act() } }
    }
}
struct MenuPress: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.6 : 1) }
}

/// The way back, in the same corner on every page.
struct MenuBack: View {
    let title: String, act: () -> Void
    var body: some View {
        Button(action: act) {
            HStack(spacing: 6) { Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold)); Text(title).font(.radio(17, bold: true)).kerning(0.6) }.foregroundStyle(.white)
                .padding(.leading, 11).padding(.trailing, 15).frame(height: 40).background(Glass(corner: 8)).contentShape(Rectangle())
        }.buttonStyle(MenuPress()).accessibilityLabel(title).accessibilityIdentifier("back")
    }
}
/// Dark glass, for words over a picture.
struct Glass: View {
    var corner: CGFloat = 10
    var body: some View {
        RoundedRectangle(cornerRadius: corner).fill(Tone.menu.back.opacity(0.92)).overlay(RoundedRectangle(cornerRadius: corner).strokeBorder(.white.opacity(0.14), lineWidth: 0.8)).shadow(color: .black.opacity(0.4), radius: 8, y: 3)
    }
}

/// A page beside the map or the ship.
struct SidePanel: View {
    @Environment(GameModel.self) private var model
    private static let width: CGFloat = 284, edge: CGFloat = 48
    /// How much of the screen's right side it takes, with a little air.
    static let taken = width + edge + 10
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuContent(hasHead: true); Spacer(minLength: 0)
            if case .career(.year(let y)) = model.screen { YearShare(year: y).padding(.horizontal, 9).padding(.top, 5) }
            SoftKeys(tone: .menu)
        }
        .padding(5).frame(width: Self.width, height: MenuStage.height - 28).background(Glass()).foregroundStyle(Tone.menu.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing).padding(.trailing, Self.edge)
    }
}

/// A page by itself: its name and keys on the left, what it says on the right.
struct MenuPage: View {
    @Environment(GameModel.self) private var model
    var body: some View {
        let keys = SoftKeys.keys(model), back = keys.first { $0.id == "back" }
        HStack(alignment: .top, spacing: 26) {
            VStack(alignment: .leading, spacing: 9) {
                if let back { MenuBack(title: back.title, act: back.act) }
                Text(title).font(.radio(34, bold: true)).kerning(1).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader).padding(.top, 8)
                Spacer(minLength: 0)
                ForEach(keys.filter { $0.id != "back" }) { k in
                    Button(action: k.act) {
                        Text(k.title).font(.radio(17, bold: true)).kerning(0.6).foregroundStyle(.white).frame(width: 190, height: 40).background(RoundedRectangle(cornerRadius: 6).fill(k.main ? MenuInk.orange : Tone.menu.key.opacity(0.9)))
                    }.buttonStyle(MenuPress()).disabled(!k.enabled).opacity(k.enabled ? 1 : 0.4).accessibilityIdentifier(k.id)
                }
                if model.careerPage != nil, ![.lesson, .lessons].contains(model.screen) { InstructorKey() }
            }.frame(width: 226, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) { MenuContent(hasHead: false); Spacer(minLength: 0) }
                .padding(7).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Glass()).foregroundStyle(Tone.menu.text)
        }.padding(.horizontal, MenuStage.edge - 6).padding(.vertical, 16)
    }
    private var title: String {
        switch model.screen {
        case .settings: "SETTINGS"
        case .about: "ABOUT"
        case .howTo: "HOW TO PLAY"
        case .testers: "FOR TESTERS"
        case .cases: "PICK A CASE"
        case .confirmClear: "CLEAR ALL PROGRESS?"
        case .record: "PAST CASES"
        case .past: "CASE RECORD"
        case .stats: "YOUR ORDERS"
        case .lesson, .lessons: "YOUR INSTRUCTOR"
        default: "SERVICE RECORD"
        }
    }
}

/// What a page says, in the menu's colors.
struct MenuContent: View {
    let hasHead: Bool
    @Environment(GameModel.self) private var model
    var body: some View {
        let tone = Tone.menu
        switch model.screen {
        case .career(let p): CareerPages(page: p, tone: tone, hasHead: hasHead)
        case .lessons:
            if hasHead { Text("YOUR INSTRUCTOR").font(.radio(15, bold: true)).foregroundStyle(tone.amber).padding(.horizontal, 9).padding(.top, 8) }
            LessonList(tone: tone)
        case .lesson: LessonView(tone: tone)
        case .settings: SettingsView(tone: tone)
        case .about: AboutView(tone: tone)
        case .howTo: HowToView(tone: tone)
        case .testers: TestersView(tone: tone)
        case .cases: CasesView(tone: tone)
        case .record: RecordView(tone: tone)
        case .past: PastView(tone: tone)
        case .stats: StatsPage(tone: tone)
        case .confirmClear: Text("This erases your case record and any case in progress, and starts your career over. Weekly cases you have played stay played, and their flags stay. It can't be undone.").font(.radio(17)).lineSpacing(2).padding(12)
        default: EmptyView()
        }
    }
}
