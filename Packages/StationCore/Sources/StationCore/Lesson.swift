import Foundation

/// A short talk by the station's instructor. Lessons are offered inside a real case and are never required.
/// To add one, write it here and record its steps. The screens, the voice and the list pick it up by themselves.
public struct Lesson: Identifiable, Sendable {
    public let id: String, title: String
    /// What the instructor says, one screen at a time. The same words are recorded and shown.
    public let steps: [String]
    /// Published guidance behind it, for docs/SOURCES.md.
    let sources: [String]
    /// The kinds of case it belongs to. Nil means any case with a search in it.
    var kinds: Set<CaseKind>? = nil
    /// How useful it is right now. 0 hides it until the case gives a reason.
    let priority: @Sendable (Game, SearchPlan?) -> Int
    /// The same idea with this case's numbers, written but not spoken. It uses only what the player can already see.
    let here: @Sendable (Game, SearchPlan?) -> String?
    /// For the talks at the world map, which belong to no case: the same idea with this officer's own record.
    var mine: (@Sendable (ServiceRecord) -> String)? = nil

    /// True until it is recorded. Until then it is read, not heard.
    public var isUnvoiced = false

    /// One step as something the radio's speaker can say.
    public func message(_ step: Int) -> Message {
        Message(id: -1 - step, time: 0, speaker: .instructor, line: "lesson", pieces: [Piece(kind: .words, text: steps[step])], quality: 1, lost: [])
    }
    public static func byID(_ id: String) -> Lesson? { (all + career).first { $0.id == id } }

    private static func miles(_ m: Double) -> String { String(format: "%.1f", m / Unit.nm) }

    /// The lesson that explains one search pattern. It plays the first time that pattern is on the chart.
    public static func id(for k: PatternKind) -> String { "kind-\(k.rawValue)" }
    public static let markings = "markings"
    /// The talk about the chart's markings. The kayak's names the kayak; every other case has one of its own.
    public static func markings(for k: CaseKind?) -> String { (k ?? .kayak) == .kayak ? markings : "markings-other" }
    /// Cases with a search to plan. The other two are about who to send.
    static let searches: Set<CaseKind> = [.kayak, .breakwater, .sinking, .overdue, .pier, .floatie, .hoax, .overboard]
    private static let others = searches.subtracting([.kayak])
    private static func about(_ k: PatternKind, _ steps: [String]) -> Lesson {
        Lesson(id: id(for: k), title: k.name, steps: steps, sources: ["SAR guide 070-11"], priority: { _, p in p == nil ? 30 : p!.kind == k ? 52 : 20 }, here: { _, _ in k.use })
    }

    public static let all: [Lesson] = [
        Lesson(id: markings, title: "Reading your search chart", steps: [
            "The red line goes around the water where they probably are. The darker red inside it is more likely still. The small square is our best estimate.",
            "The red circle is where the kayak was found. The blue dashes are the path the boat will take. The blue numbers are the legs, in order. The small black numbers are depth, in fathoms and feet.",
            "Drag the blue ring to move the plan. It catches on the kayak and on the best estimate. Drag any round corner to turn it.",
        ], sources: ["SAR guide 070-11"], kinds: [.kayak], priority: { _, p in p == nil ? 35 : 54 }, here: { g, _ in
            g.likelySize.map { "The red area is about \(miles($0.long)) by \(miles($0.wide)) miles." }
        }),
        about(.victorSierra, [
            "This is a Victor Sierra. The boat runs three triangles that meet at one point. It crosses that point three times.",
            "Use it when the area is small and you trust the position. It covers the middle well. It covers the edges poorly.",
            "The radius is how far each leg goes. The first leg points down the drift. The boat follows a marker buoy, so the pattern drifts as they do.",
            "On the water it is an even star. The water moves, so the chart shows it stretched. After one pass, the boat turns thirty degrees right and runs it again.",
        ]),
        about(.expandingSquare, [
            "This is an expanding square. The boat starts at the center and turns right at every corner. The legs get longer as it works outward.",
            "Use it when they are probably close to one point, but you are not sure. The middle gets searched first.",
            "Lanes is the distance between legs. Size is how far out the square goes. Closer lanes miss less and take longer.",
            "The water moves while the boat searches, so the path slants on the chart. On the water, the lines are straight.",
        ]),
        about(.parallelTrack, [
            "These are parallel tracks. The boat runs long, even lanes, side by side, from one edge to the other.",
            "Use them when the area is large or the position is rough. Every part gets the same coverage.",
            "Set how far apart the lanes are, how long they are, and how wide the whole box is. Point the long side along the drift.",
            "The water moves while the boat searches, so the path slants on the chart. On the water, the lines are straight.",
        ]),
        Lesson(id: "start", title: "Where to start", steps: [
            "Start with the last place we know they were. Note the time. Everything after that is drift.",
            "Wind moves them. Current moves them. Add both to that last place and you have your best estimate. That is the datum. It is the small square on your chart.",
            "An empty kayak rides high. The wind pushes it faster than a person in the water. So the paddler is usually behind it, upwind.",
        ], sources: ["Leeway table", "SAR guide 070-11"], kinds: [.kayak], priority: { _, _ in 60 }, here: { g, _ in
            g.datum.map { "The kayak was found at \(Clock.text(g.kayak.time)). The datum is now \(miles($0.distance(to: g.kayak.position))) miles from there." }
        }),
        // The same two talks for the cases without a kayak. Where the words are the same, so is the recording.
        Lesson(id: "markings-other", title: "Reading your search chart", steps: [
            "The red line goes around the water where they probably are. The darker red inside it is more likely still. The small square is our best estimate.",
            "The red circle is the last place we were given. The blue dashes are the path the boat will take. The blue numbers are the legs, in order. The small black numbers are depth, in fathoms and feet.",
            "Drag the blue ring to move the plan. It catches on the red circle and on the best estimate. Drag any round corner to turn it.",
        ], sources: ["SAR guide 070-11"], kinds: others, priority: { _, p in p == nil ? 35 : 54 }, here: { g, _ in
            g.likelySize.map { "The red area is about \(miles($0.long)) by \(miles($0.wide)) miles." }
        }),
        Lesson(id: "start-other", title: "Where to start", steps: [
            "Start with the last place we know they were. Note the time. Everything after that is drift.",
            "Wind moves them. Current moves them. Add both to that last place and you have your best estimate. That is the datum. It is the small square on your chart.",
            "Know what you are looking for. A sailboat or a raft catches the wind. A person sits low and goes mostly with the water. Each one ends up in a different place.",
        ], sources: ["Leeway table", "SAR guide 070-11"], kinds: others, priority: { _, _ in 60 }, here: { g, _ in
            g.datum.map { "The datum is now \(miles($0.distance(to: g.kayak.position))) miles from the last place you were given." }
        }),
        // One talk for what is special about each newer kind of case.
        Lesson(id: "tow", title: "Tow, or take them off", steps: [
            "Nobody is hurt yet. This is a race with the weather. Ask who else can tow them, and keep your own boat ready.",
            "If no one can reach them within about an hour, or the weather may turn first, send your own boat.",
            "A tow is slow. In rough water, the line can break. The people are still aboard a boat that can't steer.",
            "If the storm will get there first, take the people and leave the boat.",
        ], sources: ["Search and Rescue Manual Addendum 4.1.5.3", "Boat Crew Seamanship Manual, chapter 17"], kinds: [.disabled], priority: { _, _ in 92 }, here: { g, _ in
            guard let s = g.state.story else { return nil }
            return g.clock < s.stormAt ? "The forecast calls for storms. The radar on your chart shows where they are now." : "The storm is here."
        }),
        Lesson(id: "weather", title: "Reading radar and clouds", steps: [
            "Radar shows rain, and nothing else. Blue and green are light. Yellow is heavier, and red is heavy. It can't see fog, and low rain far away can slip under its beam.",
            "One picture tells you where the rain is. Two tell you where it's going. Slide the time back an hour, and watch how far it moves. That is its speed. Then work out when it reaches your people.",
            "The clouds come from a satellite. By day it sees them from above. At night it sees heat, and fog is about as warm as the water. So at night, fog hardly shows.",
            "An airport report is what the instruments saw there, at that minute. Look first at the cloud base, and how far they could see. Low cloud or fog can keep an aircraft from landing. Compare two reports.",
        ], sources: ["NOAA JetStream, Reflectivity", "NEXRAD Technical Information", "CIMSS Satellite Blog, fog at night", "Federal Meteorological Handbook No. 1"], kinds: Set(CaseKind.allCases), priority: { g, _ in
            switch g.sky.scene { case .line, .lowCloud: 80; default: 15 }
        }, here: { g, _ in "The newest radar picture is from \(Clock.text(g.skyView.time(.radar, at: g.clock))). It is always a few minutes old." }, isUnvoiced: true),
        Lesson(id: "barbs", title: "Reading wind and sea marks", steps: [
            "While the weather is on your chart, the depths make way for the wind. Each mark stands in the water, and its tail points to where the wind comes from.",
            "Count the lines on the tail. A short one is 5 knots, a long one is 10, and a solid flag is 50. Add them up. A ring means almost no wind.",
            "The other key shows how high the waves are, in feet. Both maps are estimates, and a little old. Waves need time to build, so look at the wind first.",
        ], sources: ["National Weather Service, wind barbs", "NOAA Real-Time Mesoscale Analysis", "Geoscientific Model Development 17, 1023, Great Lakes waves"], kinds: Set(CaseKind.allCases), priority: { _, _ in 14 }, here: { g, _ in
            "The newest wind map is from \(Clock.text(g.skyView.windTime(at: g.clock)))."
        }, isUnvoiced: true),
        .aircraft, .together, .scene,
        Lesson(id: "throw", title: "Reach, throw, row, go", steps: [
            "Someone in cold, rough water may have only minutes before they can't swim. So the help that is closest comes first.",
            "Reach with a pole. Throw something that floats. Then send a boat. Going in after them comes last, and only for trained swimmers.",
            "Something to hold on to buys more time than anything else. Send a boat and people on foot together. You don't know who will get there first.",
        ], sources: ["Reach, Throw, Row, Go: Michigan boating course", "Search and Rescue Manual Addendum, cold water notes"], kinds: [.breakwater], priority: { _, _ in 92 }, here: { g, _ in
            g.state.story?.hasRing == true ? "They have hold of the life ring." : "It's \(Int(((g.clock - g.state.opened) / 60).rounded())) minutes since the call."
        }),
        Lesson(id: "sinking", title: "When the radio is failing", steps: [
            "The radio could go at any moment. Ask for the position first. Then how many people, and life jackets. Then the raft.",
            "A raft sits high and catches the wind. A person sits low and goes mostly with the water. They start together and end up far apart.",
            "So they need two searches. Look for one, then the other. Your orders let you change which.",
        ], sources: ["Leeway table", "Search and Rescue Manual Addendum, table H-3"], kinds: [.sinking], priority: { _, _ in 92 }, here: { g, _ in
            g.state.story.map { $0.lostTouch == nil ? "They are still on the radio." : "The plan is for \(g.state.sought == .raft ? "the raft" : "the person in the water")." }
        }),
        Lesson(id: "overdue", title: "Looking for an overdue boat", steps: [
            "Overdue means late. It doesn't always mean lost. Ask first. Did they leave? When? Where else could they have stopped?",
            "Every answer makes the search smaller. The harbor they left can help. So can a phone tower, or another ship that passed them.",
            "Then send what covers the most water. A helicopter sees much farther than a boat. Your boat goes once it has somewhere to go.",
        ], sources: ["Search and Rescue Manual Addendum, overdue cases and sweep width tables"], kinds: [.overdue], priority: { _, _ in 92 }, here: { g, _ in
            g.likelySize.map { "The likely area is about \(miles($0.long)) by \(miles($0.wide)) miles." }
        }),
        Lesson(id: "ice", title: "People adrift on ice", steps: [
            "Ask for a helicopter first. Ask even if you aren't sure you need it. The ice can break up at any time.",
            "Keep them together, away from the edge. The gap grows while they think about it. In water this cold, arms and legs stop working in minutes.",
            "A crew on foot can reach them while the ice is close. An airboat can go farther. Past that, only the helicopter can.",
        ], sources: ["Search and Rescue Manual Addendum 4.9 and cold water notes"], kinds: [.ice], priority: { _, _ in 92 }, here: { g, _ in
            g.state.story.map { $0.remaining == 1 ? "One person is still on the ice." : "\($0.remaining) people are still on the ice." }
        }),
        Lesson(id: "tug", title: "A doctor on the radio", steps: [
            "Ask about the patient first. Age, what hurts, when it started, and whether they are awake. A flight surgeon needs all of it to decide.",
            "A hoist is dangerous for a sick person. If the doctor says no, bring them in by water.",
            "For a hoist, the tug slows down with the wind on the port bow. That holds the deck steady and gives the pilot a clear view.",
            "Check the airport before you pick one. Low cloud can close it while they are in the air.",
        ], sources: ["First District check sheet K-7", "Helicopter evacuation checklist, National Ag Safety Database"], kinds: [.tug], priority: { _, _ in 92 }, here: { g, _ in
            g.more.advice.map { $0 ? "The flight surgeon recommends a medevac." : "The flight surgeon doesn't want a hoist." } ?? "The flight surgeon hasn't been asked yet, or hasn't answered."
        }),
        Lesson(id: "pier", title: "Counting by name", steps: [
            "People in the water count wrong. They are cold, it's dark, and they forget the crew. A number is only a guess until someone checks it.",
            "Have them say every name out loud. Then ask the owner how many went out.",
            "In thick fog, ears beat eyes. The crew stops the engines and listens. People on the breakwater can listen too.",
        ], sources: ["First District check sheet K-14"], kinds: [.pier], priority: { _, _ in 92 }, here: { g, _ in
            g.more.countKnown ? "You know how many were aboard." : "Nobody has checked the count yet."
        }),
        Lesson(id: "floatie", title: "Rafts and offshore wind", steps: [
            "A beach raft has nothing under the water to hold it. An offshore wind takes it straight out, faster than anyone can swim.",
            "Near the beach the water looks flat, because the land blocks the wind. Farther out, the waves are bigger.",
            "If they come off it, the raft leaves them behind. Then they are back along the way it came, upwind.",
        ], sources: ["Leeway table"], kinds: [.floatie], priority: { _, _ in 92 }, here: { g, _ in
            "The wind is \(g.conditions.wind). It blows from the land."
        }),
        Lesson(id: "fire", title: "Fire on a boat", steps: [
            "Life jackets come first. They may have only a moment before they have to jump.",
            "Ask where the fire is. If it is shut in below, the bow is safer than the water. If it is spreading, they should leave together, on the upwind side.",
            "Another boat is often the closest help. Send the mayday relay early.",
            "Smoke hurts people hours later. Everyone gets checked, even the ones who feel fine.",
        ], sources: ["First District check sheet K-8", "Boating Magazine, boat fires"], kinds: [.fire], priority: { _, _ in 92 }, here: { g, _ in
            g.more.inWater == nil ? "They are still aboard, as far as you know." : "They are in the water."
        }),
        Lesson(id: "hoax", title: "When a mayday goes quiet", steps: [
            "One call, no name and no position. It could be a false call. It could also be all the radio had left. Treat it as real.",
            "One bearing gives you a direction, not a distance. A radio on shore looks the same as a boat far out behind it.",
            "So check both ends. Send a boat, play the call back, and ask County what is on shore along the line.",
        ], sources: ["First District check sheet K-5", "Rescue 21 published accuracy"], kinds: [.hoax], priority: { _, _ in 92 }, here: { g, _ in
            "You have \(g.bearings.count) bearing\(g.bearings.count == 1 ? "" : "s"), all from one tower."
        }),
        Lesson(id: "overboard", title: "Searching a line", steps: [
            "Nobody saw them fall. They could be anywhere the ship has been since they were last seen. That makes a line, not a circle.",
            "Ask when they were last seen, and for the ship's track. The two together give you both ends of the line.",
            "The ship is already there. Turn it back along its own track, with lookouts and lights. Then send what covers the most water.",
        ], sources: ["First District check sheet K-11", "Search and Rescue Manual Addendum, trackline patterns"], kinds: [.overboard], priority: { _, _ in 92 }, here: { g, _ in
            g.likelySize.map { "The likely area is about \(miles($0.long)) by \(miles($0.wide)) miles." }
        }),
        Lesson(id: "datum", title: "What is a datum?", steps: [
            "Datum means the most likely place they are right now, after correcting for drift. On your chart, it is the small square.",
            "We start at the last place we trust, then add the drift since then. Wind and current keep moving them. So the datum keeps moving too.",
            "It is an estimate, not a sighting. They could be anywhere in the red area. The more time goes by, the less sure we are, and the wider we search.",
        ], sources: ["Auxiliary search and rescue fundamentals 013-07"], priority: { _, _ in 56 }, here: { g, _ in
            g.datum.map { let c = Clock.coordinate($0); return "At \(Clock.text(g.clock)) the datum is \(c.0) \(Clock.sides.0), \(c.1) \(Clock.sides.1)." } ?? "There is no datum right now. The likely area may be ashore."
        }),
        Lesson(id: "pattern", title: "Which pattern to use", steps: [
            "Small area, good position. Use a Victor Sierra. It crosses the center three times. That is where they are most likely to be.",
            "Small area, some doubt. Use an expanding square. It starts at the center and works outward.",
            "Large area, rough position. Use parallel tracks. The lanes are even. Every part of the area gets the same coverage.",
        ], sources: ["SAR guide 070-11"], priority: { _, p in p == nil ? 50 : 55 }, here: { g, _ in
            g.likelySize.map { "The likely area is about \(miles($0.long)) by \(miles($0.wide)) miles." }
        }),
        Lesson(id: "lanes", title: "How far apart to search", steps: [
            "A head in the water is small. The strip your crew can cover in one pass is the sweep width. Wind, waves and darkness make it narrower.",
            "Close lanes miss less, but cover less water. Wide lanes cover more water, and miss more. You are choosing between the two.",
            "Each extra pass over the same water adds less than the one before. After two or three passes, move to new water.",
        ], sources: ["Search theory report ADA397065"], priority: { _, p in p.map { $0.kind == .victorSierra ? 40 : 58 } ?? 45 }, here: { g, p in
            "The sweep width is about \(String(format: "%.2f", g.sweepWidth / Unit.nm)) miles right now." + (p.map { $0.kind == .victorSierra ? "" : " Your lanes are \(String(format: "%.2f", $0.spacing / Unit.nm)) miles apart." } ?? "")
        }),
        Lesson(id: "again", title: "Searching again", steps: [
            "You searched and found nothing. That is still information. They are less likely to be in that water. The best place to look has moved.",
            "Searched does not mean empty. A boat can pass close to a person and not see them.",
        ], sources: ["SAR guide 070-11", "Search theory report ADA397065"], priority: { g, _ in g.state.track.isEmpty ? 0 : 80 }, here: { g, _ in
            "The hatching is thinner where the boat has already looked."
        }),
        Lesson(id: "resume", title: "Resume, or a new plan", steps: [
            "Before the crew left the pattern, they marked where they were. So they can go back to that spot and carry on, and no water is missed.",
            "Resume when nothing has changed. They were only gone a few minutes, and what they found tells you nothing new.",
            "Send a new plan when you have learned something. A find is a new place, with a new time. Work out the drift from there, and your best estimate moves.",
            "Time matters too. The old pattern drifts along with them, but every hour makes us less sure. If a lot of time has gone by, look at the red area again first.",
        ], sources: ["SAR guide 070-11, page 15", "IAMSAR Manual volume II, 5.9.1"], priority: { g, _ in g.canResume ? 96 : 0 }, here: { g, _ in
            g.leftSearch.map { s in "They left leg \(s.leg) of \(s.legs) at \(Clock.text(s.time))." + (s.moved.map { " The best estimate is now \(miles($0)) miles from the middle of that search." } ?? "") }
        }, isUnvoiced: true),
        Lesson(id: "next", title: "After the Victor Sierra", steps: [
            "After two passes, search wider. An expanding square works out from the marker buoy. Parallel tracks cover a bigger box evenly.",
        ], sources: ["Sidmouth Lifeboat procedure 57.5.4"], priority: { g, _ in g.state.boat.saidNext ? 90 : 0 }, here: { g, _ in
            g.likelySize.map { "The red area is about \(miles($0.long)) by \(miles($0.wide)) miles." }
        }),
        Lesson(id: "phone", title: "Reading a phone location", steps: [
            "Some phones send a position. Some only give us the tower that took the call. A tower can mean miles of water.",
            "If the report says within fifty yards, think of a circle, not a point. About nine times in ten, the phone was inside it.",
            "Check the time on it. They have been drifting since then. The circle gets bigger, and it moves with the wind and current.",
        ], sources: ["47 CFR 9.10"], priority: { g, _ in g.phoneAreas.isEmpty ? 0 : 70 }, here: { g, _ in
            g.phoneAreas.last.map { $0.toward == nil ? "The last position is \(Int(((g.clock - $0.time) / 60).rounded())) minutes old." : "So far you only have the side of a tower." }
        }),
        Lesson(id: "sights", title: "Using what they can see", steps: [
            "In the water, your eyes are about a foot up. A low beach is out of sight in a few miles. A tall lighthouse is not.",
            "What they can see tells you roughly how close they are. What they cannot see helps too.",
            "People who are cold and scared make mistakes. Check what they say against everything else you know.",
        ], sources: ["Coast Pilot 6", "Horizon distance formula"], priority: { g, _ in g.state.evidence.contains { if case .sees = $0 { true } else { false } } ? 65 : 0 }, here: { _, _ in
            "Big Sable Light stands 106 feet above the water. The breakwater light stands 55."
        }),
        Lesson(id: "bearings", title: "Radio bearings", steps: [
            "Our towers can tell which direction a radio call came from. One tower gives you one line. They are somewhere along it.",
            "Two towers give you two lines. Start where they cross.",
            "Every bearing is off by a few degrees. The farther out they are, the bigger that error is. A longer call gives a better line.",
        ], sources: ["Rescue 21 published accuracy"], priority: { g, _ in g.bearings.isEmpty ? 0 : 68 }, here: { g, _ in "You have \(g.bearings.count) bearing\(g.bearings.count == 1 ? "" : "s")." }),
        .fuel,
    ]
    private static func career(_ id: String, _ title: String, _ steps: [String], _ sources: [String], _ mine: @escaping @Sendable (ServiceRecord) -> String) -> Lesson {
        Lesson(id: "career-" + id, title: title, steps: steps, sources: sources, priority: { _, _ in 0 }, here: { _, _ in nil }, mine: mine, isUnvoiced: true)
    }
    /// What the instructor explains at the world map. Not recorded yet, so these are read.
    public static let career: [Lesson] = [
        career("boards", "How you get promoted", [
            "Every finished case goes on your record. If you don't pass one, that kind of case comes again. Once you have passed eight, the first promotion board meets.",
            "The board reads your decisions, not luck or how a case ended. It looks at every case, failed ones too. One failed try is how anyone learns. Failing the same kind again, or repeating a mistake, counts against you.",
            "If the answer is no, its letter tells you why. It names one or two kinds of case to pass again, and then the board meets again.",
            "Each rank takes longer than the last: two years for lieutenant, then three, four and four. Six passed cases make a year. The first board asks if you are fully qualified. Every later one wants the best qualified.",
        ], ["14 U.S.C. 2113, 2116 and 2121", "Rank.swift, marked there as guesses"]) { r in
            guard let n = r.casesToBoard else { return "You hold the highest rank in the game." }
            return "Your next board meets when you have passed \(n) more case\(n == 1 ? "" : "s")." + (r.waitsForStations ? " That takes new stations, in a later version." : "")
        },
        career("insignia", "Reading rank insignia", [
            "One gold bar is an ensign. One silver bar is a lieutenant, junior grade. Two silver bars are a lieutenant.",
            "A gold oak leaf is a lieutenant commander. A silver oak leaf is a commander. A silver eagle is a captain.",
            "Notice that silver ranks above gold. It's true of the bars, and it's true of the oak leaves.",
        ], ["Uniform Regulations COMDTINST M1020.6", "Navy Uniform Regulations article 4103"]) { r in "You wear \(r.rank == .lieutenant ? "" : "the ")\(r.rank.insignia.replacingOccurrences(of: "one ", with: "")): \(r.rank.name.lowercased())." },
        career("postings", "Choosing where you serve", [
            "Every symbol on the map is a place you could command. Tap one to see what it has and what it needs. The pale ones need a higher rank.",
            "When you are promoted, or have passed every case at your station, you can ask for any posting your rank opens. You can also stay.",
            "A blue ring fills as you pass a station's cases. When every one is passed, it turns gold.",
        ], ["Posting.swift", "When you may move is a choice, in Rank.swift"]) { r in "You command \(Posting.byID(r.posting).name)." },
        career("event", "The week's event", [
            "Each week there is an event somewhere you don't command. It is one case, and everyone gets the same one.",
            "You play it once. You can leave and come back to it until the week ends. After that, you can replay the case for practice.",
            "Events don't count for promotion. They compare your decisions with other players on the same case, in the same weather.",
        ], ["WeeklyEvent.swift"]) { _ in "This week's event is marked on the map in its own color." },
    ]
    public func note(_ r: ServiceRecord) -> String? { mine?(r) }
}

extension Game {
    /// Lessons that fit this moment, most useful first. Ones already heard drop to the end.
    public func lessons(for plan: SearchPlan? = nil, heard: Set<String> = []) -> [Lesson] {
        let kind = state.kind ?? .kayak
        return Lesson.all.filter { ($0.kinds ?? Lesson.searches).contains(kind) }.map { ($0, $0.priority(self, plan)) }.filter { $0.1 > 0 }
            .sorted { (heard.contains($0.0.id) ? 0 : 1, $0.1) > (heard.contains($1.0.id) ? 0 : 1, $1.1) }.map(\.0)
    }
    public func note(_ l: Lesson, for plan: SearchPlan? = nil) -> String? { l.here(self, plan) }
    /// How wide a strip one pass covers now, for what is known about the life jacket.
    public var sweepWidth: Double {
        if state.story != nil { return sweepWidth(at: state.clock) }
        let known = state.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j ? 1.0 : 0.0 } else { nil } }.last ?? 0.5
        return Spotting.sweepWidth(state.weather, state.clock, lifeJacket: known)
    }
}
