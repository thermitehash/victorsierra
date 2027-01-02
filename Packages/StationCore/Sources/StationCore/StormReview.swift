import Foundation

extension StormGame {
    /// How the decisions are graded, out of 100. Nothing here looks at lives: nobody could have saved the Aiden Marsh, and losing a rescuer neither adds nor takes away.
    /// What counts there is the order that risked them.
    public var review: Review? {
        guard let end = state.closed else { return nil }
        let g = state.given; var items: [Review.Item] = []
        func t(_ o: StormOrder) -> Double? { g[o.rawValue] }
        /// Full marks up to `a` minutes after `from`, none after `b`.
        func part(_ t: Double?, from: Double, _ a: Double, _ b: Double, _ most: Double) -> Double { t.map { most * min(max((b - ($0 - from) / 60) / (b - a), 0), 1) } ?? 0 }
        func add(_ title: String, _ note: String, _ p: Double, _ of: Int) { items.append(.init(title: title, note: note, points: min(max(Int(p.rounded()), 0), of), outOf: of)) }
        func list(_ a: [String]) -> String { a.count < 2 ? a.first ?? "" : a.dropLast().joined(separator: ", ") + " and " + a.last! }
        let lost = Self.cutAt, distress = Self.maydayAt

        // 1. The first call
        let air = [t(.plane), t(.helo1)].compactMap { $0 }.min(), early = air.map { $0 < distress } == true, alone = [(t(.watch), "ask the ship behind them to keep watch"), (t(.panAll), "tell other ships")].filter { $0.0 == nil }.map(\.1)
        add("Acting on the first call", (early ? "You launched an aircraft before the Mayday." : "Water coming in, in that sea, was reason enough to launch an aircraft at the first call.") + (alone.isEmpty ? " You had other ships watching, too." : " You didn't \(list(alone))."),
            part(air, from: Self.opens, 8, 40, 10) + part(t(.watch), from: Self.opens, 6, 40, 5) + part(t(.panAll), from: Self.opens, 8, 22, 3), 18)
        // 2. The calls
        let quick = g["lateMayday"] == nil
        add("Answering the distress calls", (quick ? "You answered the Mayday." : "You left the Mayday, and your radio watch had to answer it.") + (t(.relay) == nil ? " You never relayed it to other ships." : " You relayed it to other ships\(t(.relay)! - distress > 360 ? ", but late" : "")."), (quick ? 5 : 0) + part(t(.relay), from: distress, 4, 30, 7), 12)
        // 3. Help
        let asks: [(StormOrder, Double, Double, Double, String)] = [(.plane, 10, 150, 5, "the plane"), (.helo1, 15, 150, 4, "the searchlight helicopter"), (.helo2, 30, 180, 3, "the second helicopter"), (.canada, 40, 240, 4, "Canada"), (.ships, 40, 240, 4, "the ships at anchor"), (.woodrush, 40, 300, 3, "the Woodrush")]
        let more: [(StormOrder, Double, Double, Double, String)] = [(.tolliverBack, 280, 480, 2, "the Warren Tolliver"), (.guardPlane, 240, 780, 1.5, "the Air National Guard"), (.eastPlane, 240, 780, 1.5, "Elizabeth City"), (.naugatuck, 480, 900, 1, "the Naugatuck")]
        let never = (asks + more).filter { t($0.0) == nil }.map(\.4), late = asks.filter { a in t(a.0).map { ($0 - distress) / 60 > (a.1 + a.2) / 2 } == true }.map(\.4)
        add("Getting help moving", (never.isEmpty ? "You asked everyone who could come." : "You never asked \(list(never)).") + (late.isEmpty ? "" : " You were slow to ask \(list(late)). All of them take a long time to get there, so ask early and all at once."), (asks + more).reduce(0) { $0 + part(t($1.0), from: distress, $1.1, $1.2, $1.3) }, 29)
        // 4. The rescuers
        let n = { (u: StormUnit) in self.state.pressed.filter { $0 == u.rawValue }.count }, sent = state.crews[.lifeboat]!.isOrdered
        var notes: [String] = []
        if sent { notes.append("You ordered the Grand Marais lifeboat out after its station advised against it twice. An inquiry follows an order like that.") } else if n(.lifeboat) > 0 { notes.append("You pressed Grand Marais to launch a boat that couldn't live in that sea.") }
        if n(.naugatuck) > 0 { notes.append("You pressed the Naugatuck to go past its wind limit.") }
        if n(.ship2) + n(.ship3) > 0 { notes.append("You pressed a captain who had already decided for the crew.") }
        add("Protecting the rescuers", notes.isEmpty ? "You kept small boats in, and took each captain's decision as final." : notes.joined(separator: " "), sent ? 0 : 15 - Double(n(.lifeboat)) * 6 - Double(n(.naugatuck)) * 4 - Double(n(.ship2) + n(.ship3)) * 3, 15)
        // 5. The search
        let share = state.worthOf > 0 ? state.worth / state.worthOf : 0, percent = Int((covered * 100).rounded())
        add("Planning the search", state.worthOf == 0 ? "Nobody had searched any water when you stopped." : "Over the whole search, your areas were worth \(Int((share * 100).rounded()))% of the best ones. " + (share > 0.75 ? "You kept them over the drifting water." : "Everything afloat was moving the whole time. Work out the drift again every few hours, and move the areas with it."), share / 0.9 * 16, 16)
        // 6. The end
        let daylight = state.searched.reduce(0.0) { $0 + stride(from: $1.from, to: $1.to, by: 300).filter { $0 > 86400 && !StormWeather.isDark($0) }.reduce(0.0) { s, _ in s + 1.0 / 12 } }
        let isLate = end > 86400 + 12 * 3600, isThorough = covered > 0.8
        add("Ending the search", state.wasStopped ? "You never ended it, so the rescue center did, three days later." : end < 86400 + StormWeather.firstLight ? "You stopped during the first night. Nobody can search that water well in the dark." : "You stopped with about \(percent)% of the likely water searched." + (isLate && isThorough ? " By then nobody could have lived in that water." : " There was still reason to look."),
            state.wasStopped ? (isThorough ? 6 : 3) : end < 86400 + StormWeather.firstLight ? 0 : (isLate ? 4 : 1) + (isThorough ? 4 : covered * 4) + min(daylight / 8, 1) * 2, 10)
        return Review(items: items, accounts: accounts)
    }
    /// What became of everyone who was asked.
    var accounts: [Review.Account] {
        StormUnit.allCases.compactMap { u in
            let c = state.crews[u]!; guard c.isOrdered || [.ship3, .lifeboat].contains(u) && state.given[u == .ship3 ? "ships" : "lifeboat"] != nil else { return nil }
            let found = state.finds.contains { $0.by == u }, hours = state.searched.filter { $0.unit == u }.reduce(0) { $0 + $1.to - $1.from } / 3600
            let what = c.phase == .out && u == .lifeboat ? "Went over in the harbor mouth. Three of the crew got ashore, and one did not." : u == .ship3 ? "Declined to go out. That was the captain's to decide." : u == .lifeboat ? "Stayed in." : u == .ship2 ? (hours > 0 || c.phase == .out ? "Went out, and turned back in the heavy seas." : "Was on the way.")
                : hours > 0 ? "Searched for \(Int(hours.rounded())) hour\(Int(hours.rounded()) == 1 ? "" : "s")." + (found ? " Found wreckage." : "") : "Hadn't reached the scene."
            return .init(who: name(u), what: what)
        }
    }
}
