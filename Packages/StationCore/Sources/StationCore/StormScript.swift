import Foundation

// Every call of the November storm. All of it is invented, and none of it uses words from the real night. Text only until Heather has played it.
//
// SOURCE for the procedure: the FCC's 1974 study guide for the radiotelephone operator permit: "Mayday" three times for distress and "Pan" three times for urgency.
// GUESS: the form of the answer to a Mayday follows a later rule, 47 CFR 80.322. "Understood" is everyday speech and wasn't checked against a period source.

public enum StormSpeaker: String, Codable, CaseIterable, Sendable {
    case station, marsh, tolliver, airStation, plane, helo1, helo2, trenton, c130, cutters, lifeboatStation, ship1, ship2, ship3, desk
    /// Telephone and teletype, which don't fade.
    public var isPhone: Bool { [.airStation, .trenton, .cutters, .lifeboatStation].contains(self) }
    /// Notes the desk writes down. Nobody says them.
    public var isNote: Bool { self == .desk }
}

public struct StormMessage: Codable, Equatable, Identifiable, Sendable { public let id: Int, time: Double, speaker: StormSpeaker, line: String, text: String }

/// A reply the player can tap, and what it does.
public struct StormReply: Codable, Equatable, Sendable {
    public enum Act: String, Codable, Sendable { case askHelp, callBack, keepWatch, holdOn, mayday, sendPlane, onTheWay, standBy, understood, callAgain, keepLooking, acceptRefusal, press, giveArea }
    public let act: Act, label: String
    init(_ a: Act, _ l: String) { act = a; label = l }
}
public struct StormPrompt: Codable, Equatable, Sendable { public let message: Int, replies: [StormReply]; let who: StormUnit?; let expires: Double }

enum StormScript {
    /// The ships at anchor. Heather's plan: only the invented ships change from year to year. Web searches found no real ship with any of these names; registers weren't checked.
    static let names = ["Ellery Voss", "Marian Haldane", "Otto Lindgren", "Clement Rourke", "Gordon Pike", "Harriet Sloane"]
    static func ships(year: Int) -> [String] { let n = names.count, a = ((year * 5) % n + n) % n; return [names[a], names[(a + 1) % n], names[(a + 3) % n]] }

    static let lines: [String: (StormSpeaker, String)] = [
        // The Aiden Marsh
        "pan": (.marsh, "Pan, Pan, Pan. This is Aiden Marsh, Aiden Marsh, Aiden Marsh. Two two miles northwest of Whitefish Point, bound for Whitefish Bay. We have water coming into the engine room. Two six persons on board. Request you stand by on this channel. Over."),
        "panHelp": (.station, "Aiden Marsh, this is Station Sault Ste. Marie. I received your Pan. Standing by on channel one six. What help do you need? Over."),
        "panCallBack": (.station, "Aiden Marsh, this is Station Sault Ste. Marie. I received your Pan. Call me again if it gets worse. Over."),
        "anyVessel": (.marsh, "Station Sault Ste. Marie, this is Aiden Marsh. Any vessel that can stay near us. I can't turn her around in this sea. Over."),
        "stay": (.station, "Aiden Marsh, Station Sault Ste. Marie. Understood. Stay on this channel. We are listening. Over."),
        "mayday": (.marsh, "Mayday, Mayday, Mayday. This is Aiden Marsh, Aiden Marsh, Aiden Marsh. One nine miles northwest of Whitefish Point. We have lost the engine, and we are lying across the seas. Two six persons on board, all in life jackets. Request immediate assistance. Over."),
        "maydayRoger": (.station, "Mayday. Aiden Marsh, Aiden Marsh, Aiden Marsh, this is Station Sault Ste. Marie, Station Sault Ste. Marie, Station Sault Ste. Marie. Received. Mayday."),
        "aircraftComing": (.station, "Aiden Marsh, this is Station Sault Ste. Marie. An aircraft is on the way to you from Traverse City. Over."),
        "aircraftSending": (.station, "Aiden Marsh, this is Station Sault Ste. Marie. We are sending an aircraft from Traverse City. Over."),
        "maydayStandBy": (.station, "Aiden Marsh, this is Station Sault Ste. Marie. Stand by. We are finding you help. Over."),
        "rising": (.marsh, "Station Sault Ste. Marie, Aiden Marsh. The water is still rising. We can't lower a boat in this. Over."),
        "cut": (.marsh, "Station Sault Ste. Marie, Aiden Marsh. My position is now one eight ..."),
        "callAgain": (.station, "Aiden Marsh, Aiden Marsh, Aiden Marsh, this is Station Sault Ste. Marie. Do you hear me? Over."),
        "nothing": (.desk, "No answer. Only static."),
        // The Warren Tolliver
        "watchAsk": (.station, "Warren Tolliver, this is Station Sault Ste. Marie. Can you keep watch on the vessel ahead of you? Over."),
        "watchYes": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. I have them on radar, one zero miles ahead. I'll watch them. I can't make any more speed than this. Over."),
        "watchLate": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. I had them on radar until a few minutes ago. I'll keep looking. I can't make any more speed than this. Over."),
        "offRadar": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. I've lost them on radar. There's a lot of clutter from the seas. They may be hidden in it. Over."),
        "keepLooking": (.station, "Warren Tolliver, Station Sault Ste. Marie. Keep looking, and call them if you can. Over."),
        "stillNothing": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. I still can't find them, and nobody answers. Over."),
        "atPosition": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. I'm at the position. I see nothing but water. I can't stop here, but I'll keep looking as long as she can stand it. Over."),
        "inBay": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. We're inside Whitefish Point now, and out of the worst of it. We found nothing on the way. Over."),
        "backAsk": (.station, "Warren Tolliver, this is Station Sault Ste. Marie. Can you turn around and search for them? It's your ship, and your decision. Over."),
        "backYes": (.tolliver, "Station Sault Ste. Marie, Warren Tolliver. I don't like taking her back out there. But we'll go. Over."),
        // Ships at anchor
        "relay": (.station, "Mayday Relay, Mayday Relay, Mayday Relay. This is Station Sault Ste. Marie, Station Sault Ste. Marie, Station Sault Ste. Marie. The vessel Aiden Marsh is in distress one nine miles northwest of Whitefish Point, taking water, two six persons on board. Vessels able to help, answer on channel one six. Over."),
        "panAll": (.station, "All ships, all ships, all ships. This is Station Sault Ste. Marie. The vessel Aiden Marsh, two two miles northwest of Whitefish Point, is taking water. Vessels nearby, keep a lookout and listen on channel one six. Out."),
        "shipsAsk": (.station, "Ships at anchor in Whitefish Bay, this is Station Sault Ste. Marie. We are searching for the Aiden Marsh, northwest of Whitefish Point. Can any of you go out? Over."),
        "ship1Yes": (.ship1, "Station Sault Ste. Marie, {ship1}. We'll heave up and go. It will be slow. Over."),
        "ship2Yes": (.ship2, "Station Sault Ste. Marie, {ship2}. We'll try it. If she won't take it, I'm bringing her back. Over."),
        "ship3No": (.ship3, "Station Sault Ste. Marie, {ship3}. I'm sorry. We're empty and riding high, and I can't put my crew out in that. Over."),
        "ship3Accept": (.station, "{ship3}, Station Sault Ste. Marie. Understood. That is your decision. Out."),
        "ship3Press": (.station, "{ship3}, Station Sault Ste. Marie. We need you out there. Please reconsider. Over."),
        "ship3Still": (.ship3, "Station Sault Ste. Marie, {ship3}. No. I won't lose my own people looking for them. Out."),
        "ship2Back": (.ship2, "Station Sault Ste. Marie, {ship2}. She's rolling too hard out here. We're turning back. Over."),
        "ship2Accept": (.station, "{ship2}, Station Sault Ste. Marie. Understood. Thank you for trying. Out."),
        "ship2Press": (.station, "{ship2}, Station Sault Ste. Marie. Can you hold on a while longer? Over."),
        "ship2Still": (.ship2, "Station Sault Ste. Marie, {ship2}. I can't. We're going back in. Out."),
        // Traverse City
        "planeAsk": (.station, "Traverse City, this is Sault Ste. Marie. Launch the ready plane for the Aiden Marsh, northwest of Whitefish Point. She is taking water."),
        "planeYes": (.airStation, "Sault, Traverse City. The crew is loading flares now. They'll be off in about 50 minutes."),
        "helo1Ask": (.station, "Traverse City, this is Sault Ste. Marie. Launch the helicopter with the searchlight too."),
        "helo1Yes": (.airStation, "Sault, Traverse City. We're calling the crew in. It will be over an hour, and a long flight into that wind."),
        "helo2Ask": (.station, "Traverse City, this is Sault Ste. Marie. Launch your second helicopter."),
        "helo2Yes": (.airStation, "Sault, Traverse City. We'll get it ready. That one will take an hour and a half."),
        "lowCloud": (.airStation, "Sault, Traverse City. The cloud is down to 700 feet out there. We're holding the aircraft until it lifts."),
        "cloudLifts": (.airStation, "Sault, Traverse City. The cloud is lifting. The aircraft are going back out."),
        "planeOn": (.plane, "Station Sault Ste. Marie, Rescue seven two nine zero. On scene. Dropping flares. Where do you want us to search? Over."),
        "helo1On": (.helo1, "Station Sault Ste. Marie, Rescue one four eight zero. On scene with the searchlight. Where do you want us to search? Over."),
        "helo2On": (.helo2, "Station Sault Ste. Marie, Rescue one four eight three. On scene. Where do you want us to search? Over."),
        "planeBack": (.plane, "Station Sault Ste. Marie, Rescue seven two nine zero. Nothing found. Leaving for fuel. Over."),
        "helo1Back": (.helo1, "Station Sault Ste. Marie, Rescue one four eight zero. Nothing found. Leaving for fuel. Over."),
        "helo2Back": (.helo2, "Station Sault Ste. Marie, Rescue one four eight three. Nothing found. Leaving for fuel. Over."),
        // Other planes
        "canadaAsk": (.station, "Trenton rescue center, this is Sault Ste. Marie. A ship with 26 aboard is missing off Whitefish Point. Can you send a plane?"),
        "canadaYes": (.trenton, "Sault, Trenton. Yes. We'll have a C-130 on the way in a little over three hours."),
        "guardAsk": (.station, "Michigan Air National Guard, this is Sault Ste. Marie. Can you send a plane to search off Whitefish Point?"),
        "guardYes": (.cutters, "Sault, Air National Guard. We can have a C-130 there at first light."),
        "eastAsk": (.station, "Elizabeth City, this is Sault Ste. Marie. Request a C-130 to search eastern Lake Superior."),
        "eastYes": (.cutters, "Sault, Elizabeth City. We'll send one. It can be with you in the morning."),
        "canadaOn": (.c130, "Station Sault Ste. Marie, Canadian rescue plane. On scene. Where do you want us to search? Over."),
        "guardOn": (.c130, "Station Sault Ste. Marie, Air National Guard plane. On scene. Where do you want us to search? Over."),
        "eastOn": (.c130, "Station Sault Ste. Marie, Elizabeth City plane. On scene. Where do you want us to search? Over."),
        // Cutters and boats
        "woodrushAsk": (.station, "Woodrush, this is Sault Ste. Marie. Get under way for Whitefish Point. A ship with 26 aboard is missing."),
        "woodrushYes": (.cutters, "Sault, Woodrush. We're on six-hour standby, and we'll beat that. Then it's about 24 hours to you in this sea."),
        "woodrushOn": (.cutters, "Station Sault Ste. Marie, Woodrush. On scene. Where do you want us to search? Over."),
        "naugatuckAsk": (.station, "Naugatuck, this is Sault Ste. Marie. Can you go out to Whitefish Point?"),
        "naugatuckNo": (.cutters, "Sault, Naugatuck. We aren't allowed in open water when it blows over 60. And we have a broken oil line. We can go in the morning."),
        "naugatuckPress": (.station, "Naugatuck, Sault Ste. Marie. We need you out there tonight."),
        "naugatuckStill": (.cutters, "Sault, Naugatuck. We can't. I'd only give you a second ship to look for. We'll go in the morning."),
        "naugatuckOn": (.cutters, "Station Sault Ste. Marie, Naugatuck. On scene. Where do you want us to search? Over."),
        "patrolAsk": (.station, "Sault boat crew, get ready to search off Whitefish Point."),
        "patrolWait": (.cutters, "A 40-foot boat can't work out there tonight. We'll go at daylight, when the seas are down."),
        "patrolOn": (.cutters, "Station Sault Ste. Marie, Sault patrol boat. On scene. Where do you want us to search? Over."),
        "lifeboatAsk": (.station, "Grand Marais, this is Sault Ste. Marie. Can your lifeboat reach a position 30 miles east of you?"),
        "lifeboatNo": (.lifeboatStation, "Sault, Grand Marais. It's close to 40 miles, and the seas are breaking across the harbor mouth. We'd be all night getting there, if we got there. I advise against it."),
        "lifeboatAccept": (.station, "Grand Marais, Sault Ste. Marie. Understood. Keep the boat in."),
        "lifeboatPress": (.station, "Grand Marais, Sault Ste. Marie. I want the boat out."),
        "lifeboatStill": (.lifeboatStation, "Sault, Grand Marais. I have to say it again. That boat can't live out there, and it can't help anyone. Do you still order it?"),
        "lifeboatOrder": (.station, "Grand Marais, Sault Ste. Marie. Yes. Launch the boat."),
        "lifeboatLost": (.lifeboatStation, "Sault, Grand Marais. The boat went over in the harbor mouth. Three of the crew got ashore. One did not."),
        // Wreckage and the end
        "areaAsk": (.station, "{who}, this is Station Sault Ste. Marie. Search area follows, {side} miles on a side, center {where}. Over."),
        "areaRoger": (.desk, "{who} has the search area."),
        "newDay": (.desk, "First light."),
        "wreck1": (.desk, "{who} reports part of a lifeboat, {where}. Nobody is in it."),
        "wreck2": (.desk, "{who} reports a second lifeboat, damaged and empty, {where}."),
        "suspend": (.station, "All units searching for the Aiden Marsh, this is Station Sault Ste. Marie. The active search is suspended. Thank you for your help. Out."),
        "ordered": (.desk, "The rescue center in Cleveland has suspended the active search."),
    ]
}

public enum StormWords {
    /// Shown before the case and above the history page. Heather approved the idea on December 30, 2026.
    public static let disclaimer = "This case is fiction inspired by true events. The Aiden Marsh, the people and the radio calls are invented. The storm and the rescue units are modeled on published records from November 1975."
    public static let judged = "This case is judged on your decisions, not on how it ends."
    public static let seat = "You hold the search desk for eastern Lake Superior at Sault Ste. Marie. On the real night, most of these orders came from the rescue center in Cleveland."
    /// The history page. It names no one who was aboard, and it takes no side on the cause.
    /// SOURCE: the Marine Board report (1977) and the NTSB report (1978).
    public static let history: [(title: String, text: String)] = [
        ("The ship", "On the evening of November 10, 1975, the ore ship Edmund Fitzgerald sank in a storm on Lake Superior, about 15 miles from Whitefish Point. All 29 people aboard were lost."),
        ("No call for help", "The real ship sent no distress call. The calls in this case are invented. Her last words by radio were to a ship following about 10 miles behind, at about 7:10 PM. She was gone from its radar soon after."),
        ("The search", "A plane from Traverse City reached the scene at 10:53 PM, and two helicopters followed. Two merchant ships went back out into the storm and searched from about 2 AM. A third tried and had to turn back. Planes from Canada, Michigan and North Carolina joined them. The cutter Woodrush came from Duluth, about 300 miles, and took a day to arrive."),
        ("What was found", "Part of a lifeboat was seen at 8:07 the next morning, about nine miles east. A second was seen an hour later. Nobody from the crew was found. The active search ended on the night of November 13."),
        ("Why she sank", "People still disagree. Two official investigations pointed to water entering through the cargo hatches. One member of the second thought she had struck a shoal. This game doesn't choose."),
        ("Afterward", "Her bell was brought up in 1995 at the families' request. It is kept at Whitefish Point, where it is rung each November 10 in memory of the crew."),
    ]
}
