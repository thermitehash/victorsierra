# Assets and licenses

| Asset | Where it came from | License | Commercial use | OK in a public repository |
| --- | --- | --- | --- | --- |
| `chart-*.heic`, `sea.bin`, `soundings.json` and `water-squares.png` in `App/Resources/Art`: depths and soundings | NOAA BlueTopo | US government work. NOAA asks for credit | Yes | Yes |
| Roads in `Roads.swift` | USGS National Transportation Dataset | US government work. USGS asks for credit | Yes | Yes |
| `chart-*.heic` and `hills.heic` in `App/Resources/Art`: shoreline and hills | Terrain Tiles (Mapzen/Tilezen, on AWS Open Data), here mostly USGS 3DEP | Attribution required. See [the project's list](https://github.com/tilezen/joerd/blob/master/docs/attribution.md). **Confirm before the App Store** | Yes, with credit | Yes |
| `marquette-*` in `App/Resources/Art`: Marquette's chart | The same sources as Ludington's chart | As above | Yes | Yes |
| `littlecreek-*` in `App/Resources/Art`: Little Creek's chart | The same sources as Ludington's chart | As above | Yes | Yes |
| Tides and currents in `Tide.swift` | NOAA's Chesapeake Bay Operational Forecast System | US government work | Yes | Yes |
| Water temperatures off Marquette in `Coast.swift` | NOAA daily OISST v2.1 | US government work | Yes | Yes |
| `App/Resources/Art/world.jpg`, the world map | Natural Earth, 1:50m land and lakes, drawn by `tools/world/make_world.py` | Public domain | Yes | Yes |
| `marquette-weeks.json`, recorded wind and visibility | NOAA Integrated Surface Database | US government work | Yes | Yes |
| `sanjuan-*` in `App/Resources/Art`, and San Juan's roads | The same sources as Ludington's chart and roads | As above | Yes | Yes |
| `falmouth-*` in `App/Resources/Art`: Falmouth's chart | Depths: EMODnet Bathymetry, `emodnet__mean`, simplified. Hills: Terrain Tiles, as above. Shores: ESA WorldCover 2021, next row but one | [CC BY 4.0](https://emodnet.ec.europa.eu/en/terms-use-emodnet-online-services-data-and-data-products). Credit: "This data product was created by EMODnet", owned by the EU. Single data owners may have terms of their own: **check the product's page before the App Store** | Yes, with credit | Yes |
| `auckland-*` in `App/Resources/Art`: Auckland's chart | Depths: GEBCO Compilation Group (2024) GEBCO 2024 Grid. Hills: Terrain Tiles, as above. Shores: ESA WorldCover 2021, next row | Public domain. GEBCO must be credited, may not seem to endorse the game, and is not for navigation | Yes, with credit | Yes |
| The shores of `falmouth-*` and `auckland-*` | ESA WorldCover 10 m 2021 v200, simplified to 50 m. © ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), written inside the files themselves | Yes, with credit | Yes |
| `sanjuan-days.json`, `falmouth-days.json`, `auckland-days.json`, recorded wind | ERA5, Copernicus Climate Change Service. Contains modified Copernicus Climate Change Service information, 2004 to 2023 | CC BY 4.0. Neither the European Commission nor ECMWF is responsible for any use | Yes, with credit | Yes |
| Tides in `falmouth-tide.*` and `auckland-tide.*` | NOAA STOFS-2D-Global | US government work | Yes | Yes |
| Water temperatures off San Juan, Falmouth and Auckland | NOAA daily OISST v2.1 | US government work | Yes | Yes |
| The boat, kayak and helicopter on a tapped boat's page, and the radio panel | Modeled for this game in Blender. Scripts in `tools/art` | Ours | Yes | Yes |
| `App/Resources/Art/fleet.json`, the models of every boat, ship, lighthouse and other marker on the chart | Made for this game, in code. `tools/art/fleet.py`, `markers.py` and `towers.py` | Ours | Yes | Yes |
| Buoys in `<coast>-buoys.json` | The Light List, from the Navigation Center | US government work | Yes | Yes |
| `fog-horn-*.m4a`: fog horns | "S32-01 Fog horn in LA Harbor; motor in foreground" by craigsmith, from the USC Cinema sound effects, https://freesound.org/people/craigsmith/sounds/675696/, read January 1, 2027. Cut by `tools/sound/foghorn.py` | Creative Commons 0 | Yes | Yes |
| Waves, wake and floating pieces | Made for this game. `tools/art/sea_frames.py` and `sea_sheets.py` | Ours | Yes | Yes |
| `App/Resources/Art/station-ludington.jpg`, the pierhead light behind the station screen. Cropped | Bobbie Halchishak, US Fish and Wildlife Service, October 27, 2010, [on Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Ludington_Lighthouse_on_Lake_Michigan_(16904510463).jpg) | Public domain, US government work | Yes | Yes |
| `App/Resources/Art/station-littlecreek.jpg`, the Cape Henry lights behind the station screen. Cropped | Petty Officer 2nd Class Nate Littlejohn, November 18, 2016, [on DVIDS](https://www.dvidshub.net/image/3056642) | Public domain, US government work. DVIDS asks that use not imply endorsement | Yes | Yes |
| App icon, in standard, dark and tinted versions | Made for this game, with its own rescue boat model. `tools/icon`, `tools/art` | Ours | Yes | Yes |
| Barlow Semi Condensed | Google Fonts | SIL Open Font License 1.1, copy in `App/Resources/Fonts` | Yes | Yes |
| DINish | `@fontsource-variable/dinish` 6.0.0, two weights cut out and renamed "DINish VS" | SIL Open Font License 1.1, copy in `App/Resources/Fonts` | Yes | Yes |
| IM Fell English, roman, italic and small capitals (chart lettering) | Google Fonts; italic and small capitals from `@fontsource/im-fell-english` and `-sc` 6.0.0 | SIL Open Font License 1.1, copy in `App/Resources/Fonts` | Yes | Yes |
| Voices | Designed for this game with [ElevenLabs](https://elevenlabs.io) on a paid plan, December 28, 2026. No real person was copied | [ElevenLabs terms: clips made on a paid plan keep a commercial license](https://elevenlabs.io/docs/help-center/account/general/what-happens-to-my-content-after-my-subscription-ends) | Yes | Kept in the private repository |
| Static, fading and squelch | Computed as the game runs. `RadioSound.swift` | Ours | Yes | Yes |
| The ship and signal flags of the yearly screen | Modeled and drawn for this game. `tools/flags` | Ours | Yes | Yes |
| National flags at the masthead | `flag-icons` 7.10.0 (npm), bent and shaded by `tools/flags/nations.py` | MIT License, Copyright (c) 2013 Panayiotis Lipiridis | Yes | Yes |
