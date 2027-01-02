import XCTest
@testable import StationCore
@testable import VictorSierra

@MainActor
final class CareerAppTests: XCTestCase {
    private func store() -> Store { var s = Store(); s.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString); return s }
    /// Ends whatever case is open and puts its review away.
    /// A case with nobody missing, as at Auckland, can't be suspended, so it is closed by hand.
    private func finish(_ m: GameModel) { m.suspend(); if m.review == nil { m.game?.close(.suspended); m.suspend() }; XCTAssertNotNil(m.review); m.putAwayReview() }

    /// Files a case as passed, without playing it.
    private func pass(_ m: GameModel) { m.newCase(); m.file(.sample([(.planning, 40, 50), (.response, 22, 25), (.asking, 23, 25)]), m.game!) }

    /// Every order of a finished case is kept with it, and the page in the service record reads them.
    func testTheOrdersPage() throws {
        let s = store(), m = GameModel(store: s, arguments: [])
        XCTAssertTrue(m.orderStats.played.allSatisfy(\.orders.isEmpty))
        m.newCase(); m.perform(.launch); finish(m)
        XCTAssertEqual(m.career.records.last?.orders?.first?.order, .launch)
        let again = GameModel(store: s, arguments: []), row = try XCTUnwrap(again.orderStats.row(.order(.launch)))
        XCTAssertEqual(again.career.records.last?.orders, m.career.records.last?.orders); XCTAssertEqual(row.cases, 1)
        XCTAssertEqual(StatsPage.time(row.usual), "right away"); XCTAssertEqual(StatsPage.time(20 * 60), "20 min"); XCTAssertEqual(StatsPage.time(80 * 60), "1 h 20 min")
        // A case finished before this build has no orders, and still opens.
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(m.career.records.last)) as? [String: Any]); old["orders"] = nil
        XCTAssertNil(try JSONDecoder().decode(CaseRecord.self, from: JSONSerialization.data(withJSONObject: old)).orders)
    }

    func testTheMapLinesUp() {
        XCTAssertEqual(Art.load("world", "jpg").size.width, WorldView.art.width, accuracy: 1)
        for s in [CGSize(width: 384, height: 375), CGSize(width: 555, height: 393), CGSize(width: 900, height: 1000)] {
            var v = WorldView(); v.settle(s)
            // The picture always covers the window, at any zoom and after any drag.
            for z in [1.0, 2, 9, 40, 90] { for x in [-9000.0, 0, 9000] { v.zoom = z; v.middle.x += x; v.settle(s)
                let a = v.point(.zero, s), b = v.point(CGPoint(x: WorldView.art.width, y: WorldView.art.height), s)
                XCTAssertLessThanOrEqual(a.x, 0.01); XCTAssertLessThanOrEqual(a.y, 0.01); XCTAssertGreaterThanOrEqual(b.x, s.width - 0.01); XCTAssertGreaterThanOrEqual(b.y, s.height - 0.01)
            } }
        }
        for p in Posting.all { let q = WorldView.pixel(latitude: p.latitude, longitude: p.longitude); XCTAssertTrue(CGRect(origin: .zero, size: WorldView.art).contains(q), p.name) }
        for w in WeeklyEvent.coasts.indices { let e = WeeklyEvent.on(week: w), q = WorldView.pixel(latitude: e.latitude, longitude: e.longitude); XCTAssertTrue(CGRect(origin: .zero, size: WorldView.art).insetBy(dx: 60, dy: 60).contains(q), e.name) }
    }
    func testTheWidestMapHasOnlySymbols() {
        // Beside the radio, and the whole screen of the usual and the smallest iPhone.
        for s in [CGSize(width: 522, height: 368), CGSize(width: 874, height: 402), CGSize(width: 667, height: 375)] { for e in WeeklyEvent.coasts.indices.map({ WeeklyEvent.on(week: $0) }) {
            var v = WorldView(); v.settle(s); XCTAssertFalse(v.hasNames)
            // No symbol touches another, so each can be seen and tapped, as the map opens and all the way out.
            for z in [WorldView.open, 1.15, 1] { v.zoom = z; v.settle(s); let at = Posting.all.map { Spot.of($0.id).place(v.point(WorldView.pixel(latitude: $0.latitude, longitude: $0.longitude), s), zoom: v.zoom) } + [Spot.of(event: e.coast).place(v.point(WorldView.pixel(latitude: e.latitude, longitude: e.longitude), s), zoom: v.zoom)]
                + SpecialEvent.all.map { Spot.of($0.id).place(v.point(WorldView.pixel(latitude: $0.latitude, longitude: $0.longitude), s), zoom: v.zoom) }
            for i in at.indices { for j in at.indices where j > i { XCTAssertGreaterThan(hypot(at[i].x - at[j].x, at[i].y - at[j].y), 2 * WorldMark.radius, "\(i) and \(j) at \(s), zoom \(z), \(e.name)") } } }
            v = WorldView(); v.settle(s)
            v.zoom(by: 1.7, about: CGPoint(x: s.width / 2, y: s.height / 2), s); XCTAssertTrue(v.hasNames)
            // All the way in, two neighbors at their true places still don't touch.
            v.zoom = WorldView.closest
            let near = Posting.all.map { Spot.of($0.id).place(v.point(WorldView.pixel(latitude: $0.latitude, longitude: $0.longitude), s), zoom: v.zoom) }
            for i in near.indices { for j in near.indices where j > i { XCTAssertGreaterThan(hypot(near[i].x - near[j].x, near[i].y - near[j].y), 2 * WorldMark.radius, "\(i) and \(j) at \(s)") } }
        } }
    }
    func testTheSharpCoastIsWhole() throws {
        let c = WorldCoast.shared, s = CGSize(width: 522, height: 368); XCTAssertTrue(c.isLoaded)
        // Lake Michigan is water and the land east of Ludington is land, at both levels of detail.
        for z in [2.0, 40] {
            var v = WorldView(); v.zoom = z; v.middle = WorldView.pixel(latitude: 43.95, longitude: -86.47); v.settle(s)
            let k = v.scale(s), part = v.part(s, full: s, more: 0.2), i = try XCTUnwrap(c.draw(part, k: k, zoom: z, pixels: 1))
            XCTAssertEqual(CGFloat(i.width), part.width * k, accuracy: 1.5)
            func blue(_ lat: Double, _ lon: Double) -> Int {
                let p = WorldView.pixel(latitude: lat, longitude: lon); var b = [UInt8](repeating: 0, count: 4)
                let x = CGContext(data: &b, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                x.draw(i, in: CGRect(x: -(p.x - part.minX) * k, y: -(CGFloat(i.height) - 1 - (p.y - part.minY) * k), width: CGFloat(i.width), height: CGFloat(i.height)))
                return Int(b[1]) - Int(b[0])
            }
            XCTAssertGreaterThan(blue(43.9, -87.0), 0, "the lake at \(z)"); XCTAssertLessThan(blue(43.9, -85.9), 0, "the land at \(z)")
        }
    }
    func testAPinchHoldsThePlaceUnderTheFingers() {
        let s = CGSize(width: 522, height: 368), start = { var v = WorldView(); v.zoom = 2; v.settle(s); return v }(), fingers = CGPoint(x: 300, y: 150), k = start.scale(s)
        let place = CGPoint(x: start.middle.x + (fingers.x - 261) / k, y: start.middle.y + (fingers.y - 184) / k)
        for m in [1.2, 1.8, 2.4] { var v = start; v.zoom(by: m, about: fingers, s); let q = v.point(place, s); XCTAssertEqual(q.x, fingers.x, accuracy: 0.01); XCTAssertEqual(q.y, fingers.y, accuracy: 0.01) }
        var v = start; v.zoom(by: 100, about: fingers, s); XCTAssertEqual(v.zoom, WorldView.closest); v.zoom(by: 0.001, about: fingers, s); XCTAssertEqual(v.zoom, 1)
    }
    /// The page about a place covers neither its marker nor its name.
    func testThePageLeavesRoomForTheName() {
        for s in [CGSize(width: 667, height: 375), CGSize(width: 874, height: 402)] { for p in Posting.all {
            let at = WorldView.pixel(latitude: p.latitude, longitude: p.longitude); var v = WorldView(); v.aside = 310; v.settle(s); v.show(at, s, room: 100)
            let q = v.point(at, s); XCTAssertLessThanOrEqual(q.x, max(s.width - 310 - 100, 111) + 0.5, p.name)
        } }
    }
    func testTheInstructorIsAtTheWorldMapToo() {
        let m = GameModel(store: store(), arguments: []); m.newCase(); m.openMenu(); m.screen = .career(.posting(.guam)); m.openLessons()
        XCTAssertEqual(m.screen, .lessons); XCTAssertEqual(m.careerPage, .posting(.guam), "the map stays up"); XCTAssertEqual(m.lessonList.map(\.id), Lesson.career.map(\.id))
        m.setRate(.fast); XCTAssertEqual(m.rate, .paused, "the case waits"); XCTAssertFalse(m.canPutRadioAway)
        let l = m.lessonList[0]; m.open(l); XCTAssertNotNil(m.note(l)); for _ in l.steps { m.nextStep() }
        XCTAssertEqual(m.screen, .lessons); XCTAssertEqual(m.lessonList.last?.id, l.id, "heard ones go last")
        m.closeLessons(); XCTAssertEqual(m.screen, .career(.posting(.guam)))
        m.openLessons(); m.openCareer(.event); XCTAssertEqual(m.screen, .career(.event)); XCTAssertNil(m.lesson)
        // Back in the case, the talks are about the case again.
        m.continueCase(); m.openLessons(); XCTAssertNil(m.careerPage); XCTAssertFalse(m.lessonList.contains { $0.id.hasPrefix("career") })
    }
    func testEveryRankHasItsPicture() {
        for r in Rank.allCases { XCTAssertGreaterThan(Art.load("insignia-\(r)", "png").size.height, 100, r.name) }
    }
    func testACaseCountsTowardTheBoard() {
        let s = store(), m = GameModel(store: s, arguments: [])
        m.newCase(); finish(m); XCTAssertEqual(m.screen, .career(.station)); XCTAssertEqual(m.service.marks.count, 1); XCTAssertEqual(m.service.casesToBoard, m.service.marks[0].isPassed ? 7 : 8); m.clearEverything()
        for i in 1...8 { pass(m); XCTAssertEqual(m.service.marks.count, i); XCTAssertEqual(m.afterReview, i < 8 ? .career(.station) : .career(.letter(8))) }
        XCTAssertEqual(m.service.letters.count, 1)
        XCTAssertEqual(GameModel(store: s, arguments: []).career.unread, 8, "an unread letter waits"); m.readLetter(8); XCTAssertNil(GameModel(store: s, arguments: []).career.unread)
        m.clearEverything(); XCTAssertEqual(m.service.rank, .ensign); XCTAssertTrue(m.service.marks.isEmpty)
    }
    /// Heather, December 31: "Don't go back to main menu between missions." Every page read between two cases leads back to the station.
    func testTheStationComesBetweenCases() throws {
        func back(_ m: GameModel) throws { guard case .career(let p) = m.screen else { return XCTFail("\(m.screen)") }; try XCTUnwrap(m.careerKeys(p).first { $0.id == "back" }).act() }
        let m = GameModel(store: store(), arguments: []), station = Screen.career(.station)
        XCTAssertTrue(m.stationCases.allSatisfy { $0.kind == nil }); m.nextCase(); finish(m)
        XCTAssertEqual(m.screen, station); XCTAssertTrue(m.isAtMenu); XCTAssertNil(m.game)
        XCTAssertEqual(m.stationCases[0].kind, .kayak); XCTAssertEqual(m.stationCases[0].best, m.career.records[0].score); XCTAssertNil(m.stationCases[1].kind, "still a mystery")
        // A tile opens the latest play, and its BACK comes back here.
        m.open(try XCTUnwrap(m.latest(.kayak))); XCTAssertEqual(m.screen, .past); m.closePast(); XCTAssertEqual(m.screen, station); XCTAssertNil(m.latest(.disabled))
        for p in [CareerPage.map, .service] { m.screen = .career(p); try back(m); XCTAssertEqual(m.screen, station, "\(p)") }
        // The boats and aircraft lead back to where they were opened.
        m.screen = .career(.assets(.ludington, fromMap: false)); XCTAssertTrue(m.isAtMenu); try back(m); XCTAssertEqual(m.screen, station)
        m.screen = .career(.assets(.chesapeake, fromMap: true)); try back(m); XCTAssertEqual(m.screen, .career(.posting(.chesapeake))); m.screen = station
        // The next case starts from here.
        m.playCareer(); XCTAssertTrue(m.hasCase); finish(m); XCTAssertEqual(m.screen, station)
        // From the menu the same pages lead back to the menu.
        m.screen = .home; for p in [CareerPage.map, .service] { m.screen = .career(p); try back(m); XCTAssertEqual(m.screen, .home, "\(p)") }
        m.openEvent(); try back(m); XCTAssertEqual(m.screen, .home)
        // The week's event ends with its flags, and then the station.
        m.playEvent(m.thisWeek); finish(m); XCTAssertEqual(m.screen, .career(.year(m.thisYear))); try back(m); XCTAssertEqual(m.screen, station)
        m.screen = .home; m.screen = .career(.service); m.screen = .career(.year(m.thisYear)); try back(m); XCTAssertEqual(m.screen, .career(.service))
        for c in [Coast.ID.ludington, .littlecreek] { XCTAssertGreaterThan(StationPicture.picture(c).size.width, 1000) }
    }
    /// Heather, December 31: "Once all cases passed allow click any to replay." Practice changes nothing on the record.
    func testEveryCaseCanBeReplayedOnceAllArePassed() throws {
        let s = store(), m = GameModel(store: s, arguments: []); m.replay(.ice); XCTAssertNil(m.game, "not before all are passed")
        for k in CaseKind.allCases { XCTAssertFalse(m.canReplay); m.newCase(k); m.file(.sample([(.planning, 40, 50), (.response, 22, 25), (.asking, 23, 25)]), m.game!); m.putAwayReview() }
        if let n = m.career.unread { m.readLetter(n) }
        XCTAssertTrue(m.canReplay); let before = m.career, sent = m.standings
        m.replay(.ice); XCTAssertTrue(m.isPractice); XCTAssertEqual(m.game?.state.kind, .ice); XCTAssertFalse(m.canReplay, "one at a time"); XCTAssertNil(m.eventWeek)
        let again = GameModel(store: s, arguments: []); XCTAssertTrue(again.isPractice, "it is still there after the app closes"); XCTAssertTrue(again.hasCase)
        _ = AutoPlay.run(m.game!)        // the ice has no search to suspend
        finish(m); XCTAssertEqual(m.screen, .career(.station)); XCTAssertEqual(m.standings, sent)
        // Only the level on the station screen takes it in, and that never falls below passing.
        XCTAssertEqual(m.career.records, before.records); XCTAssertEqual(m.career.service, before.service); XCTAssertNil(before.drills)
        let d = try XCTUnwrap(m.career.drills?.first); XCTAssertEqual(m.career.drills?.count, 1); XCTAssertEqual(d.kind, .ice); XCTAssertEqual(d.after, 1); XCTAssertEqual(GameModel(store: s, arguments: []).career.drills, [d])
        let ice = try XCTUnwrap(m.stationCases.first { $0.kind == .ice }); XCTAssertEqual(ice.tries, 1); XCTAssertEqual(ice.best, 85); XCTAssertGreaterThanOrEqual(try XCTUnwrap(ice.mastery), .coxswain)
        XCTAssertNil(s.loadEvent()); XCTAssertTrue(m.canReplay)
        // This week's one play keeps its place.
        m.playEvent(m.thisWeek); XCTAssertFalse(m.canReplay); m.replay(.kayak); XCTAssertEqual(m.eventWeek, m.thisWeek)
    }
    func testAnOlderRecordOpensWithItsRank() throws {
        let s = store(); try FileManager.default.createDirectory(at: s.folder, withIntermediateDirectories: true)
        var c = Career(); c.records = (0..<3).flatMap { _ in CaseRecord.samples }
        var j = try JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as! [String: Any]; for k in ["service", "events", "unread"] { j[k] = nil }
        try JSONSerialization.data(withJSONObject: j).write(to: s.folder.appending(path: "career.json"))
        let m = GameModel(store: s, arguments: []); XCTAssertEqual(m.career.records.count, c.records.count); XCTAssertEqual(m.service.rank, .juniorLieutenant); XCTAssertEqual(m.career.unread, 8)
    }
    /// The week's case brings its own chart, and the station's chart comes back afterward.
    func testTheEventHasItsOwnChart() {
        Coast.goHome()        // the app these tests run in may have opened a saved event
        let m = GameModel(store: store(), arguments: []); XCTAssertEqual(Art.sheet.height, 6912, accuracy: 2); let depths = Sounding.all.count
        // Every place has its turn within the next weeks, and a test copy can open each.
        var seen = Set<Coast.ID>()
        for w in m.thisWeek..<m.thisWeek + WeeklyEvent.coasts.count {
            m.playEvent(w, isTest: true); let id = WeeklyEvent.on(week: w).coast; XCTAssertEqual(Coast.now.id, id); XCTAssertEqual(m.game!.state.coast, id); seen.insert(id)
            let ours = Fleet.ours; XCTAssertLessThan(ours.paint, max(Fleet.book.paint[ours.model]?.count ?? 1, 1), id.rawValue); XCTAssertNotNil(Fleet.portrait(ours))
            let c = SeaChart.now; XCTAssertEqual(c.width * Viewport.base, Art.sheet.width, accuracy: 3); XCTAssertEqual(c.height * Viewport.base, Art.sheet.height, accuracy: 3)
            XCTAssertEqual(Art.names.count, [.marquette: 7 + 5 + 2][id] ?? Art.names.count); XCTAssertGreaterThan(Art.names.count, 9); XCTAssertGreaterThan(Sounding.all.count, 3000, id.rawValue); XCTAssertNotEqual(Sounding.all.count, depths); XCTAssertFalse(Art.water.isEmpty)
            // The charts print the 50-metre squares of the survey, and the rules keep the average of four. On a steep rock those differ, so a few may be off.
            var off: [String] = []
            for s in Sounding.all.prefix(300) {
                // Positions are kept to a tenth of a point, which can put one just over the edge of the square its depth came from.
                let printed = Double(s.fathoms * 6 + s.feet), near = [(0, 0), (-0.05, -0.05), (0.05, -0.05), (-0.05, 0.05), (0.05, 0.05)].map { x, y in
                    c.depth(Vec(c.corner.x + (s.x + x) / Viewport.base, c.corner.y - (s.y + y) / Viewport.base)) * 3.28084
                }
                let feet = near.min { abs($0 - printed) < abs($1 - printed) }!
                if abs(printed - feet) > max(8, feet * 0.12) { off.append("\(printed) and \(feet)") }
            }
            XCTAssertLessThanOrEqual(off.count, id == .marquette ? 0 : 3, "\(id.rawValue) \(off)")
            for level in [1, 2, 3] {
                let a = Tile.across[level]!
                for x in 0..<Int((Art.sheet.width / a).rounded(.up)) { for y in 0..<Int((Art.sheet.height / a).rounded(.up)) {
                    let t = Tile(level: level, column: x, row: y); XCTAssertTrue(t.name.hasPrefix(Ground.prefix(id))); XCTAssertTrue(t.isDrawn != (Bundle.main.path(forResource: t.name, ofType: "heic") != nil), t.name)
                } }
            }
            finish(m); XCTAssertNil(m.game); XCTAssertEqual(Coast.now.id, .ludington); XCTAssertEqual(Sounding.all.count, depths)
        }
        XCTAssertEqual(seen, Set(WeeklyEvent.coasts))
    }
    /// An ensign doesn't command Little Creek. A tester can try its cases, and nothing of them goes on the record.
    func testTryingALittleCreekCase() {
        Coast.goHome(); let s = store(), m = GameModel(store: s, arguments: [])
        for k in CaseKind.littleCreek {
            m.tryCase(k, at: .littlecreek); XCTAssertTrue(m.isTrial); XCTAssertEqual(m.game?.state.kind, k); XCTAssertEqual(Coast.now.id, .littlecreek); XCTAssertNil(m.eventWeek); XCTAssertFalse(m.canTry, "one at a time")
            XCTAssertEqual(SeaChart.now.width * Viewport.base, Art.sheet.width, accuracy: 3); XCTAssertFalse(Sounding.all.isEmpty)
            m.perform(.launch); let said = m.game!.state.messages, again = GameModel(store: s, arguments: []); XCTAssertTrue(again.isTrial); XCTAssertEqual(again.game?.state.messages, said, "it is still there after the app closes")
            _ = AutoPlay.run(m.game!); m.suspend(); XCTAssertNotNil(m.review, "\(k)"); m.putAwayReview(); XCTAssertNil(m.game); XCTAssertEqual(m.screen, .career(.station)); XCTAssertEqual(Coast.now.id, .ludington)
        }
        XCTAssertTrue(m.career.records.isEmpty); XCTAssertTrue(m.service.marks.isEmpty); XCTAssertEqual(m.status(of: m.thisWeek), .ready); XCTAssertNil(s.loadEvent())
        for x in 0..<13 { for y in 0..<14 { XCTAssertTrue(Tile(coast: .littlecreek, level: 3, column: x, row: y).isThere, "\(x) \(y)") } }
    }
    /// Heather: rank opens the next station, and "Change map symbol when all cases mastered."
    func testPromotionOpensLittleCreek() throws {
        Coast.goHome(); let s = store(), m = GameModel(store: s, arguments: []), bay = Posting.byID(.chesapeake), home = Posting.byID(.ludington)
        func pass(_ k: CaseKind, at c: Coast.ID) { m.newCase(k, at: c); m.file(.sample([(.planning, 40, 50), (.response, 22, 25), (.asking, 23, 25)]), m.game!) }
        for k in CaseKind.allCases.prefix(7) { pass(k, at: .ludington) }
        m.putAwayReview(); m.move(to: bay); XCTAssertEqual(m.service.posting, .ludington, "still an ensign")
        pass(CaseKind.allCases[7], at: .ludington); XCTAssertEqual(m.service.rank, .juniorLieutenant); XCTAssertFalse(m.career.isMastered(home)); m.putAwayReview()
        m.nextCase(); m.move(to: bay); XCTAssertEqual(m.service.posting, .ludington, "the open case comes first"); _ = AutoPlay.run(m.game!); finish(m)
        m.move(to: bay); XCTAssertEqual(m.service.posting, .chesapeake); XCTAssertFalse(m.mayMove)
        // The calls are Little Creek's now, and they count.
        m.nextCase(); XCTAssertEqual(m.game?.state.kind, .crossing); XCTAssertEqual(Coast.now.id, .littlecreek); XCTAssertFalse(m.isTrial); _ = AutoPlay.run(m.game!); finish(m)
        XCTAssertEqual(m.career.records.last?.coast, .littlecreek); XCTAssertEqual(m.career.past(at: .littlecreek).count, 1); XCTAssertNotNil(m.career.passed(bay)); XCTAssertGreaterThanOrEqual(m.career.passed(home)!, 8); XCTAssertNil(m.career.passed(.byID(.guam)))
        // The boat taking on water was passed at Ludington, which says nothing about this station.
        for k in CaseKind.littleCreek { XCTAssertLessThan(m.career.passed(bay)!, 10); XCTAssertFalse(m.career.isMastered(bay)); pass(k, at: .littlecreek) }
        XCTAssertTrue(m.career.isMastered(bay)); XCTAssertTrue(m.stationIsDone); XCTAssertTrue(m.mayMove, "back to what is left at Ludington"); m.putAwayReview()
        let again = GameModel(store: s, arguments: []); XCTAssertEqual(again.service.posting, .chesapeake); XCTAssertTrue(again.career.isMastered(bay)); XCTAssertFalse(again.career.isMastered(home))
        m.move(to: home); XCTAssertEqual(m.service.posting, .ludington); m.nextCase(); XCTAssertTrue(CaseKind.allCases.dropFirst(8).contains(try XCTUnwrap(m.game?.state.kind))); XCTAssertEqual(Coast.now.id, .ludington)
        XCTAssertFalse(m.career.isMastered(.byID(.guam)), "a place with no cases has nothing to pass")
    }
    func testTheEventIsKeptApart() {
        let s = store(), m = GameModel(store: s, arguments: []); m.newCase(); m.perform(.launch); let mine = m.game!.state.messages, d = m.thisWeek
        m.openMenu(); m.playEvent(d); XCTAssertEqual(m.eventWeek, d); XCTAssertNotEqual(m.game!.state.messages, mine); XCTAssertEqual(m.status(of: d), .playing)
        m.perform(.launch); let there = m.game!.state.messages; m.leave()
        // It comes back after the app is closed, and the station's own case still waits.
        let again = GameModel(store: s, arguments: []); XCTAssertEqual(again.eventWeek, d); XCTAssertEqual(again.game!.state.messages, there); XCTAssertTrue(again.careerCaseWaits)
        again.playCareer(); XCTAssertFalse(again.isEvent); XCTAssertEqual(again.game!.state.messages, mine)
        again.playEvent(d); XCTAssertEqual(again.game!.state.messages, there)
        finish(again); XCTAssertEqual(again.screen, .career(.year(EventLog.year(ofWeek: d))), "it shows the new flag"); XCTAssertTrue(again.yearShown!.weeks.contains(d)); XCTAssertTrue(again.hasCase, "back to the station's own case"); XCTAssertEqual(again.game!.state.messages, mine)
        guard case .done(let n) = again.status(of: d) else { return XCTFail("the week is scored") }
        XCTAssertEqual(again.eventLog[d]?.score, n); XCTAssertEqual(again.eventLog.unsent(now: d), n); XCTAssertTrue(again.career.records.isEmpty, "events don't go on the record"); XCTAssertTrue(again.service.marks.isEmpty)
        // One play: not again this week, not after clearing everything.
        again.playEvent(d); XCTAssertFalse(again.isEvent); again.clearEverything(); again.playEvent(d); XCTAssertFalse(again.isEvent)
        XCTAssertFalse(GameModel(store: s, arguments: []).canPlay(d))
    }
    func testPastWeeksAreForPractice() {
        let m = GameModel(store: store(), arguments: []), d = m.thisWeek - 1; XCTAssertFalse(m.canPlay(m.thisWeek + 1))
        m.playEvent(d); XCTAssertEqual(m.play, .event(week: d, isScored: false)); finish(m); XCTAssertNil(m.eventLog[d]); XCTAssertTrue(m.canPlay(d))
    }
    /// Testers can play the week's case as often as they like. It never touches the one scored play.
    func testTestPlaysAreKeptApart() {
        let m = GameModel(store: store(), arguments: []), d = m.thisWeek; XCTAssertTrue(AppInfo.isForTesting)
        for _ in 1...2 { m.playEvent(d, isTest: true); XCTAssertEqual(m.play, .event(week: d, isScored: false)); finish(m); XCTAssertEqual(m.screen, .career(.event)); XCTAssertEqual(m.status(of: d), .ready); XCTAssertNil(m.eventLog.unsent(now: d)) }
        // A test left open doesn't turn into the scored play, and the scored play is never pushed aside.
        m.playEvent(d, isTest: true); m.leave(); m.playEvent(d); XCTAssertEqual(m.play, .event(week: d, isScored: true)); m.perform(.launch); let mine = m.game!.state.messages; m.leave()
        XCTAssertFalse(m.canPractice); m.playEvent(d, isTest: true); m.playEvent(d - 1); m.playEvent(d); XCTAssertEqual(m.game!.state.messages, mine); XCTAssertEqual(m.play, .event(week: d, isScored: true))
        finish(m); XCTAssertEqual(m.eventLog.year(m.thisYear, now: d).weeks, [d]); m.playEvent(d); XCTAssertFalse(m.isEvent); m.playEvent(d, isTest: true); XCTAssertEqual(m.play, .event(week: d, isScored: false), "still open to testers")
    }
    func testEveryFlagHasItsPicture() {
        XCTAssertEqual(YearArt.flags.count, SignalFlag.all.count); XCTAssertEqual(YearArt.flat.count, SignalFlag.all.count)
        let window = CGRect(origin: .zero, size: YearArt.size); for f in YearArt.flags { XCTAssertTrue(window.contains(f.at)) }
        XCTAssertEqual(YearArt.nations.count, 192); for r in ["US", "CA", "JP"] { XCTAssertNotNil(YearArt.masthead(r), r) }; for r in [nil, "AF", "PR", "TW", "001"] as [String?] { XCTAssertNil(YearArt.masthead(r), "the masthead stays empty") }
        // The goals match where the picture's line of flags reaches: the seventeenth is the last one forward of the mast.
        let mast = YearArt.flags[16].at.midY; XCTAssertEqual(YearArt.flags.map(\.at.midY).min()!, mast, accuracy: 25)
        let ship = Art.load("year-ship", "jpg").size; XCTAssertEqual(ship.width / ship.height, YearArt.size.width / YearArt.size.height, accuracy: 0.01)
    }
    func testTheSharedPictureTellsOnlyTheYear() throws {
        let y = EventYear(year: 2027, weeks: Array(0..<14), left: 38), p = YearPicture(year: y, inARow: 5, rank: .juniorLieutenant)
        let i = try XCTUnwrap(UIImage(data: p.jpeg())); XCTAssertEqual(i.size, YearPicture.size)
        XCTAssertTrue(p.words.contains("14 of 40 flags")); XCTAssertTrue(p.words.contains("Victor Sierra: Adrift")); XCTAssertEqual(p.words.contains("http"), AppInfo.gameLink != nil)
        for w in ["Coast Guard", "USCG", "died", "score"] { XCTAssertFalse(p.words.localizedCaseInsensitiveContains(w)) }
        let a = XCTAttachment(image: i); a.lifetime = .keepAlways; add(a)
    }
    /// Heather: "Make updates not clear progress." A file with one part this build can't read keeps the rest, and the file itself.
    func testRankAndEventsSurviveABadPart() throws {
        let s = store(), m = GameModel(store: s, arguments: []); for _ in 1...8 { pass(m) }
        m.readLetter(8); m.playEvent(m.thisWeek); finish(m); let d = m.thisWeek, file = s.folder.appending(path: "career.json"), whole = try String(contentsOf: file, encoding: .utf8)
        XCTAssertEqual(s.loadCareer(), m.career); guard case .done(let n) = m.status(of: d) else { return XCTFail("the week is scored") }
        // The tries can't be read, but the rank can.
        let bad = whole.replacingOccurrences(of: #""tries":["#, with: #""tries":[7,"#); XCTAssertNotEqual(bad, whole); try Data(bad.utf8).write(to: file)
        let hurt = GameModel(store: s, arguments: []); XCTAssertEqual(hurt.service, m.service); XCTAssertEqual(hurt.career.records.count, 8)
        let kept = try XCTUnwrap(FileManager.default.contentsOfDirectory(atPath: s.folder.path).first { $0.hasPrefix("unread-career-") })
        hurt.newCase(); finish(hurt); XCTAssertEqual(hurt.service.marks.count, 9)
        // A later build that can read the copy puts the tries back, and keeps what was played since.
        try Data(whole.utf8).write(to: s.folder.appending(path: kept)); let again = GameModel(store: s, arguments: [])
        XCTAssertEqual(again.eventLog[d]?.score, n); XCTAssertEqual(again.service.marks.count, 9); XCTAssertNil(again.career.unread, "a letter that was read stays read")
    }
    func testAnUnreadableEventIsSetAside() throws {
        let s = store(), m = GameModel(store: s, arguments: []); m.playEvent(m.thisWeek); m.perform(.launch); m.leave(); let calls = m.game!.state.messages, file = s.folder.appending(path: "event.json"), whole = try Data(contentsOf: file)
        try whole.dropLast().write(to: file); XCTAssertNil(GameModel(store: s, arguments: []).game)
        let kept = try XCTUnwrap(FileManager.default.contentsOfDirectory(atPath: s.folder.path).first { $0.hasPrefix("unread-event-") }); try whole.write(to: s.folder.appending(path: kept))
        let again = GameModel(store: s, arguments: []); again.playEvent(again.thisWeek); XCTAssertEqual(again.game!.state.messages, calls)
    }
    /// The lake beyond Ludington, its close harbor and the aircraft's base are not drawn on another coast.
    func testTheEventChartStaysOnItsPaper() {
        let m = GameModel(store: store(), arguments: []), s = CGSize(width: 874, height: 402)
        for w in m.thisWeek..<m.thisWeek + WeeklyEvent.coasts.count {
            m.playEvent(w, isTest: true); let c = SeaChart.now
            for z in [0.001, 1, 90] {
                var v = Viewport(); v.zoom = z; v.settle(s); let a = v.position(.zero, s), b = v.position(CGPoint(x: s.width, y: s.height), s)
                XCTAssertLessThanOrEqual(v.zoom, 5); XCTAssertGreaterThan(a.x, c.corner.x - 1); XCTAssertLessThan(a.y, c.corner.y + 1); XCTAssertLessThan(b.x, c.corner.x + c.width); XCTAssertGreaterThan(b.y, c.corner.y - c.height - 1)
                XCTAssertFalse(Print.rows(v, s).isEmpty && z < 1); XCTAssertEqual(CloseShapes.shown(v.zoom), 0); XCTAssertEqual(WideChart.printed(v.zoom), 1)
            }
            finish(m); XCTAssertEqual(Viewport.closest, 40)
        }
    }
    func testTimeStandsStillOnTheMap() {
        let m = GameModel(store: store(), arguments: []); m.newCase(); m.openMenu(); m.screen = .career(.map)
        m.setRate(.live); XCTAssertEqual(m.rate, .paused); XCTAssertFalse(m.canPutRadioAway)
    }
    /// A link from Game Center opens the event page from anywhere, keeps the open case and never uses up the week's play.
    func testALinkOpensTheEvent() {
        let s = store(), m = GameModel(store: s, arguments: []); XCTAssertFalse(m.center.follow(link: "something else")); XCTAssertEqual(m.screen, .home)
        m.newCase(); m.perform(.launch); let calls = m.game!.state.messages
        for from in [Screen.log, .orders, .settings, .lessons] {
            if from == .lessons { m.continueCase(); m.openLessons() } else { m.screen = from }
            XCTAssertTrue(m.center.follow(link: GameCenter.activity)); XCTAssertEqual(m.screen, .career(.event)); XCTAssertEqual(m.rate, .paused); XCTAssertNil(m.lesson)
        }
        XCTAssertEqual(m.status(of: m.thisWeek), .ready); XCTAssertEqual(m.game?.state.messages, calls); XCTAssertEqual(s.loadCase()?.messages, calls)
        // A link often arrives while the game is coming back from behind another app.
        m.continueCase(); m.leave(); _ = m.center.follow(link: GameCenter.activity); m.resume(); XCTAssertEqual(m.rate, .paused); XCTAssertEqual(m.screen, .career(.event))
        // From a finished case, whose review is put away and stays on the record.
        m.continueCase(); m.suspend(); XCTAssertNotNil(m.review); _ = m.center.follow(link: GameCenter.activity)
        XCTAssertNil(m.review); XCTAssertEqual(m.screen, .career(.event)); XCTAssertEqual(m.career.records.count, 1)
        // While the event itself is being played.
        m.playEvent(m.thisWeek); _ = m.center.follow(link: GameCenter.activity); XCTAssertEqual(m.screen, .career(.event)); XCTAssertEqual(m.status(of: m.thisWeek), .playing)
    }
    func testTheBoardsComeFromTheRecord() {
        let s = store(), m = GameModel(store: s, arguments: []); XCTAssertTrue(m.standings.isEmpty)
        for i in 1...2 { m.newCase(); if i == 2 { m.perform(.launch) }; finish(m); XCTAssertEqual(m.career.records.last?.sent, i - 1) }
        for _ in 1...6 { pass(m) }
        // Each kind counts once, by its best pass.
        let again = GameModel(store: s, arguments: []), best = Dictionary(grouping: m.career.records.filter { $0.score >= ServiceRecord.passScore }) { $0.kind ?? .kayak }.values.map { $0.map(\.score).max()! }
        XCTAssertEqual(again.standings, m.standings); XCTAssertEqual(m.standings[GameCenter.career], (m.service.rank.rawValue + 1) * 100_000 + best.reduce(0, +)); XCTAssertEqual(m.standings[GameCenter.bestYear] != nil, best.count >= 6)
        // Each year has its own season board, and the first is 2027's.
        XCTAssertNil(GameCenter.season(2026)); XCTAssertEqual(GameCenter.season(2027), "com.thermitehash.victorsierra.events2027"); XCTAssertEqual(GameCenter.season(2028), "com.thermitehash.victorsierra.events2028")
        // A test play of the event is not on any board.
        let before = m.standings; m.playEvent(m.thisWeek, isTest: true); finish(m); XCTAssertEqual(m.standings, before)
    }
}
