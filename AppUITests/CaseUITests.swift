import XCTest

final class CaseUITests: XCTestCase {
    /// REPLY stays dark until the caller has said everything.
    @MainActor private func waitUntilTheyFinish(_ reply: XCUIElement) {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: reply)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: 60), .completed, "REPLY comes on after the call")
    }
    /// Play the opening the way a person would: take the call, launch, plan, send.
    @MainActor func testPlayTheOpening() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh"]; app.launch()
        let primary = app.buttons["primary"], secondary = app.buttons["secondary"], go = app.buttons["go"].firstMatch, back = app.buttons["back"].firstMatch
        XCTAssertTrue(go.waitForExistence(timeout: 20)); XCTAssertEqual(go.label, "NEW CASE"); XCTAssertFalse(primary.exists, "the menu has no radio"); go.tap()
        // A first-time player sees the controls on one page. BACK leads to the menu, and START to the first call.
        XCTAssertTrue(app.descendants(matching: .any)["howTo"].firstMatch.waitForExistence(timeout: 5)); back.tap(); XCTAssertTrue(app.buttons["menu-map"].waitForExistence(timeout: 5)); go.tap()
        XCTAssertTrue(app.descendants(matching: .any)["howTo"].firstMatch.waitForExistence(timeout: 5)); XCTAssertEqual(go.label, "START"); go.tap(); XCTAssertTrue(primary.waitForExistence(timeout: 5))
        waitUntilTheyFinish(primary); primary.tap()                        // REPLY, ask about the kayak
        // Touched where it is drawn: on a slow simulator XCTest can call a key in plain view "not hittable".
        let first = app.buttons["reply0"].firstMatch; XCTAssertTrue(first.waitForExistence(timeout: 5)); first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        // The skipper answers seconds later, and a call closes the orders page, so pause first. An order starts the clock again.
        app.buttons["time0"].tap(); secondary.tap()
        // Touched where it is drawn, for the same reason. If anything covered it, the launch below would never be heard.
        let launch = app.buttons["order-launch"].firstMatch; XCTAssertTrue(launch.waitForExistence(timeout: 5)); launch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        // With recordings, an order waits its turn behind the calls before it.
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Launch for a possible person'")).firstMatch.waitForExistence(timeout: 60) || app.otherElements.containing(NSPredicate(format: "label CONTAINS 'Launch for a possible person'")).firstMatch.exists)
        // Run fast until the boat is outside and asks for a plan.
        let order = app.buttons["order-search"]; var ready = false
        for _ in 0..<30 where !ready {
            // The case runs at real time while a call is read out, whatever the speed, so give the calls time to finish.
            app.buttons["time2"].tap(); app.buttons["time2"].tap(); sleep(8)
            // Pause first: a radio call closes the orders page, and at speed one can land between looking and tapping.
            app.buttons["time0"].tap()
            secondary.tap(); ready = order.waitForExistence(timeout: 2) && order.isEnabled
            if !ready { secondary.tap() }        // ORDERS again closes the list
        }
        XCTAssertTrue(ready); order.tap()
        // The instructor explains the markings and each pattern the first time. SKIP goes back to the plan.
        func skipTalk() { XCTAssertTrue(app.staticTexts["lessonText"].waitForExistence(timeout: 5) || app.descendants(matching: .any)["lessonText"].firstMatch.exists); XCTAssertEqual(back.label, "SKIP"); back.tap() }
        skipTalk(); XCTAssertTrue(app.descendants(matching: .any)["onScene"].firstMatch.waitForExistence(timeout: 5))
        var met: Set<String> = [app.buttons["Victor Sierra"].firstMatch.isSelected ? "Victor Sierra" : app.buttons["Parallel tracks"].firstMatch.isSelected ? "Parallel tracks" : "Expanding square"]
        // Every plan control, up and down, for every pattern.
        for pattern in ["Expanding square", "Parallel tracks", "Victor Sierra"] {
            app.buttons[pattern].firstMatch.tap(); if met.insert(pattern).inserted { skipTalk() }
            for name in ["RADIUS", "LANES", "SIZE", "LONG", "WIDE", "FIRST LEG"] {
                let s = app.descendants(matching: .any)["step-\(name)"].firstMatch
                guard s.exists else { continue }
                for x in [0.92, 0.92, 0.08] { s.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap() }
            }
            XCTAssertTrue(app.descendants(matching: .any)["step-FIRST LEG"].firstMatch.exists, pattern)
        }
        app.buttons["useAdvice"].firstMatch.tap(); XCTAssertEqual(app.state, .runningForeground)
        XCTAssertEqual([primary.label, secondary.label], ["REPLY", "ORDERS"], "the big keys never change")
        go.tap()         // SEND
        XCTAssertTrue(app.buttons["secondary"].waitForExistence(timeout: 5)); XCTAssertEqual(secondary.label, "ORDERS")
        // Put the radio away and bring it back. Pause first, because a question on the radio closes the orders page.
        app.buttons["time0"].tap(); app.buttons["radio"].tap(); app.buttons["recenter"].tap()
        // Asking whether a key past the edge can be tapped is itself an error, so look at where it is.
        XCTAssertTrue(!secondary.exists || secondary.frame.minX >= app.frame.maxX, "the radio is off the screen")
        app.buttons["radio"].tap(); XCTAssertTrue(secondary.waitForExistence(timeout: 5))
        // Touch the key where it is drawn and look for the page. XCTest's own "hittable" can stay false here for 10 seconds while a touch works.
        secondary.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'order-'")).firstMatch.waitForExistence(timeout: 5), "ORDERS can be tapped again")
        // Leave and come back: the case is still there.
        app.terminate(); app.launchArguments = []; app.launch()
        XCTAssertTrue(go.waitForExistence(timeout: 20)); XCTAssertEqual(go.label, "CONTINUE")
    }
    /// The radar, the clouds and the airports, from the key on the chart to the report itself.
    @MainActor func testWeatherOnTheChart() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh", "-scene", "case-disabled"]; app.launch()
        let key = app.buttons["weather-layers"], radar = app.buttons["radar"], clouds = app.buttons["clouds"], legend = app.descendants(matching: .any)["weather-legend"].firstMatch
        XCTAssertTrue(key.waitForExistence(timeout: 20)); XCTAssertFalse(radar.exists); key.tap()
        XCTAssertTrue(radar.waitForExistence(timeout: 5)); XCTAssertFalse(legend.exists)
        radar.tap(); XCTAssertTrue(legend.waitForExistence(timeout: 5)); XCTAssertTrue(radar.isSelected); clouds.tap(); XCTAssertTrue(clouds.isSelected)
        let time = app.sliders["sky-time"], play = app.buttons["sky-play"]; XCTAssertTrue(time.waitForExistence(timeout: 5)); time.adjust(toNormalizedSliderPosition: 0.3)
        XCTAssertTrue((time.value as? String ?? "").contains("minutes ago"), "\(time.value ?? "")"); play.tap(); play.tap()
        let wind = app.buttons["wind"], seas = app.buttons["seas"]; XCTAssertTrue(wind.isSelected); seas.tap(); XCTAssertTrue(seas.isSelected); XCTAssertFalse(wind.isSelected); XCTAssertTrue(legend.label.contains("SEAS"), legend.label); wind.tap(); XCTAssertTrue(wind.isSelected)
        radar.tap(); clouds.tap(); XCTAssertFalse(wind.exists); XCTAssertTrue(legend.waitForNonExistence(timeout: 5))
        app.buttons["forecast"].tap()
        let page = app.scrollViews["weather"].firstMatch; XCTAssertTrue(page.waitForExistence(timeout: 5)); page.swipeUp(); page.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["metar-KLDM"].firstMatch.waitForExistence(timeout: 5))
    }
    /// The signs that point to boats out of view, on the real screen: clear of every key and of the radio.
    @MainActor func testTheSignsAtTheEdgeAreClearOfTheKeys() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh", "-scene", "case-overboard-air", "-zoom", "8"]; app.launch()
        let signs = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'edge-'"))
        XCTAssertTrue(signs.firstMatch.waitForExistence(timeout: 30))
        func check(_ step: String) {
            let keys = ["radio", "recenter", "weather-layers", "instructor", "radar", "clouds", "forecast", "wind", "seas", "reply", "orders", "pause"].map { app.buttons[$0] }.filter(\.exists).map(\.frame)
            XCTAssertGreaterThanOrEqual(keys.count, 4, step)
            for a in signs.allElementsBoundByIndex.map(\.frame) { XCTAssertTrue(app.frame.contains(a), step); for k in keys { XCTAssertFalse(a.intersects(k), "\(step): \(a) \(k)") } }
            let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "edge signs, \(step)"; shot.lifetime = .keepAlways; add(shot)
        }
        check("as it opens"); app.buttons["weather-layers"].tap(); check("weather keys open"); app.buttons["radar"].tap(); check("radar on")
    }
    /// Finish a case, look it up in the record, start another kind, and answer its first call.
    @MainActor func testPickAnotherKindOfCase() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh", "-scene", "review"]; app.launch()
        let go = app.buttons["go"].firstMatch, primary = app.buttons["primary"], secondary = app.buttons["secondary"]
        XCTAssertTrue(go.waitForExistence(timeout: 60)); XCTAssertEqual(go.label, "FINISH"); go.tap()
        // The station comes next, not the menu. The case just played has its name and level, and the others are a mystery.
        let first = app.buttons["tile-1"].firstMatch, second = app.descendants(matching: .any)["tile-2"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5)); XCTAssertEqual(go.label, "NEXT CASE"); XCTAssertTrue(first.label.hasPrefix("Empty kayak adrift. ") && first.label.contains(" of 4. "), first.label); XCTAssertEqual(second.label, "Case 2. Not played yet")
        let fleet = app.buttons["assets"].firstMatch; XCTAssertEqual(fleet.label, "5 boats, 1 aircraft"); fleet.tap()
        XCTAssertTrue(app.descendants(matching: .any)["asset-boat1"].firstMatch.waitForExistence(timeout: 5)); app.buttons["back"].firstMatch.tap(); XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap(); XCTAssertTrue(app.descendants(matching: .any)["past"].firstMatch.waitForExistence(timeout: 5)); app.buttons["back"].firstMatch.tap(); XCTAssertTrue(first.waitForExistence(timeout: 5))
        app.buttons["back"].firstMatch.tap()
        // The finished case opens from the record. Its radio log is not kept.
        let back = app.buttons["back"].firstMatch, service = app.buttons["menu-service"], map = app.buttons["menu-map"], past = app.buttons["cases"]
        XCTAssertTrue(map.waitForExistence(timeout: 5)); XCTAssertEqual(go.label, "YOUR STATION")
        // The world map has the whole screen, with the instructor in its corner. A place opens beside it, and every BACK leads to the menu.
        map.tap(); XCTAssertTrue(app.buttons["world-instructor"].firstMatch.waitForExistence(timeout: 5)); XCTAssertFalse(primary.exists)
        app.buttons["posting-ludington"].firstMatch.tap(); XCTAssertTrue(app.descendants(matching: .any)["posting-says"].firstMatch.waitForExistence(timeout: 5)); back.tap()
        XCTAssertTrue(app.buttons["world-instructor"].firstMatch.waitForExistence(timeout: 5)); back.tap(); XCTAssertTrue(service.waitForExistence(timeout: 5))
        // Finished cases are in the service record.
        service.tap(); XCTAssertTrue(past.waitForExistence(timeout: 5)); for _ in 0..<6 where !past.isHittable { app.swipeUp() }
        past.tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'past-'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5)); row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["past"].firstMatch.waitForExistence(timeout: 5)); XCTAssertFalse(app.buttons["pastCalls"].exists)
        back.tap(); XCTAssertTrue(row.waitForExistence(timeout: 5)); back.tap()
        XCTAssertTrue(past.waitForExistence(timeout: 5)); back.tap(); XCTAssertTrue(service.waitForExistence(timeout: 5))
        // Testers can pick a kind in SETTINGS.
        app.buttons["menu-settings"].tap()
        let pick = app.buttons["pickCase"]; XCTAssertTrue(pick.waitForExistence(timeout: 5)); pick.tap()
        XCTAssertTrue(app.buttons["case-disabled"].waitForExistence(timeout: 5)); app.buttons["case-disabled"].tap()
        XCTAssertTrue(primary.waitForExistence(timeout: 5)); waitUntilTheyFinish(primary); app.buttons["time0"].tap(); XCTAssertTrue(primary.isEnabled); primary.tap()
        XCTAssertTrue(app.buttons["reply0"].firstMatch.waitForExistence(timeout: 5)); app.buttons["reply0"].firstMatch.tap()
        app.buttons["time0"].tap(); secondary.tap()
        XCTAssertTrue(app.buttons["order-towboat"].waitForExistence(timeout: 5)); XCTAssertFalse(app.buttons["order-forecast"].exists); app.buttons["order-towboat"].tap(); XCTAssertEqual(app.state, .runningForeground)
    }
    /// Heather, December 29: coming back from another app must not leave the case stopped.
    @MainActor func testTheCaseGoesOnAfterAnotherApp() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh"]; app.launch()
        let go = app.buttons["go"].firstMatch, live = app.buttons["time1"]
        XCTAssertTrue(go.waitForExistence(timeout: 20)); go.tap(); XCTAssertTrue(app.descendants(matching: .any)["howTo"].firstMatch.waitForExistence(timeout: 5)); go.tap()          // NEW CASE
        XCTAssertTrue(live.waitForExistence(timeout: 5)); XCTAssertTrue(live.isSelected); sleep(4)       // part of the first call
        XCUIDevice.shared.press(.home); XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10)); sleep(3)
        app.activate(); XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10)); XCTAssertTrue(live.waitForExistence(timeout: 5)); XCTAssertTrue(live.isSelected, "still live"); sleep(3)
        app.buttons["time0"].tap(); XCUIDevice.shared.press(.home); XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate(); XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10)); XCTAssertTrue(app.buttons["time0"].waitForExistence(timeout: 5)); XCTAssertTrue(app.buttons["time0"].isSelected, "the player paused it")
    }
    /// Heather, December 29: "Clicking the volume and squelch knobs on radio should do something."
    @MainActor func testTheKnobsAnswerATap() {
        let app = XCUIApplication(); app.launchArguments = ["-fresh", "-slowknob"]        // the setting stays 20 seconds, not 4, because a slow machine needs longer than 4 to read it
        app.launch()
        let go = app.buttons["go"].firstMatch; XCTAssertTrue(go.waitForExistence(timeout: 20)); go.tap(); XCTAssertTrue(app.descendants(matching: .any)["howTo"].firstMatch.waitForExistence(timeout: 5)); go.tap()          // the radio is only in a case
        let readout = app.descendants(matching: .any)["knobReadout"].firstMatch
        for (name, first, plus) in [("volume", "8 of 10", "9 of 10"), ("squelch", "3 of 10", "4 of 10")] {
            let knob = app.descendants(matching: .any)["knob-\(name)"].firstMatch
            XCTAssertTrue(knob.waitForExistence(timeout: 20)); knob.tap()
            XCTAssertTrue(readout.waitForExistence(timeout: 3)); XCTAssertTrue((readout.value as? String ?? "").hasPrefix(first), "\(String(describing: readout.value))")
            app.buttons["knob-plus"].tap(); XCTAssertTrue((readout.value as? String ?? "").hasPrefix(plus), "\(String(describing: readout.value))")
        }
        XCTAssertTrue(readout.waitForNonExistence(timeout: 40), "it goes away by itself")
        let knob = app.descendants(matching: .any)["knob-volume"].firstMatch
        knob.tap(); XCTAssertTrue(readout.waitForExistence(timeout: 3)); knob.tap(); XCTAssertTrue(readout.waitForNonExistence(timeout: 8), "a second tap puts it away")
    }
    /// Heather, December 30: "It keeps knocking me back down." New calls leave the log alone while the player reads further up.
    @MainActor func testNewCallsLeaveTheLogWhereItIs() throws {
        let app = XCUIApplication(); app.launchArguments = ["-fresh", "-scene", "transit"]; app.launch()        // paused, with the boat about to arrive
        let log = app.scrollViews["log"].firstMatch, key = app.buttons["newCalls"], pause = app.buttons["time0"], fast = app.buttons["time2"]
        XCTAssertTrue(log.waitForExistence(timeout: 60)); XCTAssertFalse(key.exists, "at the end there is nothing to go to")
        func isInSight(_ e: XCUIElement) -> Bool { e.exists && log.frame.insetBy(dx: 0, dy: 5).intersects(e.frame) }
        func drag(from a: Double, to b: Double) { log.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: a)).press(forDuration: 0.05, thenDragTo: log.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: b)), withVelocity: .default, thenHoldForDuration: 0.2) }
        // A drag starts above the key, which would take the touch. How far it glides differs, so the call to watch is whichever one is in sight.
        func readUp() throws -> XCUIElement {
            for _ in 0..<3 { drag(from: 0.2, to: 0.85) }; sleep(1); XCTAssertTrue(key.exists)
            let call = try XCTUnwrap(log.staticTexts.allElementsBoundByIndex.first { isInSight($0) }).label
            return log.staticTexts.matching(NSPredicate(format: "label == %@", call)).firstMatch
        }
        let old = try readUp(), y = old.frame.minY; XCTAssertEqual(key.label, "LATEST")
        fast.tap(); let new = expectation(for: NSPredicate(format: "label CONTAINS 'NEW CALL'"), evaluatedWith: key); wait(for: [new], timeout: 180)
        sleep(6); pause.tap(); XCTAssertEqual(old.frame.minY, y, accuracy: 1, "the log moved")
        // The key goes to the end, and so does a finger. Either way the log follows the calls again.
        key.tap(); XCTAssertTrue(key.waitForNonExistence(timeout: 5)); sleep(1); XCTAssertFalse(isInSight(old))
        let again = try readUp(); for _ in 0..<30 where key.exists { drag(from: 0.6, to: 0.05) }
        XCTAssertFalse(key.exists); XCTAssertFalse(isInSight(again))
    }
}
