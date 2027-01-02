import Foundation

// What each station has to work with, and who it can ask. Heather, January 1, 2027: "a launch station boat order is programatically the same for every station with a
// boat", and "Should have launch boat 1, launch boat 2 for station with multiple boats. Same with aircraft."
//
// A new station fills in a sheet here instead of adding orders of its own. An order that needs something (see `OrderBook`) shows only at a station whose sheet has it.
//
// A second boat or aircraft is listed only where a published source shows one that goes out on the same case. None was found (docs/SOURCES.md, "What each station has").

public struct StationSheet: Sendable {
    /// What an order can need. The names are saved and shared with the case sheets, so they never change.
    public enum Role: String, Codable, CaseIterable, Sendable {
        case boat1, boat2, aircraft1, aircraft2, iceTeam
        case policeBoat, fireBoat, towBoat, airboat, cutter, otherStations
        case officers, rangers, beachRescue, divers
    }
    /// The station gives its own crews orders. Everyone else decides for themselves, and is asked through somebody.
    public enum Control: Equatable, Sendable { case commands, asks(through: String) }
    /// The kinds of boat a station can have, with the numbers that `Tuning` has for them.
    public enum Hull: String, Codable, Sendable { case response29, response45, craft33, allWeather, launch18 }

    public struct Asset: Identifiable, Equatable, Sendable {
        public let role: Role
        public var id: String { role.rawValue }
        /// Its number or name, as the station says it, and what it is.
        public let name: String, what: String
        /// Its drawing in the app's fleet.json. Nil for people on foot.
        public let model: String?
        public let control: Control
        /// Where it is kept.
        public let home: String
        public let source: String
        public var hull: Hull? = nil
    }

    public let coast: Coast.ID
    public let name: String
    /// The station's own first, then those it asks.
    public let assets: [Asset]
    public func asset(_ r: Role) -> Asset? { assets.first { $0.role == r } }
    public func has(_ r: Role) -> Bool { assets.contains { $0.role == r } }
    public var boats: [Asset] { assets.filter { $0.role == .boat1 || $0.role == .boat2 } }
    public var aircraft: [Asset] { assets.filter { $0.role == .aircraft1 || $0.role == .aircraft2 } }

    // MARK: The stations

    public static func at(_ c: Coast.ID) -> StationSheet {
        if let t = testing, t.coast == c { return t }
        return switch c { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; case .sanjuan: sanjuan; case .falmouth: falmouth; case .auckland: auckland }
    }
    static var here: StationSheet { at(Coast.now.id) }
    /// Tests put a station here that has two of everything.
    nonisolated(unsafe) static var testing: StationSheet?

    public static let ludington = StationSheet(coast: .ludington, name: "Station Ludington", assets: [
        Asset(role: .boat1, name: "29500", what: "29-foot rescue boat", model: "response29", control: .commands, home: "Station Ludington",
              source: "News release, 2019: content.govdelivery.com/accounts/USDHSCG/bulletins/252ae99. The number is invented.", hull: .response29),
        Asset(role: .iceTeam, name: "Ice team", what: "Crew of 4, on foot with a skiff", model: nil, control: .commands, home: "Station Ludington",
              source: "SAR Addendum M16130.2D, 4.9. That this station has a team is a GUESS."),
        Asset(role: .aircraft1, name: "Rescue 6033", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "Sector"), home: "Air Station Traverse City",
              source: "Three are based there: content.govdelivery.com/accounts/USDHSCG/bulletins/194f706. The number is invented."),
        Asset(role: .otherStations, name: "47284 and the Muskegon boat", what: "Boats from Station Manistee and Station Muskegon", model: "lifeboat47", control: .asks(through: "Sector"), home: "Manistee and Muskegon",
              source: "Station Manistee's unit overview, and marinelink.com/news/searching-michigan368965."),
        Asset(role: .policeBoat, name: "Marine Patrol", what: "25-foot sheriff's boat", model: "patrol25", control: .asks(through: "radio"), home: "Ludington harbor",
              source: "Mason County Press, June 13, 2025."),
        Asset(role: .fireBoat, name: "Harbor One", what: "26-foot fire and police boat", model: "fireboat26", control: .asks(through: "radio"), home: "Ludington harbor",
              source: "ludington.mi.us/235/Marine-Patrol."),
        Asset(role: .towBoat, name: "Muskegon Tow", what: "Commercial tow boat", model: "towboat", control: .asks(through: "radio"), home: "Muskegon",
              source: "The nearest one found: boatingindustry.com/?p=9568. The name is invented."),
        Asset(role: .airboat, name: "County airboat", what: "Sheriff's airboat, for ice and water", model: "airboat", control: .asks(through: "County"), home: "Mason County",
              source: "Other sheriffs on the lakes have one. That this county does is a GUESS."),
        Asset(role: .officers, name: "Deputies", what: "On foot, with a rope to throw", model: nil, control: .asks(through: "County"), home: "Mason County",
              source: "See docs/SOURCES.md."),
        Asset(role: .rangers, name: "Park rangers", what: "On foot, with binoculars", model: nil, control: .asks(through: "County"), home: "Ludington State Park",
              source: "GUESS."),
    ])
    /// Weekly events only.
    public static let marquette = StationSheet(coast: .marquette, name: "Station Marquette", assets: [
        Asset(role: .boat1, name: "45790", what: "45-foot response boat", model: "response45", control: .commands, home: "Station Marquette",
              source: "sunny.fm, October 10, 2012, and yahoo.com/news, May 2025. The number is invented.", hull: .response45),
        Asset(role: .aircraft1, name: "Rescue 6033", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "Sector"), home: "Air Station Traverse City",
              source: "Three are based there: content.govdelivery.com/accounts/USDHSCG/bulletins/194f706. The number is invented."),
        Asset(role: .policeBoat, name: "Marine Patrol", what: "25-foot sheriff's boat", model: "patrol25", control: .asks(through: "radio"), home: "Marquette harbor", source: "GUESS, as at Ludington."),
        Asset(role: .fireBoat, name: "Marquette Fire", what: "Fire department jet ski", model: "jetski", control: .asks(through: "radio"), home: "Marquette harbor", source: "wnmufm.org, October 3, 2025."),
        Asset(role: .officers, name: "Deputies", what: "On foot, with a rope to throw", model: nil, control: .asks(through: "County"), home: "Marquette County", source: "GUESS, as at Ludington."),
    ])
    public static let littlecreek = StationSheet(coast: .littlecreek, name: "Station Little Creek", assets: [
        Asset(role: .boat1, name: "45791", what: "45-foot response boat", model: "response45", control: .commands, home: "Station Little Creek",
              source: "News release 3913570, September 2024, which sent one. The number is invented.", hull: .response45),
        Asset(role: .aircraft1, name: "Rescue 6033", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "Sector"), home: "Air Station Elizabeth City",
              source: "The same news release. The number is invented."),
        Asset(role: .cutter, name: "Patrol cutter", what: "154-foot cutter", model: "cutter", control: .asks(through: "Sector"), home: "At sea", source: "News release 4215577, June 2025."),
        Asset(role: .policeBoat, name: "Marine Patrol", what: "City police boat", model: "patrol25", control: .asks(through: "radio"), home: "Virginia Beach", source: "The news release of September 2024."),
        Asset(role: .fireBoat, name: "Fire Boat 12", what: "38-foot fire boat", model: "fireboat38", control: .asks(through: "radio"), home: "Virginia Beach", source: "metalsharkboats.com."),
        Asset(role: .officers, name: "Officers", what: "Police on foot", model: nil, control: .asks(through: "Dispatch"), home: "Virginia Beach", source: "The news release of September 2024."),
        Asset(role: .beachRescue, name: "Beach rescue", what: "Rescue boards and a drone", model: nil, control: .asks(through: "Dispatch"), home: "Virginia Beach", source: "The same release: police and fire \"marine, land and drone units\"."),
        Asset(role: .divers, name: "Divers", what: "Police divers", model: nil, control: .asks(through: "Dispatch"), home: "Virginia Beach", source: "See docs/SOURCES.md, Little Creek's cases."),
    ])
    /// Weekly events only. SOURCE: news.uscg.mil, articles 4258324 and 4438081.
    public static let sanjuan = StationSheet(coast: .sanjuan, name: "Station San Juan", assets: [
        Asset(role: .boat1, name: "33190", what: "33-foot special purpose craft", model: "response29", control: .commands, home: "Station San Juan",
              source: "The releases name a 33-foot Special Purpose Craft. The number is invented. It is drawn as the 29-foot boat, which looks much like it.", hull: .craft33),
        Asset(role: .aircraft1, name: "Rescue 6033", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "Sector"), home: "Air Station Borinquen",
              source: "The same releases. The number is invented."),
        Asset(role: .policeBoat, name: "Marine Patrol", what: "Police boat", model: "patrol25", control: .asks(through: "radio"), home: "San Juan harbor", source: "The San Juan maritime police unit, in the same releases."),
        Asset(role: .officers, name: "Officers", what: "On foot, with a rope to throw", model: nil, control: .asks(through: "Dispatch"), home: "San Juan", source: "GUESS, as at Ludington."),
    ])
    /// Weekly events only. SOURCES: EventFalmouth.swift.
    public static let falmouth = StationSheet(coast: .falmouth, name: "Falmouth Rescue", assets: [
        Asset(role: .boat1, name: "13-90", what: "Shannon class lifeboat", model: "lifeboat47", control: .commands, home: "Falmouth",
              source: "Falmouth has had a Shannon class lifeboat since June 2025: rnli.org, June 22, 2026. The number is invented. It is drawn as the 47-foot lifeboat.", hull: .allWeather),
        Asset(role: .aircraft1, name: "Rescue 924", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "JRCC"), home: "Newquay",
              source: "gov.uk, \"Two people rescued from sinking sailing vessel\", November 2019."),
    ])
    /// Weekly events only. SOURCES: EventAuckland.swift.
    public static let auckland = StationSheet(coast: .auckland, name: "Auckland Rescue", assets: [
        Asset(role: .boat1, name: "Deodar III", what: "18-metre police launch", model: "response45", control: .commands, home: "Mechanics Bay",
              source: "nzsar.govt.nz, and police.govt.nz, December 16, 2026. It is drawn as the 45-foot boat.", hull: .launch18),
        Asset(role: .aircraft1, name: "Rescue 1", what: "Rescue helicopter", model: "jayhawk", control: .asks(through: "Rescue Coordination Centre"), home: "Ardmore",
              source: "northernrescue.org.nz. The call sign is invented."),
        Asset(role: .policeBoat, name: "Harbourmaster", what: "Harbourmaster's boat", model: "patrol25", control: .asks(through: "radio"), home: "Waitematā Harbour", source: "It came to help in the police release of December 16, 2026."),
    ])
}
