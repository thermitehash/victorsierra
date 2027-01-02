# Where the numbers come from

Every number lives in `Packages/StationCore/Sources/StationCore/Tuning.swift`, marked SOURCE or GUESS.

**"Rechecked" means the source was opened and read while building.** The rest are widely published figures that still need checking against the page itself.

| What | Value | Source | Rechecked |
| --- | --- | --- | --- |
| Water depths | 100 m grid | NOAA BlueTopo, 95 tiles at 4 m and 3 at 16 m, from the public bucket `noaa-ocs-nationalbathymetry-pds` | Yes |
| Lake level used for depths | 176.6 m NAVD88 | Estimate for a summer level | Guess |
| Shoreline and hills | Zoom 12 | Terrain Tiles, `elevation-tiles-prod` | Yes |
| Water temperature and wind by month | Table in `Tuning.climate` | Sampled from NOAA's Lake Michigan-Huron forecast model (LMHOFS), station 45024, 2025-26, 241 files | Sampled in an earlier session |
| Surface current | 1.23% of wind speed, 16° right of the wind, leftover 0.10 m/s per axis | Fitted to the same model files | Sampled in an earlier session |
| Drift of a person | 0.96% of wind, spread 12 cm/s; in a vest-style life jacket 0.48%, spread 8.3 cm/s | Allen leeway table, `OBJECTPROP.DAT` in OpenDrift 1.14.13 (PIW-1, PIW-2). Study: [Allen and Plourde 1999](https://apps.dtic.mil/sti/pdfs/ADA366414.pdf) | Yes, the table |
| Drift of an empty kayak | 2.9% plus 6 cm/s | The table only has a kayak with a person aboard, at 1.16% plus 11 cm/s | Guess |
| Wave height | Fetch-limited growth formula | Shore Protection Manual | No |
| Open water by wind direction | Table in `Weather.fetch` | Rough map measurement | Guess |
| Survival time by water temperature | Table in `Tuning.survival` | Widely published US cold-water table, for example [NASBLA](https://community.nasbla.org/ljawebsite/life-jackets/cold-water) | No |
| Wetsuit and drysuit | Twice and four times as long | None found | Guess |
| Spotting a person from a small boat | 0.2 nm sweep width in 1 to 3 nm of visibility, 0.3 in 5 or more. Halved over 15 kt or 3 ft, quartered over 25 kt or 5 ft | SAR Addendum M16130.2D, tables H-19 and H-10 ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129/http://uscg.mil/directives/cim/16000-16999/CIM_16130_2D.pdf)) | Yes, 2004 edition |
| Life jacket, bright clothing, night | 1.35, 1.15 and 0.3 times | None found | Guess |
| 29-foot boat | 6-foot seas, 25 knots of wind, 110 gallons, 200 nm at 25 knots, 45 knots at most | [Data sheet for the 29-foot boat](https://imlive.s3.amazonaws.com/Federal%20Government/ID100982363039040197314611639879460510310/29%20RB-S%20Information.pdf) | Yes. The sheet doesn't say who wrote it |
| Launch time | 10 min on average, 30 at most | [SpinSheet on Station Annapolis](https://spinsheet.com/node/120397), [Search and Rescue Manual Addendum, PPO-7](https://media.defense.gov/2022/Nov/02/2003107036/-1/-1/0/CI_16130_2G.PDF) | Yes, for another station |
| Hours a crew may be under way | 8 in seas under 4 feet, 6 over, for boats under 30 feet | BOAT Manual volume I, M16114.32A, page 2-50 ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129/http://uscg.mil/directives/cim/16000-16999/CIM_16114_32A.pdf)) | Yes, 2005 edition |
| Fuel burned at each speed | 13.1 gallons an hour at 25 knots, from the range above. Other speeds are fitted around it. 20% is kept back | None found | Guess, except at 25 knots |
| What a crew reports | "Operations normal" every 30 minutes with position, status and changes in the weather. Search units give their on-scene endurance | Boat Crew Seamanship Manual M16114.5C, page 11-12 ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129/http://uscg.mil/directives/cim/16000-16999/CIM_16114_5C.pdf)); [Joint Pub 3-50, 1991, chapter 1, 137.C](https://edocs.nps.edu/dodpubs/topic/jointpubs/JP3/JP3_50_910201.pdf) | Yes. Adding the fuel to the call, and calling only when it drops, are ours |
| "Bingo" | Not said by boat crews here. It is "a term used by pilots" | Air manual M3710.2D ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129/http://uscg.mil/directives/cim/3000-3999/CIM_3710_2D.pdf)) | Yes |
| Boat working speeds, refueling | 32 and 12 knots, 45 min | None found | Guess |
| Marine Patrol: the sheriff's 25-foot boat | Works Lake Michigan and the harbor, two aboard, June to August busiest, has gone out at night | Mason County Press: [June 13, 2025](https://www.masoncountypress.com/2025/06/13/guardians-of-the-lakes-inside-the-mason-county-sheriffs-office-marine-patrol/), [July 5, 2025](https://www.masoncountypress.com/2025/07/05/protecting-the-waterways-of-mason-county/), [May 11, 2026](https://www.masoncountypress.com/2026/05/11/mason-county-sheriffs-marine-patrol-to-move-operations-to-coast-guard-station/) | Yes |
| Harbor One: the city's 26-foot fire and police boat | Works in and around the harbor | [City of Ludington, Marine Patrol](https://ludington.mi.us/235/Marine-Patrol) | Yes |
| Both boats send their position by AIS, so the chart shows them and their past tracks | `Game.swift` | [The rule](https://www.law.cornell.edu/cfr/text/33/164.46) asks it mainly of commercial vessels of 65 feet or more. Nothing found says whether these two carry it. Shore coverage near the coast is good ([2008 fact sheet](https://webarchive.library.unt.edu/eot2008/20080921183555/http:/uscg.mil/nais/documents/NAIS_Fact_Sheet.pdf)) | Guess |
| Roads the ambulance takes to each landing | `Roads.swift` | USGS National Transportation Dataset, Michigan, 12 February 2026 (public domain, roads from the US Census Bureau). [Download](https://prd-tnm.s3.amazonaws.com/index.html?prefix=StagedProducts/Tran/Shape/) |
| GUESS: where an ambulance starts, five minutes for its crew to set off, and its speed on each class of road | `Handover.swift`, `Roads.swift` | No published times found. The chart shows only where it should be by now |
| Both boats: chance of a free crew, limits, tanks, time to leave, radio names | `Tuning.swift` | None found | Guess |
| Crew clothing by water temperature | Dry suits below 50°F, coveralls below 60°F | [Rescue and Survival Systems Manual](https://media.defense.gov/2020/Nov/03/2002528748/-1/-1/0/CIM_10470_10H.PDF) | No |
| Sunrise and sunset | Formula | NOAA solar equations | Tested against known times |
| Direction finding | About 2° | Rescue 21 published accuracy | No |
| Handheld range, fading and dead spots | Half of line of sight for 5 watts | None found | Guess |
| Calls a cold swimmer can make | Four | None found | Guess |
| Paddler never launched, or has a handheld | 8% and 55% of cases | None found | Guess |
| How far a signal stands above the noise at each quality | 14 to 32 dB down to a weak call | None found | Guess |
| Phone positions | 50 m for 67% of calls when the phone finds itself; the cell site only for the older kind. A stated radius is at 90% confidence | [47 CFR 9.10](https://www.ecfr.gov/current/title-47/chapter-I/subchapter-A/part-9/subpart-C/section-9.10) | Yes |
| Size of a good phone position | About 50 yards | Heather's estimate from real calls | Guess |
| Share of paddlers whose phone works, and who carry a radio | 60% and 10% | None found | Guess |
| Cell reach over the lake, chance of each kind of position, number of calls a phone manages | 12 nm, table in `Tuning.swift`, 3 | None found | Guess |
| Location link sent by text | Works to about 15 to 20 nm. Command centers send it | [MarineLink](https://www.marinelink.com/news/i-tapping-cellphone-location-data-save-480178), [Coast Guard news release](https://content.govdelivery.com/accounts/USDHSCG/bulletins/28a0bb1) | Yes |
| Heights of the lights | Big Sable 106 ft, Ludington breakwater 55 ft | Coast Pilot 6, chapter 11 | Yes |
| How far away something shows | 1.17 × square root of height in feet, for each end | Standard horizon formula | No |
| A swimmer's eye height, how far they recognize things, how often they name the wrong light | 1 ft, table in `Landmarks.swift`, 8% | None found | Guess |
| Where the bluffs start | `Geo.swift` | Coast Pilot 6 says south of Ludington. The exact line is ours | Guess |
| Urgent broadcast wording. "Pan" is said as in a cooking pan, from Heather; the handbook writes "pahn". The length of the gaps is a guess | `Script.swift` | [Radiotelephone Handbook, CGTTP 6-01.1B, section 8.b](https://www.cisa.gov/sites/default/files/publications/CGTTP_6-01_1B_Radiotelephone_Handbook.pdf) | Yes, except the gaps |
| Patterns follow a moving datum, so speed and direction over the ground change with the drift | `Game.swift` | [Wikipedia, citing the Canadian Coast Guard Auxiliary crew manual](https://en.wikipedia.org/wiki/Water_surface_searches) | Summary only |
| After two Victor Sierra passes the pattern is complete and an expanding square follows | `Game.swift` | [Sidmouth Lifeboat procedure 57.5.4](https://www.sidmouthlifeboat.org.uk/wp-content/uploads/sites/4/2022/06/14-Search.pdf), a UK source. The US manual calls the expanding square the usual first search for a boat, and doesn't say what follows a second pass | Yes |
| Which pattern to use, a first leg down the drift (north with no drift), a second Victor Sierra turned 30° right | `Lesson.swift`, `Game.swift` | SAR Addendum M16130.2D, pages 3-13 to 3-17, and the [Auxiliary search and rescue guide](https://wow.uscgaux.info/Uploads_wowII/070-11/SARGuide.pdf) | Yes |
| Lessons: more coverage helps less and less | `Lesson.swift` | [Search theory report](https://apps.dtic.mil/sti/pdfs/ADA397065.pdf) | Yes |
| Symbols for the rescue boat, the kayak and the search route | Search and rescue vessel, event mark, monitored route | [IMO SN.1/Circ.243/Rev.2](https://wwwcdn.imo.org/localresources/en/OurWork/Safety/Documents/IMO%20Documents%20related%20to/SN.1-Circ.243-Rev.2%20+%20Corr.1.pdf). Our own drawings. The colors are ours | Text only, not its drawings |
| Places of the lights | `<place>-marks.json`, each with its source | Wikipedia: [Little Sable Point](https://en.wikipedia.org/wiki/Little_Sable_Point_Light), [Manistee](https://en.wikipedia.org/wiki/Manistee_Pierhead_lights), [Manitowoc](https://en.wikipedia.org/wiki/Manitowoc_Breakwater_Light) | Yes |
| Places of the town names | `<place>-marks.json` | Placed from memory, for lettering only | Guess |
| Station Ludington: name, waters and 29-foot boat | Big Sable Point to Stony Lake | [Station page](https://www.atlanticarea.uscg.mil/Our-Organization/Great-Lakes-District/Units/Sector-Lake-Michigan/Units/Ludington/), [2019 news release](https://content.govdelivery.com/accounts/USDHSCG/bulletins/252ae99) | Yes |
| The real station has had no crew since 2022 | About page | [Mason County Press, May 11, 2026](https://www.masoncountypress.com/2026/05/11/mason-county-sheriffs-marine-patrol-to-move-operations-to-coast-guard-station/) | Yes |
| Call signs: place names ashore, the number for a boat | Radio lines | [Radiotelephone Handbook](https://wow.uscgaux.info/Uploads_wowII/114-01-05/CGTTP_6_01_1_Radiotelephone_Handbook.pdf), section 3.n | Yes |
| Calling another boat: its call sign, "this is", ours, the message, then "over". "This is" may be left out once in contact | Radio lines | Radiotelephone Handbook, CGTTP 6-01.1B, sections 3.m, 3.n and 4.a, and appendix A | Yes. It has no example of asking another agency for help, so "request you" and giving the situation before the request are a guess |
| Datum: the most probable location of the search object, corrected for movement over time | `Lesson.swift` | [Auxiliary search and rescue fundamentals, 013-07](https://wow.uscgaux.info/Uploads_wowII/013-07/SARfund.pdf). The SAR Addendum itself could not be opened | Yes |
| The county's 911 center | Mason-Oceana 911 | [911 log in the local paper](https://www.masoncountypress.com/2026/08/05/mason-oceana-911-log-tuesday-aug-5-2026/) | Yes |
| An ambulance meets the boat at Station Ludington | `Handover.swift` | [2018 rescue release](https://content.govdelivery.com/accounts/USDHSCG/bulletins/1f98199): "met by EMS" there. The county boat has docked there since 2026 (Mason County Press, above) | Yes |
| The crew gives the patient's condition and the station calls the local emergency services | `Handover.swift` | Boat Crew Seamanship Manual, COMDTINST M16114.5C, chapter 5, A.1 | Yes |
| How a patient is described: conscious and alert, semiconscious or unresponsive, breathing or not, signs of hypothermia | `Script.swift` | Boat Crew Seamanship Manual, COMDTINST M16114.5C, chapter 5, A.1.b (level of consciousness) and E.9 to E.12 (hypothermia). Field stages: [Wilderness Medical Society guideline](https://www.aafp.org/pubs/afp/issues/2020/1101/p571.html). Heather asked for medical terms | Yes for the terms. The exact sentences are a guess |
| Meeting at Pentwater or Manistee, ambulance minutes, first aid and dock times, the order of the calls | `Handover.swift` | None found | Guess |
| A sighting is called in with a bearing and yards, a quarter out at most | `Game.swift` | Boat Crew Seamanship Manual for the form. The error is not from a source | Guess |
| The boat's number, 29500 | Radio lines | None found | Guess |
| Engine dead: with nobody in distress, ask others for a tow first, wait about ten minutes, and send the station's own boat if nobody can come within about an hour or it may get worse. The wording of the broadcast | `Story.swift`, `StoryReview.swift`, `StoryScript.swift` | SAR Addendum M16130.2D, 4.1.5.3 | Yes |
| Who tows at Ludington | No towing company or harbor tug was found based there. The nearest tow boat works from Muskegon ([Boating Industry](https://boatingindustry.com/?p=9568)). The sheriff's boat brought in a powerless 23-foot boat from two miles off ([Mason County Press, May 2024](https://www.masoncountypress.com/?p=89142)). Tugs come and go with barges ([April 2026](https://www.masoncountypress.com/?p=108668), [July 2026](https://www.masoncountypress.com/?p=112264)) | Same | Yes. That a visiting tug answers, how often, and how fast each arrives are guesses. Their names are invented |
| Towing in a sea, and a line that can part | `Story.swift` | Boat Crew Seamanship Manual M16114.5C, chapter 17 | Yes for the care needed. Speeds and the chance of a break are guesses |
| Drift of a raft, a sailboat, a power boat and a person | `CaseKind.swift` | SAR Addendum M16130.2D, table H-3 | Yes. Halving the cross slope is a guess |
| How far off a boat or a helicopter sees each of them, and how weather cuts it | `CaseKind.swift` | SAR Addendum M16130.2D, tables H-10, H-15 and H-19 | Yes. The ice floe uses the raft for ten, a guess |
| Helicopter: ready within 30 minutes, about 125 knots, hoists | `Story.swift` | SAR Addendum M16130.2D, B-0 and table 5-6 | Yes. Ten to twenty-five minutes to get away and four minutes a hoist are guesses |
| Swept off the breakwater: cold water takes the strength to swim in 5 to 30 minutes | `Story.swift` | SAR Addendum M16130.2D, cold water notes. A real case: Ludington, November 28, 2020 ([Mason County Press](https://www.masoncountypress.com/?p=60076)) | Yes. How much a life ring adds is a guess |
| Ice: a helicopter comes first, and a skiff goes only to a known place in waves of 2 feet or less | `Story.swift`, `StoryReview.swift` | SAR Addendum M16130.2D, 4.9. Sheriffs' airboats took people off in Saginaw Bay (2023) and on Lake Erie (2022) | Yes. Whether Mason County could send an airboat, its reach and its times are guesses |
| Overdue: the first boat out searches along the route the missing boat planned, in a few long lanes out and back | `Game.swift` | SAR Addendum M16130.2D, H.5.1.2 and figure H-35 | Yes. The lane lengths tried are ours |
| Ice drifts at about 2% of the wind | `CaseKind.swift` | Nansen's rule | From memory |
| The ferry Wolverine is invented. It keeps the timetable of Ludington's real car ferry: May 14 to October 10, out at 9:00 AM, back at 7:00 PM, and in high summer out again at 8:45 PM and back at 6:30 AM | `Ferry.swift` | [ssbadger.com](https://ssbadger.com/schedule/), 2027 season | Yes. The few dates with other times are left out |
| A small boat must not get in the way of a ship that can only pass inside the channel | `Ferry.swift` | [Inland Rule 9(b), 33 CFR 83.09](https://www.law.cornell.edu/cfr/text/33/83.09): a vessel under 20 meters "shall not impede the passage" of one that can safely navigate only inside the channel | Yes |
| The ferry's dock position, speeds, notice before it moves, how long it will wait and in what wind | `Ferry.swift` | None found | Guess |
| "Reach, throw, row, go" | `Lesson.swift` | [Michigan boating course](https://www.boat-ed.com/michigan/studyGuide/Reach-Throw-Row-or-Go/10102301_130051/) | Yes |
| Squelch: where it opens, how much it cuts, and how loud its static is | `Knobs.swift` | None found | Guess |
| An unrecorded call holds the radio at about 170 words a minute | `Script.swift` | None found | Guess |
| Look of the waves, rocking and wake for each sea state | `Sea.swift` | Tuned by eye. Drawn for looks, not to the chart's scale | Guess |
| Radio range | 1.23 × square root of height in feet, per antenna | Standard line-of-sight formula | No |

Breakwater lines, launch sites and radio towers are approximate or invented. The chart is not for navigation.

## Build 11

| What | Source |
|---|---|
| Speed limit of 8 mph (7 knots) in Ludington Harbor, the station, marina, ferry terminal and anchorage | Coast Pilot 6, chapter 11, https://nauticalcharts.noaa.gov/publications/coast-pilot/files/cp6/CPB6_C11_WEB.pdf |
| The Marine Patrol's dock at the station since 2026 | Mason County Press, May 11, 2026 |
| The car ferry turning on its starboard anchor and backing into its dock: under 10 knots, port engine slow ahead and starboard slow astern, about 230 degrees round | Professional Mariner |
| How long that takes, 10 to 15 minutes from the anchor to the dock | https://www.masoncountypress.com/?p=2793 |
| Its real path, speed and turn, in and out | Recorded AIS positions, NOAA Marine Cadastre (public domain), https://noaaocm.blob.core.windows.net/ais/csv2/csv2025/ , 33 arrivals and 36 departures on 24 days from May 24 to September 6, 2025, medians. GUESS: the antenna is at the forward pilothouse, and what each propeller does |
| Its dock: the wall, fenders, braces, walkway, ramp and posts | Traced from NAIP aerial imagery (USDA, public domain), August 17, 2022, through USGS The National Map, good to about a meter. GUESS: heights, lamps and materials |
| The south side of the harbor channel, up to 65 m wider than the old chart data | USGS aerial imagery, https://basemap.nationalmap.gov/ , read January 1, 2027, `tools/chart/open_channel.py` |
| How calm the water is behind the breakwaters and in the harbor lake | GUESS, about 40 and 12 percent of the waves outside |
| Pro-words, relieving a unit on scene, confirming the responding unit has the object in sight, tows ending at the nearest safe haven | CI 16101.13, Volume III, 2.2.1, 2.4.1, 5.3.1, 5.3.3 and 7.1.2, https://home.cgaux.org/wp/wp-content/uploads/2026/12/CI_16101_13_VOLUME-III_SAR-UNIT-OPERATIONS.pdf |
| Recommending life jackets, waiting about 10 minutes for an answer, arrival normally within an hour | CI 16101.12, Volume II, 2.1.3 and 2.6.3, https://home.cgaux.org/wp/wp-content/uploads/2026/12/CI_16101_12_Volume-II_SAR-MISSION-COORDINATION.pdf |
| Patient reports, missed check-ins | CI 16101.14, Volume IV, https://media.defense.gov/2026/Oct/30/2004021475/-1/-1/0/CI_16101_14.PDF |
| Call signs on the radio, "wait, out", persons on board | Radiotelephone Handbook, CGTTP 6-01.1A; Boat Crew Seamanship Manual, M16114.5C, chapter 11 |
| Sector's "Stand by. Out." | From Heather. Radiotelephone Handbook, CGTTP 6-01.1B, section 3.m and appendix B, gives "WAIT" and "WAIT - OUT" instead, and no published example of "stand by" was found | No |
| A tug and barge at Ludington: 8 miles an hour in the harbor, and a wharf of 1,367 feet with 23 to 27 feet of water | [Coast Pilot 6, chapter 11](https://nauticalcharts.noaa.gov/publications/coast-pilot/files/cp6/CPB6_C11_WEB.pdf). It is private, and tugs have waited their turn there ([Mason County Press, May 17, 2026](https://www.masoncountypress.com/2026/05/17/candice-elise-robert-f-deegan-waiting-in-line-at-oxy/)). The exact spot is a GUESS | Yes |
| A "harbormaster of Ludington" | Named in [33 CFR 165.972](https://www.law.cornell.edu/cfr/text/33/165.972), only as someone to be told. Nothing published says who gives a commercial vessel a berth | Yes |
| How fast a tug with a barge turns, 30 degrees a minute | None | Guess |
| "Active search suspended pending further developments", search pattern letters | Addendum to the National SAR Supplement, M16130.2D, 3.8.3 and table 3 |
| Station alarms on a launch | Station Belle Isle 2012 (military.com), Quillayute River 1997 (usni.org), Montauk (dvidshub.net 143920) |
| Mason County Airport runways, 5,003 and 3,503 feet; the hospital's pad, 44 feet | airnav.com, KLDM and 3MI4 |
| Rescue helicopters working from Pellston and Menominee | dvidshub.net 544074; nbc26.com |

## Ranks, postings and weekly events

| What | Value | Source | Checked |
| --- | --- | --- | --- |
| Time in rank before promotion | 12 months to lieutenant (junior grade), then 2, 3, 4 and 4 years | 14 U.S.C. [2121 and 2113](https://www.govinfo.gov/content/pkg/USCODE-2023-title14/html/USCODE-2023-title14-subtitleII-chap21.htm) | Yes |
| Insignia of each rank | One gold bar, one silver bar, two silver bars, gold oak leaf, silver oak leaf, silver eagle | [Military OneSource](https://www.militaryonesource.mil/military-basics/new-to-the-military/military-insignia-101/) and [Navy Uniform Regulations 4103](https://www.mynavyhr.navy.mil/references/us-navy-uniforms/uniform-regulations/chapter-4/4103) in words; pictured in Uniform Regulations [COMDTINST M1020.6E](https://webarchive.library.unt.edu/web/20080916052738/http://www.uscg.mil/directives/cim/1000-1999/CIM_1020_6E.pdf), 3.D.1 | Yes. The oak leaves and the eagle are drawn after its pictures |
| What a board must find | "Fully qualified" for lieutenant (junior grade), "best qualified" for every rank above it. For ranks above lieutenant the board must also be given credible adverse information | 14 U.S.C. [2121(c), 2116(a) and 2115(a)](https://www.govinfo.gov/content/pkg/USCODE-2023-title14/html/USCODE-2023-title14-subtitleII-chap21.htm) | Yes |
| Cases in a service year, what a board accepts, a three-year tour | `Rank.swift` | | Guess |
| Lieutenant commands Station Seattle and Station Miami Beach | `Posting.swift` | [Seattle](https://www.pacificarea.uscg.mil/Portals/8/District_13/lib/doc/factsheet/station_seattle.pdf), [Miami Beach](https://content.govdelivery.com/accounts/USDHSCG/bulletins/24e3523) | Yes |
| Icebreaking tug: 140 feet, crew of 17, a lieutenant | `Posting.swift` | [Neah Bay](https://news.uscg.mil/Press-Releases/Article/3452954/coast-guard-cutter-neah-bay-wtgb-105-change-of-command-ceremony) | Yes |
| Patrol cutter in Guam, a lieutenant | `Posting.swift` | [Oliver Henry](https://content.govdelivery.com/accounts/USDHSCG/bulletins/427a436) | Yes |
| Station Cape Disappointment, a lieutenant commander until 2018 | `Posting.swift` | [Notice](https://content.govdelivery.com/accounts/USDHSCG/bulletins/1f856f0) | Yes, for before 2018 |
| Buoy tender at Kodiak, a lieutenant commander. Crew of 48 is a sister ship's | `Posting.swift` | [Cypress](https://content.govdelivery.com/accounts/USDHSCG/bulletins/41e49fd), [Hickory](https://www.hstoday.us/subject-matter-areas/maritime-security/coast-guard-cutter-hickory-crew-holds-change-of-command-ceremony-in-homer-alaska/) | Yes |
| Cutter Mackinaw: 240 feet, crew of 55, a commander | `Posting.swift` | [Mackinaw](https://www.dvidshub.net/news/424340/coast-guard-cutter-mackinaw-holding-change-command-ceremony) | Yes |
| 270-foot cutter, a commander | `Posting.swift` | [Bear](https://www.news.uscg.mil/Press-Releases/Article/4533077/coast-guard-cutter-bear-returns-home-after-seizing-more-than-63-million-in-illi/) | Yes |
| 418-foot cutter: crew up to 170, a captain | `Posting.swift` | [Waesche](https://www.news.uscg.mil/Press-Releases/Article/4540408/coast-guard-cutter-waesche-holds-change-of-command-ceremony/) | Yes |
| Alabama Gulf Coast: a captain, six boat stations | `Posting.swift` | [Sector Mobile](https://www.atlanticarea.uscg.mil/Our-Organization/District-8/District-Units/Sector-Mobile/Units) | Yes |
| Ranks for Station Little Creek, New England and Alaska | `Posting.swift` | Little Creek's is set so that the first promotion opens it. The others have no single unit yet | Guess |
| Event water temperature | The usual one for the time of year at Marquette | `Coast.swift`, see below | Not from the same week |
| Marquette depths | 100 m grid | NOAA BlueTopo, 76 tiles at 4 m and 16 m, scheme of December 29, 2026 | Yes |
| Marquette shoreline and hills | 50 m grid | Terrarium elevation tiles, zoom 12. Low specks under 2 m that the depth survey covers are treated as water, so some small rocks are not on the chart | Yes, by eye |
| Lake Superior level for depths | 183.4 m NAVD88 | A typical summer level | Guess |
| Marquette lights and points | Positions of the harbor, breakwater, Presque Isle, Big Bay Point and Grand Island lights | [United States Coast Pilot 6, chapter 13](https://nauticalcharts.noaa.gov/publications/coast-pilot/files/cp6/CPB6_C13_WEB.pdf) | Yes |
| Granite Island | 46.721 N, 87.411 W | The island in the elevation tiles | Yes, by the grid |
| Marquette breakwaters | They end at their lights. The shore ends and the bend are read off the grid | Coast Pilot 6 for the lights | Shape is a guess |
| Marquette wind | Hourly, harbor gauge, 52 real weeks from May to October | NOAA Integrated Surface Database, station 997262 | Yes |
| Marquette visibility | Middle value of the daytime hours at Sawyer airport, about 20 km inland and 190 m above the lake | Same database, station 726284 | Lake fog may differ |
| Marquette launch sites, radio towers, nearby hill | McCarty's Cove, South Beach, Little Presque Isle, Sugarloaf Mountain | `Coast.swift`. Positions read off the grid, towers invented | Guess |
| Water temperature off Marquette by month | 1.3 °C in March to 18.2 °C in August | [NOAA daily OISST v2.1](https://registry.opendata.aws/noaa-cdr-oceanic/), the cell at 46.625 N 87.375 W, four days a month from 2016 to 2025. A satellite average over 25 km, so water right at the shore can differ | Yes |
| Open water by wind direction off Marquette | `Coast.swift` | Measured roughly on a map | Guess |
| Marquette's roads and the parking places at its launch sites | `Roads.swift` | USGS National Transportation Dataset, Michigan, 12 February 2026. The drive starts by the hospital on West Baraga Avenue, and its minutes are the road length over a speed for each class of road | Roads yes, minutes a guess |
| Who works with Station Marquette | Sector Northern Great Lakes, Marquette County Central Dispatch, the sheriff's marine crew | [Station Marquette](https://www.atlanticarea.uscg.mil/), [WNMU-FM on the dispatch center](https://www.wnmufm.org/), [Mining Journal, July 2021, on a kayaker search](https://www.miningjournal.net/) | Yes |
| What Marquette's lights look like | Red square tower, and a white tower at the breakwater's end | Coast Pilot 6, chapter 13 | Yes |
| The model of Marquette Harbor Light | Square red brick tower, 40 feet, white lantern, on a two-story house | [History office](https://www.history.uscg.mil/Browse-by-Topic/Assets/Land/All/Article/1962179/marquette-harbor-lighthouse/), [Wikipedia](https://en.wikipedia.org/wiki/Marquette_Harbor_Light) for the height and lantern | Yes. The gray roof and the side the tower stands on are guesses |

### Dressing ship and the signal flags

- Flag designs, names and meanings: [NGA Pub. 102, International Code of Signals](https://www.dco.uscg.mil/Portals/9/NMC/pdfs/examinations/Pub102_2020.pdf), pages 8, 17, 18 and 21. The meanings are shortened.
- Flags at the masthead: [NTP 13(B), Flags, Pennants and Customs](https://www.ushistory.org/BETSY/images/ntp13b.pdf). Paragraph 602: a dressed ship flies the national ensign at the flagstaff and at each masthead. Paragraph 603: when a foreign nation is honored, its ensign takes the place of the US ensign at the main, or at the masthead of a ship with one mast. Paragraph 702: only ships that are not underway dress, so ours lies still.
- The cutter's length, beam, draft, flight deck and layout: [Legend-class cutter](https://en.wikipedia.org/wiki/Legend-class_cutter). GUESS: heights, the shape of the deckhouse and all small fittings.

## The longer chart, tows and forecasts

| What | Source |
|---|---|
| Depths, land and shore beyond the first chart | The same as the first: NOAA BlueTopo, U.S. Geological Survey elevation, Natural Earth for the far outline |
| Lights at Muskegon, Point Betsie and Frankfort | Coast Pilot 6, chapter 11 |
| The other added lights | Wikipedia's lists of lighthouses in Michigan and Wisconsin, which take them from the Light List |
| "Never make sharp turns when towing! Turns should be made in slow and small increments" | Boat Crew Seamanship Manual, M16114.5C |
| Form, hours, periods and words of a nearshore forecast | National Weather Service Instruction 10-3012, https://www.weather.gov/media/directives/010_pdfs/pd01003012curr.pdf |
| Zone names and everyday wording | Forecasts for Pentwater to Manistee (Grand Rapids office) and Marquette to Munising (Marquette office), https://www.ndbc.noaa.gov/data/Forecasts/FZUS53.KMQT.html |
| Great Lakes small craft advisory (22 to 33 knots, or waves over 4 feet) and gale warning (34 to 47 knots) | https://www.weather.gov/marine/cwd |

## The order of decisions, releasing the aircraft and positions

| What | Source |
|---|---|
| The order on a first call: position, persons on board, nature of distress, description, life jackets, then sending help and the broadcast | Initial SAR Check Sheet, COMDTINST M16130.2F, appendix G, https://wow.uscgaux.info/Uploads_wowII/114-01/Comms/Initial_SAR_Check_Sheets_CIM_16130_2F.pdf |
| The numbered steps for each kind of case (K-6 disabled, K-8 taking on water, K-9 overdue, K-11 person in the water) | First District check sheets, https://wow.uscgaux.info/Uploads_wowII/070-17-09/d1_20checksheets.pdf |
| Ask for a tow before sending the station's own boat. The aircraft comes first for people on drifting ice. When a broadcast is an urgency | SAR Addendum, COMDTINST M16130.2D, 4.1.5.3, 4.9 and 2.6.1 |
| Talk, reach, throw, and never go in | National Fire Chiefs Council, https://nfcc.org.uk/?p=18511. GUESS: that it comes before the questions |
| A unit stays in touch until it is released, and calls before it leaves | Boat Crew Seamanship Manual, M16114.5C; SAR Addendum, C.2.2 |
| "Degrees", "minutes" and "decimal" are always said | NENA-STA-048.1-2026, 4.3 |

### Weekly events at Marquette

- Weather of the event days: hourly records of the Stannard Rock light station (ISD 994200) from NOAA's public Integrated Surface Database, picked by `tools/events/make_days.py`. The wind is brought from 35 m down to 10 m with the usual power law, exponent 0.11.
- The 45-foot boat's limits, speed, tank and range: the operator's manual's general description, [wow.uscgaux.info 070-13-08](https://wow.uscgaux.info/). Two more hours of crew endurance: see "Boats from nearby stations".
- The fire department's jet ski: [WNMU-FM, October 3, 2025](https://www.wnmufm.org/).
- Airfield: Sawyer International Airport, 46.3536 N, 87.3954 W. GUESS: 27 minutes by ambulance.

## The six newer Ludington cases

Each case starts from something that happened on Lake Michigan. The people, boats and details in the game are invented, and the endings are the game's own.

| Case | What happened | Where it was reported |
|---|---|---|
| Sick sailor on a tug | September 2015: a tug's crewman with a suspected heart attack in a storm. The tug changed course for the helicopter, and weather moved the landing from one airport to another | splash247.com/?p=30424 |
| Boat hits the pier in fog | May 2010, Manistee: a charter boat hit the pier before dawn and sank. A boat nearby picked up six people. One died | foxnews.com, "1 man dies, 6 rescued after charter boat hits pier" |
| Children blown out on a raft | July 10, 2023, Platte River Point: two children adrift on inflatables, found alive | cbsnews.com/detroit/news/2-michigan-children-rescued-after-found-adrift-on-inflatables |
| Boat on fire | July 18, 2017, near Big Sable Point: five people off a burning boat, picked up by another boater. Possible smoke inhalation | cbsnews.com/detroit/news/coast-guard-good-samaritans-rescue-5-from-vessel-fire |
| A mayday with nobody there | June 24, 2024, Little Sable Point Light: a mayday sent from the lighthouse's own radio | oceanacountypress.com/2024/06/28/mayday-call-for-sinking-vessel-was-a-prank |
| Overboard from a ship at night | August 23, 2015: a freighter's crewman missing. The ship turned back, and others joined, the car ferry among them | masoncountypress.com/?p=25225, professionalmariner.com |

What the watch asks, and in what order, follows the First District's search and rescue check sheets (`d1_20checksheets.pdf` from wow.uscgaux.info): K-7 medical evacuation, K-14 collision, K-8 fire, K-5 uncorrelated mayday and probable hoax, K-11 person in the water.

| Number or practice | Source | Certain? |
|---|---|---|
| A flight surgeon hears about the patient before a hoist | K-7, B4 | Yes |
| For a hoist: clear the deck aft, slow down, wind on the port bow, life jacket on the patient | Helicopter evacuation checklist, nasdonline.org/1048 | Yes |
| What the flight surgeon and the tug say | Written for the game around the questions on K-7 | The words are ours |
| Mason County and Manistee County airports, their places and runways | airnav.com, KLDM and KMBL | Yes |
| When fog or low cloud closes an airport | None | Guess |
| Life jackets first in a fire, then gather far from it, and leave on the upwind side | K-8, B1, and boatingmag.com/?p=87509 | Yes |
| How a beach raft drifts | Allen and Plourde 1999 (ADA366414), a life raft without ballast | Guess. Not checked against the printed table, and a toy isn't a life raft |
| Playing back a recorded call, asking County about overdue boats and trailers, and Sector agreeing before the case closes | K-5, B2, B6, B9 and D1 | Yes |
| One strange mayday in four is real | None | Guess |
| A ship asked to turn back along its track, with lookouts | K-11 and the 2015 case | Yes |
| How far off voices are heard in fog, how soon another boat turns up, how fast a fire spreads | None | Guesses, marked in `Ludington.swift` |
| Tugs send out AIS | 33 CFR 164.46: commercial towing vessels of 26 feet or more and over 600 horsepower | Yes |

## Little Creek, Chesapeake Bay

Each case starts from a real rescue near there. The people, boats and ships in the game are invented, and so is how each case ends.

| Case | What happened | Where it was reported |
|---|---|---|
| Sailboat in front of a ship | About 2 a.m.: a 48-foot sailboat blocked Thimble Shoal Channel two miles east of the bridge-tunnel and answered nobody. Four people, 48 hours at sea, a failed autopilot. Towed to Little Creek | wavy.com |
| Six adrift in a squall | About 9 p.m., off Ocean View: six people taken off an 18-foot boat, which ended up aground | yahoo.com |
| Capsized at Second Island | July 3, 2026: a 17-foot boat, four people on the rocks, two with minor injuries | aol.com |
| Chest pains on a cruise ship | Called in at 1:54 a.m., four miles east of Cape Henry. The boat arrived at 2:30, and the man, his wife and a nurse were ashore at 3:28 | military.com |
| Truck through the rail | December 29, 2020: 178 square miles searched, then suspended | content.govdelivery.com/accounts/USDHSCG/bulletins/2b35f92 |
| Kayaker overdue | Left Crab Creek at 11:30 p.m., due at 3 a.m., reported at 10 a.m. 1,873 square miles searched over two days, then suspended | chesapeakebaymagazine.com |
| Sport fisher sinks offshore | June 12, 2025: a 57-foot boat 34 miles southeast. A raft, an emergency beacon, a cutter, then a transfer to a 45-foot boat | news.uscg.mil, article 4215577 |
| Swimmer missing at night | September 21, 2024: three in trouble off Virginia Beach at 8:30 p.m., one found on the beach. 102 square miles searched, then suspended | news.uscg.mil, article 3913570 |
| Coal ship aground | January 10, 2019: 958 feet, 26 crew, 2.5 miles east of Virginia Beach. It came off on the rising tide and was escorted to an anchorage. No pollution | content.govdelivery.com/accounts/USDHSCG/bulletins/2275f5e, professionalmariner.com |
| Boat taking on water at the bridge | The same kind of case as at Ludington, with the tide carrying it | None: written for the game |

| Number or practice | Source | Certain? |
|---|---|---|
| Lights, Little Creek, Lynnhaven Inlet, the bridge-tunnel and its islands | Coast Pilot 3, chapter 9 | Yes |
| Tides, tidal currents and water temperature | NOAA's Chesapeake Bay forecast model (CBOFS), July 2026, fitted by `tools/tide/fit_tide.py` | Yes, for the fit. Simplified |
| Jetties and docks at Little Creek | The depth survey, by eye | Guess, to about 100 yards |
| Five short blasts for danger | Inland Rule 34(d), 33 CFR 83.34 | Yes |
| When to say securite, pan-pan and mayday | Radiotelephone Handbook, CGTTP 6-01.1A | Yes |
| A ship makes a lee for the boat | Boat Crew Seamanship Manual, M16114.5C | Yes |
| What the pilot, bridge police and lifeguards say | None | Guess |
| When a ship comes free, how long a tug takes, how long people last holding on | None | Guesses, marked in `LittleCreek.swift` and `LittleCreekPlay.swift` |

The voices follow the area's people. Virginia Beach, July 2025 estimates: white, not Hispanic 59.1%, Black 20.4%, Hispanic 9.4%, Asian 8.1% (census.gov/quickfacts/virginiabeachcitycountyvirginia). The Filipino community there is one of the region's largest: 17,930 people in 2010 (Old Dominion University's fact sheet).

## Morse and older radio

| What | Source |
|---|---|
| Morse characters, and the lengths of dots, dashes and gaps | ITU-R M.1677, https://www.johndcook.com/ITU_Morse_Code.pdf |
| Alarm of twelve four-second dashes, one second apart | 47 CFR 80.317, https://www.law.cornell.edu/cfr/text/47/80.317. The year it came into use is not confirmed |
| Distress calls sent at 8 to 16 words a minute, with two dashes of 10 to 15 seconds for bearings | 47 CFR 80.319 (1997), https://kiwi.hallikainen.org/org/FCC/FccRules/1997/80/319 |
| Answer to a distress message, in Morse and by voice | 47 CFR 80.322, https://codes.findlaw.com/cfr/title-47-telecommunication/cfr-sect-47-80-322/. The present rule. The wording used in earlier years is not confirmed |
| CQD from 1904, SOS under the rules in force from July 1908, both heard for some years after | https://earlyradiohistory.us/1913dist.htm |
| Spark sets sounded like a buzz to a musical note, at about 50 to 1,000 sparks a second | https://en.wikipedia.org/wiki/Spark_transmitter and https://www.hammondmuseumofradio.org/spark.html |
| Morse on the lakes from about 1910, voice taking over from about 1939, distress on 410 kHz and then 500 kHz from 1940 | https://imradioha.org/CW.htm and https://imradioha.org/Great_Lakes.htm |
| Lake ships carried voice sets so that mates could work them, and called Mayday on channels 51 (2182 kHz) and 16 | Proceedings, July 1968, https://www.dco.uscg.mil/Portals/9/DCO%20Documents/Proceedings%20Magazine/Archive/1968/Vol25_No7_Jul1968.pdf |
| Repeating the signal and the call signs three times at the start of a Morse distress call | Not found in a source yet. Guess, from the voice form in 47 CFR 80.314 and the answer in 80.322 |
| How uneven the operator's hand is, the headphone's ring, and how loud fading and static are | Guess |

### Charts drawn on the phone

- The paper's noise: the reference code for `feTurbulence` in the W3C's [Filter Effects Module Level 1](https://www.w3.org/TR/filter-effects-1/#feTurbulenceElement).
- Every light and name on a chart has its source beside it in `Packages/StationCore/Sources/StationCore/Resources/<place>-marks.json`.

### Levels on the station screen

| What | Source | Confirmed |
|---|---|---|
| Trainee, coxswain and surfman as boat crew roles, with a surfman above a coxswain | Boat Forces Operations Personnel Qualification Standard, M16114.30A, https://rdept.cgaux.org/documents/ManualsTemp/16114_30ABoat%20Force%20Operations.pdf | Yes. That a surfman is above a coxswain is read from the order of its tasks |
| Boat crew member as a qualification | https://www.dcms.uscg.mil/Gear-Grit-Blog-View/Article/3817184/the-training-path-from-coxswain-to-conn/ | Yes |
| 65% for the newest try and 35% for the result so far | The usual setting of school mastery software, https://community.canvaslms.com/t5/MasteryConnect-Admin/Proficiency-Calculations-Overview/ta-p/386970 | Yes |
| Recent tries say more about skill than the whole history | Galyardt and Goldin, 2015, https://arxiv.org/abs/1501.02732 | Yes. It doesn't test the 65% itself |
| The cutoffs at 40, 65 and 85 | None | Guess, the same as the words in the review |

### Fixes from playing build 18

| What | Source | Confirmed |
|---|---|---|
| Roads to the beach and the airports, and the minutes they take by class of road | USGS National Transportation Dataset, Michigan, February 12, 2026, public domain. Found with `tools/chart/roads.py` | The roads, yes. The speeds are guesses |
| An aircraft on a rescue is "Rescue" and its number, and what "roger", "wilco", "over" and "out" mean | Radiotelephone Handbook, CGTTP 6-01.1B | Yes. "Wilco" includes "roger", so they aren't said together |
| How the ice team guides an aircraft: "in sight" and "proceeding to that position" | Written for the game in the handbook's form. No published example of a crew on the ice guiding an aircraft was found | No |
| How far off a floe can be made out from the beach by day, two miles | None | Guess |
| The watch at Sector consults the duty flight surgeon, who recommends, and then sends help | https://www.news.uscg.mil/Press-Releases/Article/3427378/ | Yes |
| The flight surgeon only recommends, and tries to answer by telephone within five minutes | Aviation Medicine Manual, 5.D.2.h, https://www.omao.noaa.gov/sites/default/files/documents/Coast%20Guard%20Aviation%20Medicine%20Manual.pdf | Yes |

### Vessels at Marquette and Little Creek

| What | Source | Confirmed |
|---|---|---|
| Ore leaves from Presque Isle Harbor, and coal comes in | Coast Pilot 6, chapter 13, https://nauticalcharts.noaa.gov/publications/coast-pilot/files/cp6/CPB6_C13_WEB.pdf | Yes |
| Thimble Shoal Channel is the deep way to Hampton Roads, and a vessel drawing under 25 feet may only cross it | Coast Pilot 3, chapter 9, https://nauticalcharts.noaa.gov/publications/coast-pilot/files/cp3/CPB3_C09_WEB.pdf | Yes |
| 10 knots or less at the bay entrance from November 1 to April 30, for vessels of 65 feet or more | The same chapter | Yes. The game keeps to it the whole way in, which is a simplification |
| The turning points of each ship's way | Laid along the deepest water in the NOAA depth grid | The depths, yes. They are not charted tracks |
| How many pass, other speeds, and everything about small boats | None | Guess |
| A yacht that sends its position on AIS | 33 CFR 164.46 doesn't require it of her | Guess |

## Lighthouses

| What | Source |
|---|---|
| Place, color, rhythm, height and horn of each light | Light List, volumes 7 and 2, corrected to December 30, 2026, https://navcen.uscg.gov/sites/default/files/pdf/lightLists/weeklyUpdates/v7d09WeeklyChanges.pdf and v2d05WeeklyChanges.pdf. Each light's number is in `<coast>-marks.json` |
| What the towers look like, and which are out of service (Little Sable Point since 2014, White River, Mission Point) | https://www.ibiblio.org/lighthouse/miwl.htm and its pages minwl, miwu, wi, widp and va |
| The shape and colors of each named tower and the house beside it | Photographs on the same pages and on Wikimedia Commons, looked at only. The list is in `tools/art/towers.py`. Which way each building faces is a guess |
| South Manitou Island's steady white light, 105 feet | The same directory. The Light List has it as a private aid with no details |
| Big Bay Point stands dark | It isn't in the Light List of December 30, 2026. The directory still gives it a flash every 6 seconds, so this may be wrong |
| Thimble Shoal has no horn | The Light List gives none and calls it a private aid. The directory, which is older, gives one |
| Algoma's tower is ashore for repairs, expected back in spring | https://fox11online.com/news/local/spring-return-likely-for-algoma-lighthouse-after-repairs-weather-and-equipment-concerns-pierhead-roen-salvage-sturgeon-bay |
| Horns a mariner turns on by keying the radio five times on channel 83A, for about 45 minutes | 33 CFR 62.47, https://www.law.cornell.edu/cfr/text/33/62.47, and the Light List's remarks |
| Short forms of light and horn descriptions | U.S. Chart No. 1, sections P and R. White is named only for lights with more than one color |
| How long a flash lasts, where the Light List gives only the period | GUESS: a tenth of the period, and one second for Holland, Milwaukee and Rawley Point. A light that is occulting every 4 seconds is dark for one |
| The horn's sound | A real fog horn recorded in Los Angeles Harbor, with a low note and many overtones. Heather picked it on January 1, 2027, as the closest to the real horn in https://youtu.be/AkqCdBpIhhI at 0:19. All the lights share it, so for every light but Ludington's it is a GUESS. That video's own sound isn't used: it belongs to its maker |
| How far apart in height the models are, roofs, doors and which way houses face | GUESS |

## Buoys

| What | Source |
|---|---|
| Every buoy's place, name, color, shape, light, sound and winter dates | Light List, volumes 7 and 2, corrected to December 30, 2026, the same two files as for the lighthouses. Each buoy's number is its `id` in `<coast>-buoys.json`. A few private ones in rivers too narrow for the chart are left out; `tools/chart/make_buoys.py` names them |
| What the floating buoys look like: the towers, radar plates, hatches, lifting eyes, rust, bleaching, droppings and growth | Looked at, not copied or traced. Wikimedia Commons: "Buoy in Puget Sound", "Sea lions and birds on a buoy", "USCGC James Rankin exchanges seasonal buoys", "USCGC James Rankin sets the Francis Scott Key buoy", "Buoy arrival DVIDS1089541", "Coast Guard Cutter Anthony Petit crew conducts buoy maintenance in southeast Alaska". GUESS: exact sizes, by eye from those, the looks of the can, the information buoys and the weather buoy, and where the letters stand on those, on the mooring buoys and on the striped ones |
| Which color and shape mean what, and which rhythm goes with which buoy | 33 CFR 62.25 to 62.45, https://www.law.cornell.edu/cfr/text/33/62.45 |
| The printed symbol: a small circle at the place, a diamond leaning 25 degrees toward the lettering, a magenta disc under a lighted one, red printed in magenta, and lettering such as R "22" Fl R 4s BELL | NOAA Nautical Chart Manual, volume 1, 5.4.1 and 5.4.2, https://ocsdata.ncd.noaa.gov/mcs/05_ncm_vol1_pt2.pdf. N and C for nun and can: U.S. Chart No. 1, section Q |
| How long each flash lasts | GUESS. The Light List gives only the period. Morse A is taken to repeat every 8 seconds |
| The few whose entry names no color or shape | GUESS from the number and the purpose, by the same rules: odd is green, even is red, research is yellow |
| Buoys replaced "when endangered by ice" stay as in summer | The list gives no dates for those |
| How high waves get in sheltered water | Shore Protection Manual (1984), the height a wind builds over a distance. GUESS: up to half the waves of open water still reach a buoy that lies open to it some other way, and less of them through a narrow entrance |
| How far and how fast a buoy rises and leans, and how it leans with the tide | GUESS, tuned by eye. They are drawn far larger than life, like the boats |

## Weather on the chart

| What | Source | Confirmed |
|---|---|---|
| Places and heights of the three radars | https://www.ncei.noaa.gov/access/homr/file/nexrad-stations.txt | Yes |
| Beam 0.925 degrees wide, lowest scan at half a degree, a scan every 4.3 to 6 minutes in rain and 7 to 11 without | https://roc.noaa.gov/public-documents/wsr88d/NEXRAD-Technical-Information.pdf | Yes. The 5 and 7 minutes used, and two minutes until the picture is out, are guesses |
| What the steps of reflectivity stand for | https://www.noaa.gov/jetstream/reflectivity | Yes. The colors are from memory |
| A beam that passes over shallow snow or rain | https://courses.ems.psu.edu/meteo101/node/1975 | Yes |
| The satellite takes the United States every five minutes | https://www.nesdis.noaa.gov/our-satellites/currently-flying/goes-east-west/abi-scan-mode-information-and-channel-summary | Yes. Five more minutes until it arrives is a guess |
| Fog is hard to see by heat | https://cimss.ssec.wisc.edu/satellite-blog/archives/250 | Yes |
| The form of a METAR, its steps and when a special report goes out | Federal Meteorological Handbook No. 1, 2019, https://www.sheppardair.com/download/FCM-H1_2019.pdf | Yes |
| AO2, and what an automated station can't tell | FAA Order JO 7900.5E, Change 1 | Yes |
| Mason County's and Manistee's stations | https://www.airnav.com/airport/KLDM | Yes |
| The minutes each airport reports at | One day's reports for Mason County, https://www.flightaware.com/resources/airport/KLDM/weather, and one report each for Manistee, Sawyer and Norfolk | Partly. Sawyer's three an hour is a guess |
| VFR, MVFR, IFR and LIFR | https://www.weather.gov/zme/safety_cigvis | Yes. The dot's colors are from memory |
| A wind map every 15 minutes, out 15 minutes later, in squares of 2.5 km | NOAA, Real-Time Mesoscale Analysis, rapid update, https://vlab.noaa.gov/web/emc/rtma-ru | Yes. How many knots it is off is a guess |
| A Great Lakes wave model that is run every hour | Geoscientific Model Development 17, 1023 (2024), https://gmd.copernicus.org/articles/17/1023/2024/ | Yes. Out half an hour later, up to a fifth off, and the same for the Chesapeake Bay are guesses |
| Wind barbs: 5, 10 and 50 knots, pointing to where the wind comes from | https://www.weather.gov/hfo/windbarbinfo | Yes |
| The barbs stand on the left of the shaft north of the equator, 120 degrees from it | WMO, GDPFS Manual, Appendix II-4, https://old.wmo.int/extranet/pages/prog/www/ISS/Meetings/IPET-DRMM_Beijing2015/Documents/IPET-DRMM-III_Doc11-5_GDPFS_Manual_Appendix_II-4.pdf | Yes |
| Size, speed and shape of storms, showers and clouds, and air temperature by month | None | Guess, shaped after ordinary examples |

## The boats and ships on the chart

Each is a model in meters in `tools/art/fleet.py`, drawn and colored by `Fleet.swift`. All colors are guesses unless a line says otherwise, private boats are invented, and nobody's emblem or lettering is copied.

| What | Source |
|---|---|
| The ferry Wolverine: 410 feet 6 inches by 59 feet 6 inches, seven stories | https://ssbadger.com/about/ |
| Its flush gray passenger deck, black hull with a white band and a red line, wide forward pilothouse, white lifeboats, stack with a red disc and two masts | Photographs on ssbadger.com and [SS_Badger_2025.jpg](https://commons.wikimedia.org/wiki/File:SS_Badger_2025.jpg), looked at only. What stands on its roof is a guess: no picture from above was found |
| Its second pilothouse, aft, used for backing in | https://www.masoncountypress.com/2025/09/19/engine-error-cause-of-carferry-accident/ |
| Harbor One: a 26-foot boat with two outboards, a water cannon and dive doors on both sides | https://www.ludington.mi.us/235/Marine-Patrol |
| The sheriff's 25-foot boat | Length from masoncountypress.com. Its maker and looks weren't found: guess |
| Virginia Beach's Fire Boat 12: a 38-foot boat with three outboards and two water cannons | wavy.com, metalsharkboats.com |
| The 45-foot response boat: 44 feet 9 inches by 14 feet 8 inches, water jets | https://en.wikipedia.org/wiki/Response_Boat_%E2%80%93_Medium |
| The cutter: 154 by 25 feet, a 25 mm gun forward | uscg.mil fact sheet, article 1822563 |
| The airboat: 24 feet by 7 feet 7 inches | A maker's sheet on nauticexpo.com |
| The C-130: 97 feet 9 inches long, 132 feet 7 inches across, 38 feet 10 inches tall, six-bladed propellers | https://en.wikipedia.org/wiki/Lockheed_Martin_C-130J_Super_Hercules. The rest of its shape is a guess |
| The fish tug: closed in from bow to stern | https://en.wikipedia.org/wiki/Fish_tug |
| The tow boats, charter boats, sailboats, freighters, barge, harbor tug and cruise ship | Common shapes of their kind, at the lengths the game gives them: guess |

## What the aircraft can see

Heather, January 1, 2027: "They have flir which works in fog and night sun. Make both in game. But keep to realism first." The sources say the heat camera helps in thin fog and not in thick fog, so the game does the same. `NightSearch.swift`

| What | Source | Rechecked |
| --- | --- | --- |
| Night goggles, with and without a light: the sweep width for each thing searched for, and how moon, visibility, waves and whitecaps change it | SAR Addendum M16130.2D, tables H-32, H-32a and H-32b, pages H-60 and H-61 ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/16000-16999/CIM_16130_2D.pdf)) | Yes, 2004 edition with change 1. The table calls its values for a person estimates. The game has no moon, so it always uses the row without one |
| Wind at which whitecaps are few or many | Beaufort scale | From memory |
| The heat camera "is adversely affected by rain and moderate to heavy fog" | The same manual, H.5.5.9 | Yes. Rain is not counted separately in the game |
| In thin fog a heat camera sees far past the eye. In the thickest it does no better | [FLIR, Can thermal imaging see through fog and rain?](https://www.flir.com/discover/rd-science/can-thermal-imaging-see-through-fog-and-rain/) | Text only. Its table is a picture that couldn't be read, so the distances in `heatReach` are a guess |
| How wide a strip the heat camera covers | The same manual says there is no published figure for aircraft, and gives a way to work it out, figure H-23 | The way, yes. How far off the crew is sure to see a person, a raft or a boat is a guess |
| The heat camera has "limited use as a pure search tool, but is effective in identifying objects detected by other means" | Air Operations Manual M3710.1F, B-5 ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/3000-3999/CIM_3710_1F.pdf)) | Yes |
| The aircraft has a heat camera and can be fitted with a searchlight of several million candlepower. Fitting it takes off a fuel tank, about 30 minutes of fuel | The same manual, appendix B, C.3 and C.4 | Yes, for the earlier H-60. That today's gives up as much, and that every night flight carries the light, are guesses |
| Goggle searches use the light "except under damp and/or foggy conditions (resulting in excessive backscatter)" | [DTIC ADA376017](https://apps.dtic.mil/sti/tr/pdf/ADA376017.pdf) | Yes, read through a page reader. Half a mile as the limit is a guess |
| The beam is 4 to 20 degrees wide and reaches about a kilometer | [Spectrolab SX-16 data sheet](https://www.spectrolab.com/searchlights/pdfs/SX-16_IFCO.pdf) | Yes. Which light the aircraft carries today was not found. Its sweep on the chart is a guess |
| An aircrew from Traverse City found a kayaker at night with the heat camera and led a boat to them | [April 2024](https://www.yahoo.com/news/watch-coast-guard-uses-infrared-162033401.html) | Yes |

## Conversations, rough weather and a burned boat

| What | Source |
|---|---|
| Listen first, be sure nobody else is transmitting, and distress has priority | Radiotelephone Handbook, CGTTP 6-01.1B, 3.m and 8.a, https://www.cisa.gov/sites/default/files/publications/CGTTP_6-01_1B_Radiotelephone_Handbook.pdf |
| A boat's limits can be waived, and a heavy weather coxswain works in 20 feet and 50 knots | Boat Operations and Training Manual, volume I, CI 16114.32F, part 4 C.2 and table 3-2 |
| An aircraft may take off on a mission with a quarter mile of visibility | Air Operations Manual, CIM 3710.1F, D.2.a, https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/3000-3999/CIM_3710_1F.pdf |
| People first, the local fire service leads, and a boat crew fights a fire itself only to save life or when it has just begun | SAR Addendum, M16130.2F, 4.4, https://www.atlanticarea.uscg.mil/Portals/7/CG%20092%20Extract%20COMDT%20Inst%20M16130_2F%20Addendum%20SAR%20Manual_Firefighting.pdf |
| A boat that burned to the waterline, and commercial salvage | https://www.cbsnews.com/detroit/news/five-people-rescued-from-a-pleasure-craft-on-fire-near-pictured-rocks-national-lakeshore |
| A fire boat put the fire out while station boats kept others clear, and the owner arranged the salvage | https://www.marinelink.com/news/pleasure-aflame-craft358141 |
| A burned boat that sank under tow | https://www.news.uscg.mil/Press-Releases/Article/3990458 |
| A warning to vessels about a wreck | 33 CFR 72.01-25 |

## The aircraft's dewatering pump

| What | Source | Confirmed |
|---|---|---|
| This aircraft carries a pump as part of its rescue gear. The smaller Dolphin only takes one when told to | [Air Operations Manual M3710.1F](https://webarchive.library.unt.edu/web/20120928003323/http://www.uscg.mil/directives/cim/3000-3999/CIM_3710_1F.pdf), table 7-2 and appendix B, C.4.f and C.5.f. SAR Addendum M16130.2D, 5.6.2 | Yes, in 2008. A newer article says it stays off routine flights because of its weight. The current manual's list could not be read |
| It is lowered by hoist with a flashlight and instructions. If the risk is low the swimmer runs it, and if not the people aboard do. Up to 120 gallons a minute, two tanks of about two and a half hours | [Fishermen's News](https://fishermensnews.com/article/coast-guard-dewatering-pump-operations) | Yes |
| Done by Traverse City, in 6 to 7 foot waves: swimmer and pump, then another boat to tow | [MarineLink, Lake Huron, August 26, 2015](https://www.marinelink.com/news/collaboration-sinking396897) | Yes |
| People come first, and nobody boards a boat that could roll or sink | Boat Crew Seamanship Manual M16114.5C, 18.H.1 | Yes |
| Ten minutes until it runs with the swimmer, fourteen without. No swimmer with under 15 minutes left afloat, and no pump with under 8. The odds that it keeps up, a quarter lower without the swimmer | None | Guess |
| What the crew and the station say about it | None. The form of the calls is the Radiotelephone Handbook's | Guess |

## Boats and aircraft together

Behind the talks in `TeamSearch.swift`. The two archive copies were read in full. The two marked "page reader" were read through one, and only in part.

| What | Source | Confirmed |
|---|---|---|
| An aircraft "can generally search an area faster or may arrive on-scene sooner". A vessel "can investigate more thoroughly and usually provide more direct assistance" | Boat Crew Seamanship Manual M16114.5C, chapter 19, introduction ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/16000-16999/CIM_16114_5C.pdf)) | Yes |
| The search area is divided, usually with one crew to each part. Each part has a letter and a number, such as A-1 | SAR Addendum M16130.2D, H.6.2, H.6.2.2 and H.6.3 ([2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/16000-16999/CIM_16130_2D.pdf)) | Yes, 2004 edition. Its examples are all aircraft |
| Crews can be moved to likelier parts if the parts were ranked beforehand | The same, the paragraph on drift compensation after figure H-52 | Yes |
| For a person in the water, a helicopter searches its area "repeatedly using patterns of different orientations" | The same, 3.4.2(b) | Yes. In the game the aircraft takes the boat's part too from its second pass. That part is a guess |
| Aircraft and boat in one pattern (creeping line, single-unit coordinated): the aircraft passes over the boat on each leg. It is more accurate and "enables quick rescue by marine craft once survivors are located" | The same, H.7.3.3(b) and figure H-46. The speed rule, boat = spacing x aircraft / (leg + spacing), is the usual one for it: [MarineGyaan](https://marinegyaan.com/what-are-different-search-patterns/6) gives it for 5-mile spacing | Yes. Not in the game |
| The first boat usually searches an expanding square close to the datum | Boat Crew Seamanship Manual, 15, E.20.a | Yes |
| Two boats, or two aircraft at about the same height, never run a Victor Sierra together | SAR Unit Operations, CI 16101.13, 4.8.6 ([page reader](https://home.cgaux.org/wp/wp-content/uploads/2026/12/CI_16101_13_VOLUME-III_SAR-UNIT-OPERATIONS.pdf)) | Yes. In the game only 29500 runs one |
| An aircraft that can't recover what it found stays overhead and gives bearings and ranges until the boat has it in sight | The same, 5.3 to 5.3.3 | Yes. In the game from build 23. How often it calls, and the sentences, are guesses: no published example was found |
| The on-scene coordinator: named when two or more units are there, usually the first to arrive, then the most capable, with endurance in mind. It briefs arrivals and watches everyone's endurance | Boat Crew Seamanship Manual, 15, A.2.c | Yes. In the game the station gives these orders, a simplification |
| A unit calls about 15 minutes before it arrives with its limits, search speed and endurance | National Search and Rescue Supplement, 1.18.3 ([page reader](https://www.jcs.mil/Portals/36/Documents/Doctrine/Other_Pubs/nsrsupp.pdf)) | Yes |
| All units call before they leave | SAR Addendum, C.2.2.2, item 26 | Yes |
| No flares near a helicopter without its say. A boat an aircraft can't pick out makes a tight turn | Boat Crew Seamanship Manual, 19, D.7 and E.2.b | Yes. Not in the game |
| A Traverse City aircrew found a kayaker with the heat camera and led a boat from Kenosha to them | [April 2024](https://www.yahoo.com/news/watch-coast-guard-uses-infrared-162033401.html) | Yes |
| Station Ludington's 25-foot boat and a Traverse City helicopter were sent together for an overdue boater bound for Pentwater | [MarineLink, May 13, 2014](https://www.marinelink.com/news/searching-michigan368965) | Yes |

The manuals above dated 2004 to 2008 have since been replaced. In October 2026 four new volumes replaced the Addendum ([ALCOAST 352/26](https://content.govdelivery.com/accounts/USDHSCG/bulletins/43113bd)); only volume III, SAR Unit Operations, was found to read.

## Boats from nearby stations

| What | Source | Checked |
|---|---|---|
| Other stations do join a search: Station Ludington's boat and a helicopter began one, and crews from Station Muskegon came to help | [MarineLink, May 13, 2014](https://www.marinelink.com/news/searching-michigan368965) | Yes |
| Hours a crew may be under way, boats of 40 feet and over: 10 in seas under 4 feet, 8 over that, 6 in heavy weather, then 8 hours of rest. Under 40 feet: 8 and 6 | BOAT Manual volume I, CI 16114.32F, part 4 C.4, table 4-2, as two sets of crew study cards quote it ([one](https://www.brainscape.com/flashcards/1135153/packs/2205550), [two](https://www.brainscape.com/flashcards/7266070/packs/11842515)) | The manual's own page could not be read. That heavy weather starts at 8 feet is a GUESS |
| Station Manistee has motor lifeboat 47284, and covers heavy weather as far as Ludington | [Station Manistee unit overview](https://www.atlanticarea.uscg.mil/Portals/7/Ninth%20District/Documents/Sector_Lake_Michigan_Documents/STA_Manistee_Unit_Overview.pdf) | Yes |
| Station Muskegon is staffed by Station Grand Haven "as able", and Grand Haven has two 45-foot boats | Station Grand Haven's published unit information | Yes. No hull number was found, so the radio says "Muskegon boat" |
| 47-foot motor lifeboat: 394 gallons, 373 usable, 20 to 22 knots cruising and 25 at most, 200 nautical miles, 30-foot seas and 50 knots of wind | [Crew study cards](https://www.brainscape.com/flashcards/47-motor-life-boat-2988202/packs/4815934) | Cards, not the manual |
| A search unit is ready to leave within 30 minutes | SAR readiness standard (B-0) | The 14 to 26 minutes in the game are a GUESS inside that |

GUESSES: whether a crew is free (9 in 10 at Manistee, 7 in 10 at Muskegon), speed in waves, five minutes to bring people aboard, and the words of the calls. No published script for handing a search from one boat to another was found. In the game the station says how each boat is used, a simplification: Sector or the on-scene coordinator would.

## Search patterns for everyone

Behind `SearchUnits.swift`. All from the [2008 archive copy](https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/16000-16999/CIM_16130_2D.pdf) of the SAR Addendum M16130.2D unless it says otherwise. It has been replaced since, see "Boats and aircraft together".

| What | Source | Confirmed |
|---|---|---|
| The search mission coordinator "usually assigns an SRU to each subarea, designates search pattern execution and direction of pattern creep, and assigns search altitudes for aircraft" | H.6.3(a) | Yes. In the game the station does it, a simplification |
| Sometimes the on-scene coordinator picks the patterns, the spacing and who searches where | H.6.3(b) | Yes |
| Changing patterns "becomes difficult" once a large search is under way | H.7.1.2 | Yes. In the game it only costs the time to get there |
| Two craft never run a Victor Sierra together | SAR Unit Operations CI 16101.13, 4.8.6, see "Boats and aircraft together" | Yes |
| State and local boats and Good Samaritans are "acceptable sources" of help "when volunteered or available". If "their expertise is unknown", the coordinator "shall more closely monitor the assistance provided", above all from Good Samaritans | 4.1.5.2 | Yes |
| Before planning with another agency's boat, ask its limits, its response time and how long it can stay | 1.5.2.2 | Yes |
| Merchant ships "should be used sparingly for extended searches" | 1.6.6.2, note | Yes. So no patterns for passing ships |
| That a sheriff's boat is given a place in plain words instead of a pattern | | No source found. Heather's idea |
| "Unable" and the wording of the read-back | The form of 29500's own, see "Radio" | Partly: no published example for an aircraft or another station's boat |

## Airports near the stations

Read on January 1, 2027. The hours are local.

| What | Source | Confirmed |
|---|---|---|
| Aircraft may buy fuel at commercial airports along the way, military fields and contract sellers first, and planners must make sure it will be there | [Air Operations Manual M3710.1F](https://webarchive.library.unt.edu/eot2008/20080921153129mp_/http://uscg.mil/directives/cim/3000-3999/CIM_3710_1F.pdf), A.2.a | Yes, in 2008 |
| Refueling with an engine running needs pressure equipment. By gravity it is prohibited | The same, B.4 | Yes, in 2008 |
| Helicopters with two pilots are scheduled for no more than 8 hours of flying and 12 hours on duty | The same, table 3-2 | Yes, in 2008 |
| Mason County: jet fuel, pumped by staff. 9 to 5 daily from April 16 to October 15, weekdays only the rest of the year | https://www.airnav.com/airport/KLDM | Yes |
| Manistee: jet fuel. 8 to 5 November to March, to 6 in April and October, to 7 in May and September, to 8 June to August | https://www.airnav.com/airport/KMBL | Yes |
| Muskegon: jet fuel. Weekdays 5 am to 9 pm April to October and 6 am to 10 pm the rest of the year, an hour less on weekend evenings | https://www.airnav.com/airport/KMKG | Yes |
| Manitowoc: jet fuel. Weekdays 7 to 5, Saturdays 7 to 1, an hour behind Michigan | https://www.airnav.com/airport/KMTW | Yes |
| Frankfort: gasoline only, so ambulances but no refueling | https://www.airnav.com/airport/KFKS | Yes |
| Sawyer, for Marquette: jet fuel, 4:30 am to 12:30 am | https://www.airnav.com/airport/KSAW | Yes |
| Munising: a grass field with no fuel, no staff and no snow removal. Ambulances only, May to October | https://www.airnav.com/airport/5Y7 | Yes. The months are a guess |
| Norfolk: jet fuel at all hours | https://www.airnav.com/airport/KORF | Yes |
| Accomack County: jet fuel, 8:30 to 5:30 | https://www.airnav.com/airport/KMFV | Yes |
| Newport News: jet fuel, 6 am to 10:30 pm | https://www.airnav.com/airport/KPHF | Yes |
| A crew from Traverse City took three people to Manistee's airport to meet an ambulance | https://dvidshub.net/news/487709/us-coast-guard-air-station-traverse-city-rescues-three-disabled-vessel-near-manistee-harbor | Yes |
| This aircraft refueling at one of these airports during a search | No published case found | Guess |
| 30 minutes on the ground, 15 minutes' notice, no stop for less than 45 minutes more of searching, and the ambulances' drives to the newer airports | None | Guess |
| What the crew and the station say about it | None. The form of the calls is the Radiotelephone Handbook's | Guess |

## Civilian medical helicopters

Read on January 1, 2027.

| What | Source | Confirmed |
|---|---|---|
| A rescue crew lands and hands its patient to a civilian medical helicopter's crew, who fly on to a hospital: North Bend, Oregon, to Springfield, after a hoist from a cruise ship | https://hlcopters.com/coast-guard-medevacs-61-year-old-man-of-cruise-33-miles-of-coos-bay/ | Yes, at the crew's own airfield |
| One stands at Traverse City and covers northern Michigan. Up to 180 miles an hour, and able to fly on instruments | https://www.munsonhealthcare.org/about-the-system/news-media-relations/news/north-flight-aero-med-adds-new-helicopter-its-fleet | Yes |
| The one that serves Marquette stands at Escanaba | https://www.miningjournal.net/life/2018/09/above-and-beyond-in-patient-care/ | In 2018, from an advertisement |
| One stands at the hospital in Norfolk, flies within 125 miles, and flies by sight | https://sentara.com/medicalservices/nightingale/about-nightingale and its page for requests | Yes |
| Places of Escanaba's airport and the Norfolk hospital's pad | https://www.airnav.com/airport/KESC and https://airnav.com/airport/VA88 | Yes |
| 5 to 10 minutes to warm up | [StatPearls, NBK518986](https://www.ncbi.nlm.nih.gov/books/NBK518986/) | Yes. The longer one is used |
| 133 knots | [PMC8008477](https://pmc.ncbi.nlm.nih.gov/articles/PMC8008477), assumed for Alabama | Yes |
| Least weather by sight away from home: 800 feet by day, 1,000 by night, and 3 miles with night vision goggles. The game holds Traverse City's to this too, though it can fly on instruments | 14 CFR 135.609, as first published at https://www.govinfo.gov/content/pkg/FR-2014-02-21/html/2014-03689.htm | Yes, in 2014 |
| Asked for through Sector, the words, one in four being away on another flight, two minutes for an answer, and ten to load | None | Guess |

## What each station has

Behind `StationSheet.swift`. Looked up on January 2, 2027, for boats and aircraft by number.

| What | Source | Confirmed |
|---|---|---|
| Station Ludington had one 25-foot boat | [Station Ludington information sheet, 2013](https://www.atlanticarea.uscg.mil/Portals/7/Ninth%20District/Documents/Sector_Lake_Michigan_Documents/STA_Ludington_Unit_Info_Sheet.pdf) | In 2013 |
| A "2010 Response Boat Plan" in its overview gives it one RB-M (the 45-foot kind) and one RB-S (a smaller one). Two more craft are listed by hull number only, UTM 304444 and SKI 144348 | [Station Ludington unit overview](https://www.atlanticarea.uscg.mil/Portals/7/Ninth%20District/Documents/Sector_Lake_Michigan_Documents/STA_Ludington_Unit_Overview.pdf) | A plan only. No source shows two rescue boats there now, so there is no boat 2 |
| Station Little Creek sends one 45-foot boat in each release that was read, and got its first on April 7, 2008 | [Release of September 2024](https://www.news.uscg.mil/Press-Releases/Article/3913570/coast-guard-suspends-search-for-missing-swimmers-off-virginia-beach/), https://content.govdelivery.com/accounts/USDHSCG/bulletins/19c077d, and for 2008 https://www.dvidshub.net/image/1086646 | One boat each time. No boat 2 |
| Air Station Traverse City has three MH-60 helicopters | https://content.govdelivery.com/accounts/USDHSCG/bulletins/194f706 | Yes, but no source with two on one case was found, so there is no aircraft 2 |
| MH-60 number 6059 flew with an Air Station Traverse City crew | [Photo description, July 28, 2025](https://www.dvidshub.net/image/9225237/coast-guard-rescues-3-lake-michigan), and [AirHistory.net](https://www.airhistory.net/photo/843712/6059), September 2025 | Yes, in both descriptions. The photos themselves weren't seen |
| Station Marquette's page lists no boats | The station's own page | Nothing to go on |

GUESS: the ten minutes, the words and the limits of a second crew. Only a test station uses them.

## Each station's boats and aircraft

What the list on a station's page says (`StationAssets.swift`). A "~" on a card marks an estimate.

| What the list says | Source |
|---|---|
| 29-foot response boat: 45 knots, 200 miles, 6-foot seas | The data sheet under "29-foot boat" above |
| 45-foot response boat: 42.5 knots at most, 250 miles at 30 knots | [Fact sheet, October 2022](https://www.dcms.uscg.mil/Portals/10/CG-9/Acquisition%20PDFs/Factsheets/RB-M_1022.pdf) |
| Its crew of four | [Wikipedia](https://en.wikipedia.org/wiki/Response_Boat_%E2%80%93_Medium) |
| Its 8-foot seas | The operator's manual, [wow.uscgaux.info 070-13-08](https://wow.uscgaux.info/) |
| 47-foot motor lifeboat: 25 knots at most, 30-foot seas | [uscg.mil, article 1825014](https://www.uscg.mil/Assets/Article/1825014/47-foot-motor-life-boat) |
| Its crew of four | [Historian's Office](https://www.history.uscg.mil/Browse-by-Topic/Assets/Water/All/Boats-Less-than-65-ft/Article/2028253/boat-47-motor-life-boat-mlb/), which gives an older 23 knots and 20-foot seas |
| Its 200 miles | Crew study cards, under "Boats from nearby stations" |
| 154-foot patrol cutter: 28 knots or more, 2,500 miles | [Fact sheet, June 2023](https://www.dcms.uscg.mil/Portals/10/CG-9/Acquisition%20PDFs/Factsheets/FRC_0623.pdf) |
| Its crew of 24 | [Wikipedia](https://en.wikipedia.org/wiki/Sentinel-class_cutter), 4 officers and 20 crew. Other pages say 22 or 23 |
| Its seas, about 13 feet | GUESS from its size. No figure was found |
| Marine Patrol: a crew of two | Mason County Press, above |
| Marine Patrol and the Virginia Beach police boat: about 45 knots, about 175 miles | GUESS. Neither is published. These are the figures of the 25-foot Defender with two 225-horsepower outboards: 46 knots and 175 miles ([Wikipedia](https://en.wikipedia.org/wiki/Defender-class_boat)) |
| Both: about 6-foot seas | GUESS, the same as the rules have (`patrolSeaLimitFeet`) |
| The police boat's crew, about two | GUESS, as at Ludington |
| Harbor One: about 40 knots, about 150 miles, a crew of about three | GUESS. It has the same two outboards as the Defender, and carries a third engine for its water cannon ([City of Ludington](https://ludington.mi.us/235/Marine-Patrol)) |
| Harbor One and Fire Boat 12: about 4-foot seas | GUESS, the same as the rules have (`harborSeaLimitFeet`) |
| Fire Boat 12: 48 knots | [WAVY](https://www.wavy.com/news/local-news/virginia-beach/new-boat-allows-vbfd-to-respond-faster-better-to-maritime-emergencies/amp/) |
| Its range, about 200 miles, and crew, about four | GUESS, from the 400-gallon tank [the maker gives the type](https://www.metalsharkboats.com/pdf/Defiant%2038.pdf) |
| Helicopter: 700 miles | [Fact sheet](https://www.dcms.uscg.mil/Portals/10/CG-9/Acquisition%20PDFs/Factsheets/MH-60T.pdf). It gives 6.5 hours aloft, where the game flies 3.5, so the list doesn't say how long |
| Its crew of four | [Air Station Cape Cod](https://www.atlanticarea.uscg.mil/Our-Organization/Northeast-District/Units/Air-Station-Cape-Cod/MH60-JAYHAWK/), which gives about 600 miles |
| Its 125 knots | SAR Addendum M16130.2D, table 5-6 |
| County airboat: about 30 knots | The Bay County sheriff's in Michigan, [MLive, January 2026](https://www.mlive.com/news/saginaw-bay-city/2026/01/bay-county-deputies-use-state-of-the-art-airboat-to-save-4-from-saginaw-bay.html). That Mason County has one is a GUESS: no source was found |
| Its range, about 50 miles, and crew, about two | GUESS, from the 40-gallon tank on [a maker's sheet](https://www.nauticexpo.com/prod/1000-island-airboats/product-22528-523490.html) |
| Its seas, about 3 feet | GUESS, the same as the rules have (`StoryPlay.swift`) |
| Ice team: 2-foot seas | SAR Addendum M16130.2D, 4.9 |
| Its crew of four, about 600 yards out, two people a trip | GUESS, the same as the rules have (`Tuning.iceTeamReach`). A skiff on the ice: [Station Grand Haven, Fox 17](https://www.fox17online.com/news/local-news/venturing-out-on-lake-michigan-ice-heres-how-the-coast-guard-prepares-for-rescues) |
| A crew of four on the station's own boat | The game's own number |

## The search plane

Behind `Hercules.swift`. Looked up on January 2, 2027.

| What | Source | Confirmed |
|---|---|---|
| One from Air Station Elizabeth City searched Lake Michigan for a missing fisherman, with a Canadian one and a Traverse City helicopter | [WILX, September 13, 2023](https://www.wilx.com/2023/09/13/coast-guard-search-missing-fisherman-lake-michigan) | Yes. So it can come to the overdue sailboat at Ludington, half of the time |
| They search off Virginia and North Carolina from the same base | [Release 3734635, 2024](https://www.news.uscg.mil/Press-Releases/Article/3734635), and the photo below | Yes. So it can come to the sinking far offshore at Little Creek |
| Number 2017 is one of theirs | [Photo of April 8, 2025](https://www.dvidshub.net/image/8998868/coast-guard-air-station-elizabeth-city-assets), before a search along the Mid-Atlantic coast | By the description of the photo. The photo itself was not seen |
| One found a disabled sailboat and handed it over to a helicopter | [Article 1650230, 2017](https://www.dcms.uscg.mil/Our-Organization/Assistant-Commandant-for-Acquisitions-CG-9/Newsroom/Latest-Acquisition-News/Article/1650230/first-coast-guard-minotaur-aircraft-conducts-search-and-rescue/) | Yes. So it stays over them and guides the others in |
| Cruises at 320 knots, 4,900 miles, crew of 7, takes off within 30 minutes | Air Operations Manual M3710.1F, appendix B | Yes. A public data sheet says 5,000 miles |
| Twelve hours of flying for its crew | The same, table 3-2 | Yes |
| How wide a strip its radar covers for a raft and for boats, by wind | SAR Addendum M16130.2D, table H-27: 16-mile scale for rafts, 32-mile for boats | For the older AN/APS-137 radar. GUESS: today's APY-11 does as well |
| How wide a strip its crew covers by eye, by visibility | The same, table H-11, at 500 feet and 180 knots | Yes |
| Searches at 180 to 220 knots | The same, notes to table H-27 | Yes |
| Lanes under a mile apart suit a helicopter or a boat better | The same, 5.6.3 | Yes |
| Radar is preferred "when visibility is poor, sea state is low to moderate", and waves hide small targets | The same, chapter 5 on surface radar, and H.5.5.8 | Yes for boats' radar. GUESS that fog costs a plane's radar nothing |
| The camera is "of limited use as a pure search tool" | M3710.1F, B-5 | Yes |

GUESSES, all marked in the code: how often Sector has one free, half of a helicopter's goggle width after dark, 30 percent more fuel low down, a wind limit of 60 knots, how many other echoes there are, two and a half to four minutes to tell what an echo is, and the wording of its calls.

## The November storm

| What | Source |
| --- | --- |
| Who searched, when they left and arrived, and what was found | U.S. Marine Board of Investigation, 1977, and NTSB, 1978 |
| Wind and waves on the first evening | Hultquist and others, Bulletin of the American Meteorological Society, 2006 |
| Wind from the next morning | NOAA Integrated Surface Database, Sault Ste. Marie, November 1975. A third more out on the lake is a GUESS |
| Shoreline | Terrain Tiles, by `tools/storm/make_chart.py` |
| Radio words | FCC study guide, 1974: "Mayday" and "Pan" three times. The form of the answer to a Mayday follows a later rule, 47 CFR 80.322 |
| Drift | Fitted to where the real wreckage was seen: 9 miles east in 13 hours. The spread is a GUESS |
| Search speeds and how wide a strip each crew can search | GUESS, except the helicopter's 85 knots |
| The bell, raised in 1995 and kept at Whitefish Point | Great Lakes Shipwreck Museum |
| Names of the invented ships | Web searches found no real ship with them. Ship registers were not checked |
