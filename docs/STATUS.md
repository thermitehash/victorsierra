# Status

| Build | What it is | Saved as |
| --- | --- | --- |
| 1 | The empty kayak: find a missing paddler with one rescue boat, in text | commit [`0e36951`](https://github.com/thermitehash/victorsierra/tree/0e36951c319a9412b736fc69929a0b6b916f59b8) |
| 2 | The radio: voices, static, dead spots, bearings, and paddlers who may be safe ashore | the merge of pull request 2 |
| 3 | A cleaner radio and new voices, the 911 cell call, search planning lessons, the moving map, and chart markers that keep one size | commit [`e5633ee`](https://github.com/thermitehash/victorsierra/tree/e5633eea394cab3c53b5db3b2970760f4a0bddfc) |
| 4 | A chart of the whole width of the lake, waves that zoom with it, a chart that moves to each event, a radio that slides away, and the real Station Ludington | commit [`897f966`](https://github.com/thermitehash/victorsierra/tree/897f966d58751446be13a678d51fbc11e666d345) |
| 5 | Fixes from playing build 4: calls that play by themselves, words that follow the voice, a crash in the plan controls, and a Victor Sierra that starts down the drift | commit [`f400917`](https://github.com/thermitehash/victorsierra/tree/f400917925ede81022c01e7c2c158fc1b2782d80) |
| 6 | Fixes from playing build 5: everyone you ask answers right away, the boat heads out after launch with a countdown over the station, and search plans you can turn, snap and change with the radio away | commit [`114f44f`](https://github.com/thermitehash/victorsierra/tree/114f44f3a5c84aa01433bef74082ca41ba671d65) |
| 7 | Search plans drawn as the real path over the drifting water, a second Victor Sierra pass, a choice of what to search next, fuel by speed with radio reports, and two local boats to ask for help | commit [`97b0793`](https://github.com/thermitehash/victorsierra/tree/97b07932d4ffc4c9ffe85a8a12d2699fc394b14a) |
| 8 | An ambulance to meet the boat and hand the paddler over, radio keys that never change their names, sightings plotted as they are called in, every boat and its track on the chart, times said in pairs, formal calls between agencies, and a chart that is sharp everywhere | never uploaded; it went out as part of build 9 |
| 9 | Tap a boat to see it in the sidebar while the chart follows it, and land vehicles on the chart | commit [`5e15693`](https://github.com/thermitehash/victorsierra/tree/5e15693e68495bd60f2fad28224da5b948dec76f) |
| 10 | Five new kinds of case, tows and tugs to ask for, the ferry Wolverine's daily crossings, and radio knobs that answer a tap | the merge of pull request 14 |
| 11 | Progress kept through updates, other audio, real radio terms, the Jayhawk, visible tows, launch alarms, traffic, real docks, harder scores, and calls that wait their turn | the merge of pull request 15 |
| 11 | Progress kept through updates, music that pauses only for voices, and a reading-only setting | in progress |

Builds 1 and 2 were approved by Heather on December 28, 2026, and so was the work in build 3.

## Not done yet

- Build 10 has 13 new voices, and new ones for Marine Patrol and Harbor One, that Heather hasn't judged yet.
- These builds were checked on a simulator only, not on a real iPhone.
- Builds 1 to 4 were uploaded to TestFlight on December 28, 2026, Michigan time, builds 5 and 6 on the morning of December 29. Build 7 followed the same afternoon, and build 9, which also holds everything from build 8, at 4:08 PM. Build 9 is waiting for Heather's playtest.
- Following a boat costs about 36% to 46% of one processor core on a simulator. The chart's drawing cost fell from about 130% to 40% of one processor core on a simulator. Heat on a real iPhone is not measured.
- Small flaw in build 9: a boat checking a sighting covers part of its question mark.
- The screen test `testPlayTheOpening` failed once on Heather's Mac, because a key was not tappable a second after the radio slid back in. It passed every later run. The cause is not known.
- Small flaw since build 7: with the radio showing, the lowest lane of a large plan can run off the screen until the chart is dragged.
- Several realism numbers are guesses or need a second look at the source. `docs/SOURCES.md` marks each one.
- `docs/DECISIONS.md` lists smaller choices that are easy to change.
