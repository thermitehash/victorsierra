import Foundation

// Auckland, New Zealand: a motorboat's engine is dead out on the Hauraki Gulf, and a front is coming.
//
// SOURCES. The Police Maritime Unit works from the Marine Rescue Centre at Mechanics Bay, and covers the Hauraki Gulf and the Firth of Thames (nzsar.govt.nz, "Tāmaki
// Makaurau Police Maritime Unit"). Its 18.5-metre launch is Deodar III, and the police call it Deodar (police.govt.nz, December 16, 2026: a charter boat taking on
// water off Stanley Point, where the harbourmaster's crew came to help too). 25 knots in service and about 400 miles: its builder's page. The rescue helicopters are
// two AW169s that can winch, at Ardmore, and cruise at 135 knots (northernrescue.org.nz). Nationally, aircraft are sent by the Rescue Coordination Centre New Zealand.
// Depths: GEBCO 2024. Tides: NOAA STOFS-2D-Global. Weather: ERA5. Lights: see auckland-marks.json. The roads are drawn by hand from memory (GUESS).
// The names "Auckland Rescue" and "Rescue One", the people and all boats in trouble are invented. GUESS: that the launch tows, and who says what to whom ashore.

extension Coast {
    static let auckland: Coast = {
        let c = SeaChart.auckland, e = EventCoast.auckland
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let tiritiri = p(-36.6055, 174.8975), bean = p(-36.8333, 174.8317)
        // Up the Rangitoto Channel, off Whangaparāoa, past Tiritiri Matangi, off Kawau, north of Waiheke and round its end, the Coromandel side, and the harbor.
        let ways = [e.way[0], p(-36.7881, 174.8107), p(-36.7200, 174.8500), p(-36.6400, 174.8200), p(-36.5800, 174.9300), p(-36.4800, 174.9200), p(-36.7100, 175.0300), p(-36.7000, 175.2200), p(-36.6000, 175.3300), e.way[1], p(-36.7998, 174.9241), p(-36.7786, 174.9807)]
        return Coast(id: .auckland, chart: c, entrance: e.way[0], station: p(-36.8470, 174.7870), farLight: tiritiri, breakwaterLight: bean,
                     lights: ChartMark.lights(.auckland, on: c), towers: [p(-36.7900, 174.7600), p(-36.8000, 175.0700)], waypoints: ways,
                     sites: [p(-36.7870, 174.7740), p(-36.7200, 174.7480), p(-36.6300, 174.7600)], siteOdds: [0, 0, 1, 1, 2], headings: [30, 45, 60, 20, 75, 0],
                     landings: [e.way[0], p(-36.6288, 174.7866), p(-36.7795, 174.9835)], driveMinutes: [5, 11, 7],        // GUESS
                     // SOURCE: 300 and 50 feet above the water (ibiblio.org/lighthouse). High ground: North Head, GUESS.
                     farLightFeet: 300, breakwaterFeet: 50, hill: p(-36.8275, 174.8110), hillFeet: 200,
                     // Measured roughly on a map (GUESS).
                     fetch: [150, 120, 50, 45, 40, 45, 20, 10, 10, 15, 20, 60],
                     climate: gulf, latitude: -36.84, longitude: 174.79,
                     // SOURCE for the way it floods: the fitted currents there, whose long axis runs 151 to 331 degrees. The flood goes in to the harbor.
                     tide: Tide("auckland-tide", on: c, utc: newZealand), tidePlace: ("Rangitoto Channel", p(-36.7900, 174.8100)), floodToward: 151,
                     utc: newZealand, joined: ways.map { a in ways.map { c.isClear(from: a, to: $0) } })
    }()
    static let newZealand: @Sendable (Int) -> Double = { (4...9).contains($0) ? 12 : 13 }
    /// Surface temperature in the Hauraki Gulf, °C: mean, spread, lowest and highest. SOURCE: NOAA daily OISST v2.1 (public domain), the cell at 36.625 S 174.875 E,
    /// four days a month from 2016 to 2025. The winds are a GUESS, and events use real days instead.
    private static let gulf: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (21.2, 1.2, 18.9, 23.2, 12), (22.0, 0.7, 20.3, 23.3, 12), (21.4, 0.7, 19.9, 22.6, 12), (20.1, 0.8, 18.6, 22.2, 12), (18.3, 0.8, 16.5, 19.9, 13), (16.3, 0.6, 15.0, 17.7, 14),
        (14.9, 0.5, 13.7, 15.9, 14), (14.3, 0.4, 13.7, 15.2, 14), (14.7, 0.5, 13.8, 15.8, 15), (16.0, 0.7, 14.8, 17.8, 15), (18.0, 1.1, 16.3, 21.2, 14), (20.1, 1.1, 17.9, 22.0, 13),
    ]
}

extension EventCoast {
    static let auckland: EventCoast = {
        let c = SeaChart.auckland
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        func way(_ l: [(Double, Double)]) -> [Vec] { l.map { p($0.0, $0.1) } }
        return EventCoast(
            waters: "the Hauraki Gulf off Auckland",
            way: way([(-36.8220, 174.8304), (-36.8310, 174.8220), (-36.8407, 174.8085), (-36.8405, 174.7950), (-36.8430, 174.7894)]),
            inside: Box(south: -36.8500, north: -36.8350, west: 174.7600, east: 174.8100), gate: Box(south: -36.8500, north: -36.8250, west: 174.8100, east: 174.8400),
            out: Vec(0, 1),
            marks: [p(-36.8220, 174.8304), p(-36.6055, 174.8975)], offing: (5...50, [0, 1, 2], 9...19, 2500),
            landings: ["Mechanics Bay", "Gulf Harbour", "Matiatia"],
            // Ships for the port from the north and by the Colville Channel.
            seaway: Seaway(lanes: [(way([(-36.3500, 175.1300), (-36.4502, 175.1002), (-36.7912, 174.8107), (-36.8227, 174.8304), (-36.8407, 174.8085), (-36.8385, 174.7799)]), 7...18, 12),
                                   (way([(-36.5900, 175.5000), (-36.6140, 175.4300), (-36.6905, 174.9117), (-36.7881, 174.8107), (-36.8236, 174.8304), (-36.8407, 174.8079), (-36.8385, 174.7799)]), 18...40, 12)],
                           ships: ["SOUTHERN HARRIER", "PACIFIC TOTARA", "TASMAN MERIDIAN", "KOWHAI TRADER", "CAPE SOLITUDE"], charters: ["KINGFISH KATE", "GULF SEEKER", "SNAPPER JACK"], yachts: ["WANDERING ALBATROSS", "TIDE SONG"], months: Set([10, 11, 12, 1, 2, 3, 4, 5])),
            hasTug: true,
            // From Auckland City Hospital down to the waterfront, by the motorway to Gulf Harbour, and from Ostend on Waiheke. Drawn by hand, GUESS.
            ambulance: [way([(-36.8605, 174.7700), (-36.8560, 174.7730), (-36.8510, 174.7800), (-36.8480, 174.7860)]),
                        way([(-36.7810, 174.7560), (-36.7500, 174.7150), (-36.7000, 174.6950), (-36.6500, 174.6800), (-36.6200, 174.6900), (-36.6330, 174.7400), (-36.6240, 174.7850)]),
                        way([(-36.7960, 175.0470), (-36.7850, 175.0200), (-36.7830, 175.0050), (-36.7800, 174.9920)])],
            toAirport: way([(-36.8600, 174.7690), (-36.8605, 174.7700)]),
            airStation: p(-37.02972, 174.97333),
            airports: [
                // GUESS that no fuel can be had there.
                Airport(name: "the Auckland hospital helipad", position: p(-36.8605, 174.7700), driveMinutes: 2, hasJetFuel: false, hours: [0...24]),
                // SOURCE: Aeronautical Information Publication, NZNE, page 52: Jet A1 by swipecard, and a curfew from 2230. GUESS that it ends at 6.
                Airport(name: "North Shore Airport", position: p(-36.65667, 174.65528), driveMinutes: 8, hasJetFuel: true, hours: [6...22.5]),
            ],
            // Every half hour. GUESS for the minutes.
            reports: [WeatherStation(code: "NZAA", name: "Auckland Airport", latitude: -37.00806, longitude: 174.79167, minutes: [0, 30], hearsThunder: true, isAuto: false, isNearHarbor: false)],
            // The weather radar near Warkworth. GUESS for its height and place, from memory.
            radar: RadarSite(code: "AKL", name: "Warkworth", latitude: -36.3083, longitude: 174.7333, feet: 1430),
            // GUESS, near the published normals.
            airC: [20.1, 20.6, 19.2, 16.8, 14.3, 12.1, 11.2, 11.6, 12.9, 14.4, 16, 18.5],
            zone: "Hauraki Gulf", towerFaces: [45, 90],
            names: [
                (" north, {lon:#} west", " south, {lon:#} east"),
                ("the Station Ludington dock", "the Mechanics Bay dock"), ("the station dock", "the Mechanics Bay dock"), ("Station, five zero zero", "Auckland Rescue, Deodar"),
                ("Two nine five zero zero", "Deodar"), ("Five zero zero", "Deodar"), ("five zero zero", "Deodar"), ("29500", "DEODAR III"), ("29-foot rescue boat", "18-metre police launch"),
                ("Station Ludington", "Auckland Rescue"), ("STATION LUDINGTON", "AUCKLAND RESCUE"), ("We hear you, Station!", "We hear you, Auckland!"),
                ("Mason-Oceana 911", "Police North Comms"), ("Mason County Airport", "the Auckland hospital helipad"), ("Air Station Traverse City", "Ardmore"), ("Traverse City", "Ardmore"),
                ("Rescue six zero three three", "Rescue One"), ("six zero three three", "One"), ("6033", "1"),
                ("Sector Lake Michigan", "Rescue Coordination Centre"), ("Sector", "Rescue Coordination Centre"), ("SECTOR", "RCC NZ"), ("this is the tug Lake Runner", "this is the tug Gulf Runner"), ("Lake Runner", "Gulf Runner"), ("LAKE RUNNER", "GULF RUNNER"),
                ("Ludington", "Auckland"), ("Lake Michigan", "the Hauraki Gulf"),
                ("their county", "the police"), ("the county", "North Comms"), ("The county", "North Comms"), ("County", "North Comms"), ("COUNTY", "NORTH COMMS"),
                ("25-foot sheriff's boat", "Harbourmaster's boat"), ("The sheriff's boat", "The harbourmaster's boat"), ("the sheriff's boat", "the harbourmaster's boat"), ("Marine Patrol", "Harbourmaster"), ("MARINE PATROL", "HARBOURMASTER"),
                ("the sheriff", "the harbourmaster"), ("a deputy", "an officer"), ("the deputy", "the officer"), ("The deputy", "The officer"), ("deputies", "officers"), ("Deputies", "Officers"), ("DEPUTY", "OFFICER"), ("DEPUTIES", "OFFICERS"),
                ("Kestrel", "Tui"), ("KESTREL", "TUI"), ("Lazy Daze", "Salty Dog"), ("LAZY DAZE", "SALTY DOG"),
                ("A line of thunderstorms is crossing the lake", "A strong front is crossing the gulf"), ("with west winds above thirty knots and seas building past six feet", "with winds above twenty-five knots and seas building"),
                ("The storm is on you now. West winds above thirty knots for the next several hours.", "The front has reached you. Expect strong winds and rough seas."),
                ("a broadcast notice to mariners", "a navigational warning"), ("the broadcast notice to mariners", "the navigational warning"),
                ("the breakwaters", "the harbor entrance"), ("the north breakwater", "the harbor entrance"), ("the breakwater", "the harbor entrance"),
                ("in the lake", "in the gulf"), ("on the lake", "on the gulf"), ("The lake", "The gulf"), ("the lake", "the gulf"),
                ("flashlight", "torch"), ("yards", "metres"),
                ("harbor", "harbour"), ("Harbor", "Harbour"), ("HARBOR", "HARBOUR"),
            ],
            lists: [
                "launch": ["Takapuna", "Long Bay", "Gulf Harbour"], "mark": ["the harbour entrance", "Tiritiri Matangi", "Tiritiri Matangi"], "airfield": ["the Auckland hospital helipad", "Ardmore"], "hospital": ["Auckland"],
                "airport": ["the Auckland hospital helipad", "North Shore Airport"], "landing": ["the Mechanics Bay dock", "Gulf Harbour", "Matiatia on Waiheke"],
                "view": ["the lighthouse, it's pretty far off", "the shore, but I can't get any closer", "just water, I can't see the shore"],
                "sees": ["a white lighthouse on top of an island, a long way off", "a white lighthouse on an island, it's pretty close", "a white tower with red stripes in the water", "a big dark cone-shaped island", "the shore, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
                "seesLate": ["the lighthouse, far away", "the lighthouse, it's close", "a striped tower in the water", "a big dark island", "the shore", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
                "seesRelay": ["a white lighthouse on an island, a long way off", "a white lighthouse on an island, close by", "a white tower with red stripes, standing in the water", "a big dark cone-shaped island", "the shore", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
                "cell": ["northeast side of the Takapuna tower", "east side of the Takapuna tower", "northeast side of the Waiheke tower", "east side of the Waiheke tower"],
            ])
    }()
}
