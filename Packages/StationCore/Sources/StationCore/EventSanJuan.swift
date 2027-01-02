import Foundation

// San Juan, Puerto Rico: someone is swept off the rocks below the old fort, with the trade wind piling the ocean up against them.
//
// SOURCES. Station, command, police and 911: news releases about rescues off San Juan (news.uscg.mil articles 4258324 and 4438081): a 911 operator calls
// Sector San Juan, the station sends a 33-foot Special Purpose Craft, Air Station Borinquen an MH-60T, and the San Juan maritime police unit helps.
// Harbor, light, wind and current: United States Coast Pilot 5, chapter 13. Depths: NOAA BlueTopo. Roads: USGS National Transportation Dataset, Puerto Rico,
// 12 February 2026 (public domain). Airports: airnav.com, TJIG and TJSJ. All names of private boats are invented, and so is the number 33190.
// GUESS: which dock the station's boat uses, the bends of the way in, and where the ambulance and the police start from.

extension Coast {
    static let sanjuan: Coast = {
        let c = SeaChart.sanjuan, e = EventCoast.sanjuan
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        let light = p(18.4710, -66.1236), point = p(18.4718, -66.12557)
        // Off Isla de Cabras, off Punta Salinas, off Condado, off Boca de Cangrejos, and inside the harbor.
        let ways = [e.way[0], p(18.4850, -66.1480), p(18.4900, -66.2000), p(18.4760, -66.0850), p(18.4760, -65.9900), e.way[1], p(18.4565, -66.1144)]
        return Coast(id: .sanjuan, chart: c, entrance: e.way[0], station: p(18.4609, -66.1166), farLight: light, breakwaterLight: point,
                     lights: ChartMark.lights(.sanjuan, on: c), towers: [p(18.4560, -66.0760), p(18.4420, -66.1600)], waypoints: ways,
                     sites: [p(18.4590, -66.0700), p(18.4600, -66.0600), p(18.4560, -66.0380)], siteOdds: [0, 0, 1, 1, 2], headings: [0, 20, 340, 45, 320, 300],
                     // The dock, the ship piers of Old San Juan and Cataño across the bay. GUESS that people are brought to these. The drives are by the roads below.
                     landings: [e.way[0], p(18.4615, -66.1085), p(18.4448, -66.1200)], driveMinutes: [5, 4, 7],
                     // SOURCE: the light stands 169 feet above the water (Light List, volume 3). High ground: the old city, GUESS.
                     farLightFeet: 169, breakwaterFeet: 10, hill: p(18.4668, -66.1170), hillFeet: 130,
                     // Measured roughly on a map (GUESS). The ocean is counted as 300 km.
                     fetch: [300, 300, 300, 300, 60, 8, 6, 6, 8, 60, 300, 300],
                     climate: atlantic, latitude: 18.47, longitude: -66.12, utc: { _ in -4 }, joined: ways.map { a in ways.map { c.isClear(from: a, to: $0) } })
    }()
    /// Surface temperature off San Juan, °C: mean, spread, lowest and highest. SOURCE: NOAA daily OISST v2.1 (public domain), the cell at 18.625 N 66.125 W, four
    /// days a month from 2016 to 2025. The winds are a GUESS, and events use real days instead.
    private static let atlantic: [(mean: Double, sd: Double, low: Double, high: Double, windKnots: Double)] = [
        (27.0, 0.3, 26.4, 27.8, 14), (26.7, 0.3, 26.1, 27.4, 14), (26.6, 0.4, 26.1, 27.5, 13), (27.0, 0.4, 26.3, 27.9, 13), (27.6, 0.6, 26.6, 29.1, 13), (28.3, 0.5, 27.6, 29.7, 14),
        (28.6, 0.4, 27.8, 29.5, 15), (29.0, 0.4, 28.4, 29.8, 13), (29.5, 0.5, 28.1, 30.5, 11), (29.4, 0.6, 28.2, 30.8, 10), (28.8, 0.4, 27.9, 29.8, 12), (27.9, 0.4, 26.9, 29.0, 14),
    ]
}

extension EventCoast {
    static let sanjuan: EventCoast = {
        let c = SeaChart.sanjuan
        func p(_ a: Double, _ b: Double) -> Vec { c.position(latitude: a, longitude: b) }
        func way(_ l: [(Double, Double)]) -> [Vec] { l.map { p($0.0, $0.1) } }
        let paseo = [(18.46690, -66.11925), (18.46670, -66.12200), (18.46770, -66.12370), (18.46950, -66.12470), (18.47160, -66.12510), (18.47180, -66.12557)]
        let fromAshford = [(18.45474, -66.06511), (18.45481, -66.06575), (18.45414, -66.06926), (18.45435, -66.07056), (18.45380, -66.07063), (18.45341, -66.07279), (18.45324, -66.07290), (18.45352, -66.07358), (18.45334, -66.07372), (18.45429, -66.07709)]
        let toOldCity = fromAshford + [(18.45493, -66.07807), (18.45620, -66.07943), (18.45677, -66.08044), (18.45822, -66.08589), (18.45871, -66.08625), (18.46054, -66.08660), (18.46101, -66.08694), (18.46123, -66.08734), (18.46172, -66.08892), (18.46289, -66.09479), (18.46294, -66.09885), (18.46345, -66.10162), (18.46464, -66.10382), (18.46514, -66.10568), (18.46497, -66.10620), (18.46394, -66.10687), (18.46378, -66.10716)]
        return EventCoast(
            waters: "the Atlantic off San Juan",
            way: way([(18.4755, -66.1285), (18.4690, -66.1278), (18.4630, -66.1230), (18.4598, -66.1205), (18.4597, -66.1180)]),
            inside: Box(south: 18.4560, north: 18.4650, west: -66.1250, east: -66.1060), gate: Box(south: 18.4650, north: 18.4722, west: -66.1320, east: -66.1240),
            out: Vec(0, 1),
            // The rocks turn a corner at the point. The ocean breaks on the side that runs east by south, and the other faces the channel, where the survey shows
            // the rocks reaching farther out.
            beside: { light, along, out in out >= 0 ? light + Vec.polar(112, along) + Vec.polar(22, out + 20) : light + Vec.polar(174, along) + Vec.polar(264, 25 - out * 0.7) },
            marks: [p(18.4755, -66.1285), p(18.4710, -66.1236)], landings: ["Station San Juan", "Old San Juan piers", "Cataño"],
            // Ships for the cargo docks, for the old city's piers, and past the island.
            seaway: Seaway(lanes: [(way([(18.700, -66.160), (18.4732, -66.1282), (18.4633, -66.1244), (18.4475, -66.1087), (18.4331, -66.1078), (18.4318, -66.1025), (18.4336, -66.0997)]), 9...26, 11),
                                   (way([(18.700, -66.100), (18.4732, -66.1282), (18.4615, -66.1229), (18.4565, -66.1144), (18.4606, -66.1101)]), 16...40, 11),
                                   (way([(18.620, -66.350), (18.600, -65.850)]), 10...30, 14)],
                           ships: ["ATLANTIC HARRIER", "CAPE TALISMAN", "CORAL MONARCH", "GULF ORIOLE", "ISLA VERACRUZ", "CARIBE PIONEER"], charters: ["DOÑA MARINA", "PESCA BUENA", "TRADE WIND"], yachts: ["SALT MARSH", "LUNA LLENA"], months: Set(1...12)),
            // From the hospital on Ashford Avenue in Condado.
            ambulance: [way(toOldCity + [(18.46400, -66.11141), (18.46335, -66.11395), (18.46357, -66.11433), (18.46329, -66.11557), (18.46090, -66.11672)]), way(toOldCity + [(18.46380, -66.10850)]),
                        way(fromAshford.dropLast(2) + [(18.45164, -66.07403), (18.45079, -66.07443), (18.44651, -66.07712), (18.44416, -66.07824), (18.42389, -66.09677), (18.42171, -66.09831), (18.41935, -66.09941), (18.41799, -66.10029), (18.41730, -66.10385), (18.41770, -66.10685), (18.41807, -66.10766), (18.41871, -66.10847), (18.42102, -66.11004), (18.42553, -66.11174), (18.42683, -66.11258), (18.42797, -66.11371), (18.42845, -66.11313), (18.42868, -66.11313), (18.44188, -66.11851), (18.44235, -66.11723), (18.44299, -66.11641)])],
            toAirport: way(fromAshford.dropLast(2) + [(18.45326, -66.07374), (18.45389, -66.07644), (18.45429, -66.07736), (18.45614, -66.07955), (18.45671, -66.08062), (18.45780, -66.08505), (18.45743, -66.08634), (18.45767, -66.08659), (18.45747, -66.08714), (18.45713, -66.08768), (18.45627, -66.08845), (18.45720, -66.08987), (18.45670, -66.09354), (18.45362, -66.09655), (18.45486, -66.09808), (18.45552, -66.09767), (18.45588, -66.09860)]),
            siteRoads: way([(18.45800, -66.07400), (18.45500, -66.06400), (18.45100, -66.03900)]), beaches: way([(18.46499, -66.11219), (18.45474, -66.06511), (18.45100, -66.03900)]),
            // By car to the old city gate, and on foot along the walk below the walls. The walk is drawn roughly, because the road data has no path there. GUESS.
            toBreakwater: (way([(18.46499, -66.11219), (18.46386, -66.11572), (18.46393, -66.11632), (18.46411, -66.11643), (18.46395, -66.11768), (18.46644, -66.11830), (18.46629, -66.11908), (18.46690, -66.11925)]), way(paseo)),
            besideBreakwater: way([(18.46499, -66.11219), (18.46386, -66.11572), (18.46393, -66.11632), (18.46411, -66.11643), (18.46395, -66.11768), (18.46644, -66.11830), (18.46629, -66.11908)] + paseo.prefix(4)),
            airStation: p(18.4949, -67.1294),
            airports: [
                // SOURCE: attended from 6 AM to 7:30 PM, with jet fuel, and a runway of 5,539 feet.
                Airport(name: "Isla Grande Airport", position: p(18.4568, -66.0981), driveMinutes: 4, hasJetFuel: true, hours: [6...19.5]),
                // SOURCE: attended all day, with jet fuel.
                Airport(name: "San Juan International Airport", position: p(18.4394, -66.0018), driveMinutes: 9.5, hasJetFuel: true, hours: [0...24]),
            ],
            // Its reports come at 56 past, from one real report (airnav.com shows it). GUESS that they always do.
            reports: [WeatherStation(code: "TJSJ", name: "San Juan Airport", latitude: 18.4394, longitude: -66.0018, minutes: [56], hearsThunder: true, isAuto: false, isNearHarbor: false)],
            // GUESS for the height. It stands on a mountain at Cayey, and the list with its exact height couldn't be opened.
            radar: RadarSite(code: "TJUA", name: "Cayey", latitude: 18.1156, longitude: -66.0781, feet: 2794),
            // GUESS, near the published normals.
            airC: [25, 25, 25.5, 26.5, 27.5, 28.5, 28.5, 28.7, 28.5, 28, 27, 25.8],
            zone: "Northern Puerto Rico coastal waters",
            names: [
                ("Mason-Oceana 911", "Puerto Rico 911"), ("Mason County Airport", "Isla Grande Airport"), ("Air Station Traverse City", "Air Station Borinquen"), ("Traverse City", "Aguadilla"),
                ("Sector Lake Michigan", "Sector San Juan"), ("at the Ludington north breakwater", "off the rocks below El Morro"), ("Ludington", "San Juan"), ("Lake Michigan", "the Atlantic"),
                ("their county", "the city"), ("the county", "the city"), ("The county", "The city"), ("County", "Dispatch"), ("COUNTY", "DISPATCH"),
                ("The sheriff's boat", "The police boat"), ("the sheriff's boat", "the police boat"), ("the sheriff", "the police"), ("a deputy", "an officer"), ("the deputy", "the officer"), ("The deputy", "The officer"), ("deputies", "officers"), ("Deputies", "Officers"), ("DEPUTY", "OFFICER"), ("DEPUTIES", "OFFICERS"),
                ("Two nine five zero zero", "Three three one nine zero"), ("Five zero zero", "One nine zero"), ("five zero zero", "one nine zero"), ("29500", "33190"), ("29-foot rescue boat", "33-foot special purpose craft"),
                ("Kestrel", "Brisa"), ("KESTREL", "BRISA"),
                // The case: no breakwater with a beach beside it, but rocks below a fort, with a walk along the wall.
                ("one out by the light and one on the beach", "one out at the point and one on the walk below the walls"), ("the caller at the light", "the caller at the point"), ("the caller on the beach", "the caller on the walk"), ("CALLER AT THE LIGHT", "CALLER AT THE POINT"), ("CALLER ON THE BEACH", "CALLER ON THE WALK"),
                ("out along the breakwater", "out along the walk to the point"), ("the beach on the north side of the breakwater", "the walk below the city walls"), ("along the breakwater and the beach", "along the rocks"),
                ("swept a person off the north breakwater", "swept a person off the rocks below El Morro"), ("at the north breakwater", "off the rocks below El Morro"), ("the north breakwater", "the rocks below El Morro"),
                ("To the end of the breakwater", "Out to the point"), ("To the beach beside it", "To the walk below the walls"), ("by the breakwater", "by the rocks"), ("the breakwaters", "the harbor entrance"), ("the breakwater", "the rocks"), ("BREAKWATER", "THE ROCKS"),
                ("The lake side, the north side. They're getting pushed toward the beach.", "The ocean side. The current's taking them west, out past the point."), ("They're coming this way a little.", "They're getting carried away from me."),
                ("ashore on the beach", "ashore"), ("They can't get to them from the beach.", "They can't get down to them from the walk."), ("pulled them up the beach", "pulled them up the rocks"),
                // The ocean is 26 to 30 degrees there, so an hour in it tires people out but doesn't chill them.
                ("alert, shivering, signs of hypothermia", "alert, exhausted, cuts from the rocks"), ("signs of hypothermia", "signs of exhaustion"),
                ("along the beach", "along the shore"), ("Close to the beach", "Close to the shore"), ("On the beach", "On the walk"),
                ("lake side", "ocean side"), ("in the lake", "in the ocean"), ("on the lake", "on the ocean"), ("The lake", "The ocean"), ("the lake", "the ocean"),
            ],
            lists: [
                "launch": ["Condado", "Ocean Park", "Isla Verde"], "mark": ["the harbor", "the light on El Morro", "the light on El Morro"], "airfield": ["Isla Grande Airport", "Air Station Borinquen"], "hospital": ["San Juan"],
                "airport": ["Isla Grande Airport", "San Juan International Airport"], "landing": ["the Station San Juan dock", "the Old San Juan piers", "the Cataño waterfront"],
                "state": ["conscious and alert, exhausted", "semiconscious and breathing", "unresponsive, not breathing, CPR in progress"], "how": ["Conscious and alert, exhausted", "Semiconscious and breathing", "Unresponsive, not breathing, CPR in progress"],
                "view": ["the old fort, it's pretty far off", "the shore, but I can't get any closer", "just water, I can't see the shore"],
                // SOURCE for the light's looks: Coast Pilot 5 and the Light List: a buff square tower on top of the fort.
                "sees": ["a light on top of an old fort, a long way off", "an old fort with a light on it, it's pretty close", "some rocks below a big wall", "old city walls up on a hill", "the shore, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
                "seesLate": ["the fort, far away", "the fort, it's close", "rocks, and a wall", "a big wall", "the shore", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
                "seesRelay": ["an old fort with a light on it, a long way off", "an old fort with a light on it, close by", "rocks below a high wall", "old city walls on a hill", "the shore", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
                "cell": ["northeast side of the Condado tower", "northwest side of the Condado tower", "northeast side of the Bayamón tower", "northwest side of the Bayamón tower"],
            ])
    }()
}
