import Foundation

public enum Speaker: String, Codable, CaseIterable, Sendable {
    case station, rescue29, fishingBoat, sailboat, county, sector, paddler, console
    public var name: String {
        switch self {
        case .station: "STATION"
        case .rescue29: "RESCUE 29"
        case .fishingBoat: "SECOND WIND"
        case .sailboat: "KESTREL"
        case .county: "COUNTY"
        case .sector: "SECTOR"
        case .paddler: "UNKNOWN CALLER"
        case .console: "CONSOLE"
        }
    }
    /// County calls on the telephone, so it never fades. The console only writes.
    public var isPhone: Bool { self == .county }
    public var isSilent: Bool { self == .console }
}

/// One spoken line, written once. Text in braces is filled in: `{name:list}` from a word list, `{name:#}` as spoken digits.
/// Voices are recorded per fixed stretch of words, per list entry and per digit, then joined, so transcript and audio always agree.
public struct Line: Sendable {
    public let id: String, speaker: Speaker, template: String
    init(_ id: String, _ speaker: Speaker, _ template: String) { self.id = id; self.speaker = speaker; self.template = template }
}

/// A recorded stretch of a line.
public struct Piece: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case words, digits }
    public let kind: Kind, text: String
}

public enum Script {
    // Word lists. Every entry is recorded for every speaker that uses the list.
    public static let lists: [String: [String]] = [
        "count": (1...20).map(String.init),
        "seas": ["under 2 feet"] + (2...12).map { "\($0) feet" },
        "launch": ["the state park beach", "Stearns Park beach", "the beach south of the harbor"],
        "direction": ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"],
        "mark": ["the harbor", "Big Sable light"],
        "pattern": ["Victor Sierra", "expanding square", "parallel track"],
        "gear": ["dry suits", "anti-exposure coveralls", "uniforms and life jackets"],
        "paddle": ["The paddle is still on its leash", "The paddle is gone"],
        "jacket": ["there's no life jacket aboard", "there's a life jacket strapped to the deck"],
        "water": ["it's nearly dry inside", "there's a few inches of water in it", "it's swamped"],
        "habit": ["They always wear a life jacket", "Their life jacket is still in the garage"],
        "clothes": ["a wetsuit", "shorts and a T-shirt"],
        "junk": ["a drifting log", "a loose fender", "a bunch of old balloons", "a raft of gulls"],
        "view": ["the lighthouse, it's pretty far off", "the beach, but I can't get any closer", "just water, I can't see the shore"],
        "tower": ["south", "north"],
    ]

    static let lines: [Line] = [
        // The report
        Line("report", .fishingBoat, "Station Sable, Station Sable, this is the fishing vessel Second Wind. We just came up on a yellow kayak, adrift, with nobody in it. Position {lat:#} north, {lon:#} west. Over."),
        Line("askKayak", .station, "Second Wind, Station Sable, roger. Please look the kayak over. Is there a paddle, a life jacket, or water inside? Over."),
        Line("thanks", .station, "Second Wind, Station Sable, roger. Thank you for the report. Station Sable, out."),
        Line("kayak", .fishingBoat, "Station Sable, Second Wind. {paddle:paddle}, {jacket:jacket}, and {water:water}. We've looked around and don't see anyone. Over."),
        Line("rogerKayak", .station, "Second Wind, Station Sable, roger, good information. Please keep a sharp lookout. Station Sable, out."),
        // Telephone and broadcast
        Line("callCounty", .station, "County, this is Station Sable. We have an empty kayak adrift offshore. Please check the launch sites for a vehicle with an empty rack."),
        Line("countyRoger", .county, "Copy, Station Sable. Sending a deputy to check the beaches now."),
        Line("car", .county, "Station Sable, County. We have a car with an empty kayak rack at {site:launch}. The parking slip says {time:#}. We're finding the family now."),
        Line("noCar", .county, "Station Sable, County. We've checked all the launch sites. There's no car with a kayak rack at any of them."),
        Line("family", .county, "Station Sable, County. We reached the family. {habit:habit}, and today they went out in {clothes:clothes}."),
        Line("rogerCounty", .station, "County, Station Sable. Copy all, thank you."),
        Line("safe", .county, "Station Sable, County. Good news. Your paddler is safe ashore. They swam in, walked to a house, and called us. Cold, but fine."),
        Line("wasHome", .county, "Station Sable, County. Good news. We found the owner at home. The kayak blew off the beach and they never knew it was gone."),
        Line("broadcast", .station, "Pan-pan, pan-pan, pan-pan. All stations, all stations, all stations. This is Station Sable. An empty yellow kayak was found adrift off Ludington. A person may be in the water. Keep a sharp lookout, assist if possible, and report all sightings to Station Sable. Out."),
        Line("sighted", .sailboat, "Station Sable, this is the sailing vessel Kestrel. We saw someone paddling a yellow kayak at about {time:#}, about {miles:count} miles {direction:direction} of {mark:mark}. Over."),
        Line("rogerKestrel", .station, "Kestrel, Station Sable, roger. That helps, thank you. Station Sable, out."),
        // The boat
        Line("launch", .station, "Rescue two nine, Station Sable. Launch for a person in the water. Stand by for your search plan. Over."),
        Line("mustering", .rescue29, "Station, two nine, roger. The crew is going in {gear:gear}. Underway in about {minutes:count} minutes. Over."),
        Line("underway", .rescue29, "Station, two nine. Underway with four aboard, clear of the breakwaters. Over."),
        Line("needPlan", .rescue29, "Station, two nine. We're outside the breakwaters and standing by for a search plan. Over."),
        Line("search", .station, "Rescue two nine, Station Sable. Your search is {pattern:pattern}, centered on {lat:#} north, {lon:#} west. First leg {heading:#}. Over."),
        Line("searchRoger", .rescue29, "Station, two nine, roger, {pattern:pattern}. We'll be on scene at {time:#}. Over."),
        Line("onScene", .rescue29, "Station, two nine. On scene. Datum marker buoy is in the water. Starting the search. Over."),
        Line("halfway", .rescue29, "Station, two nine. Halfway through the pattern, nothing sighted. Over."),
        Line("complete", .rescue29, "Station, two nine. Pattern complete, nothing sighted. Seas {seas:seas}. Ready for a new plan. Over."),
        Line("standBy", .station, "Rescue two nine, Station Sable, roger. Stand by for a new plan. Over."),
        Line("rogerBoat", .station, "Rescue two nine, Station Sable, roger. Out."),
        Line("sighting", .rescue29, "Station, two nine. We have something in the water, bearing {bearing:#}. Closing to check it. Over."),
        Line("junk", .rescue29, "Station, two nine. It's {junk:junk}. Resuming the search. Over."),
        Line("foundWell", .rescue29, "Station, two nine. We have the paddler. Awake and talking, very cold. Bringing them aboard now. Over."),
        Line("foundPoor", .rescue29, "Station, two nine. We have the paddler. Alive, barely responding. We're warming them up and heading in. Have an ambulance at the dock. Over."),
        Line("foundLost", .rescue29, "Station, two nine. We have recovered the paddler. There are no signs of life. We have started CPR and are heading in. Over."),
        Line("rogerFound", .station, "Rescue two nine, Station Sable, roger. An ambulance will meet you. Well done. Station Sable, out."),
        Line("rogerLost", .station, "Rescue two nine, Station Sable, roger. We'll meet you at the dock. Out."),
        Line("recall", .station, "Rescue two nine, Station Sable. Return to station. Over."),
        Line("returning", .rescue29, "Station, two nine, roger. Returning to station. Out."),
        Line("fuel", .rescue29, "Station, two nine. We're down to our fuel reserve and returning to station. Over."),
        Line("weather", .rescue29, "Station, two nine. Seas are {seas:seas} and past our limit. We're coming in. Over."),
        Line("ready", .rescue29, "Station, two nine. We're fueled, the crew has been relieved, and we're ready to go again."),
        // Refusals
        Line("refuseWeather", .rescue29, "Station, two nine, unable. It's past our limits outside, with seas at {seas:seas}. We'll be ready when it eases. Over."),
        Line("refuseShoal", .rescue29, "Station, two nine, unable. Part of that search is on land or in water too shallow for us. Request a new plan. Over."),
        Line("refuseFuel", .rescue29, "Station, two nine, unable. We don't have the fuel to finish that and get home. Request a shorter search. Over."),
        // Sector
        Line("window", .sector, "Station Sable, Sector. By our numbers the survival window is closing. Let us know when you're ready to make a recommendation. Over."),
        Line("rogerSector", .station, "Sector, Station Sable, roger. We're still searching. Over."),
        Line("suspend", .station, "Sector, Station Sable. We recommend suspending the active search, pending further information. Over."),
        Line("suspendRoger", .sector, "Station Sable, Sector, we concur. We'll speak with the family. Thank your crew for us. Sector, out."),
        // The paddler's own radio
        Line("mayday", .paddler, "Hello? Can anybody hear me? I fell out of my kayak and I can't find it. I'm in the water. Please help."),
        Line("askCount", .station, "Person in the water, this is Station Sable. We hear you. Hold the radio up high and count slowly to ten. Over."),
        Line("counting", .paddler, "One. Two. Three. Four. Five. Six. Seven. Eight. Nine. Ten."),
        Line("askSee", .station, "Person in the water, this is Station Sable. We hear you and help is coming. What can you see from there? Over."),
        Line("see", .paddler, "I can see {view:view}. I'm really cold. Please hurry."),
        Line("rogerPaddler", .station, "Person in the water, Station Sable. Stay with your gear, keep your knees up, and save your battery. A boat is on its way. Over."),
        Line("sayAgain", .station, "Station calling Station Sable, you are broken and weak. Say again. Over."),
        Line("bearing", .console, "Direction finder, {tower:tower} tower: bearing {bearing:#} true."),
    ]
    static let byID: [String: Line] = Dictionary(uniqueKeysWithValues: lines.map { ($0.id, $0) })

    enum Part { case fixed(String), list(slot: String, list: String), digits(slot: String) }
    static func parts(_ template: String) -> [Part] {
        var out: [Part] = [], rest = Substring(template)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            if open > rest.startIndex { out.append(.fixed(String(rest[..<open]))) }
            let f = rest[rest.index(after: open)..<close].split(separator: ":")
            out.append(f[1] == "#" ? .digits(slot: String(f[0])) : .list(slot: String(f[0]), list: String(f[1])))
            rest = rest[rest.index(after: close)...]
        }
        if !rest.isEmpty { out.append(.fixed(String(rest))) }
        return out
    }
    static func pieces(_ id: String, _ values: [String: String]) -> (Speaker, [Piece]) {
        guard let line = byID[id] else { preconditionFailure("No line called \(id)") }
        return (line.speaker, parts(line.template).map { p in
            switch p {
            case .fixed(let s): return Piece(kind: .words, text: s)
            case .digits(let slot): return Piece(kind: .digits, text: values[slot]!)
            case .list(let slot, let list):
                precondition(lists[list]!.contains(values[slot]!), "\(values[slot]!) is not in the \(list) list")
                return Piece(kind: .words, text: values[slot]!)
            }
        })
    }

    /// What a recorded stretch says once spaces and leading or trailing punctuation are gone.
    public static func spoken(_ s: String) -> String {
        s.trimmingCharacters(in: CharacterSet(charactersIn: " ,.;")).replacingOccurrences(of: "  ", with: " ")
    }
    public static let digits = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "."]
    /// File name for a recording. It depends only on the speaker and the words.
    public static func clipName(_ speaker: Speaker, _ words: String) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in words.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        return "\(speaker.rawValue)-" + String(repeating: "0", count: max(0, 16 - String(h, radix: 16).count)) + String(h, radix: 16)
    }
    /// The recordings needed to play a line, in order.
    public static func clips(_ speaker: Speaker, _ piece: Piece) -> [String] {
        switch piece.kind {
        case .words: let s = spoken(piece.text); return s.isEmpty ? [] : [clipName(speaker, s)]
        case .digits: return piece.text.filter { digits.contains(String($0)) }.map { clipName(speaker, "digit " + String($0)) }
        }
    }
    /// Every recording the game can ask for: (file name, speaker, words). The voice tool reads this.
    public static var recordings: [(name: String, speaker: Speaker, words: String)] {
        var seen = Set<String>(), out: [(String, Speaker, String)] = []
        func add(_ s: Speaker, _ words: String) {
            let n = clipName(s, words)
            if !words.isEmpty, seen.insert(n).inserted { out.append((n, s, words)) }
        }
        for l in lines where !l.speaker.isSilent {
            for p in parts(l.template) {
                switch p {
                case .fixed(let s): add(l.speaker, spoken(s))
                case .list(_, let list): for w in lists[list]! { add(l.speaker, spoken(w)) }
                case .digits: for d in digits { add(l.speaker, "digit " + d) }
                }
            }
        }
        return out
    }
}

/// One entry in the radio log.
public struct Message: Codable, Equatable, Identifiable, Sendable {
    public let id: Int, time: Double, speaker: Speaker, line: String, pieces: [Piece]
    /// 1 is clear, 0 is gone. Pieces lost to fading are listed by index.
    public let quality: Double, lost: [Int]
    public var text: String {
        pieces.enumerated().map { i, p in
            lost.contains(i) ? " ... " : p.text
        }.joined().replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }
}
