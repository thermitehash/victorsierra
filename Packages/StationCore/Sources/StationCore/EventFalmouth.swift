import Foundation

// Falmouth, Cornwall: a motorboat is taking on water off the Lizard or Carrick Roads, in a lumpy Channel with a strong tide.
//
// SOURCES. The rescue center at Falmouth answers maydays here and sends helicopters and lifeboats: gov.uk, "Two people rescued from sinking sailing vessel"
// (November 2019), which also gives the aircraft's call sign, Rescue 924, its home, Newquay, and a mayday answered on the radio. Patients go to the Royal Cornwall
// Hospital at Truro: gov.uk, "Dramatic helicopter rescue in Cornwall" (November 2019). Which type flies from Newquay now wasn't found, so the game doesn't name one.
// The boat: Falmouth has a Shannon class lifeboat, number 13-56, since June 2025 (rnli.org, June 22, 2026). The class: 25 knots, 250 nautical miles and a crew of
// six (the same site, lifeboat fleet). The game says "Falmouth lifeboat" and invents the number 13-90.
// Depths: EMODnet Bathymetry. Tides: NOAA STOFS-2D-Global. Weather: ERA5. Lights: see falmouth-marks.json. The roads are drawn by hand from memory (GUESS).
// The name "Falmouth Rescue", the people and all boats in trouble are invented. GUESS: who says what to whom ashore.

extension Coast {
    static let falmouth: Coast = {
        let c = SeaChart.falmouth, e = EventCoast.falmouth
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let lizard = p(49.96028, -5.20222), anthony = p(50.14115, -5.01607)
        // Off the Manacles, off the Lizard, west of it, out in Mount's Bay, off the Dodman, off Mevagissey, in Carrick Roads, and off St Mawes.
        let ways = [e.way[0], p(50.0350, -5.0200), p(49.9350, -5.1900), p(49.9700, -5.3000), p(50.0450, -5.3600), p(50.1900, -4.7900), p(50.2650, -4.7600), p(50.1550, -5.0350), p(50.1480, -5.0240), p(50.1337, -4.9591), p(50.2354, -4.7580)]
        return Coast(id: .falmouth, chart: c, entrance: e.way[0], station: p(50.1535, -5.0600), farLight: lizard, breakwaterLight: anthony,
                     lights: ChartMark.lights(.falmouth, on: c), towers: [p(50.1400, -5.1000), p(50.0300, -5.1200)], waypoints: ways,
                     sites: [p(50.1420, -5.0780), p(50.1210, -5.0950), p(50.1750, -4.9700)], siteOdds: [0, 0, 1, 1, 2], headings: [135, 120, 160, 100, 180, 200],
                     landings: [e.way[0], p(50.2692, -4.7818), p(50.1562, -5.0145)], driveMinutes: [6, 9, 30],             // GUESS
                     // SOURCE: 72 and 230 feet above the water (ibiblio.org/lighthouse). High ground: Pendennis Point, GUESS.
                     farLightFeet: 230, breakwaterFeet: 72, hill: p(50.1472, -5.0478), hillFeet: 200,
                     // Measured roughly on a map (GUESS).
                     fetch: [6, 6, 15, 45, 180, 180, 180, 300, 90, 20, 8, 6],
                     climate: channel, latitude: 50.14, longitude: -5.02,
                     // SOURCE for the way it floods: the fitted currents there. Their long axis runs 103 to 283 degrees. The flood goes up the Channel.
                     tide: Tide("falmouth-tide", on: c, utc: britain), tidePlace: ("the Lizard", p(49.9000, -5.2000)), floodToward: 103,
                     utc: britain, joined: ways.map { a in ways.map { c.isClear(from: a, to: $0) } })
    }()
    static let britain: @Sendable (Int) -> Double = { (4...10).contains($0) ? 1 : 0 }
    /// Surface temperature off Falmouth, °C: mean, spread, lowest and highest. SOURCE: NOAA daily OISST v2.1 (public domain), the cell at 50.125 N 4.875 W, four
    /// days a month from 2016 to 2025. The winds are a GUESS, and events use real days instead.
    private static let channel: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (11.0, 0.5, 9.9, 11.7, 18), (10.3, 0.4, 8.4, 10.9, 17), (10.0, 0.7, 7.8, 11.0, 16), (10.8, 0.7, 9.2, 12.8, 14), (12.7, 1.3, 10.3, 15.2, 13), (15.3, 1.1, 13.5, 17.6, 12),
        (17.0, 1.2, 14.7, 19.9, 12), (17.1, 0.9, 15.3, 19.3, 12), (16.4, 0.9, 14.7, 18.5, 13), (14.9, 0.7, 13.3, 16.1, 16), (13.4, 0.6, 12.4, 14.6, 17), (12.0, 0.5, 11.1, 13.1, 18),
    ]
}

extension EventCoast {
    static let falmouth: EventCoast = {
        let c = SeaChart.falmouth
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        func way(_ l: [(Double, Double)]) -> [Vec] { l.map { p($0.0, $0.1) } }
        // From the hospital west of Truro: to the main road, and down it by Carnon Downs, Perranarworthal and Penryn. Drawn by hand, GUESS.
        let south = [(50.2667, -5.0916), (50.2590, -5.0950), (50.2480, -5.0820), (50.2310, -5.0790), (50.2190, -5.0950), (50.2040, -5.1130), (50.1850, -5.1200), (50.1740, -5.1020)]
        let toTown = south + [(50.1640, -5.0900), (50.1560, -5.0830), (50.1500, -5.0720), (50.1508, -5.0630)]
        return EventCoast(
            waters: "the English Channel off Falmouth",
            way: way([(50.1400, -5.0229), (50.1500, -5.0345), (50.1567, -5.0432), (50.1576, -5.0579), (50.1553, -5.0579)]),
            inside: Box(south: 50.1510, north: 50.1620, west: -5.0800, east: -5.0400), gate: Box(south: 50.1420, north: 50.1620, west: -5.0400, east: -5.0100),
            out: Vec(0, -1),
            marks: [p(50.1400, -5.0229), p(49.96028, -5.20222)], offing: (100...190, [2, 3, 4], 4...9, 3000),
            landings: ["Falmouth lifeboat station", "Mevagissey", "St Mawes"],
            // Ships for the docks, and along the coast a good way out. The middle of the Channel lies off the chart.
            seaway: Seaway(lanes: [(way([(49.7600, -4.9000), (50.1405, -5.0236), (50.1571, -5.0355)]), 16...40, 10), (way([(49.8200, -5.5000), (49.9300, -4.5500)]), 8...22, 13)],
                           ships: ["NORTHERN PETREL", "CELTIC HARRIER", "MAREN VINTER", "ATLAS MERIDIAN", "STRAIT OF LORN"], charters: ["MORVOREN", "BOY TRISTAN", "SILVER DARLING"], yachts: ["TAMSIN", "CURLEW"], months: Set(4...10)),
            ambulance: [way(toTown + [(50.1525, -5.0605)]), way([(50.3390, -4.7930), (50.3200, -4.7950), (50.2990, -4.8020), (50.2800, -4.7930), (50.2700, -4.7880)]), way([(50.2667, -5.0916), (50.2640, -5.0500), (50.2790, -5.0000), (50.2680, -4.9140), (50.2140, -4.9300), (50.1850, -5.0050), (50.1595, -5.0145)])],
            toAirport: way([(50.2640, -5.0900), (50.2667, -5.0916)]),
            airStation: p(50.44083, -4.99528),
            airports: [
                // SOURCE for where patients go: the gov.uk story above. No fuel is counted on there. GUESS.
                Airport(name: "the hospital helipad in Truro", position: p(50.2667, -5.0916), driveMinutes: 2, hasJetFuel: false, hours: [0...24]),
                // A naval air station. Whether it would fuel a visitor isn't published, so it doesn't.
                Airport(name: "Culdrose Airfield", position: p(50.08611, -5.25583), driveMinutes: 9, hasJetFuel: false, hours: [0...24]),
            ],
            // GUESS for the minutes past the hour.
            reports: [WeatherStation(code: "EGDR", name: "Culdrose", latitude: 50.08611, longitude: -5.25583, minutes: [50], hearsThunder: true, isAuto: false, isNearHarbor: false)],
            // The weather radar on the Lizard, at Predannack. GUESS for the height, and the position is from memory.
            radar: RadarSite(code: "PRED", name: "Predannack", latitude: 50.0033, longitude: -5.2225, feet: 330),
            // GUESS, near the published normals.
            airC: [7.3, 7.1, 8.2, 9.8, 12.3, 14.9, 16.7, 16.9, 15.4, 12.7, 10, 8],
            zone: "Lyme Regis to Land's End", towerFaces: [135, 90],
            names: [
                ("the Station Ludington dock", "the lifeboat station"), ("the station dock", "the lifeboat station"), ("Station, five zero zero", "Falmouth Rescue, Falmouth lifeboat"),
                ("Two nine five zero zero", "Falmouth lifeboat"), ("Five zero zero", "Falmouth lifeboat"), ("five zero zero", "Falmouth lifeboat"), ("29500", "13-90"), ("29-foot rescue boat", "Shannon class lifeboat"),
                ("Station Ludington", "Falmouth Rescue"), ("STATION LUDINGTON", "FALMOUTH RESCUE"), ("We hear you, Station!", "We hear you, Falmouth!"),
                ("Mason-Oceana 911", "Ambulance Control"), ("the Mason County Airport", "the hospital helipad in Truro"), ("Mason County Airport", "the hospital helipad in Truro"), ("Air Station Traverse City", "Newquay"), ("Traverse City", "Newquay"),
                ("Rescue six zero three three", "Rescue nine two four"), ("six zero three three", "nine two four"), ("6033", "924"),
                // SOURCE for the name: the Joint Rescue Coordination Centre, which runs the aircraft (gov.uk).
                ("Sector Lake Michigan", "JRCC"), ("Sector", "JRCC"), ("SECTOR", "JRCC"), ("Ludington", "Falmouth"), ("Lake Michigan", "the Channel"),
                ("their county", "the police"), ("the county", "ambulance control"), ("The county", "Ambulance control"), ("County", "Ambulance Control"), ("COUNTY", "AMBULANCE CONTROL"),
                ("the sheriff", "the police"), ("The sheriff", "The police"), ("a deputy", "an officer"), ("the deputy", "the officer"), ("The deputy", "The officer"), ("deputies", "officers"), ("Deputies", "Officers"), ("DEPUTY", "OFFICER"), ("DEPUTIES", "OFFICERS"),
                ("Kestrel", "Guillemot"), ("KESTREL", "GUILLEMOT"), ("Silver Lining", "Sea Spurrey"), ("SILVER LINING", "SEA SPURREY"),
                // SOURCE: the worldwide name for such a message (IMO resolution A.706(17)).
                ("a broadcast notice to mariners", "a navigational warning"), ("the broadcast notice to mariners", "the navigational warning"),
                ("the breakwaters", "the harbor entrance"), ("the north breakwater", "the harbor entrance"), ("the breakwater", "the harbor entrance"),
                ("lake side", "sea side"), ("in the lake", "in the sea"), ("on the lake", "at sea"), ("The lake", "The sea"), ("the lake", "the sea"),
                ("flashlight", "torch"), ("Captain, we", "Skipper, we"), ("yards", "metres"),
                ("harbor", "harbour"), ("Harbor", "Harbour"), ("HARBOR", "HARBOUR"),
            ],
            lists: [
                "launch": ["Gyllyngvase", "Maenporth", "Portscatho"], "mark": ["the harbour entrance", "Lizard Point", "Lizard Point"], "airfield": ["the hospital helipad in Truro", "Newquay"], "hospital": ["Truro"],
                "airport": ["the hospital helipad in Truro", "Culdrose Airfield"], "landing": ["the lifeboat station", "Mevagissey harbour", "St Mawes harbour"],
                "view": ["the lighthouse, it's pretty far off", "the shore, but I can't get any closer", "just water, I can't see the shore"],
                "sees": ["two white towers up on a cliff, a long way off", "two white towers on a cliff, they're pretty close", "a white lighthouse low on the rocks", "some cliffs", "the shore, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
                "seesLate": ["the two towers, far away", "the two towers, they're close", "a lighthouse on the rocks", "cliffs", "the shore", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
                "seesRelay": ["two white towers on a cliff, a long way off", "two white towers on a cliff, close by", "a white lighthouse low on the rocks", "cliffs", "the shore", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
                "cell": ["southeast side of the Falmouth tower", "east side of the Falmouth tower", "southeast side of the St Keverne tower", "east side of the St Keverne tower"],
            ])
    }()
}
