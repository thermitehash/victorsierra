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
        ("Station Ludington", "Station Marquette"), ("Sector Lake Michigan", "Sector Northern Great Lakes"), ("Mason-Oceana 911", "Marquette County Central Dispatch"), ("off Ludington", "off Marquette"),
        ("Two nine five zero zero", "Four five seven nine zero"), ("Five zero zero", "Seven nine zero"), ("five zero zero", "seven nine zero"), ("29500", "45790"), ("29-foot rescue boat", "45-foot response boat"),
        ("the fishing vessel Second Wind", "the charter boat Morning Star"), ("Second Wind", "Morning Star"), ("SECOND WIND", "MORNING STAR"), ("Fishing boat that", "Charter boat that"),
        ("Kestrel", "Halcyon"), ("KESTREL", "HALCYON"), ("Lazy Daze", "Reel Patience"), ("LAZY DAZE", "REEL PATIENCE"), ("Silver Lining", "Copper Penny"), ("SILVER LINING", "COPPER PENNY"),
        ("this is the tug Lake Runner", "this is the fish tug Nordic Rose"), ("We're in port at Ludington with no barge on", "We're in port at Marquette with our nets landed"), ("Lake Runner", "Nordic Rose"), ("TUG LAKE RUNNER", "NORDIC ROSE"),
        ("the Ludington north breakwater", "the Marquette lower harbor breakwater"), ("the north breakwater", "the lower harbor breakwater"), ("the breakwaters", "the breakwater"),
        ("Mason County Airport", "Sawyer International Airport"),
        ("Harbor One", "Fire Department Jet Ski"), ("HARBOR ONE", "FIRE JET SKI"),
    ]
    /// Speakers with another voice at Marquette, because they are other people there. The station is the player's own voice everywhere, and the aircraft is the same crew.
    static let marquetteCast: Set<Speaker> = [.rescue29, .fishingBoat, .sailboat, .county, .sector, .patrol, .harborOne, .skipper, .sinking, .witness0, .witness1, .caller, .paddler, .tug]
    /// Whose voice says a line. The file names of the recordings begin with it.
    static func voice(_ s: Speaker, _ coast: Coast.ID = Coast.now.id) -> String { coast == .marquette && marquetteCast.contains(s) ? "marquette" + s.rawValue.prefix(1).uppercased() + s.rawValue.dropFirst() : s.rawValue }
    /// Words for the screen, with the names of the coast being played.
    public static func shown(_ words: String) -> String { local(words, Coast.now.id) }
    /// Whether words use a name that Marquette got after its first recordings.
    static func isNewAtMarquette(_ words: String) -> Bool { marquetteNames.dropFirst(4).contains { words.contains($0.1) } }
    /// Lists with other entries there, in the same order as Ludington's.
    private static let marquetteLists: [String: [String]] = [
        "launch": ["McCarty's Cove", "South Beach", "Little Presque Isle"],
        "mark": ["the harbor", "Marquette Harbor Light"],
        "landing": ["the Station Marquette dock", "Presque Isle Harbor", "Big Bay harbor"],
        "view": ["the lighthouse, it's pretty far off", "the shore, but I can't get any closer", "just water, I can't see the shore"],
        // SOURCE for the lights' looks: Coast Pilot 6, chapter 13: a red square tower on a dwelling, and a white tower at the end of the breakwater.
        "sees": ["a red lighthouse up on the rocks, a long way off", "a red lighthouse on the rocks, it's pretty close", "a little white tower at the end of a breakwater", "a big round hill with trees all over it", "the shore, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
        "seesLate": ["the red lighthouse, far away", "the red lighthouse, it's close", "a little tower on a breakwater", "a big hill", "the shore", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
        "seesRelay": ["a red lighthouse on the rocks, a long way off", "a red lighthouse on the rocks, close by", "a small white tower at the end of a breakwater", "a big round wooded hill", "the shore", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
        "cell": ["northeast side of the Marquette tower", "southeast side of the Marquette tower", "northeast side of the north county tower", "southeast side of the north county tower"],
    ]
    /// Some words as they are said on this coast.
    static func local(_ words: String, _ coast: Coast.ID) -> String {
        coast == .ludington ? words : marquetteNames.reduce(words) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
    static func list(_ name: String, _ coast: Coast.ID = Coast.now.id) -> [String] { (coast == .marquette ? marquetteLists[name] : nil) ?? lists[name]! }
    /// Lines that are never heard away from Ludington: the other kinds of case, the ferry and the city's boat.
    static func isHeard(_ l: Line, on coast: Coast.ID) -> Bool {
        coast == .ludington || (lines + closingLines).contains { $0.id == l.id } && l.speaker != .harborOne && !l.id.hasPrefix("harbor")
    }
}
