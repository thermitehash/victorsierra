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
| Spotting a person from a small boat | 0.20 nm sweep width, halved then quartered as wind and seas rise | Coast Guard search planning tables | No |
| Life jacket, bright clothing, night | 1.35, 1.15 and 0.3 times | None found | Guess |
| 29-foot boat | 6-foot sea limit, over 40 knots | [Coast Guard fact sheet](https://www.uscg.mil/Assets/Article/1825078) | No |
| Launch time | 10 min on average, 30 at most | [SpinSheet on Station Annapolis](https://spinsheet.com/node/120397), [Search and Rescue Manual Addendum, PPO-7](https://media.defense.gov/2022/Nov/02/2003107036/-1/-1/0/CI_16130_2G.PDF) | Yes, for another station |
| Boat working speeds, endurance, refueling | 32 and 12 knots, 6 h, 45 min | None found | Guess |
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
| After two Victor Sierra passes the pattern is complete and an expanding square follows | `Game.swift` | [Sidmouth Lifeboat procedure 57.5.4](https://www.sidmouthlifeboat.org.uk/wp-content/uploads/sites/4/2022/06/14-Search.pdf), a UK source. No US source was found for this step | Yes |
| Which pattern to use, a first leg down the drift (north with no drift), a second Victor Sierra turned 30° right | `Lesson.swift`, `Game.swift` | [Coast Guard Auxiliary search and rescue guide](https://wow.uscgaux.info/Uploads_wowII/070-11/SARGuide.pdf) | Yes |
| Lessons: more coverage helps less and less | `Lesson.swift` | [Search theory report](https://apps.dtic.mil/sti/pdfs/ADA397065.pdf) | Yes |
| Symbols for the rescue boat, the kayak and the search route | Search and rescue vessel, event mark, monitored route | [IMO SN.1/Circ.243/Rev.2](https://wwwcdn.imo.org/localresources/en/OurWork/Safety/Documents/IMO%20Documents%20related%20to/SN.1-Circ.243-Rev.2%20+%20Corr.1.pdf). Our own drawings. The colors are ours | Text only, not its drawings |
| Places of the lights | Five on the chart | Wikipedia: [Little Sable Point](https://en.wikipedia.org/wiki/Little_Sable_Point_Light), [Manistee](https://en.wikipedia.org/wiki/Manistee_Pierhead_lights), [Manitowoc](https://en.wikipedia.org/wiki/Manitowoc_Breakwater_Light) | Yes |
| Places of the town names | `make_chart.py` | Placed from memory, for lettering only | Guess |
| Station Ludington: name, waters and 29-foot boat | Big Sable Point to Stony Lake | [Station page](https://www.atlanticarea.uscg.mil/Our-Organization/Great-Lakes-District/Units/Sector-Lake-Michigan/Units/Ludington/), [2019 news release](https://content.govdelivery.com/accounts/USDHSCG/bulletins/252ae99) | Yes |
| The real station has had no crew since 2022 | About page | [Mason County Press, May 11, 2026](https://www.masoncountypress.com/2026/05/11/mason-county-sheriffs-marine-patrol-to-move-operations-to-coast-guard-station/) | Yes |
| Call signs: place names ashore, the number for a boat | Radio lines | [Radiotelephone Handbook](https://wow.uscgaux.info/Uploads_wowII/114-01-05/CGTTP_6_01_1_Radiotelephone_Handbook.pdf), section 3.n | Yes |
| The county's 911 center | Mason-Oceana 911 | [911 log in the local paper](https://www.masoncountypress.com/2026/08/05/mason-oceana-911-log-tuesday-aug-5-2026/) | Yes |
| The boat's number, 29500 | Radio lines | None found | Guess |
| Look of the waves, rocking and wake for each sea state | `Sea.swift` | Tuned by eye. Drawn for looks, not to the chart's scale | Guess |
| Radio range | 1.23 × square root of height in feet, per antenna | Standard line-of-sight formula | No |

Breakwater lines, launch sites and radio towers are approximate or invented. The chart is not for navigation.
