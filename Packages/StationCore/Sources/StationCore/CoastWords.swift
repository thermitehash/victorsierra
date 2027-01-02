import Foundation

/// What changes in the radio script on another coast. Every line is written for Ludington; elsewhere the names and the things
/// people can see are swapped, so there is one script to keep.
extension Script {
    /// SOURCE: Sector Northern Great Lakes and Station Marquette, the units' own pages (atlanticarea.uscg.mil). Marquette County Central Dispatch
    /// answers 911 there (WNMU-FM, February 28, 2018). The sheriff's marine crew searches Lake Superior (Mining Journal, July 2021).
    /// Heather, playing build 12: "Why is the fishing vessel also second wind in weekly event? Awefully repetitive." and "Marquet rescue boat same numbers
    /// as Ludington?" So Marquette has its own boats, names and people. SOURCE for its rescue boat: a 45-foot response boat
    /// (sunny.fm, October 10, 2012, and Station Marquette's own words on a rescue off Grand Marais, yahoo.com/news, May 2025). Its real number isn't
    /// published there, so 45790 is invented, and past the end of the numbers that were built. GUESS. SOURCE for the city's jet ski: the fire
    /// department found two sailors with one (wnmufm.org, October 3, 2025). Fish tugs are the enclosed fishing boats of the upper lakes. All names of private boats are invented.
    private static let marquetteNames = [
        ("Ludington", "Marquette"), ("Sector Lake Michigan", "Sector Northern Great Lakes"), ("Mason-Oceana 911", "Marquette County Central Dispatch"),
        ("Two nine five zero zero", "Four five seven nine zero"), ("Five zero zero", "Seven nine zero"), ("five zero zero", "seven nine zero"), ("29500", "45790"), ("29-foot rescue boat", "45-foot response boat"),
        ("the fishing vessel Second Wind", "the charter boat Morning Star"), ("Second Wind", "Morning Star"), ("SECOND WIND", "MORNING STAR"), ("Fishing boat that", "Charter boat that"),
        ("Kestrel", "Halcyon"), ("KESTREL", "HALCYON"), ("Lazy Daze", "Reel Patience"), ("LAZY DAZE", "REEL PATIENCE"), ("Silver Lining", "Copper Penny"), ("SILVER LINING", "COPPER PENNY"),
        ("this is the tug Lake Runner", "this is the fish tug Nordic Rose"), ("We're in port at Marquette with no barge on", "We're in port at Marquette with our nets landed"), ("Lake Runner", "Nordic Rose"), ("TUG LAKE RUNNER", "NORDIC ROSE"),
        ("the Marquette north breakwater", "the Marquette lower harbor breakwater"), ("the north breakwater", "the lower harbor breakwater"), ("the breakwaters", "the breakwater"),
        ("Mason County Airport", "Sawyer International Airport"),
        ("Call Harbor One", "Call the fire department"), ("Harbor One", "Marquette Fire"), ("HARBOR ONE", "FIRE JET SKI"), ("The city's boat. It stays near the harbor.", "Two firefighters on a jet ski. Near shore and by day only."), ("26-foot fire and police boat", "Fire department jet ski, 2 aboard"),
        ("Harbor tug, here with a barge", "Fishing boat that works from the harbor"),
        // The waves run along this breakwater and out past its end. The front may come from any side.
        ("The lake side, the north side. They're getting pushed toward the beach.", "The lake side, the east side. They're getting carried out past the light."), ("They're coming this way a little.", "They're getting carried away from the shore."),
        ("A line of thunderstorms is crossing", "A strong front is crossing"), ("with west winds above thirty knots and seas building past six feet", "with winds above twenty-five knots and seas building"),
        ("The storm is on you now. West winds above thirty knots for the next several hours.", "The front has reached you. Expect strong winds and rough seas."),
    ]
    /// Little Creek. Names of boats, people's boats and the invented number 45791 are made up, as at Marquette.
    /// SOURCES: Sector Virginia is the command over the station (its page at atlanticarea.uscg.mil). Virginia Beach answers its own 911 calls, being a city that belongs
    /// to no county (vbgov.com, Emergency Communications and Citizen Services). Its police run a marine unit, and its fire department Fire Boat 12, a 38-foot boat
    /// (metalsharkboats.com). How the city's dispatchers are called on the line is a GUESS.
    /// The longer names stand first, because each swap is made in the words the one before it left.
    private static let littlecreekNames = [
        ("Mason-Oceana 911", "Virginia Beach 911"), ("Mason County Airport", "Norfolk International Airport"), ("the north county tower", "the Eastern Shore tower"), ("Air Station Traverse City", "Air Station Elizabeth City"), ("Traverse City", "Elizabeth City"),
        ("Sector Lake Michigan", "Sector Virginia"), ("Ludington tower", "Lynnhaven tower"), ("Ludington", "Little Creek"), ("Lake Michigan", "Chesapeake Bay"),
        ("their county", "the city"), ("the county", "the city"), ("The county", "The city"), ("County", "Dispatch"), ("COUNTY", "DISPATCH"),
        ("The sheriff's boat", "The city police boat"), ("the sheriff's boat", "the city police boat"), ("the sheriff", "the police"), ("a deputy", "an officer"), ("the deputy", "the officer"), ("The deputy", "The officer"), ("deputies", "officers"), ("DEPUTY", "OFFICER"),
        ("Two nine five zero zero", "Four five seven nine one"), ("Five zero zero", "Seven nine one"), ("five zero zero", "seven nine one"), ("29500", "45791"), ("29-foot rescue boat", "45-foot response boat"),
        ("Second Wind", "Ebb Tide"), ("SECOND WIND", "EBB TIDE"), ("Kestrel", "Sandpiper"), ("KESTREL", "SANDPIPER"), ("Lazy Daze", "Knot Working"), ("LAZY DAZE", "KNOT WORKING"), ("Silver Lining", "Tidewater Belle"), ("SILVER LINING", "TIDEWATER BELLE"),
        ("Lake Runner", "Hampton Pride"), ("LAKE RUNNER", "HAMPTON PRIDE"),
        ("the north breakwater", "the west jetty"), ("the breakwaters", "the jetties"), ("the breakwater", "the jetty"),
        ("Call Harbor One", "Call Fire Boat 12"), ("Harbor One", "Fire Boat One Two"), ("HARBOR ONE", "FIRE BOAT 12"), ("26-foot fire and police boat", "38-foot fire boat"),
        ("in the lake", "in the bay"), ("on the lake", "on the bay"), ("The lake", "The bay"), ("the lake", "the bay"),
    ]
    /// Speakers with another voice at Marquette, because they are other people there. The station is the player's own voice everywhere, and the aircraft is the same crew.
    static let marquetteCast: Set<Speaker> = [.rescue29, .fishingBoat, .sailboat, .county, .sector, .patrol, .harborOne, .skipper, .sinking, .witness0, .witness1, .caller, .paddler, .tug]
    /// Abroad only the player's own voice stays, so nobody there is heard with a crew's voice from home. Their calls are text until they are recorded.
    static func isAbroad(_ c: Coast.ID) -> Bool { c == .falmouth || c == .auckland }
    /// Whose voice says a line. The file names of the recordings begin with it.
    static func voice(_ s: Speaker, _ coast: Coast.ID = Coast.now.id) -> String { coast != .ludington && marquetteCast.contains(s) || coast == .littlecreek && s == .family || isAbroad(coast) && s != .station && s != .instructor ? coast.rawValue + s.rawValue.prefix(1).uppercased() + String(s.rawValue.dropFirst()) : s.rawValue }
    /// Words for the screen, with the names of the coast being played.
    public static func shown(_ words: String) -> String { local(words, Coast.now.id) }
    /// Whether words use a name that Marquette got after its first recordings.
    static func isNewAtMarquette(_ words: String) -> Bool { marquetteNames.dropFirst(3).contains { words.contains($0.1) } }
    /// Lists with other entries there, in the same order as Ludington's.
    private static let marquetteLists: [String: [String]] = [
        "launch": ["McCarty's Cove", "South Beach", "Little Presque Isle"],
        "mark": ["the harbor", "Marquette Harbor Light", "Granite Island"],
        "airfield": ["Sawyer International Airport", "Air Station Traverse City"],
        "hospital": ["Marquette"],
        "airport": ["Sawyer International Airport", "Hanley Field in Munising"],
        "landing": ["the Station Marquette dock", "Presque Isle Harbor", "Big Bay harbor"],
        "view": ["the lighthouse, it's pretty far off", "the shore, but I can't get any closer", "just water, I can't see the shore"],
        // SOURCE for the lights' looks: Coast Pilot 6, chapter 13: a red square tower on a dwelling, and a white tower at the end of the breakwater.
        "sees": ["a red lighthouse up on the rocks, a long way off", "a red lighthouse on the rocks, it's pretty close", "a little white tower at the end of a breakwater", "a big round hill with trees all over it", "the shore, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
        "seesLate": ["the red lighthouse, far away", "the red lighthouse, it's close", "a little tower on a breakwater", "a big hill", "the shore", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
        "seesRelay": ["a red lighthouse on the rocks, a long way off", "a red lighthouse on the rocks, close by", "a small white tower at the end of a breakwater", "a big round wooded hill", "the shore", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
        "cell": ["northeast side of the Marquette tower", "southeast side of the Marquette tower", "northeast side of the north county tower", "southeast side of the north county tower"],
    ]
    private static let littlecreekLists: [String: [String]] = [
        "launch": ["Lynnhaven Inlet", "Chic's Beach", "Ocean View"],
        "mark": ["Little Creek Inlet", "Thimble Shoal Light", "Cape Henry Light"],
        "airfield": ["Norfolk International Airport", "Air Station Elizabeth City"],
        "hospital": ["Norfolk"],
        "airport": ["Norfolk International Airport", "Accomack County Airport", "Newport News airport"],
        "landing": ["the Station Little Creek dock", "Lynnhaven Inlet", "Cape Charles harbor"],
        "view": ["the lighthouse, it's pretty far off", "the shore, but I can't get any closer", "just water, I can't see the shore"],
        // SOURCE for the lights' looks: Coast Pilot 3, chapter 9: an eight-sided tower, its sides black and white by turns; and a brown cone-shaped tower on a cylinder in the water.
        "sees": ["a tall lighthouse, black and white, a long way off", "a tall black and white lighthouse, it's pretty close", "a stubby brown lighthouse standing in the water", "some sand dunes with trees", "the shore, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
        "seesLate": ["the tall lighthouse, far away", "the tall lighthouse, it's close", "a brown lighthouse in the water", "some dunes", "the shore", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
        "seesRelay": ["a tall black and white lighthouse, a long way off", "a tall black and white lighthouse, close by", "a short brown lighthouse standing in the water", "sand dunes with trees", "the shore", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
        "cell": ["northwest side of the Lynnhaven tower", "northeast side of the Lynnhaven tower", "northwest side of the Eastern Shore tower", "northeast side of the Eastern Shore tower"],
    ]
    /// Some words as they are said on this coast.
    static func local(_ words: String, _ coast: Coast.ID) -> String {
        coast == .ludington ? words : (coast == .marquette ? marquetteNames : coast == .littlecreek ? littlecreekNames : EventCoast.of(coast)!.names).reduce(words) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
    static func list(_ name: String, _ coast: Coast.ID = Coast.now.id) -> [String] { (coast == .marquette ? marquetteLists[name] : coast == .littlecreek ? littlecreekLists[name] : EventCoast.of(coast)?.lists[name]) ?? lists[name]! }
    /// Lines that are never heard away from Ludington: the overdue sailboat and the ice, the ferry, passing ships and the towing company.
    static let onlyLittleCreek: Set<String> = ["skBridge", "rogerBridge", "skBridgeSeen"]
    static func isHeard(_ l: Line, on coast: Coast.ID) -> Bool {
        if isLittleCreek(l.id) { return coast == .littlecreek }
        if coast == .ludington { return true }
        // No fire boat and no lake ship at the places for weekly events, and a tug only where there is a tow to give.
        if let e = EventCoast.of(coast), l.speaker == .harborOne || ["harbor", "askHarbor", "rogerVoyager"].contains(where: { l.id.hasPrefix($0) }) || (l.speaker == .tug || l.id.hasPrefix("tug")) && !e.hasTug { return false }
        if [.ferry, .freighter, .charter, .towboat, .windrose, .family, .harborOffice, .iceCaller, .iceTeam, .tugMaster, .passenger, .parent, .burning, .goodBoat, .unknown, .mate, .harbormaster, .lady, .manisteeBoat, .muskegonBoat, .boat2, .aircraft2].contains(l.speaker) || ludingtonIDs.contains(l.id) || l.id.hasSuffix("@overdue") || l.id.hasSuffix("@ice") { return false }
        return !awayFrom.contains { l.id.hasPrefix($0) }
    }
    private static let awayFrom = ["ferry", "nearby", "askNearby", "manistee", "muskegon", "boat2", "air2", "launch2", "askAir2", "od", "askOd", "ice", "askIce", "airboat", "askAirboat", "wr", "askWr", "callWr", "askOffice", "rogerOffice", "askHarbors", "askPhone", "askTowboat", "askStage", "staged", "rogerShip",
                                   "heloSail", "heloHoldRoger", "heloHoistRoger", "heloStays", "heloLeavesNow", "heloConfirm", "heloSome", "heloAll", "heloSeesFloe", "heloGuided", "askGuide", "guideRoger", "tellHold", "tellHoist", "divert", "liftSector"]
    /// The lines from the rest of the script that Little Creek's ten cases use. Its voices say only these and its own (`simcase 30 kind:truck@littlecreek lines` finds them).
    static func isPlayed(_ l: Line, on coast: Coast.ID) -> Bool { coast != .littlecreek || isLittleCreek(l.id) && !onlyLittleCreek.contains(l.id) || usedAtLittleCreek.contains(l.id) }
    private static let usedAtLittleCreek = Set("""
        rogerKestrel mustering search searchRogerNear searchRoger onScene halfway secondPass askNext nextSquare nextUp complete standBy sighting sightingFar junk medicYes medicTell medicRoger medicHeard
        boatTo boatToMedic boatGoes dockWaits dockNone medicThere handover handoverThen recall returning fuel fuelState endurance low crewLimit ready weather refuseWeather refuseShoal refuseFuel refuseHours
        patrolYes patrolRoger patrolNo patrolNone patrolRough patrolBeach patrolOut patrolAskStatus patrolStatus patrolLow patrolIn patrolHome patrolMedic patrolHandover patrolThen patrolWaits
        harborNo harborNone harborRough harborAskStatus harborStatus harborLow harborIn harborHome harborMedic harborHandover harborThen harborWaits
        window rogerSector suspend suspendRoger sayAgain skThen skDocked sectorTakes towTo takeOff towStarted offDone towMoored offMoored medicEarly earlyTell earlyStay earlyStayRoger closeAdrift closeRoger
        askHelo heloYes heloWait tellHelo heloRoger heloAirborne heloThere heloSeesPerson heloPerson heloPersonPoor heloPersonLost heloClear heloFuel heloHome heloBingo heloAskPerson heloAskRaft heloDeploy heloHold
        heloPlan heloPlanRoger heloPlanNear heloPlanDone heloNoFuel patrolOn harborOn patrolWay harborWay
        splitHelo splitRoger splitDone leadFirst leadFar leadNear leadSeen nearTell nearRoger nearDone
        swimRoger holdRoger heloGoes heloRaftAll heloTakes tellRelease heloFreed hoistTell liftTo liftRoger liftStay liftStayRoger liftWhere liftCounty liftCountyYes liftGoes liftUrgent liftWaits liftDone liftBingo liftBack
        farTo farRoger farSector farSectorYes farGoes farUrgent farWaits farDone fuelAsk fuelNone fuelDeck fuelGo fuelHome fuelRoger fuelDown fuelCrew
        flyAsk flyYes flyBusy flyWeather flyHas
        """.split { " \n".contains($0) }.map(String.init))
    /// The lines that were recorded for Marquette before it had more than the kayak.
    static func wasHeard(_ l: Line) -> Bool { lines.contains { $0.id == l.id } && l.speaker != .harborOne && !l.id.hasPrefix("harbor") }
}
