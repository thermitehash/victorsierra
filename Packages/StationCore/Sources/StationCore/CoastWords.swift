import Foundation

/// What changes in the radio script on another coast. Every line is written for Ludington; elsewhere the names and the things
/// people can see are swapped, so there is one script to keep.
extension Script {
    /// SOURCE: Sector Northern Great Lakes and Station Marquette, the units' own pages (atlanticarea.uscg.mil). Marquette County Central Dispatch
    /// answers 911 there (WNMU-FM, February 28, 2018). The sheriff's marine crew searches Lake Superior (Mining Journal, July 2021).
    private static let marquetteNames = [("Station Ludington", "Station Marquette"), ("Sector Lake Michigan", "Sector Northern Great Lakes"), ("Mason-Oceana 911", "Marquette County Central Dispatch"), ("off Ludington", "off Marquette")]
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
        coast == .ludington || lines.contains { $0.id == l.id } && l.speaker != .harborOne && !l.id.hasPrefix("harbor")
    }
}
