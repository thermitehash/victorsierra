# Choices made while building

Heather approved builds 1 and 2 on December 28, 2026. These smaller choices were made overnight and are easy to change.

| Choice | Why | Change it in |
| --- | --- | --- |
| The station is called "Station Sable" | It had to be fictional and quick to say on the radio | `Script.swift` |
| Live is real time. Fast is 60×, and a second press gives 240× | A real search takes hours. Any call drops back to live | `GameModel.swift` |
| The first case is always the same and gentle. It suggests Victor Sierra first | It teaches the pattern the game is named for | `Truth.swift`, `Weather.swift` |
| After that, every case gets random weather, season and paddler | Rule 12 | `Weather.swift` |
| Search patterns drift with the water | Crews follow a datum marker buoy, so the pattern moves with the person | `Game.swift` |
| The score is out of 100 and never uses whether the person lived | Rule 14 | `Review.swift` |
| No case is hopeless when the first call comes in | The paddler has at least 30 more minutes, so orders matter | `Truth.swift` |
| Chart lettering is the unconfirmed round 5 style | It was the latest draft | `Plot.swift` |
| Game Center is prepared but not connected | It needs the app record. Seeds replay identically, so a weekly shared case will work | later |

| The first case never uses the paddler's radio or a surprise ending | It stays the same teaching case as build 1 | `Truth.swift` |
| A paddler with a handheld manages four calls | Cold hands, wet radio. It makes you choose what to ask | `Tuning.swift` |
| At most four calls wait to be heard. Pressing FAST cuts the sound | Old calls shouldn't pile up. The log keeps everything | `RadioVoice.swift` |
| The radio plays even with the ring switch off | It's the heart of the game, and VOL turns it down | `RadioVoice.swift` |
| Two radio towers, south and north | One bearing gives a line, two give a place. Both towers are invented | `Script.swift`, `Geo.swift` |

## Planned for later: iPad

Heather, December 28, 2026: "don't build it yet, but plan ipad support as development continues." The app stays iPhone only for now. New work should make iPad easy to add:

- Lay out new screens from the space they are given, never from a fixed iPhone size.
- Keep the chart and the radio panel as separate views, so an iPad can give the chart more room. The panel is drawn at one size and scaled to the screen's height, which will need a limit on iPad.
- Keep touch targets, text and art sharp when scaled up. Save larger versions of new art.
- Don't rely on anything only iPhones have, such as vibration.

## Left out on purpose

- Losing a crew member, the inquiry, named crew and fatigue. They belong to phase 3.
- Helicopters, other boats, and more kinds of calls. Also phase 3.
