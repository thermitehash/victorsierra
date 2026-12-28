# Where the numbers come from

Every number lives in `Packages/StationCore/Sources/StationCore/Tuning.swift`, marked SOURCE or GUESS.

**"Rechecked" means the source was opened and read while building.** The rest are widely published figures that still need checking against the page itself.

| What | Value | Source | Rechecked |
| --- | --- | --- | --- |
| Water depths | 100 m grid | NOAA BlueTopo tile BC25V276 (16 m) and 21 tiles at 4 m, from the public bucket `noaa-ocs-nationalbathymetry-pds` | Yes |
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
| Boat working speeds, launch time, endurance, refueling | 32 and 12 knots, 12 min, 6 h, 45 min | None found | Guess |
| Crew clothing by water temperature | Dry suits below 50°F, coveralls below 60°F | [Rescue and Survival Systems Manual](https://media.defense.gov/2020/Nov/03/2002528748/-1/-1/0/CIM_10470_10H.PDF) | No |
| Sunrise and sunset | Formula | NOAA solar equations | Tested against known times |
| Direction finding | About 2° | Rescue 21 published accuracy | No |
| Handheld range, fading and dead spots | Half of line of sight for 5 watts | None found | Guess |
| Calls a cold swimmer can make | Four | None found | Guess |
| Paddler never launched, or has a handheld | 8% and 55% of cases | None found | Guess |
| How far a signal stands above the noise at each quality | 14 to 32 dB down to a weak call | None found | Guess |
| Radio range | 1.23 × square root of height in feet, per antenna | Standard line-of-sight formula | No |

Breakwater lines, launch sites and radio towers are approximate or invented. The chart is not for navigation.
