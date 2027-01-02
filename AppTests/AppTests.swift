import AVFoundation
import SwiftUI
import XCTest
@testable import StationCore
@testable import VictorSierra

@MainActor
final class AppTests: XCTestCase {
    private func store() -> Store { var s = Store(); s.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString); return s }

    func testArtAndTypeAreInTheApp() {
        XCTAssertEqual(Art.wake.count, 16); XCTAssertEqual(Art.names.count, 30 + 21 + 48)        // and what 69 of the lights show
        for l in ["sea", "water-squares"] { XCTAssertGreaterThan(Art.load(l, "png").size.width, 1000, l) }
        XCTAssertEqual(Art.load("chart-whole", "heic").size.width, 2304, accuracy: 3); XCTAssertEqual(Art.load("panel-night", "jpg").size.width, 891, accuracy: 2)
        for f in ["DINishVS-SemiBold", "DINishVS-Medium", "BarlowSemiCondensed-SemiBold", "BarlowSemiCondensed-Medium", "IM_FELL_English_Roman", "IM_FELL_English_Italic", "IM_FELL_English_SC"] { XCTAssertNotNil(UIFont(name: f, size: 12), f) }
    }
    /// Heather: "Why does blue heron look like harbor one?" Every boat has its own model and colors, and each of them can be drawn.
    func testEveryBoatHasItsOwnLook() throws {
        Coast.goHome(); let b = Fleet.book
        for (name, m) in b.models { XCTAssertGreaterThan(m.parts.count, m.ground == true ? 3 : 10, name); for i in (b.paint[name] ?? [[:]]).indices { for night in [false, true] { XCTAssertEqual(b.render(Fleet.Look(model: name, paint: i), 96, heading: 45, roll: 3, night: night)?.width, 96, name) } } }
        for (name, n) in b.named { XCTAssertLessThan(n.paint, try XCTUnwrap(b.paint[n.model], name).count, name) }
        // Every part's colors are in the book, or it would show gray.
        for (name, m) in b.models { for p in m.parts where p.kind != .deck { for role in [p.color, p.lid] where !role.hasPrefix("#") { XCTAssertNotNil(b.base[role], "\(name) \(role)") } } }
        let looks = [Fleet.look("BLUE HERON", "cruiser"), Fleet.fire, Fleet.police, Fleet.finder, Fleet.Look(model: "towboat"), Fleet.look("TUG LAKE RUNNER", "tug"), Fleet.Look(model: "cutter"), Fleet.Look(model: "ferry")]
        XCTAssertEqual(Set(looks.map(\.model)).count, looks.count); XCTAssertEqual(Fleet.ours.model, "response29")
        // Every lighthouse on every coast has a model.
        for c in [Coast.ID.ludington, .marquette, .littlecreek, .sanjuan, .falmouth, .auckland] { for m in ChartMark.all(c) where m.kind == .light { XCTAssertNotNil(b.models[m.tower ?? m.id], m.id) } }
        XCTAssertEqual(Fleet.look("SOME BOAT", "charter"), Fleet.look("SOME BOAT", "charter"))
        for l in looks { XCTAssertNotNil(Fleet.card(l), l.model) }
        // Every boat on a station's page has a model of its own, and a color set that exists.
        for a in Posting.all.flatMap(\.boats) { let n = a.model!; XCTAssertNotNil(Fleet.portrait(.init(model: n, paint: a.paint)), a.name); XCTAssertNotNil(b.models[n], a.name); XCTAssertLessThan(a.paint, max(b.paint[n]?.count ?? 1, 1), a.name) }
    }
    /// A boat that turns needs a new picture at once, so making one has to be quick.
    func testABoatIsDrawnQuickly() {
        let start = Date(); for h in 0..<24 { _ = Fleet.book.render(Fleet.Look(model: "cruiser"), 105, heading: h * 15, roll: 0, night: false) }
        let each = Date().timeIntervalSince(start) / 24; print("FLEET one small boat: \(each * 1000) ms"); XCTAssertLessThan(each, 0.03)
        let big = Date(); _ = Fleet.book.render(Fleet.Look(model: "ferry"), 620, heading: 60, roll: 0, night: true); print("FLEET the ferry, close: \(Date().timeIntervalSince(big) * 1000) ms")
    }
    /// The corners of each closed line in a path.
    private func rings(_ p: Path) -> [[CGPoint]] {
        var all: [[CGPoint]] = []
        p.forEach { e in
            switch e { case .move(let q): all.append([q]); case .line(let q): all[all.count - 1].append(q); case .closeSubpath: break; default: XCTFail("a curve in the land") }
        }
        return all
    }
    func testTheFerryStaysOffTheLand() {
        // Heather: "Goes on shore." Its whole way in, its outline against the shore the chart draws close in.
        Coast.goHome(); let c = SeaChart.ludington, land = CloseShapes.all.squares.values.map(\.land).filter { !$0.isEmpty }.map { ($0.boundingRect, rings($0)) }; var tried = 0
        /// Counted edge by edge. On GitHub's simulator `Path.contains` once called open water land, 112 m from the nearest shore.
        func isLand(_ q: CGPoint) -> Bool {
            land.contains { box, rings in
                guard box.contains(q) else { return false }
                var isIn = false
                for r in rings { for (a, b) in zip(r, r.dropFirst() + r.prefix(1)) where (a.y > q.y) != (b.y > q.y) && q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x { isIn.toggle() } }
                return isIn
            }
        }
        let town = c.position(latitude: 43.955, longitude: -86.44); XCTAssertTrue(isLand(CGPoint(x: (town.x - c.corner.x) * Viewport.base, y: (c.corner.y - town.y) * Viewport.base)), "the town is land")
        for seed in 0..<40 as Range<UInt64> where tried == 0 {
            let g = Game(seed: seed, edition: .phone, kind: .disabled); guard (6...8).contains(g.state.weather.month) else { continue }
            for _ in 0..<9000 where !g.isClosed {
                g.advance(5); guard let f = g.ferry, f.isInbound, f.position.distance(to: Place.ferryDocks[0]) < 1400 else { if tried > 0 { break }; continue }
                tried += 1; let h = f.heading * .pi / 180
                for (x, y) in [(0.0, 62.0), (7, 40), (-7, 40), (9, 0), (-9, 0), (8, -58), (-8, -58)] {
                    let p = f.position + Vec(x * cos(h) + y * sin(h), y * cos(h) - x * sin(h)), q = CGPoint(x: (p.x - c.corner.x) * Viewport.base, y: (c.corner.y - p.y) * Viewport.base)
                    XCTAssertFalse(isLand(q), "on land \(f.note) at \(f.position)")
                }
            }
        }
        XCTAssertGreaterThan(tried, 100)
    }
    func testChartArtLinesUpWithTheRules() {
        // The art covers the rules' grid and everywhere a boat or an aircraft comes from.
        let c = SeaChart.ludington, k = Viewport.base; Coast.goHome()
        XCTAssertTrue(Art.sheet.contains(CGRect(x: 0, y: 0, width: c.width * k, height: c.height * k)))
        for p in [c.position(latitude: 43.2273, longitude: -86.3465), Place.airStation] + Place.ferryDocks + Place.lights { XCTAssertTrue(Art.sheet.insetBy(dx: 60, dy: 60).contains(CGPoint(x: (p.x - c.corner.x) * k, y: (c.corner.y - p.y) * k)), "\(p)") }
        // Printed depths beyond the grid of the rules come in the same order as the rest, and none of them is on that grid twice.
        let all = Sounding.all; XCTAssertTrue(zip(all, all.dropFirst()).allSatisfy { $0.zoom <= $1.zoom }); XCTAssertGreaterThan(all.filter { $0.y > c.height * k }.count, 1000)
        var v = Viewport(); let s = CGSize(width: 500, height: 393); v.settle(s)
        let p = v.position(CGPoint(x: 120, y: 60), s), q = v.point(p, s)
        XCTAssertEqual(q.x, 120, accuracy: 1e-6); XCTAssertEqual(q.y, 60, accuracy: 1e-6)
    }
    func testEveryChartTileIsInTheApp() {
        Coast.goHome(); var soft = 0
        for level in [0, 1, 2] {
            let a = Tile.across[level]!, tiles = Tile.needed({ var v = Viewport(); v.zoom = [0.16, 0.3, 0.7][level]; return v }(), CGSize(width: 500, height: 393), CGSize(width: 852, height: 393))
            XCTAssertFalse(tiles.isEmpty); XCTAssertLessThan(tiles.count, 20); XCTAssertTrue(tiles.allSatisfy { $0.level == level })
            for x in 0..<Int((Art.sheet.width / a).rounded(.up)) { for y in 0..<Int((Art.sheet.height / a).rounded(.up)) {
                let t = Tile(level: level, column: x, row: y); if level == 2, !t.isThere { soft += 1 } else { XCTAssertTrue(t.isDrawn != (Bundle.main.path(forResource: t.name, ofType: "heic") != nil), "\(t.name) is a picture or drawn, never both") }
            } }
        }
        // The sharpest ones are left out only deep inland. There the next softer one takes their place, once.
        XCTAssertLessThan(soft, 80); var v = Viewport(); v.zoom = 0.7; v.center = SeaChart.ludington.position(latitude: 44.2, longitude: -85.4)
        let inland = Tile.needed(v, CGSize(width: 500, height: 393), CGSize(width: 852, height: 393)); XCTAssertFalse(inland.isEmpty); XCTAssertTrue(inland.allSatisfy(\.isThere)); XCTAssertEqual(Set(inland).count, inland.count); XCTAssertTrue(inland.contains { $0.level == 1 })
    }
    /// The close-up shapes reach as far as the printed chart, and a file cut short is refused, not half read.
    func testCloseShapesReachTheTowBoatsHarbor() throws {
        let u = try XCTUnwrap(Bundle.main.url(forResource: "close", withExtension: "bin")), d = try Data(contentsOf: u), c = try XCTUnwrap(CloseShapes.read(d)); Coast.goHome()
        XCTAssertNil(CloseShapes.read(d.prefix(d.count / 2))); XCTAssertNil(CloseShapes.read(Data([1, 2, 3])))
        for (la, lo) in [(43.2273, -86.3465), (43.9535, -86.4695), (44.63, -86.25)] {
            var v = Viewport(); v.zoom = 6; v.center = SeaChart.ludington.position(latitude: la, longitude: lo); let s = CGSize(width: 852, height: 393), q = c.visible(v, s, s)
            XCTAssertTrue(q.contains { !$0.shore.isEmpty }, "\(la)"); XCTAssertTrue(q.contains { !$0.land.isEmpty }, "\(la)")
        }
    }
    /// Scrolled anywhere at any zoom, the sheet's edge either lies outside the window or is hidden under the wide chart.
    func testNoEdgeShows() {
        Coast.goHome(); let s = CGSize(width: 852, height: 393)
        for z in [0.02, 0.12, 0.2, 1, 6] { for (la, lo) in [(43.2, -86.4), (42.7, -86.5), (45.08, -86.0), (44.0, -85.25), (43.8, -88.16), (41.9, -87.6)] {
            var v = Viewport(); v.zoom = z; v.center = SeaChart.ludington.position(latitude: la, longitude: lo); v.settle(s)
            let r = WideChart.sheet(v, s), w = CGRect(origin: .zero, size: s); XCTAssertEqual(WideChart.isCovered(v, s, s), r.insetBy(dx: 60, dy: 60).contains(w))
        } }
    }
    /// The boat in tow keeps its place on the line: it cuts inside the turn, never swings past the tower's course, and doesn't jump in fast mode.
    func testATowFollowsRoundTheTurn() {
        for step in [0.2, 11.0, 60] {
            var line = 270.0, most = 0.0, gone = 0.0
            while gone < 1500 { let new = Towline.pulled(line, toward: 0, by: step, length: 60); XCTAssertGreaterThanOrEqual(angleDifference(new, line), -0.001); XCTAssertLessThanOrEqual(angleDifference(0, new), 90.01); most = max(most, angleDifference(new, line) / step); line = new; gone += step }
            XCTAssertEqual(angleDifference(line, 0), 0, accuracy: 0.1); XCTAssertLessThan(most, 1)
        }
    }
    func testATappedBoatShowsInTheSidebar() {
        let m = GameModel(store: store(), arguments: ["-scene", "ship"]), p = m.game!.shownBoat.position
        XCTAssertEqual(m.screen, .ship); XCTAssertEqual(m.card?.ship, .ours); XCTAssertTrue(m.isFollowing)
        XCTAssertEqual(m.ship(near: p, reach: 50, beside: .zero), .ours); XCTAssertNil(m.ship(near: p + Vec(0, 90000), reach: 50, beside: .zero))
        // The orders and an answer come back to the boat, not to the log.
        m.pressOrders(); XCTAssertEqual(m.screen, .orders); m.pressOrders(); XCTAssertEqual(m.screen, .ship)
        m.isFollowing = false; XCTAssertNil(m.followedPosition); XCTAssertNotNil(m.card)
        // It slides the radio in when it was away.
        m.toggleRadio(); XCTAssertTrue(m.radioIsAway); m.show(.kayak); XCTAssertFalse(m.radioIsAway); XCTAssertEqual(m.card?.ship, .kayak)
        m.closeShip(); XCTAssertEqual(m.screen, .log); XCTAssertNil(m.card)
    }
    func testTheScreenOffersTheNextSearch() {
        let m = GameModel(store: store(), arguments: ["-scene", "next"])
        XCTAssertEqual(m.game?.state.prompt?.replies.prefix(2).map(\.label), ["Sierra Sierra, expanding square", "Parallel tracks"])
        XCTAssertEqual(m.game?.state.plan?.passes, 2)
    }
    func testTheScreenOffersBothBoatsToAsk() {
        let m = GameModel(store: store(), arguments: []); m.newCase()
        XCTAssertTrue(m.game!.orders.contains(.patrol)); XCTAssertTrue(m.game!.orders.contains(.harborOne))
        m.perform(.patrol); m.perform(.harborOne)
        // The fishing boat has the radio, so both calls wait. SEND NOW makes them at once.
        XCTAssertEqual(m.screen, .log); XCTAssertEqual(m.heldOrders.map(\.to), [.patrol, .harborOne])
        m.sendHeldNow(0); m.sendHeldNow(0); XCTAssertTrue(m.heldOrders.isEmpty); XCTAssertFalse(m.game!.available(.patrol).allowed)
        m.game!.advance(10); XCTAssertTrue(m.game!.state.messages.contains { $0.speaker == .harborOne || $0.speaker == .patrol })
    }
    func testAPlanIsShownBetweenTheBars() {
        let s = CGSize(width: 874, height: 402); var v = Viewport(); let c = v.center
        let p = [c + Vec(-2500, -1200), c + Vec(2500, 1200)]
        v.show(p, least: 3000, in: s, top: Planner.topBar, bottom: Planner.bottomBar)
        for y in p.map({ v.point($0, s).y }) { XCTAssertGreaterThan(y, Planner.topBar); XCTAssertLessThan(y, s.height - Planner.bottomBar) }
    }
    func testTheRadioSlidesAwayAndSaysWhoIsCalling() {
        let m = GameModel(store: store(), arguments: []); m.toggleRadio(); XCTAssertFalse(m.radioIsAway, "the menus need it")
        m.newCase(); XCTAssertNotNil(m.game?.state.prompt); m.toggleRadio()
        XCTAssertTrue(m.radioIsAway); XCTAssertEqual(m.missedCall, "SECOND WIND")
        m.toggleRadio(); XCTAssertFalse(m.radioIsAway); XCTAssertNil(m.missedCall)
        m.toggleRadio(); m.suspend(); XCTAssertNotNil(m.review); XCTAssertFalse(m.radioIsAway, "the review needs it")
    }
    func testTheWeatherLiesOverTheChart() async throws {
        let m = GameModel(store: store(), arguments: ["-scene", "case-disabled"]); XCTAssertFalse(m.showsWeather); XCTAssertTrue(m.skyWish(around: .zero, across: 50_000).now.isEmpty)
        m.showsRadar = true; m.showsClouds = true
        func wish() -> SkyPictures.Wish { m.skyWish(around: m.game!.kayak.position, across: 50_000) }; let ask = wish().now; XCTAssertTrue(wish().soon.isEmpty, "nothing old is made before it is asked for"); XCTAssertEqual(Set(ask.keys), Set(SkyPicture.Layer.allCases))
        // A picture is always a little old, never from the future.
        for a in ask.values { XCTAssertLessThan(a.time, m.game!.clock); XCTAssertGreaterThan(a.time, m.game!.clock - 900) }
        m.sky.want(wish(), from: m.game!.skyView)
        for _ in 0..<600 where m.sky.ready.count < 2 { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(m.sky.ready[.radar]?.ask, ask[.radar]); XCTAssertEqual(m.sky.ready[.clouds]?.ask, ask[.clouds])
        // The slider goes back two hours and stops at now.
        XCTAssertGreaterThan(m.skyTimes.count, 16); m.slideSky(to: 5); XCTAssertEqual(wish().now[.radar]?.time, m.skyTimes[5]); XCTAssertGreaterThan(wish().soon.count, 30)
        XCTAssertLessThan(m.chartMetars[0].time, m.metars[0].time + 1); m.slideSky(to: -3); XCTAssertEqual(m.skyBack, 0)
        // The wind map is the one of that time, and there are marks on the water and none on the land.
        let now = m.chartWind!; XCTAssertEqual(now.time, m.game!.skyView.windTime(at: m.game!.clock)); m.slideSky(to: 12); XCTAssertLessThan(m.chartWind!.time, now.time); m.slideSky(to: 0)
        XCTAssertTrue(Winds.isWater(Coast.now.entrance + Vec(-9000, 0))); XCTAssertFalse(Winds.isWater(Coast.now.entrance + Vec(15_000, 0)))
        XCTAssertTrue(Winds.isWater(SeaChart.ludington.position(latitude: 42.5, longitude: -87)), "off the printed chart"); XCTAssertFalse(Winds.isWater(SeaChart.ludington.position(latitude: 42.5, longitude: -85)))
        m.showsSeas = true; XCTAssertEqual(m.chartWind!.time, m.game!.skyView.seasTime(at: m.game!.clock)); XCTAssertTrue(m.chartWind!.isSeas); m.showsSeas = false
        m.playSky(); XCTAssertTrue(m.playsSky); XCTAssertEqual(m.skyBack, m.skyTimes.count - 1); m.sky.want(wish(), from: m.game!.skyView)
        for _ in 0..<600 where m.skyBack > m.skyTimes.count - 4 { m.sky.want(wish(), from: m.game!.skyView); try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertLessThanOrEqual(m.skyBack, m.skyTimes.count - 4)
        m.showsRadar = false; XCTAssertTrue(m.playsSky); m.showsClouds = false; XCTAssertFalse(m.playsSky); XCTAssertEqual(m.skyBack, 0); XCTAssertNil(m.chartWind, "the depths are back")
        m.sky.want(wish(), from: nil); XCTAssertTrue(m.sky.ready.isEmpty, "a layer that is off is gone")
    }
    func testATappedAirportOpensItsReport() {
        let m = GameModel(store: store(), arguments: ["-scene", "case-disabled"]); m.toggleRadio(); XCTAssertTrue(m.radioIsAway)
        XCTAssertEqual(m.metars.map(\.station.code), ["KLDM", "KMBL"]); XCTAssertEqual(m.metars, m.game!.metars)
        m.showAirports(); XCTAssertEqual(m.screen, .weather); XCTAssertFalse(m.radioIsAway); XCTAssertTrue(m.startsAtAirports)
    }
    func testTheChartGoesToTheLastEvent() {
        let m = GameModel(store: store(), arguments: []); m.newCase(); XCTAssertEqual(m.focus, .kayak)
        XCTAssertEqual(GameModel(store: store(), arguments: ["-scene", "phone"]).focus, .phone); XCTAssertEqual(GameModel(store: store(), arguments: ["-scene", "bearings"]).focus, .bearings)
        // A phone is shown as its whole area, never as a point.
        let p = GameModel(store: store(), arguments: ["-scene", "phone"]), a = p.game!.phoneAreas.last!, pts = p.places(.phone)!.points
        XCTAssertGreaterThanOrEqual(pts.map { $0.distance(to: a.center) }.max()!, a.radius - 1)
        var v = Viewport(); let s = CGSize(width: 500, height: 393); v.show(pts, least: 6000, in: s)
        for q in pts { XCTAssertTrue(CGRect(origin: .zero, size: s).contains(v.point(q, s))) }
    }
    func testBoatsTurnIntoSymbolsWhenZoomedOut() {
        for z in [0.3, 0.7, 1, 2.4, 2.6, 2.8, 3, 9] { XCTAssertEqual(SeaLook.symbols(z), SeaLook.landmarks(z), "everything turns together") }
        XCTAssertEqual(SeaLook.symbols(3), 0); XCTAssertEqual(SeaLook.symbols(2.7), 0.5, accuracy: 0.01); XCTAssertEqual(SeaLook.symbols(2.3), 1)
        XCTAssertEqual(SeaLook.flat(1), 0); XCTAssertEqual(SeaLook.flat(0.5), 1); XCTAssertEqual(SeaLook.vector(16, 0.5), 38.8, accuracy: 0.01); XCTAssertLessThan(SeaLook.vector(20, 9), 80)
        XCTAssertEqual(SeaLook.fine(1.3), 0); XCTAssertEqual(SeaLook.fine(2.5), 1); XCTAssertEqual(SeaLook.fine(40), 4); for z in stride(from: 1.0, to: 40, by: 0.1) { XCTAssertGreaterThanOrEqual(SeaLook.fine(z + 0.1), SeaLook.fine(z)); if z > 3 { let w = 8 * z * pow(0.5, SeaLook.fine(z)); XCTAssertTrue((7...22).contains(w), "waves \(w) points long at \(z)") } }
    }
    func testTheChartHasFinePicturesCloseIn() {
        // Everywhere the chart goes, not only near Ludington.
        Coast.goHome()
        for x in 0..<20 { for y in 0..<17 {
            if Tile(level: 3, column: x, row: y).isDrawn { continue }
            guard let p = Bundle.main.path(forResource: "chart-3-\(x)-\(y)", ofType: "heic"), let i = UIImage(contentsOfFile: p) else { XCTFail("chart-3-\(x)-\(y)"); continue }
            XCTAssertEqual(i.size.width, 1156)
        } }
        var v = Viewport(); v.zoom = 90; let s = CGSize(width: 874, height: 402); v.settle(s); XCTAssertEqual(v.zoom, Viewport.closest)
        XCTAssertEqual(Tile.needed(v, s, s).first?.level, 3); v.zoom = 1; XCTAssertEqual(Set(Tile.needed(v, s, s).map(\.level)), [2])
    }
    /// Heather, January 1: "Why doesn't aircraft time float over aircraft when base is in site?"
    func testTheAircraftsCountdownStandsOverItsBase() {
        let s = CGSize(width: 600, height: 402)
        let r = Countdowns.over(base: CGPoint(x: 300, y: 200), width: 160, in: s, top: 8, bottom: 12, not: [])
        XCTAssertEqual(r?.midX, 300); XCTAssertEqual(r?.maxY, 174)
        XCTAssertEqual(Countdowns.over(base: CGPoint(x: 300, y: 40), width: 160, in: s, top: 8, bottom: 12, not: [])?.minY, 66, "below a base at the top")
        for q in [CGPoint(x: 700, y: 200), CGPoint(x: 300, y: -5), CGPoint(x: -10, y: 200), CGPoint(x: 300, y: 401)] { XCTAssertNil(Countdowns.over(base: q, width: 160, in: s, top: 8, bottom: 12, not: [])) }
        XCTAssertNil(Countdowns.over(base: CGPoint(x: 300, y: 200), width: 160, in: s, top: 8, bottom: 12, not: [CGRect(x: 250, y: 140, width: 150, height: 40)]), "another box is there")
        XCTAssertNil(Plot.inside(CGPoint(x: -50, y: -10), CGPoint(x: 900, y: -10), CGRect(origin: .zero, size: s)))
        XCTAssertEqual(Plot.inside(CGPoint(x: -50, y: 10), CGPoint(x: 900, y: 10), CGRect(origin: .zero, size: s))?.1.x ?? 0, 600, accuracy: 0.01)
    }
    func testCountdownsFollowTheStationWithoutJumping() {
        let s = CGSize(width: 600, height: 402); var last: CGRect?
        for i in 0..<1400 {
            // The station slides from far left to far right, and up and down past both edges.
            let q = CGPoint(x: -400 + Double(i), y: 200 + 400 * sin(Double(i) / 400))
            let at = Countdowns.place(station: q, lift: 41, in: s, top: 8, bottom: 12, harbor: [150, 170], away: [160])
            XCTAssertEqual(at.away[0], CGRect(x: 364, y: 8, width: 160, height: 40), "the aircraft's box stays in the corner")
            for r in at.harbor { XCTAssertTrue(CGRect(origin: .zero, size: s).contains(r)); XCTAssertFalse(r.intersects(at.away[0])) }
            XCTAssertFalse(at.harbor[0].intersects(at.harbor[1]))
            if let l = last { XCTAssertLessThan(hypot(at.harbor[0].midX - l.midX, at.harbor[0].midY - l.midY), 1.6, "no jump at \(i)") }
            last = at.harbor[0]
        }
    }
    /// Heather, playing build 21: "After assigning search zooms way to far out", and "Show full search and boat current position or timer if at station".
    /// Heather: "Zoom keep zooming me out too far on this case with events."
    func testEventsStayCloseWhenTheyAreCloseToTheHarbor() {
        let s = CGSize(width: 500, height: 393)
        for k in [CaseKind.pier, .breakwater] {
            let m = GameModel(store: store(), arguments: []); m.newCase(k); let g = m.game!; m.reply(0, early: true); g.perform(.launch)
            for _ in 0..<150 where !g.isClosed && g.state.handover == nil {
                g.advance(10)
                for f in [Focus.kayak, .boat, .search, .seen, .contact] { var v = Viewport(); let (p, least) = m.places(f)!; v.show(p, least: least, in: s); XCTAssertGreaterThan(v.zoom, 2.5, "\(k) \(f) \(g.state.boat.phase)") }
            }
        }
        // A closer view that already shows it is left alone. One that doesn't show it moves.
        var v = Viewport(); v.center = Place.harborEntrance; v.zoom = 20; let was = v; let p = Place.harborEntrance
        v.turn(to: [p], least: 3000, in: s); XCTAssertEqual(v.zoom, was.zoom); XCTAssertEqual(v.center, was.center)
        v.turn(to: [p + Vec(-9000, 0)], least: 3000, in: s); XCTAssertLessThan(v.zoom, 20); XCTAssertTrue(v.holds([p + Vec(-9000, 0)], in: s))
    }
    /// Heather: "Why is lake voyager calling but not on map?" and "Maybe when they call auto zoom to show them and rest of events."
    func testWhoeverCallsFromOutOfViewCanBeFound() {
        let s = CGSize(width: 500, height: 393), window = CGRect(origin: .zero, size: s)
        // The signs keep to the window, off the keys, the countdowns and each other, whichever way they point.
        let box = CGRect(x: 200, y: 340, width: 120, height: 40), far: [(to: CGPoint, width: CGFloat)] = [(CGPoint(x: 260, y: 4000), 120), (CGPoint(x: 300, y: 3800), 110), (CGPoint(x: -900, y: 200), 130), (CGPoint(x: -2000, y: 230), 100), (CGPoint(x: 4000, y: -3000), 90)]
        let all = EdgeMarks.place(far, in: s, clear: [box]).compactMap { $0 } + [box]; XCTAssertEqual(all.count, far.count + 1)
        for (i, a) in all.enumerated() { XCTAssertTrue(window.contains(a)); XCTAssertLessThanOrEqual(a.maxX, s.width - 76); for b in all.dropFirst(i + 1) { XCTAssertFalse(a.intersects(b), "\(a) \(b)") } }
        // A ship that answers is brought into view together with the scene.
        for seed in 1...30 as ClosedRange<UInt64> {
            let g = Game(seed: seed, edition: .phone, kind: .floatie); g.perform(.broadcast); for _ in 0..<30 where !g.isClosed { g.advance(10) }
            guard g.state.messages.contains(where: { $0.speaker == .freighter }), let ship = g.ship(of: .freighter) else { continue }
            let m = GameModel(store: store(), arguments: []); m.begin(g, as: .career); let p = m.sceneWith(ship)!; var v = Viewport(); v.show(p, least: 700, in: s)
            XCTAssertTrue(v.holds(p, in: s)); XCTAssertEqual(p[0].distance(to: g.card(ship)!.position), 0, accuracy: 300)
            if g.helping.contains(ship) { XCTAssertTrue(m.edgeSigns(from: g.focus).contains { $0.ship == ship && $0.name == "LAKE VOYAGER" }) }
            return
        }
        XCTFail("no ship answered")
    }
    /// Heather: "Those direction markers and floating under buttons. Seems wrong."
    func testTheSignsAtTheEdgeNeverLieUnderAKey() {
        let m = GameModel(store: store(), arguments: []); m.newCase(.overboard)
        // The open chart beside the radio and the whole screen, on the smallest phone, a middle one and the largest.
        for s in [CGSize(width: 384, height: 375), CGSize(width: 667, height: 375), CGSize(width: 570, height: 402), CGSize(width: 874, height: 402), CGSize(width: 624, height: 440), CGSize(width: 956, height: 440)] {
            for (keys, radar, clouds) in [(false, false, false), (true, false, false), (true, true, true), (false, true, true)] {
                m.weatherKeysOpen = keys; m.showsRadar = radar; m.showsClouds = clouds
                let glass = m.glass(s), boat = CGRect(x: s.width * 0.55, y: 8, width: 62, height: 62)
                for turn in stride(from: 0.0, to: 360, by: 10) {
                    let all = [0.0, 8, 16, 170].map { a in let r = (turn + a) * .pi / 180; return (to: CGPoint(x: s.width / 2 + 3000 * cos(r), y: s.height / 2 + 3000 * sin(r)), width: CGFloat(138)) }
                    let boxes = EdgeMarks.place(all, in: s, clear: glass, pieces: [boat]), there = boxes.compactMap { $0 }
                    if !keys, !radar { XCTAssertEqual(there.count, all.count, "\(s) \(turn)") }
                    for (i, a) in there.enumerated() {
                        XCTAssertTrue(CGRect(origin: .zero, size: s).contains(a)); XCTAssertFalse(glass.contains { $0.intersects(a) }, "\(a) in \(s), \(turn)")
                        if !keys, !radar { XCTAssertFalse(a.intersects(boat), "\(a) in \(s), \(turn)") }
                        for b in there.dropFirst(i + 1) { XCTAssertFalse(a.intersects(b), "\(a) \(b)") }
                    }
                }
            }
        }
        // The aircraft's countdown in the corner makes room for the CALL sign.
        let s = CGSize(width: 874, height: 402), at = Countdowns.place(station: CGPoint(x: 300, y: 300), lift: 41, in: s, top: 8, bottom: 12, harbor: [150], away: [190], beside: 214)
        XCTAssertLessThan(at.away[0].maxX, s.width - 210)
    }
    func testASearchThatWasSentFillsTheChartWithItsBoat() {
        for k in [CaseKind.pier, .breakwater, .kayak, .floatie] {
            let m = GameModel(store: store(), arguments: []); m.newCase(k); let g = m.game!; m.reply(0, early: true); g.perform(.launch); for _ in 0..<4 { g.advance(10) }
            for _ in 0..<6 where g.state.prompt != nil { m.reply(0, early: true) }
            m.perform(.search); guard m.draft != nil else { XCTFail("\(k): no plan to send"); continue }; let before = m.events; m.sendPlan()
            XCTAssertEqual(m.focus, .assigned); XCTAssertGreaterThan(m.events, before); let (p, least) = m.places(.assigned)!; XCTAssertGreaterThan(g.planPath.count, 3)
            for s in [CGSize(width: 500, height: 393), CGSize(width: 852, height: 393), CGSize(width: 400, height: 320)] {
                var v = Viewport(); v.show(p, least: least, in: s, top: 46); let q = v.point(Plot.stationHouse, s), plan = g.planPath.map { v.point($0, s) }
                for a in plan + [q] { XCTAssertTrue(CGRect(origin: .zero, size: s).insetBy(dx: 12, dy: 8).contains(a), "\(k) \(a) in \(s)") }
                // Nothing closer would hold it: it fills more than half the window one way or the other.
                let x = (plan + [q]).map(\.x), y = (plan + [q]).map(\.y); XCTAssertTrue(x.max()! - x.min()! > s.width * 0.5 || y.max()! - y.min()! > (s.height - 46) * 0.5, "\(k) is too small in \(s)")
            }
        }
    }
    func testACountdownStepsOffTheSearch() {
        let s = CGSize(width: 600, height: 393), q = CGPoint(x: 330, y: 230), plan = CGRect(x: 250, y: 120, width: 60, height: 80)
        let r = Countdowns.place(station: q, lift: 30, in: s, top: 8, bottom: 12, harbor: [134, 150], away: [160], clear: plan)
        for b in r.harbor { XCTAssertFalse(b.intersects(plan)); XCTAssertTrue(CGRect(origin: .zero, size: s).contains(b)); XCTAssertFalse(b.intersects(r.away[0])) }; XCTAssertFalse(r.harbor[0].intersects(r.harbor[1]))
        let far = CGRect(x: 20, y: 300, width: 50, height: 50); XCTAssertEqual(Countdowns.place(station: q, lift: 30, in: s, top: 8, bottom: 12, harbor: [134], away: [], clear: far).harbor[0].maxY, 200)
    }
    func testDepthsNeverCrowdAndMatchTheRules() {
        XCTAssertGreaterThan(Sounding.all.count, 20000); XCTAssertEqual(Sounding.all.map(\.zoom), Sounding.all.map(\.zoom).sorted())
        struct Square: Hashable { let x: Int, y: Int }
        for z in [0.16, 0.5, 1, 2, 3.2, Viewport.closest] {
            let gap = 34 / z; var near: [Square: [Sounding]] = [:], count = 0
            for a in Sounding.all where a.zoom <= z {
                let q = Square(x: Int(a.x / gap), y: Int(a.y / gap)); count += 1
                for x in q.x - 1...q.x + 1 { for y in q.y - 1...q.y + 1 { for b in near[Square(x: x, y: y)] ?? [] where hypot(a.x - b.x, a.y - b.y) < gap { XCTFail("crowded at \(z)") } } }
                near[q, default: []].append(a)
            }
            XCTAssertGreaterThan(count, 100)
        }
        // The printed chart runs farther than the depths the game knows, so only the numbers inside those can be compared.
        let c = SeaChart.ludington.corner, known = Sounding.all.map { ($0, Vec(c.x + $0.x / Viewport.base, c.y - $0.y / Viewport.base)) }.filter { SeaChart.ludington.contains($0.1) }
        XCTAssertGreaterThan(known.count, 5000)
        for (s, p) in known.prefix(300) {
            let feet = SeaChart.ludington.depth(p) * 3.28084
            XCTAssertEqual(Double(s.fathoms * 6 + s.feet), feet, accuracy: max(8, feet * 0.12))
        }
    }
    func testTheBoatRocksGently() {
        for feet in [1.0, 3, 6, 12] { for beam in [0.0, 45, 90] { for t in stride(from: 0.0, to: 30, by: 0.1) { XCTAssertLessThanOrEqual(abs(SeaLook.roll(t, feet: feet, beam: beam)), 4) } } }
        XCTAssertEqual(SeaLook.wake(0).opacity, 0); XCTAssertGreaterThan(SeaLook.wake(20).length, SeaLook.wake(5).length)
    }
    func testTheWaterStopsWhenTheCaseIsPaused() {
        let m = GameModel(store: store(), arguments: []); m.newCase()
        RunLoop.main.run(until: Date() + 0.4); let t = m.waterTime; XCTAssertGreaterThan(t, 0.1)
        m.setRate(.paused); RunLoop.main.run(until: Date() + 0.3); XCTAssertEqual(m.waterTime, t, accuracy: 0.06)
    }
    func testACaseIsSavedAndComesBack() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); m.reply(0, early: true); m.perform(.launch); m.leave()
        let again = GameModel(store: s, arguments: [])
        XCTAssertTrue(again.hasCase); XCTAssertEqual(again.game?.state.messages, m.game?.state.messages); XCTAssertEqual(again.screen, .home)
    }
    func testAnOutcomeGoesOnTheRecordAndStays() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); XCTAssertTrue(m.game!.state.isFirst); m.perform(.suspend); XCTAssertEqual(m.screen, .confirmSuspend); m.suspend()
        XCTAssertNotNil(m.review); XCTAssertNil(s.loadCase()); XCTAssertEqual(s.loadCareer().records.count, 1)
        m.putAwayReview(); m.newCase(); XCTAssertFalse(m.game!.state.isFirst)
        m.clearEverything(); XCTAssertTrue(s.loadCareer().records.isEmpty); XCTAssertNil(s.loadCase())
    }
    func testNightFollowsTheCase() {
        let m = GameModel(store: store(), arguments: []); m.settings.chart = .followCase; m.newCase()
        XCTAssertFalse(m.isNight(system: true)); m.settings.chart = .night; XCTAssertTrue(m.isNight(system: false))
        m.settings.chart = .phone; XCTAssertTrue(m.isNight(system: true)); XCTAssertFalse(m.isNight(system: false)); m.settings.chart = .followCase
    }
    func testACallIsJoinedFromItsRecordings() throws {
        let g = Game(seed: 4, edition: .radio), m = g.state.messages[0]
        var asked: [String] = []
        let tone = (0..<4_800).map { Float(sin(Double($0) * 0.25) * 0.3) }
        let s = try XCTUnwrap(RadioVoice.sound(for: m, squelch: 0.2, load: { asked.append($0); return tone }))
        XCTAssertEqual(asked, m.pieces.flatMap { Script.clips(m.speaker, $0) }); XCTAssertGreaterThan(s.count, asked.count * tone.count)
        XCTAssertNil(RadioVoice.sound(for: m, squelch: 0.2, load: { _ in nil }), "a missing recording falls back to text")
        XCTAssertNotNil(RadioVoice.buffer(s, AVAudioFormat(standardFormatWithSampleRate: RadioSound.sampleRate, channels: 1)!))
    }
    /// Runs in full only in a build that has the recordings.
    /// The public copy has no recordings, so this gives the lessons a tone to say. Build 3 stopped here on a phone.
    func testEveryLessonCanBeHeard() throws {
        let tone = (0..<4_800).map { Float(sin(Double($0) * 0.25) * 0.05) }
        for l in Lesson.all { for i in l.steps.indices { XCTAssertGreaterThan(try XCTUnwrap(RadioVoice.sound(for: l.message(i), squelch: 0.2, load: { _ in tone }), l.id).count, 1_000) } }
    }
    func testEveryRecordingIsPresentAndReadable() throws {
        try XCTSkipUnless(RadioVoice.hasRecordings, "This copy has no recordings")
        for r in Script.recordings where !Script.awaitingVoice.contains(r.name) { XCTAssertGreaterThan(try XCTUnwrap(RadioVoice.recording(r.name), r.words).count, 2_000, r.words) }
    }
    /// Every sheet starts with a tone from sample 2,400 to 3,600. If the phone counted samples differently, calls would be clipped.
    func testTheSheetsAreReadFromTheRightPlace() throws {
        try XCTSkipUnless(!RadioVoice.sheets.isEmpty, "This copy has no sheets")
        for s in Set(RadioVoice.sheets.values.map(\.sheet)) {
            let url = try XCTUnwrap(Bundle.main.url(forResource: s, withExtension: "m4a")), a = try XCTUnwrap(RadioVoice.samples(url, from: 0, count: 6_000))
            let on = try XCTUnwrap(a.firstIndex { abs($0) > 0.1 }), off = try XCTUnwrap(a.lastIndex { abs($0) > 0.1 })
            XCTAssertEqual(on, 2_400, accuracy: 60, s); XCTAssertEqual(off, 3_600, accuracy: 60, s)
            // Reading from the middle gives the same sound as reading from the start.
            let b = try XCTUnwrap(RadioVoice.samples(url, from: 2_000, count: 4_000)); XCTAssertEqual(try XCTUnwrap(b.firstIndex { abs($0) > 0.1 }), on - 2_000, accuracy: 30, s)
        }
    }
    func testAKnobShowsItsSettingAndPutsItAway() async throws {
        let m = GameModel(store: store(), arguments: []), old = m.settings; defer { m.settings = old }
        XCTAssertNil(m.knob); m.touch(.squelch); XCTAssertEqual(m.knob, .squelch)
        m.set(.volume, 0.5); XCTAssertEqual(m.knob, .volume); XCTAssertEqual(m.settings.volume, 0.5)
        try await Task.sleep(for: .seconds(4.5)); XCTAssertNil(m.knob)
        XCTAssertEqual(GameModel(store: store(), arguments: ["-scene", "garbled", "-knob", "squelch"]).knob, .squelch)
    }
    func testNewCasesHavePhones() { let m = GameModel(store: store(), arguments: []); m.newCase(); XCTAssertEqual(m.game?.state.edition, .phone) }
    func testALessonStopsTheClockAndComesBackToThePlan() {
        let s = store(), m = GameModel(store: s, arguments: ["-scene", "plan"]); m.setRate(.live); let plan = m.draft
        XCTAssertNotNil(plan); m.openBestLesson(); XCTAssertEqual(m.screen, .lesson); XCTAssertEqual(m.rate, .paused); XCTAssertTrue(m.isPlanning)
        let l = m.lesson!; for _ in l.steps { m.nextStep() }
        XCTAssertEqual(m.screen, .lessons); XCTAssertTrue(m.heard.contains(l.id)); XCTAssertTrue(s.loadCareer().heard!.contains(l.id))
        m.closeLessons(); XCTAssertEqual(m.screen, .plan); XCTAssertEqual(m.rate, .live); XCTAssertEqual(m.draft, plan)
    }
    func testARecordFromAnEarlierBuildStillOpens() throws {
        XCTAssertNil(try JSONDecoder().decode(Career.self, from: Data(#"{"records":[]}"#.utf8)).heard)
        // Builds 1 to 9 wrote no kind, because there was only one.
        let old = #"{"records":[{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","seed":4,"edition":"phone","wasFirst":true,"month":7,"day":2,"opened":50000,"minutes":80,"outcome":"foundWell","score":90}]}"#
        let c = try JSONDecoder().decode(Career.self, from: Data(old.utf8))
        XCTAssertNil(c.records[0].kind); XCTAssertEqual(c.played, [.kayak]); XCTAssertEqual(c.best(.kayak), 90); XCTAssertNil(c.best(.ice))
    }
    // MARK: Progress is kept through updates

    private func file(_ s: Store, _ name: String) -> URL { s.folder.appending(path: name) }
    private func put(_ text: String, _ s: Store, _ name: String) throws {
        try FileManager.default.createDirectory(at: s.folder, withIntermediateDirectories: true); try Data(text.utf8).write(to: file(s, name))
    }
    private func files(_ s: Store) -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: s.folder.path)) ?? []).sorted() }
    private let good = #"{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","seed":4,"edition":"phone","wasFirst":true,"month":7,"day":2,"opened":50000,"minutes":80,"outcome":"foundWell","score":90}"#
    private let odd = #"{"id":"7F9619FF-8B86-D011-B42D-00CF4FC964FF","seed":5,"edition":"phone","wasFirst":false,"month":7,"day":2,"opened":50000,"minutes":80,"outcome":"fromALaterBuild","score":70}"#

    func testOneBadRecordDoesNotCostTheRest() throws {
        let s = store(); try put(#"{"records":[\#(good),\#(odd)],"heard":["datum"],"new":{"a":1}}"#, s, "career.json")
        let m = GameModel(store: s, arguments: [])
        XCTAssertEqual(m.career.records.map(\.score), [90]); XCTAssertEqual(m.career.heard, ["datum"])
        XCTAssertEqual(files(s).filter { $0.hasPrefix("unread-career-") }.count, 1, "the whole file is kept too")
        // A finished case adds to it, and the copy stays for a build that can read it.
        m.newCase(); m.suspend(); XCTAssertEqual(s.loadCareer().records.count, 2)
        XCTAssertEqual(files(s).filter { $0.hasPrefix("unread-career-") }.count, 1)
        let f = file(s, files(s).first { $0.hasPrefix("unread-career-") }!)
        try Data(String(contentsOf: f, encoding: .utf8).replacingOccurrences(of: "fromALaterBuild", with: "foundWell").utf8).write(to: f)      // now it can be read
        XCTAssertEqual(Set(s.loadCareer().records.map(\.score)).intersection([90, 70]), [90, 70]); XCTAssertEqual(s.loadCareer().records.count, 3)
        XCTAssertEqual(files(s).filter { !$0.hasPrefix("report-") }, ["career.json"])
    }
    func testAnUnreadableRecordIsNeverWrittenOver() throws {
        let s = store(); try put("not a record", s, "career.json")
        let m = GameModel(store: s, arguments: []); XCTAssertTrue(m.career.records.isEmpty); m.newCase(); m.suspend()
        let kept = try XCTUnwrap(files(s).first { $0.hasPrefix("unread-career-") }); XCTAssertEqual(try String(contentsOf: file(s, kept), encoding: .utf8), "not a record")
        XCTAssertEqual(s.loadCareer().records.count, 1)
        // An empty start never wipes what is in the file.
        s.save(Career()); XCTAssertEqual(s.loadCareer().records.count, 1)
        m.clearEverything(); XCTAssertEqual(files(s), [], "only the player clears everything")
    }
    func testAnUnreadableCaseComesBackOnceItCanBeRead() throws {
        let s = store(), g = Game(seed: 3, edition: .phone, kind: .sinking); s.save(g.state)
        let whole = try String(contentsOf: file(s, "case.json"), encoding: .utf8); try put(String(whole.dropLast()), s, "case.json")
        XCTAssertNil(GameModel(store: s, arguments: []).game); XCTAssertEqual(files(s).filter { $0.hasPrefix("unread-case-") }.count, 1)
        try put(whole, s, files(s)[0]); XCTAssertEqual(GameModel(store: s, arguments: []).game?.state.kind, .sinking); XCTAssertEqual(files(s), ["case.json"])
    }
    func testOnlyTheTwoSpoiledCasesStartAgain() throws {
        // As build 18 left them: partway, with version 3 in the file. Everything else on the record stays.
        for k in [CaseKind.ice, .tug, .sinking] {
            let s = store(), g = Game(seed: 3, edition: .radio, kind: k); g.advance(600); s.save(g.state)
            var c = Career(); c.records = CaseRecord.samples; s.save(c)
            let now = try String(contentsOf: file(s, "case.json"), encoding: .utf8); XCTAssertTrue(now.contains("\"version\":4"))
            XCTAssertEqual(GameModel(store: s, arguments: []).game?.clock, g.clock, "a case from this build plays on")
            try put(now.replacingOccurrences(of: "\"version\":4", with: "\"version\":3"), s, "case.json")
            let m = GameModel(store: s, arguments: []), open = try XCTUnwrap(m.game)
            XCTAssertEqual(open.state.kind, k); XCTAssertEqual(open.state.seed, 3)
            if k == .sinking { XCTAssertEqual(open.clock, g.clock) } else { XCTAssertEqual(open.clock, open.state.opened); XCTAssertLessThan(open.clock, g.clock) }
            XCTAssertEqual(m.career.records, CaseRecord.samples)
        }
    }
    func testAnEmptyStartLooksAgain() throws {
        let s = store(), m = GameModel(store: s, arguments: []); XCTAssertFalse(m.hasCase)
        try put(#"{"records":[\#(good)]}"#, s, "career.json"); s.save(Game(seed: 3, edition: .phone, kind: .ice).state)       // the phone was unlocked
        m.follow(.active); XCTAssertEqual(m.career.records.count, 1); XCTAssertEqual(m.game?.state.kind, .ice)
    }
    func testSettingsFromAnEarlierBuildAreKept() throws {
        let old = try JSONDecoder().decode(Settings.self, from: Data(#"{"chart":"night","haptics":false,"volume":0.3,"squelch":0.6}"#.utf8))
        XCTAssertEqual(old.chart, .night); XCTAssertFalse(old.haptics); XCTAssertEqual(old.volume, 0.3); XCTAssertEqual(old.squelch, 0.6); XCTAssertFalse(old.readsOnly)
        XCTAssertEqual(try JSONDecoder().decode(Settings.self, from: Data(#"{"chart":"sepia","volume":0.3}"#.utf8)).volume, 0.3)
        XCTAssertEqual(try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(old)), old)
    }

    // MARK: Other apps' audio, and playing by reading

    /// A pretend speaker, with music playing on it.
    private final class Music { var plays = true, isBusy = 0, isTaken = false, log: [String] = []
        var speaker: VictorSierra.Speaker { VictorSierra.Speaker(othersPlay: { self.plays }, open: { alone in if self.isTaken { throw CocoaError(.featureUnsupported) }; self.log.append(alone ? "alone" : "shared"); if alone { self.plays = false } }, close: { tell in if self.isBusy > 0 { self.isBusy -= 1; self.log.append("busy"); return false }; self.log.append(tell ? "back" : "close"); if tell { self.plays = true }; return true }) } }
    private func calls(_ n: Int) -> [Message] { let g = Game(seed: 3, edition: .phone); if n > 1 { g.reply(0) }; return Array(g.state.messages.filter { !$0.speaker.isSilent }.prefix(n)) }
    private func tone(_ n: Int) -> @Sendable (String) -> [Float]? { { _ in (0..<n).map { Float(sin(Double($0) * 0.25) * 0.05) } } }

    func testMusicPausesForAVoiceAndComesBack() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, load: tone(1_200)), c = calls(1); XCTAssertEqual(c.count, 1)
        radio.say(c)
        for _ in 0..<200 where !radio.isAlone { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(radio.isAlone); XCTAssertFalse(music.plays)
        for _ in 0..<400 where radio.isAlone { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(music.plays, "it goes on by itself"); XCTAssertEqual(music.log.first, "alone"); XCTAssertEqual(music.log.filter { $0 == "back" }.count, 1)
    }
    func testLeavingInTheMiddleOfACallGivesTheMusicBack() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, load: tone(24_000)); radio.say(calls(1))
        for _ in 0..<200 where !radio.isAlone { try await Task.sleep(for: .milliseconds(20)) }
        radio.pause(); XCTAssertFalse(radio.isAlone); XCTAssertTrue(music.plays)
        radio.resume(); XCTAssertTrue(radio.isAlone, "the call goes on, so the music waits again"); radio.stop()
    }
    /// Heather, January 1: "Clicking pause should pause game including text and audio".
    func testPauseHoldsTheVoiceAndItsWords() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, load: tone(24_000)), c = calls(2); music.plays = false; radio.say(c)
        for _ in 0..<200 where radio.heard ?? 0 < 0.3 { try await Task.sleep(for: .milliseconds(20)) }
        radio.isHeld = true; let at = try XCTUnwrap(radio.heard), words = radio.wordsSaid
        try await Task.sleep(for: .milliseconds(400)); XCTAssertEqual(radio.heard, at); XCTAssertEqual(radio.wordsSaid, words); XCTAssertEqual(radio.unheard.map(\.id), c.map(\.id), "nothing is lost")
        radio.isHeld = false; XCTAssertEqual(try XCTUnwrap(radio.heard), max(0, at - 0.4), accuracy: 0.1, "it goes on from the same place"); radio.stop()
    }
    func testAnEntryCanBeHeardAgainWhilePaused() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, load: tone(1_200)), c = calls(2); music.plays = false; XCTAssertEqual(c.count, 2)
        radio.isHeld = true; radio.say([c[1]]); try await Task.sleep(for: .milliseconds(200)); XCTAssertNil(radio.heard); XCTAssertEqual(radio.waiting, [c[1].id])
        var heard: [Int] = [], isOn = false; radio.onChange = { isOn = $0 != nil; if let m = $0 { heard.append(m.id) } }
        radio.stop(); radio.say([c[0], c[1]], again: c[0].id)
        for _ in 0..<300 where isOn || heard.isEmpty { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertFalse(isOn, "it came to an end"); XCTAssertEqual(heard, [c[0].id]); XCTAssertEqual(radio.waiting, [c[1].id])
        radio.isHeld = false; XCTAssertEqual(heard, [c[0].id, c[1].id]); radio.stop()
    }
    func testReplyWaitsForTheWholeCall() {
        let m = GameModel(store: store(), arguments: []), old = m.settings; defer { m.settings = old }
        m.settings.readsOnly = true; m.newCase(); let g = m.game!, n = g.state.messages.count
        XCTAssertNotNil(g.question); m.reply(0); XCTAssertEqual(g.state.messages.count, n, "they are still speaking"); XCTAssertFalse(m.canReply)
        g.advance(40); m.reply(0); XCTAssertGreaterThan(g.state.messages.count, n)
    }
    /// "Sounds pauses but not always resumes." The phone says that something took the speaker, and never that it is free again.
    private func interrupt() { NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil, userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue]) }
    func testACallGoesOnWhenNobodySaysTheInterruptionIsOver() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, patience: 0.1, load: tone(24_000)); music.plays = false; radio.say(calls(2))
        for _ in 0..<200 where radio.heard == nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNotNil(radio.heard); music.isTaken = true; interrupt(); XCTAssertTrue(radio.isPaused)
        try await Task.sleep(for: .milliseconds(500)); XCTAssertTrue(radio.isPaused, "a telephone call still has the speaker"); XCTAssertEqual(radio.unheard.count, 2)
        music.isTaken = false
        for _ in 0..<100 where radio.isPaused { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertFalse(radio.isPaused, "it goes on by itself"); XCTAssertEqual(radio.unheard.count, 2, "from the same call"); radio.stop()
    }
    func testAnInterruptionBetweenCallsDoesNotSilenceTheNextOne() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, patience: 0.1, load: tone(24_000)); music.plays = false; interrupt(); radio.say(calls(1)); XCTAssertNil(radio.heard)
        for _ in 0..<200 where radio.heard == nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNotNil(radio.heard); radio.stop()
    }
    func testACallIsKeptWhenTheSpeakerIsBusy() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, patience: 0.2, load: tone(24_000)); music.plays = false; music.isTaken = true; radio.say(calls(1))
        try await Task.sleep(for: .milliseconds(150)); XCTAssertNil(radio.heard); XCTAssertEqual(radio.unheard.count, 1); music.isTaken = false
        for _ in 0..<200 where radio.heard == nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNotNil(radio.heard, "it was dropped in build 12"); radio.stop()
    }
    func testMusicComesBackEvenWhenTheSpeakerIsSlowToLetGo() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, load: tone(1_200)); music.isBusy = 2; radio.say(calls(1))
        for _ in 0..<200 where !radio.isAlone { try await Task.sleep(for: .milliseconds(20)) }
        for _ in 0..<400 where !music.plays { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(music.plays); XCTAssertEqual(music.log.filter { $0 == "busy" }.count, 2)
    }
    func testCallsHeldByALessonAreHeardAfterTheMenu() { let m = GameModel(store: store(), arguments: []); m.newCase(); m.openLessons(); m.openMenu(); m.continueCase(); XCTAssertEqual(m.rate, .live) }
    func testTheStaticBetweenCallsLeavesMusicPlaying() async throws {
        let music = Music(), radio = RadioVoice(speaker: music.speaker, load: tone(1_200)); radio.squelch = 0; radio.isListening = true
        try await Task.sleep(for: .milliseconds(200)); XCTAssertFalse(radio.isAlone); XCTAssertTrue(music.plays); XCTAssertFalse(music.log.contains("alone")); radio.isListening = false
    }
    func testReadingOnlyPlaysInText() async throws {
        let m = GameModel(store: store(), arguments: []), old = m.settings; defer { m.settings = old }
        m.settings.readsOnly = true; XCTAssertFalse(m.hasVoices); m.newCase()
        try await Task.sleep(for: .milliseconds(600)); XCTAssertNil(m.onAir); XCTAssertNotNil(m.callNow, "the call is there to read")
        m.hear(m.game!.state.messages[0]); m.openLessons(); m.open(m.lessonList[0]); try await Task.sleep(for: .milliseconds(200)); XCTAssertNil(m.onAir)
        XCTAssertTrue(Settings.load().readsOnly)
    }

    func testCallsComeInByThemselvesAndGetHarder() throws {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.nextCase(); XCTAssertEqual(m.screen, .log); XCTAssertTrue(m.game!.state.isFirst); XCTAssertNil(m.game!.state.kind)
        m.suspend(); m.putAwayReview()
        m.career.records = [CaseRecord.samples[0]]; m.nextCase()
        XCTAssertEqual(m.game?.state.kind, .disabled, "the easiest kind not passed yet"); XCTAssertEqual(m.screen, .log); XCTAssertEqual(m.rate, .live); XCTAssertNotNil(m.game?.state.prompt)
        // It is saved, comes back, and goes on the record as what it was.
        m.leave(); XCTAssertEqual(GameModel(store: s, arguments: []).game?.state.kind, .disabled)
        // Doing nothing until it is over isn't passing, so the same kind comes in again. This kind can't be given up: a boat adrift has to be helped.
        func neglect() throws { let g = try XCTUnwrap(m.game); for _ in 0..<20_000 where !g.isClosed { _ = g.advance(10) }; XCTAssertTrue(g.isClosed); m.suspend() }
        try neglect(); XCTAssertTrue(try XCTUnwrap(m.review).verdict.hasPrefix("Not passed")); m.putAwayReview(); m.nextCase(); XCTAssertEqual(m.game?.state.kind, .disabled)
        try neglect(); m.putAwayReview()
        // Once every kind is passed there is nothing left to start.
        func passed(_ k: CaseKind) -> CaseRecord { var g: Game; repeat { g = Game(seed: UInt64.random(in: 1...9999), edition: .phone, kind: k); _ = AutoPlay.run(g) } while g.review()!.score < 65; return CaseRecord(game: g, review: g.review()!) }
        m.career.records = CaseKind.allCases.map(passed); XCTAssertTrue(m.stationIsDone); m.nextCase(); XCTAssertNil(m.game); XCTAssertEqual(m.screen, .record)
    }
    func testAFinishedCaseOpensFromTheRecord() throws {
        let s = store(), m = GameModel(store: s, arguments: []); m.nextCase(); m.suspend(); let items = m.review!.items; m.putAwayReview()
        let n = GameModel(store: s, arguments: []); n.screen = .record; n.open(n.career.records[0])
        XCTAssertEqual(n.screen, .past); XCTAssertEqual(n.past?.report?.items, items)
        // The radio log isn't kept with it. Heather: "Don't save case radio log." A file from builds 11 to 18 has one, and still opens.
        let id = n.career.records[0].id, file = s.folder.appending(path: "report-\(id.uuidString).json")
        var saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]); XCTAssertNil(saved["calls"])
        saved["calls"] = [["time": 50000, "name": "Station Ludington", "text": "Over.", "isOurs": true]]; try JSONSerialization.data(withJSONObject: saved).write(to: file)
        XCTAssertEqual(s.loadReport(id)?.items, items); XCTAssertEqual(n.career.records.count, 1)
        n.closePast(); XCTAssertEqual(n.screen, .record); XCTAssertNil(n.past)
        // One from before build 11 has no details, and still opens.
        n.open(CaseRecord.samples[0]); XCTAssertEqual(n.screen, .past); XCTAssertNil(n.past?.report)
        n.clearEverything(); XCTAssertEqual(files(s), [])
    }
    func testASecondTapPutsTheKnobAway() { let m = GameModel(store: store(), arguments: []); m.touch(.volume); XCTAssertEqual(m.knob, .volume); m.putKnobAway(); XCTAssertNil(m.knob) }
    /// Every kind opens with a call to answer, somewhere to look on the chart, a lesson, and orders with a title.
    func testEveryKindOpensOnTheScreens() {
        for k in CaseKind.allCases {
            let m = GameModel(store: store(), arguments: []); m.newCase(k); let g = m.game!
            XCTAssertNotNil(g.state.prompt, k.rawValue); XCTAssertFalse(m.lessonList.isEmpty); XCTAssertFalse(g.orders.isEmpty)
            for f in [Focus.search, .kayak, .boat, .contact, .landing] {
                let (p, least) = m.places(f)!; var v = Viewport(); let s = CGSize(width: 500, height: 393); v.show(p, least: least, in: s)
                XCTAssertTrue(p.contains { CGRect(origin: .zero, size: s).insetBy(dx: -1, dy: -1).contains(v.point($0, s)) }, "\(k) \(f)")
            }
            for o in g.orders { XCTAssertFalse(g.title(of: o).isEmpty) }
            m.reply(0, early: true); m.pressOrders(); XCTAssertEqual(m.screen, .orders); m.pressOrders(); m.openLessons(); m.closeLessons(); XCTAssertEqual(m.screen, .log)
        }
    }
    /// Heather, December 29: real time during a call, then back to the speed that was set, except while something urgent waits.
    func testTheSpeedDropsForACallAndComesBack() async throws {
        let m = GameModel(store: store(), arguments: []); m.newCase(); m.reply(0, early: true); m.setRate(.fast)
        XCTAssertEqual(m.rate, .fast)
        for _ in 0..<60 where !m.isSlowed { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(m.isSlowed); XCTAssertEqual(m.pace, .live); XCTAssertEqual(m.rate, .fast, "the player's speed is kept")
        for _ in 0..<900 where m.isSlowed { try await Task.sleep(for: .milliseconds(100)); if m.game?.state.prompt != nil { m.reply(0, early: true) } }
        XCTAssertFalse(m.isSlowed); XCTAssertEqual(m.pace, m.rate); XCTAssertEqual(m.rate, .fast)
    }
    func testABoatInTowIsShown() throws {
        let m = GameModel(store: store(), arguments: ["-scene", "case-disabled-tow"]), t = try XCTUnwrap(m.game?.tow)
        XCTAssertEqual(t.name, "LAZY DAZE"); XCTAssertEqual(m.game?.card(.kayak)?.state, "In tow")
    }
    func testTheAlarmsSoundAsACrewIsSent() {
        let g = Game(seed: 4, edition: .phone); g.perform(.launch)
        let order = g.state.messages.first { $0.line == "launch" }!
        XCTAssertGreaterThan(RadioVoice.alarm(for: order).count, 24_000)
        XCTAssertTrue(RadioVoice.alarm(for: g.state.messages[0]).isEmpty)
        // Every way Sector can say an aircraft is launching, at every station.
        for id in Script.launchesAircraft { XCTAssertGreaterThan(RadioVoice.alarm(.sector, id).count, 80_000, id) }
    }
    func testEveryFogHornHasItsRecording() throws {
        for c in [Coast.ID.ludington, .marquette, .littlecreek, .sanjuan, .falmouth, .auckland] { for m in ChartMark.all(c) { if let h = m.horn { XCTAssertFalse(RadioVoice.hornTakes(h.length).isEmpty, m.id) } } }
        for length in [1.0, 2, 3] { for name in RadioVoice.hornTakes(length) {
            let s = try XCTUnwrap(RadioVoice.hornSound(name), name), seconds = Double(s.count) / RadioSound.sampleRate, peak = s.map(abs).max()!
            XCTAssertGreaterThan(seconds, length, name); XCTAssertLessThan(seconds, length + 1.2, name)
            XCTAssertGreaterThan(peak, 0.3, name); XCTAssertLessThan(peak, 1, name); XCTAssertLessThan(abs(s.last!), 0.01, name)
        } }
    }
    func testAPlanFitsTheSizeOfTheCase() {
        let m = GameModel(store: store(), arguments: ["-scene", "case-breakwater-plan"])
        XCTAssertEqual(m.screen, .plan); XCTAssertLessThan(m.reach.radius, 0.25 * Unit.nm)
        for k in PatternKind.allCases { m.setKind(k); XCTAssertLessThanOrEqual(m.draft!.spacing, 0.2 * Unit.nm + 1) }
        let far = GameModel(store: store(), arguments: ["-scene", "case-overdue-plan"]); XCTAssertEqual(far.screen, .plan)
        XCTAssertTrue(far.snapPoints.allSatisfy { SeaChart.ludington.contains($0) }, "nobody plans a search on the far shore")
    }
    func testAHelperGlidesAndCanBeTapped() throws {
        let m = GameModel(store: store(), arguments: ["-scene", "case-sinking-out"]), a = try XCTUnwrap(m.game?.shownAssets.first)
        XCTAssertLessThan(m.position(of: a).distance(to: a.position), 700, "never more than a step behind")
        XCTAssertEqual(m.ship(near: m.position(of: a), reach: 50, beside: .zero), Ship(a.kind))
        m.show(Ship(a.kind)); XCTAssertEqual(m.card?.name, a.name); XCTAssertEqual(m.followedPosition, m.position(of: a))
    }
    /// The real player, with short tones in place of the recordings.
    func testCallsPlayInOrderAndThenTheRadioGoesQuiet() async {
        let g = Game(seed: 4, edition: .radio); g.reply(0)
        let calls = Array(g.state.messages.filter { !$0.speaker.isSilent }.prefix(2)); XCTAssertEqual(calls.count, 2)
        let radio = RadioVoice(load: { _ in (0..<1_200).map { Float(sin(Double($0) * 0.25) * 0.05) } })
        var heard: [Int?] = []; let quiet = expectation(description: "quiet")
        radio.onChange = { heard.append($0?.id); if $0 == nil { quiet.fulfill() } }
        radio.say(calls)
        await fulfillment(of: [quiet], timeout: 60)
        try? await Task.sleep(for: .seconds(3))       // the clock behind the last call must not report again
        XCTAssertEqual(heard, [calls[0].id, calls[1].id, nil]); print("RADIO engine ran: \(radio.isReady)")
        XCTAssertEqual(radio.wordsSaid, 0)
    }
    func testACallGoesOnFromWhereItWasAfterAnotherApp() async throws {
        let g = Game(seed: 4, edition: .radio), call = try XCTUnwrap(g.state.messages.first { !$0.speaker.isSilent })
        let radio = RadioVoice(load: { _ in (0..<24_000).map { Float(sin(Double($0) * 0.25) * 0.05) } })
        var log: [Int?] = []; let quiet = expectation(description: "quiet"); radio.onChange = { log.append($0?.id); if $0 == nil { quiet.fulfill() } }
        radio.say([call])
        for _ in 0..<200 where (radio.heard ?? 0) < 2 { try await Task.sleep(for: .milliseconds(50)) }
        radio.pause(); radio.pause()        // leaving is reported twice
        let at = try XCTUnwrap(radio.heard); XCTAssertGreaterThanOrEqual(at, 2)
        try await Task.sleep(for: .seconds(1.5)); XCTAssertEqual(radio.heard, at, "it waits")
        radio.resume(); let back = try XCTUnwrap(radio.heard)
        XCTAssertGreaterThan(back, at - 0.6, "it does not start over"); XCTAssertLessThan(back, at + 0.2)
        await fulfillment(of: [quiet], timeout: 60)
        XCTAssertEqual(log, [call.id, nil], "the call was given once")
    }
    func testTheLaunchClockGoesOnAfterAnotherApp() {
        let m = GameModel(store: store(), arguments: []); m.newCase(); m.perform(.launch); m.setRate(.live)
        XCTAssertNotNil(m.game?.launchCountdown)
        m.follow(.inactive); XCTAssertEqual(m.rate, .live, "a banner does not stop the case")
        m.follow(.background); m.follow(.background); XCTAssertEqual(m.rate, .paused)
        let left = m.game!.launchCountdown!
        m.follow(.inactive); m.follow(.active); XCTAssertEqual(m.rate, .live)
        RunLoop.main.run(until: Date().addingTimeInterval(1.5)); XCTAssertLessThan(m.game!.launchCountdown!, left - 0.5, "the countdown goes on")
        m.setRate(.fast); m.follow(.background); m.follow(.active); XCTAssertEqual(m.rate, .fast, "the player's own speed comes back")
        m.setRate(.paused); m.follow(.background); m.follow(.active); XCTAssertEqual(m.rate, .paused, "a case the player paused stays paused")
    }
    /// Heather, December 29: "Auto pauses too often. Should go live when you tap a continue."
    func testContinueStartsTheCaseLive() {
        let s = store(), m = GameModel(store: s, arguments: []); m.newCase(); m.setRate(.paused); m.save()
        let again = GameModel(store: s, arguments: []); XCTAssertTrue(again.hasCase); XCTAssertEqual(again.screen, .home)
        again.continueCase(); XCTAssertEqual(again.rate, .live); XCTAssertEqual(again.screen, .log)
        let clock = again.game!.clock; again.screen = .home       // the menu
        RunLoop.main.run(until: Date().addingTimeInterval(0.6)); XCTAssertEqual(again.game!.clock, clock, "the case waits under the menu")
        again.continueCase(); XCTAssertEqual(again.rate, .live)
    }
    func testTheInstructorGivesBackTheSpeed() {
        let m = GameModel(store: store(), arguments: []); m.newCase()
        for r in [Rate.live, .fast, .paused] {
            m.setRate(.live); if r != .live { m.setRate(r) }
            m.openLessons(); XCTAssertEqual(m.rate, .paused); m.open(m.lessonList[0]); XCTAssertEqual(m.rate, .paused)
            m.follow(.background); m.follow(.active); XCTAssertEqual(m.rate, .paused, "still with the instructor")
            m.closeLessons(); XCTAssertEqual(m.rate, r)
        }
    }
    func testTheFirstLegTurnsBothWays() {
        let m = GameModel(store: store(), arguments: ["-scene", "plan"])
        for k in PatternKind.allCases {
            m.setKind(k); m.turnFirstLeg(0); let was = m.draft!.heading
            for _ in 0..<40 { m.turnFirstLeg(1) }; XCTAssertEqual(m.draft!.heading, (was + 400).truncatingRemainder(dividingBy: 360), accuracy: 0.01)
            for _ in 0..<40 { m.turnFirstLeg(-1) }; XCTAssertEqual(m.draft!.heading, was, accuracy: 0.01)
        }
    }
    /// 29500 and the aircraft share the water: the key gives the aircraft its part, its ring moves that, and promising a plan opens the planner.
    func testABoatFromAnotherStationIsOnTheChart() throws {
        let m = GameModel(store: store(), arguments: ["-scene", "case-overdue-nearcard"]), g = try XCTUnwrap(m.game), a = try XCTUnwrap(g.shownAssets.first { [.lifeboat47, .response45].contains($0.kind) })
        XCTAssertEqual(a.phase, .searching); let look = try XCTUnwrap(Fleet.look(a)); XCTAssertNotNil(Fleet.card(look)); XCTAssertEqual(look.model, "lifeboat47"); XCTAssertEqual(m.followed, Ship(a.kind))
        XCTAssertGreaterThan(g.courseAhead(a).count, 1); XCTAssertEqual(g.note(a), "Searching")
        let ask = GameModel(store: store(), arguments: ["-scene", "case-overdue-nearask"]); XCTAssertEqual(ask.screen, .reply); XCTAssertNotNil(ask.game?.state.prompt)
        let n = try XCTUnwrap(GameModel(store: store(), arguments: ["-scene", "case-overdue-nearready"]).game); XCTAssertTrue(n.assetCountdowns.contains { [.lifeboat47, .response45].contains($0.kind) })
    }
    func testTheAircraftSearchesAroundThePlan() throws {
        let m = GameModel(store: store(), arguments: ["-scene", "case-hoax-split"]); XCTAssertEqual(m.screen, .plan); XCTAssertNotNil(m.draft?.around)
        let lanes = m.aircraftDraft; XCTAssertGreaterThan(lanes.count, 3)
        m.moveAircraft(to: Vec(4000, 0)); XCTAssertEqual(m.draft?.around, Vec(4000, 0)); XCTAssertNotEqual(m.aircraftDraft, lanes)
        // Let go of, the ring stays where the finger left it, on a lane.
        let s = CGSize(width: 571, height: 402), now = m.aircraftDraft; var v = Viewport(); v.show([m.draft!.center] + now, least: 700, in: s)
        for (a, b) in zip(now, now.dropFirst()).prefix(3) {
            let p = a + (b - a) * 0.4, q = v.point(p, s); m.aircraftHeld = p; XCTAssertEqual(m.aircraftRing(v, s), q); m.aircraftHeld = nil; m.aircraftLeft = p
            let isClear = CGRect(origin: .zero, size: s).insetBy(dx: 60, dy: 60).contains(q) && !m.glass(s).contains { $0.insetBy(dx: -24, dy: -24).contains(q) }
            if isClear, let r = m.aircraftRing(v, s), hypot(v.point(m.draft!.center, s).x - q.x, v.point(m.draft!.center, s).y - q.y) > 200 { XCTAssertLessThan(hypot(r.x - q.x, r.y - q.y), 2) }
        }
        m.aircraftLeft = nil
        m.setKind(.expandingSquare); XCTAssertNotNil(m.draft?.around, "another pattern keeps the split")
        m.toggleSplit(); XCTAssertNil(m.draft?.around); XCTAssertTrue(m.aircraftDraft.isEmpty); m.useAdvice(); if m.draft?.around == nil { m.toggleSplit() }; m.sendPlan(); XCTAssertNotNil(m.game?.state.plan?.around)
        let n = GameModel(store: store(), arguments: ["-scene", "case-overboard-next"]), q = try XCTUnwrap(n.game?.state.prompt), i = try XCTUnwrap(q.replies.firstIndex { $0.promisesPlan })
        n.reply(i, early: true); XCTAssertEqual(n.screen, .plan); XCTAssertNotNil(n.draft)
        XCTAssertNotNil(GameModel(store: store(), arguments: ["-scene", "case-overboard-lead"]).game?.lead)
    }
    /// Heather: "Allow user to set search patterns for all boats and aircraft."
    func testASearchForAnotherCrew() throws {
        let m = GameModel(store: store(), arguments: ["-scene", "case-overdue-pattern"]); XCTAssertEqual(m.screen, .plan); XCTAssertEqual(m.planFor, .aircraft)
        let g = try XCTUnwrap(m.game); XCTAssertNotNil(m.draft); XCTAssertEqual(m.draft, m.advice?.plan); XCTAssertNil(m.draft?.around)
        m.setKind(.expandingSquare); m.movePlan(to: try XCTUnwrap(m.draft).center + Vec(-3000, 0)); let sent = try XCTUnwrap(m.draft)
        XCTAssertGreaterThan(m.track(sent).points.count, 3); m.sendPlan(); XCTAssertNil(m.draft); XCTAssertEqual(m.screen, .log)
        if !g.heldOrders.isEmpty { m.sendHeldNow(0) }
        for _ in 0..<12 where g.pattern(of: .aircraft) == nil { g.advance(10) }
        XCTAssertEqual(g.pattern(of: .aircraft)?.kind, .expandingSquare); XCTAssertEqual(g.pattern(of: .aircraft)?.center, sent.center)
        let n = GameModel(store: store(), arguments: ["-scene", "case-overdue-pattern-boat"]); XCTAssertNotNil(n.planFor.ship == .lifeboat47 || n.planFor.ship == .response45 ? n.draft : nil)
        // Another crew from the list, and back to 29500 from its own order.
        if let u = n.searchers.first(where: { $0 != n.planFor }) { n.openPlanner(for: u); XCTAssertEqual(n.planFor, u); XCTAssertFalse(n.isChoosing) }
        n.openPlanner(); XCTAssertEqual(n.planFor, .boat)
    }
    func testAPlanCatchesOnTheKayakAndTurnsToAnyDegree() {
        let m = GameModel(store: store(), arguments: ["-scene", "plan"]), k = m.game!.kayak.position
        XCTAssertTrue(m.movePlan(to: k + Vec(150, 80), reach: 300)); XCTAssertEqual(m.draft!.center, k)
        XCTAssertFalse(m.movePlan(to: k + Vec(90, 0), reach: 300), "one tick when it catches, not a stream of them"); XCTAssertEqual(m.draft!.center, k)
        m.movePlan(to: k + Vec(9000, 9000), reach: 300); XCTAssertEqual(m.draft!.center, k + Vec(9000, 9000))
        m.turn(to: 372.4); XCTAssertEqual(m.draft!.heading, 12); m.turn(to: -10); XCTAssertEqual(m.draft!.heading, 350)
        m.movePlan(to: k); m.toggleRadio(); XCTAssertTrue(m.radioIsAway); m.sendPlan(); XCTAssertNil(m.draft); XCTAssertEqual(m.screen, .log); XCTAssertTrue(m.radioIsAway)
        XCTAssertTrue(m.game!.state.messages.contains { $0.line == "search" })
    }
    func testTheInstructorExplainsEachPatternOnce() {
        let s = store(), m = GameModel(store: s, arguments: ["-scene", "intro"]); XCTAssertEqual(m.screen, .lesson); XCTAssertTrue(m.isIntroducing)
        XCTAssertEqual(m.lesson?.id, Lesson.markings); let kind = m.draft!.kind
        for _ in m.lesson!.steps { m.nextStep() }; XCTAssertEqual(m.lesson?.id, Lesson.id(for: kind))
        m.closeLessons(); XCTAssertEqual(m.screen, .plan); XCTAssertFalse(m.isIntroducing); XCTAssertTrue(s.loadCareer().heard!.contains(Lesson.id(for: kind)))
        let other = PatternKind.allCases.first { $0 != kind }!
        m.toggleRadio(); m.setKind(other); XCTAssertEqual(m.lesson?.id, Lesson.id(for: other)); XCTAssertFalse(m.radioIsAway)
        m.closeLessons(); XCTAssertEqual(m.screen, .plan); XCTAssertTrue(m.radioIsAway, "the radio goes back where it was")
        m.setKind(kind); m.setKind(other); XCTAssertEqual(m.screen, .plan)
    }
    func testTheInstructorCanBeAskedFromTheChart() {
        let m = GameModel(store: store(), arguments: []); m.newCase(); m.toggleRadio(); m.openLessons()
        XCTAssertEqual(m.screen, .lessons); XCTAssertFalse(m.radioIsAway, "the lessons are on the radio's screen"); XCTAssertEqual(m.rate, .paused); XCTAssertFalse(m.lessonList.isEmpty)
        m.closeLessons(); XCTAssertEqual(m.screen, .log); XCTAssertEqual(m.rate, .live)
    }
    func testAnOrderStartsAPausedClock() {
        let m = GameModel(store: store(), arguments: []); m.newCase(); m.setRate(.paused); m.perform(.county)
        XCTAssertEqual(m.rate, .live)
    }
}
