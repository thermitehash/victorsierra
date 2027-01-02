import Foundation

public enum Speaker: String, Codable, CaseIterable, Sendable {
    case station, rescue29, fishingBoat, sailboat, county, sector, paddler, caller, instructor, console, patrol, harborOne
    // The newer kinds of case
    case skipper, sinking, family, witness0, witness1, iceCaller, iceTeam, helo, towboat, tug, freighter, harborOffice, ferry, charter, windrose
    // Little Creek
    case pilot, boater, bridgePolice, cruiseShip, sportFisher, cutter, coalShip
    // Added in build 14
    case tugMaster, passenger, parent, burning, goodBoat, unknown, mate
    // Added in build 20
    case harbormaster
    // Added in build 22
    case lady
    // Added in build 23
    case manisteeBoat, muskegonBoat
    // The second boat and aircraft, where a station has them
    case boat2, aircraft2
    /// The long-range search plane
    case searchPlane
    /// As the screen shows it, with the boats and crews of the coast being played.
    public var name: String { Script.shown(title) }
    private var title: String {
        switch self {
        case .station: "STATION"
        case .rescue29: "29500"
        case .fishingBoat: "SECOND WIND"
        case .sailboat: "KESTREL"
        case .county: "COUNTY"
        case .sector: "SECTOR"
        case .paddler: "UNKNOWN CALLER"
        case .caller: "911 CALLER"
        case .instructor: "INSTRUCTOR"
        case .console: "CONSOLE"
        case .patrol: "MARINE PATROL"
        case .harborOne: "HARBOR ONE"
        case .skipper: "LAZY DAZE"
        case .sinking: "SILVER LINING"
        case .family: "FAMILY"
        case .witness0: "CALLER AT THE LIGHT"
        case .witness1: "CALLER ON THE BEACH"
        case .iceCaller: "CALLER ON THE ICE"
        case .iceTeam: "ICE TEAM"
        case .helo: "RESCUE 6059"
        case .towboat: "MUSKEGON TOW"
        case .tug: "TUG LAKE RUNNER"
        case .freighter: "LAKE VOYAGER"
        case .harborOffice: "MANITOWOC HARBOR"
        case .ferry: "WOLVERINE"
        case .charter: "LUCKY COHO"
        case .windrose: "WINDROSE"
        case .pilot: "MERIDIAN STAR"
        case .boater: "CALLER ON THE BOAT"
        case .bridgePolice: "BRIDGE POLICE"
        case .cruiseShip: "OCEAN LARK"
        case .sportFisher: "BLUE ERRAND"
        case .cutter: "CUTTER PETREL"
        case .coalShip: "IRON HARVEST"
        case .tugMaster: "DOROTHY KANE"
        case .passenger: "911 CALLER"
        case .parent: "CALLER ON THE BEACH"
        case .burning: "STARDUST"
        case .goodBoat: "BLUE HERON"
        case .unknown: "UNKNOWN CALLER"
        case .mate: "THOMAS HARLAN"
        case .harbormaster: "HARBORMASTER"
        case .lady: "THIRD COAST LADY"
        case .manisteeBoat: Neighbor.Home.manistee.name
        case .muskegonBoat: Neighbor.Home.muskegon.name
        case .boat2: Neighbor.Home.boat2.name
        case .aircraft2: Neighbor.Home.air2.name
        case .searchPlane: Neighbor.Home.plane.name
        }
    }
    /// Telephone voices. County's own line never fades, but a caller's cell phone can cut out. The console only writes.
    public var isPhone: Bool { [.county, .caller, .family, .witness0, .witness1, .iceCaller, .harborOffice, .passenger, .parent, .boater, .bridgePolice].contains(self) }
    public var isSilent: Bool { self == .console }
}

/// One spoken line, written once. Text in braces is filled in: `{name:list}` from a word list, `{name:#}` as spoken digits, `{name:@}` as a time.
/// Voices are recorded per fixed stretch of words, per list entry and per digit, then joined, so transcript and audio always agree.
public struct Line: Sendable {
    public let id: String, speaker: Speaker, template: String
    init(_ id: String, _ speaker: Speaker, _ template: String) { self.id = id; self.speaker = speaker; self.template = template }
}

/// A recorded stretch of a line.
public struct Piece: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case words, digits, time }
    public let kind: Kind, text: String
}

public enum Script {
    // Word lists. Every entry is recorded for every speaker that uses the list.
    public static let lists = baseLists.merging(storyLists) { a, _ in a }.merging(newerLists) { a, _ in a }.merging(nearbyLists) { a, _ in a }.merging(planeLists) { a, _ in a }
    private static let baseLists: [String: [String]] = [
        "count": (1...20).map(String.init),
        "seas": ["under 2 feet"] + (2...12).map { "\($0) feet" },
        "launch": ["Ludington State Park", "Stearns Park", "Buttersville Park"],
        "direction": ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"],
        "mark": ["the harbor", "Big Sable light"],
        "pattern": ["Victor Sierra", "Sierra Sierra", "parallel track"],
        "paddle": ["The paddle is still on its leash", "The paddle is gone"],
        "jacket": ["there's no life jacket aboard", "there's a life jacket strapped to the deck"],
        "water": ["it's nearly dry inside", "there's a few inches of water in it", "it's swamped"],
        "habit": ["They always wear a life jacket", "Their life jacket is still in the garage"],
        "clothes": ["a wetsuit", "shorts and a T-shirt"],
        "landing": ["the Station Ludington dock", "Pentwater harbor", "Manistee harbor"],
        "state": ["conscious and alert, signs of hypothermia", "semiconscious and breathing, signs of hypothermia", "unresponsive, not breathing, CPR in progress"],
        "eta": ["five minutes", "ten minutes", "twenty minutes", "thirty minutes", "forty-five minutes", "one hour", "ninety minutes"],
        "range": ["one hundred", "two hundred", "three hundred", "four hundred", "five hundred", "seven hundred", "one thousand"],
        "junk": ["a drifting log", "a loose fender", "a bunch of old balloons", "a raft of gulls"],
        "view": ["the lighthouse, it's pretty far off", "the beach, but I can't get any closer", "just water, I can't see the shore"],
        "fuel": ["three quarters", "half", "one quarter"],
        "how": ["Conscious and alert, signs of hypothermia", "Semiconscious and breathing, signs of hypothermia", "Unresponsive, not breathing, CPR in progress"],
        "endurance": ["under one hour", "one hour", "two hours", "three hours or more"],
        "tower": ["south", "north"],
        // A 911 caller, by how far gone they are, and the same things said by the county. The order matches `Landmarks.Sight`.
        "sees": ["a tall lighthouse, white with a black middle, a long way off", "a tall white and black lighthouse, it's pretty close", "a little white lighthouse at the end of a pier", "some big sandy bluffs", "the beach, but I can't get to it", "a lighthouse, I don't know which one", "a light flashing, way off", "just water, I can't see land"],
        "seesLate": ["the tall lighthouse, far away", "the tall lighthouse, it's close", "a little lighthouse on a pier", "some bluffs", "the beach", "a lighthouse, I don't know", "a light, it's flashing", "only water"],
        "seesRelay": ["a tall lighthouse, white with a black middle, a long way off", "a tall white and black lighthouse, close by", "a small white lighthouse at the end of a pier", "high sandy bluffs", "the beach", "a lighthouse, but not which one", "a flashing light in the distance", "only water, no land"],
        "radius": ["fifty yards", "three hundred yards", "half a mile", "two miles"],
        "cell": ["northwest side of the Ludington tower", "southwest side of the Ludington tower", "northwest side of the north county tower", "southwest side of the north county tower"],
        "vest": ["They have a life jacket on", "They don't have a life jacket"],
        "span": ["fifteen minutes", "half an hour", "forty-five minutes", "an hour", "an hour and a half", "two hours", "three hours", "four hours", "five or six hours"],
    ]

    /// What builds 1 to 3 called the launch sites, in the same order.
    static let formerLaunchSites = ["the state park beach", "Stearns Park beach", "the beach south of the harbor"]

    static let lines: [Line] = [
        // The report
        Line("report", .fishingBoat, "Station Ludington, Station Ludington, this is the fishing vessel Second Wind. We just came up on a yellow kayak, adrift, with nobody in it. Position {lat:#} north, {lon:#} west. Over."),
        Line("askKayak", .station, "Second Wind, Station Ludington, roger. Please look the kayak over. Is there a paddle, a life jacket, or water inside? Over."),
        Line("kayakRoger", .fishingBoat, "Station Ludington, Second Wind, roger. We'll look it over and call you back in a couple of minutes. Over."),
        Line("thanks", .station, "Second Wind, Station Ludington, roger. Thank you for the report. Station Ludington, out."),
        Line("kayak", .fishingBoat, "Station Ludington, Second Wind. {paddle:paddle}, {jacket:jacket}, and {water:water}. We've looked around and don't see anyone. Over."),
        Line("rogerKayak", .station, "Second Wind, Station Ludington, roger. Please keep a sharp lookout. Station Ludington, out."),
        // Telephone and broadcast
        Line("callCounty", .station, "County, this is Station Ludington. We have an empty kayak adrift offshore. Please check the launch sites for a vehicle with an empty rack."),
        Line("countyRoger", .county, "Copy, Station Ludington. Sending a deputy to check the beaches now. We'll call you back in about twenty minutes."),
        Line("car", .county, "Station Ludington, County. We have a car with an empty kayak rack at {site:launch}. The parking slip says {time:@}. We're finding the family now."),
        Line("noCar", .county, "Station Ludington, County. We've checked all the launch sites. There's no car with a kayak rack at any of them."),
        Line("family", .county, "Station Ludington, County. We reached the family. {habit:habit}, and today they went out in {clothes:clothes}."),
        Line("rogerCounty", .station, "County, Station Ludington. Copy all, thank you."),
        Line("safe", .county, "Station Ludington, County. Good news. Your paddler is safe ashore. They swam in, walked to a house, and called us. Cold, but fine."),
        Line("wasHome", .county, "Station Ludington, County. Good news. We found the owner at home. The kayak blew off the beach and they never knew it was gone."),
        Line("broadcast", .station, "Pan-pan, pan-pan, pan-pan. All stations. This is Station Ludington. Break. An empty yellow kayak was found adrift off Ludington. A person may be in the water. Vessels in the area are asked to keep a sharp lookout, assist if possible, and report all sightings to Station Ludington. Out."),
        Line("sighted", .sailboat, "Station Ludington, this is the sailing vessel Kestrel. We saw someone paddling a yellow kayak at about {time:@}, about {miles:count} miles {direction:direction} of {mark:mark}. Over."),
        Line("rogerKestrel", .station, "Kestrel, Station Ludington, roger, thank you. Station Ludington, out."),
        // The boat
        Line("launch", .station, "Two nine five zero zero, Station Ludington. Launch for a possible person in the water. Proceed to the kayak's position. Search plan to follow. Over."),
        Line("mustering", .rescue29, "Station, five zero zero, roger. Underway in about {minutes:count} minutes. Over."),
        Line("underway", .rescue29, "Station, five zero zero. Underway with four persons on board, clear of the breakwaters. Over."),
        Line("needPlan", .rescue29, "Station, five zero zero. Underway and clear of the breakwaters, heading for the kayak's position. Ready for your search plan. Over."),
        Line("atKayak", .rescue29, "Station, five zero zero. On scene at the kayak's position. Ready for your search plan. Over."),
        Line("search", .station, "Five zero zero, Station Ludington. Your search is {pattern:pattern}, centered on {lat:#} north, {lon:#} west. First leg {heading:#}. Over."),
        Line("searchRogerNear", .rescue29, "Station, five zero zero, roger, {pattern:pattern}. Over."),
        Line("searchRoger", .rescue29, "Station, five zero zero, roger, {pattern:pattern}. We'll be on scene at {time:@}. Over."),
        Line("onScene", .rescue29, "Station, five zero zero. On scene. Datum marker buoy is in the water. Starting the search. On-scene endurance is {endurance:endurance}. Over."),
        Line("halfway", .rescue29, "Station, five zero zero. Halfway through the pattern, nothing sighted. Over."),
        Line("secondPass", .rescue29, "Station, five zero zero. First pass complete, nothing sighted. Coming right thirty degrees for a second pass. Over."),
        Line("askNext", .rescue29, "Station, five zero zero. Victor Sierra nearly complete, nothing sighted. Request your next pattern, Sierra Sierra or parallel track. Over."),
        Line("nextSquare", .station, "Five zero zero, Station Ludington. Sierra Sierra next. Over."),
        Line("nextTracks", .station, "Five zero zero, Station Ludington. Parallel track next. Over."),
        Line("nextUp", .rescue29, "Station, five zero zero. Victor Sierra complete. Starting {pattern:pattern}, centered on the marker buoy. Over."),
        Line("complete", .rescue29, "Station, five zero zero. Pattern complete, nothing sighted. Seas {seas:seas}. Ready for a new search plan. Over."),
        Line("standBy", .station, "Five zero zero, Station Ludington, roger. New search plan to follow. Wait. Out."),
        Line("rogerBoat", .station, "Five zero zero, Station Ludington, roger. Out."),
        Line("sighting", .rescue29, "Station, five zero zero. We have something in the water, bearing {bearing:#}, {range:range} yards. Closing to check it. Over."),
        // "Resume the search" is the SAR guide's own wording (070-11, page 15). The rest is a GUESS: no published example of these calls was found.
        Line("resumeTell", .station, "Five zero zero, Station Ludington. Return to where you left the pattern, and resume your search. Over."),
        Line("resumeRoger", .rescue29, "Station, five zero zero, roger. Returning to where we left the pattern. Over."),
        Line("resumed", .rescue29, "Station, five zero zero. Back on the pattern, where we left it. Resuming the search. Over."),
        Line("junk", .rescue29, "Station, five zero zero. It's {junk:junk}. Resuming the search. Over."),
        Line("foundWell", .rescue29, "Station, five zero zero. We have the paddler. Conscious and alert, shivering, signs of hypothermia. Over."),
        Line("foundPoor", .rescue29, "Station, five zero zero. We have the paddler. Semiconscious and breathing, signs of hypothermia. Request an ambulance. Over."),
        Line("foundLost", .rescue29, "Station, five zero zero. We have recovered the paddler. Unresponsive, not breathing, no pulse. CPR in progress. Over."),
        // Meeting the ambulance
        Line("medicAsk", .station, "County, Station Ludington. Request an ambulance at {landing:landing}. One kayaker, {state:state}. The boat will be there in about {eta:eta}."),
        Line("medicYes", .county, "Station Ludington, County. An ambulance is on the way to {landing:landing}."),
        Line("medicTell", .station, "Five zero zero, Station Ludington. An ambulance will meet you at {landing:landing}. Over."),
        Line("medicRoger", .rescue29, "Station, five zero zero, roger. Heading for {landing:landing}. Over."),
        Line("medicHeard", .rescue29, "Station, five zero zero, roger. Over."),
        Line("boatTo", .station, "Two nine five zero zero, Station Ludington. Bring your survivor to {landing:landing}. Over."),
        Line("boatGoes", .rescue29, "Station, five zero zero. Our survivor can't wait. Heading for {landing:landing}. Over."),
        Line("dockWaits", .rescue29, "Station, five zero zero. Moored at {landing:landing}. The ambulance isn't here yet. Over."),
        Line("patrolWaits", .patrol, "Station Ludington, Marine Patrol. Moored at your dock. The ambulance isn't here yet. Over."),
        Line("harborWaits", .harborOne, "Station Ludington, Harbor One. Moored at your dock. The ambulance isn't here yet. Over."),
        Line("medicThere", .county, "Station Ludington, County. The ambulance is standing by at {landing:landing}."),
        Line("handover", .rescue29, "Station, five zero zero. Moored at {landing:landing}. The medics have the patient. Over."),
        Line("recall", .station, "Five zero zero, Station Ludington. Return to station. Over."),
        Line("returning", .rescue29, "Station, five zero zero, roger. Returning to station. Out."),
        Line("fuelState", .rescue29, "Station, five zero zero. Operations normal. Position {lat:#} north, {lon:#} west. Fuel is at {fuel:fuel}. Over."),
        Line("endurance", .rescue29, "Station, five zero zero. On-scene endurance is {endurance:endurance}. Over."),
        Line("low", .rescue29, "Station, five zero zero. Thirty minutes of search time left, then we return to station. Over."),
        Line("crewLimit", .rescue29, "Station, five zero zero. We're at our crew hours limit, returning to station. Over."),
        Line("fuel", .rescue29, "Station, five zero zero. We're down to our fuel reserve and returning to station. Over."),
        Line("weather", .rescue29, "Station, five zero zero. Seas are {seas:seas}, past our limits. Returning to station. Over."),
        Line("ready", .rescue29, "Station, five zero zero. Refueled, and the crew is relieved. Ready to launch. Over."),
        // Refusals
        Line("roughGo", .rescue29, "Station, five zero zero, roger. Seas are {seas:seas}, more than we usually go out in. Sector has cleared us, and we'll take it slow. Underway in about {minutes:count} minutes. Over."),
        Line("roughOn", .rescue29, "Station, five zero zero. Seas are {seas:seas} now, more than we usually work in. We're slowing down and staying with it. Over."),
        Line("refuseWeather", .rescue29, "Station, five zero zero, unable. Conditions are past our limits, with seas at {seas:seas}. We'll be ready when they ease. Over."),
        Line("refuseShoal", .rescue29, "Station, five zero zero, unable. Part of that search is on land or in water too shallow for us. Request a new plan. Over."),
        Line("refuseFuel", .rescue29, "Station, five zero zero, unable. That search is past our fuel limit. Request a shorter search. Over."),
        Line("refuseHours", .rescue29, "Station, five zero zero, unable. That's past our crew hours limit. Request a shorter search. Over."),
        // The sheriff's boat, which can be asked but not ordered
        Line("patrolAsk", .station, "Marine Patrol, this is Station Ludington. We have an empty kayak adrift off Ludington, possible person in the water. Request you launch and assist with the search. Advise if able. Over."),
        Line("patrolYes", .patrol, "Station Ludington, Marine Patrol. Affirmative, we can assist. Underway in ten minutes. Where do you want us? Over."),
        Line("patrolNo", .patrol, "Station Ludington, Marine Patrol. Negative, we have no crew available. Over."),
        Line("patrolRough", .patrol, "Station Ludington, Marine Patrol. Negative, conditions are past our limits. Call again if they ease. Over."),
        Line("patrolBeach", .station, "Marine Patrol, Station Ludington, roger. Request you search along the beach. Report any sightings. Over."),
        Line("patrolKayak", .station, "Marine Patrol, Station Ludington, roger. Request you search the area around the kayak. Report any sightings. Over."),
        Line("patrolOut", .patrol, "Station Ludington, Marine Patrol. Clear of the harbor, two persons on board. Over."),
        Line("patrolAskStatus", .station, "Marine Patrol, Station Ludington. Request your status. Over."),
        Line("patrolStatus", .patrol, "Station Ludington, Marine Patrol. Nothing sighted, still searching. Over."),
        Line("patrolLow", .patrol, "Station Ludington, Marine Patrol. We have about thirty minutes left to search. Over."),
        Line("patrolIn", .patrol, "Station Ludington, Marine Patrol. Nothing sighted. Returning to the dock. Over."),
        Line("patrolHome", .patrol, "Station Ludington, Marine Patrol. Nothing sighted. Low on fuel, heading in. Over."),
        Line("patrolWell", .patrol, "Station Ludington, Marine Patrol. We have your paddler. Conscious and alert, signs of hypothermia. Heading in. Over."),
        Line("patrolPoor", .patrol, "Station Ludington, Marine Patrol. We have your paddler. Semiconscious and breathing, signs of hypothermia. Heading in. Over."),
        Line("patrolLost", .patrol, "Station Ludington, Marine Patrol. We have recovered your paddler. Unresponsive, not breathing. CPR in progress, heading in. Over."),
        Line("patrolMedic", .station, "Marine Patrol, Station Ludington, roger. An ambulance will meet you at the Station Ludington dock. Over."),
        Line("patrolHandover", .patrol, "Station Ludington, Marine Patrol. Moored at your dock. The medics have the patient. Over."),
        // The city's boat, which keeps to the harbor and the beaches beside it
        Line("harborAsk", .station, "Harbor One, this is Station Ludington. We have an empty kayak adrift off Ludington, possible person in the water. Request you launch and search near the harbor. Advise if able. Over."),
        Line("harborYes", .harborOne, "Station Ludington, Harbor One, wilco. We'll search the beaches near the harbor. Over."),
        Line("harborNo", .harborOne, "Station Ludington, Harbor One. Negative, no crew available. Over."),
        Line("harborRough", .harborOne, "Station Ludington, Harbor One. Negative, conditions are past our limits. Over."),
        Line("harborAskStatus", .station, "Harbor One, Station Ludington. Request your status. Over."),
        Line("harborStatus", .harborOne, "Station Ludington, Harbor One. Nothing sighted, still searching. Over."),
        Line("harborLow", .harborOne, "Station Ludington, Harbor One. We have about thirty minutes left to search. Over."),
        Line("harborIn", .harborOne, "Station Ludington, Harbor One. Nothing sighted. Returning to the dock. Over."),
        Line("harborHome", .harborOne, "Station Ludington, Harbor One. Nothing sighted. Low on fuel, heading in. Over."),
        Line("harborFound", .harborOne, "Station Ludington, Harbor One. We have your paddler. {how:how}. Heading in. Over."),
        Line("harborMedic", .station, "Harbor One, Station Ludington, roger. An ambulance will meet you at the Station Ludington dock. Over."),
        Line("harborHandover", .harborOne, "Station Ludington, Harbor One. Moored at your dock. The medics have the patient. Over."),
        // Sector
        Line("window", .sector, "Station Ludington, Sector Lake Michigan. Our survival model shows little time left. Request your recommendation on the search. Over."),
        Line("rogerSector", .station, "Sector, Station Ludington, roger. Continuing the search. Over."),
        Line("suspend", .station, "Sector Lake Michigan, Station Ludington. We recommend suspending the active search, pending further developments. Over."),
        Line("suspendRoger", .sector, "Station Ludington, Sector, we concur. Active search suspended, pending further developments. We will notify the family. Sector, out."),
        // The paddler's own radio
        Line("mayday", .paddler, "Hello? Can anybody hear me? I fell out of my kayak and I can't find it. I'm in the water. Please help."),
        Line("askCount", .station, "Person in the water, this is Station Ludington. We hear you. Hold the radio up high and count slowly to ten. Over."),
        Line("counting", .paddler, "One. Two. Three. Four. Five. Six. Seven. Eight. Nine. Ten."),
        Line("askSee", .station, "Person in the water, this is Station Ludington. We hear you and help is coming. What can you see from there? Over."),
        Line("see", .paddler, "I can see {view:view}. I'm really cold. Please hurry."),
        Line("rogerPaddler", .station, "Person in the water, Station Ludington. Stay with your gear, keep your knees up, and save your battery. A boat is on its way. Over."),
        Line("sayAgain", .station, "Station calling Station Ludington, you are broken and weak. Say again. Over."),
        // A 911 call. The county states what it has and leaves the judging to the station.
        Line("phoneFix", .county, "Station Ludington, this is Mason-Oceana 911. I've got a kayaker on the line, in the water and separated from the boat. At {time:@}, the phone was at {lat:#} north, {lon:#} west, within {radius:radius}."),
        Line("phoneTower", .county, "Station Ludington, this is Mason-Oceana 911. I've got a kayaker on the line, in the water and separated from the boat. All we have is a cell tower and a direction from it. That is, {cell:cell}."),
        Line("phoneNone", .county, "Station Ludington, this is Mason-Oceana 911. I've got a kayaker on the line, in the water and separated from the boat. We're not getting a location."),
        Line("takeCall", .station, "County, Station Ludington. Put them through, please."),
        Line("askRelay", .station, "County, Station Ludington. Please stay on with them and tell us what they say."),
        Line("relayRoger", .county, "Will do. I'll ask, and tell you what they say."),
        Line("relayWear", .county, "Station Ludington, County. {vest:vest}, and they're in {clothes:clothes}."),
        Line("relaySee", .county, "Station Ludington, County. The caller can see {sees:seesRelay}."),
        Line("relayTime", .county, "Station Ludington, County. They think they've been in the water {span:span}. They've hung up to save the battery."),
        Line("lostCall", .county, "Station Ludington, County. We lost the call. We're trying them back."),
        Line("backFix", .county, "Station Ludington, County. I have your kayaker back on the line. At {time:@}, the phone was at {lat:#} north, {lon:#} west, within {radius:radius}."),
        Line("backNone", .county, "Station Ludington, County. I have your kayaker back on the line. No location this time."),
        Line("noAnswer", .county, "Station Ludington, County. The phone's going straight to voicemail."),
        Line("callHello", .caller, "Hello? Hi. I fell out of my kayak, and it blew away from me. I'm in the lake. I can't get to shore."),
        Line("callAgain", .caller, "Hi, it's me again. I'm still out here."),
        Line("callSee", .caller, "Okay, um. I can see {sees:sees}."),
        Line("callWearYes", .caller, "Yeah, I've got a life jacket on, and {clothes:clothes}."),
        Line("callWearNo", .caller, "No, no life jacket. Just {clothes:clothes}."),
        Line("callTime", .caller, "I don't know. Maybe {span:span}, I think."),
        Line("callBye", .caller, "Okay. Okay. Please hurry."),
        Line("lateHello", .caller, "Hello? I'm so cold. I can't stop shaking."),
        Line("lateAgain", .caller, "I'm still here. I can't really feel my hands. Are you close?"),
        Line("lateSee", .caller, "I see {sees:seesLate}."),
        Line("lateWearYes", .caller, "Life jacket, yeah. And {clothes:clothes}."),
        Line("lateWearNo", .caller, "No life jacket. I'm in {clothes:clothes}."),
        Line("lateTime", .caller, "A long time. I think {span:span}."),
        Line("lateBye", .caller, "Okay. I'll try."),
        Line("phSee", .station, "This is Station Ludington. We're here to help you. Look all the way around. What can you see?"),
        Line("phWear", .station, "Do you have a life jacket on? And what are you wearing?"),
        Line("phTime", .station, "About how long have you been in the water?"),
        Line("phStay", .station, "Pull your knees up to stay warm, and keep the phone dry. We're ending this call now to save your battery. Leave the phone on, and call back if anything changes."),
        Line("phAgain", .station, "You cut out on me. Say that one more time?"),
        Line("askLink", .station, "Sector Lake Michigan, Station Ludington. Please text a location link to the kayaker's phone. Over."),
        Line("linkRoger", .sector, "Station Ludington, Sector, roger. Sending it now. Over."),
        Line("linkFix", .sector, "Station Ludington, Sector. They opened the link. At {time:@}, the phone was at {lat:#} north, {lon:#} west, within {radius:radius}. Over."),
        Line("linkNone", .sector, "Station Ludington, Sector. The link hasn't been opened. Over."),
        Line("thankSector", .station, "Sector, Station Ludington, roger, thank you. Out."),
        Line("bearing", .console, "Direction finder, {tower:tower} tower: bearing {bearing:#} true."),
    ]
    static let byID: [String: Line] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static let all = lines + closingLines + storyLines + ferryLines + trafficLines + newerLines + littleCreekLines + nearbyLines + teamLines + patternLines + secondLines + planeLines
    /// The calls that say an aircraft is being launched. The alarm sounds with each of them.
    public static let launchesAircraft = all.map(\.id).filter { $0.hasPrefix("heloYes") }
    /// A line can have its own words for one kind of case: "launch@ice" stands in for "launch".
    /// The line as this kind of case words it. A wording that was written for another coast gives way to the plain one.
    static func variant(_ id: String, _ kind: CaseKind?) -> String { kind.map { "\(id)@\($0.rawValue)" }.flatMap { byID[$0] }.flatMap { isHeard($0, on: Coast.now.id) ? $0.id : nil } ?? (kind?.isBay == true ? byID[id + "@bay"]?.id : nil) ?? id }

    enum Part { case fixed(String), list(slot: String, list: String), digits(slot: String), time(slot: String) }
    static func parts(_ template: String) -> [Part] {
        var out: [Part] = [], rest = Substring(template)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            if open > rest.startIndex { out.append(.fixed(String(rest[..<open]))) }
            let f = rest[rest.index(after: open)..<close].split(separator: ":")
            out.append(f[1] == "@" ? .time(slot: String(f[0])) : f[1] == "#" ? .digits(slot: String(f[0])) : .list(slot: String(f[0]), list: String(f[1])))
            rest = rest[rest.index(after: close)...]
        }
        if !rest.isEmpty { out.append(.fixed(String(rest))) }
        return out
    }
    static func pieces(_ id: String, _ values: [String: String]) -> (Speaker, [Piece]) {
        guard let line = byID[id] else { preconditionFailure("No line called \(id)") }
        return (line.speaker, parts(line.template).map { p in
            switch p {
            case .fixed(let s): return Piece(kind: .words, text: local(s, Coast.now.id))
            case .digits(let slot): return Piece(kind: .digits, text: values[slot]!)
            case .time(let slot): return Piece(kind: .time, text: values[slot]!)
            case .list(let slot, let list):
                precondition(Script.list(list).contains(values[slot]!), "\(values[slot]!) is not in the \(list) list")
                return Piece(kind: .words, text: values[slot]!)
            }
        })
    }

    /// What a recorded stretch says once spaces and leading or trailing punctuation are gone.
    public static func spoken(_ s: String) -> String {
        s.trimmingCharacters(in: CharacterSet(charactersIn: " ,.;")).replacingOccurrences(of: "  ", with: " ")
    }
    public static let digits = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "."]
    /// How a time is said, from Heather: in pairs, "eleven eleven", "oh-nine oh-five", "thirteen hundred". One digit at a time, with
    /// "zero" for 0, is only for a poor signal or a repeat, and for the hour after midnight, which has no pair. GUESS for that hour.
    static func timeWords(_ speaker: Speaker, _ t: String) -> [String] {
        let one = t.compactMap(\.wholeNumberValue); guard one.count == 4, one[0] + one[1] > 0 else { return one.map { "digit \($0)" } }
        func pair(_ a: Int, _ b: Int) -> [String] {
            if a == 0 { return ["oh \(b)"] }
            if a == 1 || b == 0 { return ["\(a)\(b)"] }
            return ["\(a)0", counts.contains(speaker) || b == 9 ? "\(b)" : "digit \(b)"]       // "niner" is only for single digits
        }
        return pair(one[0], one[1]) + (one[2] + one[3] == 0 ? ["hundred"] : pair(one[2], one[3]))
    }
    static func slowly(_ p: [Piece]) -> [Piece] { p.map { $0.kind == .time ? Piece(kind: .digits, text: $0.text) : $0 } }
    /// Speakers whose counts are already recorded as plain words, which their times can use.
    private static let counts = Set(lines.filter { $0.template.contains(":count}") }.map(\.speaker))
    /// File name for a recording. It depends only on the speaker and the words.
    public static func clipName(_ speaker: Speaker, _ words: String, on coast: Coast.ID = Coast.now.id) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in words.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        return "\(voice(speaker, coast))-" + String(repeating: "0", count: max(0, 16 - String(h, radix: 16).count)) + String(h, radix: 16)
    }
    /// A position is said with its units: "four three degrees, five eight decimal two minutes". SOURCE: "The words 'degrees,' 'minutes,' and
    /// 'decimal' MUST be verbalized" (NENA-STA-048.1-2026, 4.3). A heading or a bearing is only its digits.
    static func isPosition(_ s: String) -> Bool { s.contains(" ") && s.contains(".") }
    static func figures(_ s: String) -> [String] {
        let unit = isPosition(s)
        return s.compactMap { digits.contains(String($0)) ? "digit " + String($0) : unit && $0 == " " ? "degrees" : nil } + (unit ? ["minutes"] : [])
    }
    /// The recordings needed to play a line, in order.
    public static func clips(_ speaker: Speaker, _ piece: Piece) -> [String] {
        switch piece.kind {
        case .words: return parts(speaker, spoken(piece.text)).map { clipName(speaker, $0) }
        case .digits: return figures(piece.text).map { clipName(speaker, $0) }
        case .time: return timeWords(speaker, piece.text).map { clipName(speaker, $0) }
        }
    }
    /// Openings said once and reused by every call that starts with them, like an audio sprite sheet (Heather). Longest first.
    static let openers: [Speaker: [String]] = [
        .station: ["Pan-pan, pan-pan, pan-pan. All stations. This is Station Ludington. Break", "Two nine five zero zero, Station Ludington", "Sector Lake Michigan, Station Ludington", "Marine Patrol, this is Station Ludington",
                   "Marine Patrol, Station Ludington, roger", "Harbor One, this is Station Ludington", "Manitowoc harbor, Station Ludington", "Silver Lining, Station Ludington", "Wolverine, this is Station Ludington", "Lazy Daze, Station Ludington",
                   "County, Station Ludington", "Five zero zero, Station Ludington",
                   "Bridge police, Station Little Creek", "Meridian Star, Station Little Creek", "Ocean Lark, Station Little Creek", "Iron Harvest, Station Little Creek", "Blue Errand, Station Little Creek", "Petrel, Station Little Creek"],
        .rescue29: ["Station, five zero zero, roger", "Station, five zero zero"], .county: ["Station Ludington, County"], .sector: ["Station Ludington, Sector"], .searchPlane: ["Station Ludington, Rescue two zero one seven, roger", "Station Ludington, Rescue two zero one seven"], .helo: ["Station Ludington, Rescue six zero five niner, roger", "Station Ludington, Rescue six zero five niner"], .patrol: ["Station Ludington, Marine Patrol"],
        .harborOne: ["Station Ludington, Harbor One"], .tug: ["Station Ludington, Lake Runner"], .towboat: ["Station Ludington, Muskegon Tow"], .ferry: ["Station Ludington, Wolverine, roger", "Station Ludington, Wolverine"], .iceTeam: ["Station, ice team"], .skipper: ["Station Ludington, Lazy Daze"],
        .pilot: ["Station Little Creek, Meridian Star"], .bridgePolice: ["Station Little Creek, bridge police"], .cruiseShip: ["Station Little Creek, Ocean Lark"], .coalShip: ["Station Little Creek, Iron Harvest"], .cutter: ["Station Little Creek, cutter Petrel"],
    ]
    /// Calls that carry real feeling are recorded in one breath, so their opening isn't borrowed from a calmer call.
    private static let charged = ["CPR", "did not survive", "holding on to the pieces", "lost the phone", "getting bad", "has gone aground", "ice is cracking", "lost his grip", "We see him!", "He is gray", "We are afloat"]
    /// Lines recorded before openings were shared. They stay whole.
    private static let wholes = Set(lines.flatMap { l in parts(l.template).compactMap { if case .fixed(let s) = $0 { return clipName(l.speaker, spoken(s), on: .ludington) }; return nil } })
    /// The recordings that make up some words: usually one, or a shared opening and the rest.
    static func parts(_ speaker: Speaker, _ words: String) -> [String] {
        guard !words.isEmpty else { return [] }
        guard let o = openers[speaker]?.flatMap({ [$0, local($0, .marquette), local($0, .littlecreek)] }).first(where: { words.hasPrefix($0 + ". ") }), !charged.contains(where: words.contains), !wholes.contains(clipName(speaker, words, on: .ludington)) else { return [words] }
        return [o, spoken(String(words.dropFirst(o.count)))]
    }
    /// Lines that wait for voices, with the instructor's talks at the world map. Until they are recorded, the game shows them as text.
    /// New lines go in `unrecorded` until the voice tool has recorded them, and so do the voices and names that only Marquette has.
    static let unrecorded: [Line] = nearbyLines + teamLines + patternLines + secondLines + planeLines + storyLines.filter { $0.id.hasPrefix("fuel") || $0.id.hasPrefix("fly") || ["farTo", "farRoger", "farSector", "farSectorYes", "farGoes", "farUrgent", "farWaits", "farDone"].contains($0.id) }
    /// Said at Ludington already, and waiting for Little Creek's own voices.
    static let unrecordedAtLittleCreek: Set<String> = ["patrolRoger"]
    static let marquetteIsRecorded = false, littleCreekIsRecorded = true
    public static let awaitingVoice: Set<String> = {
        let new = Set(unrecorded.map(\.id)), done = all.filter { !new.contains($0.id) }
        var old = names(of: done, on: marquetteIsRecorded ? [.ludington, .marquette] : [.ludington], steps: Lesson.all.filter { !$0.isUnvoiced }.flatMap(\.steps))
        if !marquetteIsRecorded { old += names(of: done.filter(wasHeard), on: [.marquette], steps: []).filter { !$0.name.hasPrefix("marquette") && !isNewAtMarquette($0.words) } }
        if littleCreekIsRecorded { old += names(of: done.filter { !unrecordedAtLittleCreek.contains($0.id) }, on: [.littlecreek], steps: []) }
        return Set(recordings.map(\.name)).subtracting(old.map(\.name))
    }()
    /// Every recording the game can ask for: (file name, speaker, words). The voice tool reads this.
    public static var recordings: [(name: String, speaker: Speaker, words: String)] { names(of: all, on: [.ludington, .marquette, .littlecreek], steps: (Lesson.all + Lesson.career).flatMap(\.steps)) }
    /// The recordings one station needs, and its script as the voice tool reads it.
    public static func recordings(at coast: Coast.ID) -> [(name: String, speaker: Speaker, words: String)] { names(of: all, on: [coast], steps: []) }
    public static func source(at coast: Coast.ID) -> String {
        var out = "static let lists\n"
        for k in lists.keys.sorted() { let words = list(k, coast).map { "\"" + $0 + "\"" }; out += "    \"\(k)\": [" + words.joined(separator: ", ") + "],\n" }
        out += "static let lines\n"
        for l in all where isHeard(l, on: coast) && isPlayed(l, on: coast) { out += "    Line(\"\(l.id)\", .\(l.speaker.rawValue), \"" + local(l.template, coast) + "\"),\n" }
        return out
    }
    private static func names(of lines: [Line], on coasts: [Coast.ID], steps: [String]) -> [(name: String, speaker: Speaker, words: String)] {
        var seen = Set<String>(), out: [(String, Speaker, String)] = [], place = Coast.ID.ludington
        func add(_ s: Speaker, _ words: String) {
            let n = clipName(s, words, on: place)
            if !words.isEmpty, seen.insert(n).inserted { out.append((n, s, words)) }
        }
        for coast in coasts { place = coast; for l in lines where !l.speaker.isSilent && isHeard(l, on: coast) && isPlayed(l, on: coast) {
            for p in parts(l.template) {
                switch p {
                case .fixed(let s): for w in Script.parts(l.speaker, spoken(local(s, coast))) { add(l.speaker, w) }
                case .list(_, let list): for w in Script.list(list, coast) { add(l.speaker, spoken(w)) }
                case .digits(let slot): for d in digits { add(l.speaker, "digit " + d) }; if ["lat", "lon"].contains(slot) { add(l.speaker, "degrees"); add(l.speaker, "minutes") }
                case .time:
                    for d in digits { add(l.speaker, "digit " + d) }
                    for m in 0..<1440 { for w in timeWords(l.speaker, String(format: "%02d%02d", m / 60, m % 60)) { add(l.speaker, w) } }
                }
            }
        } }
        place = .ludington; for s in steps { add(.instructor, spoken(s)) }
        return out
    }
}

/// One entry in the radio log.
public struct Message: Codable, Equatable, Identifiable, Sendable {
    public let id: Int, time: Double, speaker: Speaker, line: String, pieces: [Piece]
    /// 1 is clear, 0 is gone. Pieces lost to fading are listed by index.
    public let quality: Double, lost: [Int]
    /// Who the station is talking to, `.station` for everyone. Nil for other speakers, where it isn't known, and in logs from before build 22.
    public let to: Speaker?
    public init(id: Int, time: Double, speaker: Speaker, line: String, pieces: [Piece], quality: Double, lost: [Int], to: Speaker? = nil) {
        self.to = to; self.id = id; self.time = time; self.speaker = speaker; self.line = line; self.pieces = pieces; self.quality = quality; self.lost = lost
    }
    public var text: String {
        pieces.enumerated().map { i, p in
            lost.contains(i) ? " ... " : p.text
        }.joined().replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }

    /// The words in order, and when each is said, in seconds from the start of the sound. `clips` holds the length of each
    /// recording, piece by piece, in samples. `times` says when each word of a recording starts, in seconds from the start of that
    /// recording, by its name. A recording that has none, or whose times can't be right, spreads its words by their letters.
    public func words(clips: [[Int]], times: [String: [Double]] = [:]) -> [(text: String, start: Double)] {
        var letters: [(Character, Double)] = [], at = RadioSound.lead(isInRoom: speaker == .instructor, isClean: speaker.isPhone || speaker == .station)
        let gap = speaker == .instructor ? 0 : RadioSound.gap
        for (i, p) in pieces.enumerated() {
            let begin = at, spans = (i < clips.count ? clips[i] : []).map { n in let s = at; at += Double(n) / RadioSound.sampleRate; defer { at += gap }; return (s, at) }
            if lost.contains(i) { letters += " ... ".map { ($0, begin) }; continue }
            let text = Array(p.text), end = spans.last?.1 ?? begin
            var digit = 0
            // A call that opens with a shared recording changes over where its own words begin.
            let turn = p.kind == .words && spans.count == 2 ? Script.parts(speaker, Script.spoken(p.text))[0].count + 1 : 0
            let known = times.isEmpty ? [] : starts(p, spans, times), first = p.text.prefix { " ,.;".contains($0) }.count
            var word = -1
            for (k, c) in text.enumerated() {
                if p.kind == .words, k >= first, c != " ", k == first || text[k - 1] == " " { word += 1 }
                if !known.isEmpty, let t = known[min(max(word, 0), known.count - 1)], p.kind != .digits {
                    letters.append((c, t))
                } else if p.kind == .digits {
                    letters.append((c, digit < spans.count ? (digit < known.count ? known[digit] : nil) ?? spans[digit].0 : end))
                    if Script.digits.contains(String(c)) || c == " " && Script.isPosition(p.text) { digit += 1 }
                } else if turn > 0 {
                    let s = k <= turn ? spans[0] : spans[1], share = k <= turn ? Double(k) / Double(turn + 1) : Double(k - turn - 1) / Double(max(text.count - turn - 1, 1))
                    letters.append((c, s.0 + (s.1 - s.0) * share))
                } else { letters.append((c, begin + (end - begin) * Double(k) / Double(max(text.count, 1)))) }
            }
        }
        return letters.split { $0.0 == " " }.map { (String($0.map(\.0)), $0.first!.1) }
    }
    /// When each word of a piece is said, one recording after another, from the times stored with the recordings. Nil where they aren't known.
    private func starts(_ p: Piece, _ spans: [(Double, Double)], _ times: [String: [Double]]) -> [Double?] {
        let names = Script.clips(speaker, p); guard names.count == spans.count else { return [] }
        let texts = p.kind == .words ? Script.parts(speaker, Script.spoken(p.text)) : names
        return zip(zip(names, texts), spans).flatMap { clip, span -> [Double?] in
            let n = p.kind == .words ? clip.1.split(separator: " ").count : 1
            guard let t = times[clip.0], t.count == n, zip(t, t.dropFirst()).allSatisfy(<=), t.first! >= 0, span.0 + t.last! < span.1 else { return Array(repeating: nil, count: n) }
            return t.map { span.0 + $0 }
        }
    }

    /// How long each part would take to say, in samples, for a call with no recording yet. Its words then come up at the pace of
    /// speech, in silence, and the calls after it wait their turn.
    public var silentClips: [[Int]] {
        pieces.enumerated().map { i, p in
            if lost.contains(i) { return [Int(0.4 * RadioSound.sampleRate)] }
            let n = Script.clips(speaker, p).count
            let each = p.kind == .words ? Double(p.text.count) / 17 / Double(max(n, 1)) : p.kind == .digits ? 0.32 : 0.45        // GUESS: about 170 words a minute
            return Array(repeating: Int(each * RadioSound.sampleRate), count: n)
        }
    }
    /// The whole length of such a call, in samples.
    public var silentLength: Int {
        let clips = silentClips.flatMap { $0 }, lead = RadioSound.lead(isInRoom: speaker == .instructor, isClean: speaker.isPhone || speaker == .station)
        return clips.reduce(0, +) + Int((lead + Double(clips.count) * (speaker == .instructor ? 0 : RadioSound.gap) + 0.3) * RadioSound.sampleRate)
    }

    /// The same call in today's words. A case saved in an older build keeps its log, and that log would otherwise mix old
    /// names with new ones.
    func refreshed() -> Message {
        guard let l = Script.byID[line] else { return self }
        let parts = Script.parts(l.template)
        var old = pieces, gone = lost
        // Before build 5 the crew also said what they were wearing.
        if line == "mustering", old.count == parts.count + 2 { old.removeSubrange(1...2); gone = gone.compactMap { $0 == 0 ? 0 : $0 > 2 ? $0 - 2 : nil } }
        guard old.count == parts.count else { return self }
        var new: [Piece] = []
        for (p, o) in zip(parts, old) {
            switch p {
            case .fixed(let s): guard o.kind == .words else { return self }; new.append(Piece(kind: .words, text: Script.local(s, Coast.now.id)))
            case .digits, .time: guard o.kind != .words else { return self }; new.append(o)
            case .list(_, let list):
                let was = Script.formerLaunchSites.firstIndex(of: o.text)
                new.append(list == "launch" && was != nil ? Piece(kind: .words, text: Script.list("launch")[was!]) : o)
            }
        }
        return Message(id: id, time: time, speaker: speaker, line: line, pieces: new, quality: quality, lost: gone, to: to)
    }
}
