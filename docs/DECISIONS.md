# Choices made while building

Heather approved builds 1 and 2 on December 28, 2026. These smaller choices were made overnight and are easy to change.

| Choice | Why | Change it in |
| --- | --- | --- |
| The station is the real Station Ludington, played as if it had a crew. The real one has had none since 2022, and the About page says so | Heather, December 29, 2026: "Use real coast guard station, locations, names, radio call signs, capabilities as possible" | `Script.swift`, `Pages.swift` |
| The boat is 29500, "two nine" for short | Boats go by their number. No published number for Ludington's boat was found, so this one is invented | `Script.swift` |
| People, vessels and cases are always fictional | Heather, December 29, 2026: "People should always be fictional" | |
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
| Static comes from working out an FM receiver, not from laying hiss over the voice | Heather found build 2's static too much and fake. A good signal is now nearly quiet, and only a weak one crackles | `RadioSound.swift` |
| Voices come from ElevenLabs. Heather picked the captain, the boat crew member and the kayaker by ear | The first voices sounded too artificial. The rest of the cast was chosen to match | private repository |
| The radio plays even with the ring switch off | It's the heart of the game, and VOL turns it down | `RadioVoice.swift` |
| Two radio towers, south and north | One bearing gives a line, two give a place. Both towers are invented | `Script.swift`, `Geo.swift` |

## The 911 call, the lessons and the moving map

Heather asked for and approved these on December 28, 2026.

| Choice | Why | Change it in |
| --- | --- | --- |
| Most paddlers in new cases call 911 on a cell phone. A few carry a radio | Heather: a kayaker "is more likely to have cell phone then marine radio" | `Truth.swift`, `Tuning.swift` |
| The county answers 911, then relays what it hears or transfers the caller | Heather: "this game is based on coast guard so county psap can transfer caller. Or relay information" | `Phone.swift` |
| A phone gives a circle or one side of a tower, never a point. A good one is about 50 yards | Heather, from real calls: "General area at best", and "like half a city block?" | `Phone.swift`, `Plot.swift` |
| The dispatcher gives facts only, never advice about trusting them | Heather: "Don't need don't lean on it language" | `Script.swift` |
| Callers describe what they could really see from the water, and can be wrong | Heather: "Caller might describe what landmarks they can see" | `Landmarks.swift` |
| The caller weakens as time passes, and never says goodbye | Heather wants emotion, and called a goodbye "borderline" | `Script.swift` |
| Standing rule for every station: teach how searches are planned. Short, optional and inside real cases | Heather: "Make sure to teach player about techniques used for searching" | `Lesson.swift` |
| No practice mode | Heather's words | |
| One lesson system. A new lesson is words, a source and a rule for when it helps | It has to grow with each station | `Lesson.swift` |
| The instructor is a fictional member of the station. The voice is original and copies no real person. It says exactly what is on screen | Rules 19 and 20. Heather picked take B3 | `Lesson.swift`, private repository |
| Close in, the boat and kayak float in moving water. Farther out they become chart plotter symbols | Heather: "Add this to game", with a smaller wake and less rocking | `Sea.swift` |
| Waves move in real seconds, also in fast time, and stop on pause, with Reduce Motion or in Low Power Mode | Sped-up waves flicker | `Sea.swift` |
| The kayak symbol marks where it was reported, not where it is now | Rule 3 | `Plot.swift` |
| Depths, names, lights, the compass rose and the boats keep one size at every zoom. More depths appear as you zoom in | Heather: "Depth map markers should stay same font size on zoom. Same with other markers." | `Print.swift`, `tools/chart/make_chart.py` |
| Waves are locked to the chart and zoom with it. Close in, a finer set of waves takes over | Heather: "Zooming in and out looks really weird when the wave layer doesn't change size" | `Sea.swift`, `Sea.metal` |
| The chart covers the whole width of Lake Michigan, from Manitowoc to Ludington and from Sheboygan to Arcadia. Cases still begin near Ludington | Heather: "Map should be more expansive in all directions" | `tools/chart/make_grid.py`, `ChartSheet.swift` |
| An event with a place moves the chart to it. The target key returns to the last event, and a second press shows the whole search. While you plan, the chart holds still and the key glows | Heather: "Auto zoom should zoom to event or return to last event" | `GameModel.swift`, `ChartView.swift` |
| An event shows only what the station was told, such as the whole phone circle | Rule 3 | `GameModel.swift` |
| No title on the chart. The compass shows only while planning a search or while a bearing is news | Heather: "Map doesn't need title or permanent compass" | `Print.swift`, `GameModel.swift` |
| The radio slides away and back. A small CALL sign shows on the chart if someone calls while it is away | Heather: "Make right bar toggle on and off. Slide in and out." The sign is our addition | `ChartKeys.swift` |
| ORDERS stays open when someone makes a report, and closes only for a new question | Claude, January 1, 2027, for new testers: the page closed by itself about a second after a plan was sent. Easy to change back | `callArrived` in `GameModel.swift` |
| The words "Coast Guard" appear nowhere in the game | Heather, December 29, 2026 | |
| A case saved in an older build keeps its old rules | Nothing changes halfway through a case | `Truth.swift` |
| Its log takes today's names, so one case never mixes two stations | Heather, December 29, 2026: "Mix of station sable and ludington in first mission" | `Script.swift` |
| Every call plays by itself, in and out, one after another. Fast time no longer cuts off a call | Heather: "Messages should auto play audio as they come in or go out" | `RadioVoice.swift` |
| Words appear as they are said, and the page follows them. On a repeat the words ahead are faint | Heather: "Should scroll text with live audio" | `Display.swift` |
| An order or a reply starts a paused clock | Otherwise nobody can answer | `GameModel.swift` |
| The case stops by itself only for the home menu, another app, the instructor and the end. CONTINUE and coming back make it live, unless the player had paused it before leaving | Heather, December 29: "Auto pauses too often. Should go live when you tap a continue." | `GameModel.swift` |
| Nobody says what the crew is wearing | Heather: "Uniforms don't need to be said as being worn" | `Script.swift` |
| Everyone who is asked for something answers within 20 seconds, even if the result takes longer | Heather: "When I ask second wind to look the kayak over why don't they respond!" | `Game.swift`, `Script.swift` |
| The urgent broadcast says "pan-pan" three times, then who is called and who is calling once each, in a steady voice with a clear gap after each "pan-pan". The handbook says each three times | Heather: "Only needs calling and receiving stations once" and "Pan pan b" | `Script.swift`, recordings |
| With no plan yet, the boat heads for the kayak's reported position. An orange box over the station counts down to launch | Heather: "Why do I not see the boat start heading towards the site after I launch it?" and "Put countdown over its launch location in Orange box?" | `Game.swift`, `Plot.swift` |
| Hearing an old call again, a lesson or leaving the app no longer drops the calls still waiting | Heather did not hear 29500 answer the launch | `GameModel.swift`, `RadioVoice.swift` |
| No chance of success on screen during a case. The game still works it out, and the review shows it | Heather: "Shouldn't have a live probability of finding percentage" and "Can know in background" | `Display.swift`, `Review.swift` |
| A plan turns by any corner, with the angle by the finger, and catches on the kayak or the datum. With the radio away, its controls sit along the bottom of the chart | Heather, after build 5 | `ChartView.swift`, `Display.swift` |
| The instructor explains the chart markings and each pattern the first time they appear, with a skip | Heather: "Instructor should explain each on first load" | `Lesson.swift`, `GameModel.swift` |
| A finished case keeps its result and review, not its radio log. An open case still saves its log, so it can be put down and taken up again. Logs saved by builds 11 to 18 are no longer shown, and their files are left alone until CLEAR ALL | Heather, December 31: "Don't save case radio log." | `CaseReport` in `Store.swift`, `PastView` in `Pages.swift` |
| The radio log follows new calls only while the player is at its end. After scrolling up it stays put, and a small key says how many calls are new | Heather, playing build 12: "Need to be able to scroll text event when live text is coming in. It keeps knocking me back down." | `Display.swift` |
| The instructor has their own key beside ORDERS, which turns into REPLY while someone waits, and a key on the chart | Heather: "Asking instructor shouldn't be under orders but it's own top menu" | `RadioPanel.swift`, `ChartKeys.swift` |
| County says when it will call back | Heather: "County doesn't reply when asked to search beaches" | `Script.swift` |
| Victor Sierra's first leg points down the expected drift, or north if there is almost none | The search guide in `SOURCES.md` | `Game.swift` |
| Every plan is drawn as its real path over the ground, stretched by the drift the station expects and never the true drift. The shallow-water check follows that path, and the thin hatching over searched water drifts too | Heather: "moves with the current. So it doesn't look like the path you're drawing on the chart. This is a serious flaw." | `Game.swift`, `Plot.swift` |
| All three patterns move with the water. For parallel tracks this is a guess | Most water searches follow a moving datum. No source found for parallel tracks alone | `Game.swift` |
| A Victor Sierra is run twice, the second pass turned 30° right around the same marker. If the second pass would reach shallow water or run out of fuel, it is run once | Heather: "Victor Sierra is a repeating pattern not just a one and done" | `SearchPlan.swift`, `Game.swift` |
| Near the end, the crew asks which search is next: expanding square or parallel tracks. With no answer they start the square. They keep going until there is a new plan, the search is finished or they reach their limits | Heather: "Should be choice of expanding square or parallel track" | `Game.swift`, `Script.swift` |

## Planned for later: iPad

Heather, December 28, 2026: "don't build it yet, but plan ipad support as development continues" and "make decisions now that make that easier later." The app stays iPhone only until Heather says otherwise. These choices apply to all new work from here on.

| Choice | Why |
| --- | --- |
| One app for iPhone and iPad, not two | One App Store page, one set of saves and one Game Center |
| The rules never know the screen size | `StationCore` has no screens already. Keep it that way, so a case plays the same on both |
| The chart gets the extra room, and the radio stays a radio | The panel keeps its shape and stops growing at a comfortable size. Today it always fills the height, so it needs that limit before iPad |
| Screens lay themselves out from the window they are given | iPad windows can be resized. In a tall window the radio will sit below the chart |
| New art is made at least 2,048 pixels tall for a full-height piece | That fills the largest iPad sharply. The radio panel is 1,179 today and must be rendered again. The scripts in `tools/art` can do it |
| A bigger screen shows more chart, never more information | Game Center compares players on the same case, so neither device may have an edge |
| Every action has a button | Dragging and pinching stay shortcuts, so a keyboard, trackpad or Pencil works too |
| Saved cases carry a version number | A case can then move between devices, or survive an update, without breaking |

## Build 7: fuel, and other people's boats

Heather, December 29, 2026: "Track fuel for all rescue assets and have them report via radio status when appropriate. Add ludington harbor patrol as a non controlled asset to interact with." Heather then picked both real boats, the sheriff's Marine Patrol and the city's Harbor One.

Later that day: "Marine patrol doesn't need to report fuel when leaving harbor. Just have them tell when they have limited time left to search." So neither local boat gives its fuel. Each says once that it has about thirty minutes left. 29500 still reports its own.

- Faster running burns more. A crew goes home for fuel or for its hours, whichever comes first.
- 29500 gives its endurance when a search starts, its fuel when that drops a quarter, and a warning before it leaves.
- The station asks the other two boats and never orders them. They can say no, and they choose their own track and when to stop.
- They can make the rescue. Their searching counts in the likely area like any other.
- They aren't graded, because whether they come is luck.
- Asking never changes anything else in the case, so two players on the same case still meet the same one.
- In the first case the Marine Patrol always has a crew, so a new player meets them.

## Build 8: how times are said

Heather, December 29, 2026: "Military times are rarely read as single digits but pairs. Ex 1111 is not 1-1-1-1 but 11-11. Only spell out one digit at a time when difficult to hear."

- 1111 is "eleven eleven", 0905 is "oh-nine oh-five", 1300 is "thirteen hundred", 0900 is "oh-nine hundred".
- One digit at a time, with "zero" for 0, on a poor signal or when a call is repeated.
- The hour after midnight is also said one digit at a time. That is a guess.
- The Boat Crew Seamanship Manual only says a time is written as four digits, and that numbers in general are said digit by digit. Heather's way wins for times.
- Positions, bearings and headings are still said digit by digit, as the manual says.

## Build 8: sightings, the ambulance and the radio keys

- A crew's sighting goes on the chart with the call, at the bearing and the yards they give, which can be a quarter out. It shows a question mark and never hints at what it is until they have looked. The boat goes over to look, then back to where it left the pattern. Marine Patrol and Harbor One only call when they have the paddler.
- With someone aboard, the player calls County and picks where the boat meets an ambulance: Station Ludington, or the nearer of Pentwater and Manistee. The local boats always come to Station Ludington. If nobody calls, the crew calls from the dock and the review says so. The time taken and the harbor picked are graded. How the person is never is.
- Radio lines say "ambulance", never the name of the real service or hospital, because those are trademarks.
- The two big keys always say REPLY and ORDERS. Everything else is a button on the radio's screen, with back on the left and the way forward on the right.
- The finest chart pictures cover the whole chart, 20 MB as WebP. The 50 meter shoreline data still sets the closest zoom.

## Build 10: five new cases, the knobs and the Wolverine

Heather, December 29, 2026: "All five suit ludington. Build all and sort by difficulty."

- Order, easiest first: the kayak, engine dead with a storm coming, swept off the breakwater, boat taking on water, overdue sailboat, people adrift on ice. The first watch is always the kayak. After that NEW CASE opens a list with the easiest unplayed kind marked NEXT, and "Surprise me" at the end.
- Every line has a voice since December 29, when Heather upgraded the voice plan. Lines still to be recorded go in `Script.unrecorded`: such a call shows its words at the pace of speech, in silence, and the next call waits for it.
- Heather: "Remember to sprite it up to save room and usage." An opening such as "Station Ludington, County" is recorded once and shared by every new call that starts with it (`Script.openers`). Calls full of feeling, such as a mayday or a report of someone not breathing, are recorded whole. The app holds one packed sheet per speaker instead of a file per clip, with a list of where each clip starts.
- Marine Patrol and Harbor One have new voices. The first two were left over from other parts. The voices Heather picked are unchanged.
- Heather: "Need rescue tugs you can ask for depending on station." At Ludington you can ask every vessel nearby, where a visiting tug may answer, the sheriff's boat close to shore, or the tow boat from Muskegon, which takes about two hours. Any of them may say no. Their names are invented.
- An order never shows in a case it has no use in.
- The overdue boat may be safe in another harbor. Calls alone can settle it.
- In the boat that sinks, the raft and one person drift apart, so there are two searches. An order changes which one the plans are for.
- A case nobody works goes to another station after 11 to 30 hours, and is graded that way.
- Heather: "Clicking the volume and squelch knobs on radio should do something." A tap shows the setting with a minus and a plus for four seconds. Turning still works. Squelch at 0 or 1 of 10 is open and hisses between calls. Set high, it cuts off weak calls, but their words stay in the log.
- Heather: "For ludington badger coming in and out should be a special twice daily event. Could cause marine traffic conflict." The game's ferry is the Wolverine, a stand-in name Heather agreed to on December 29. It keeps the real ferry's published timetable and route.
- The Wolverine calls before it moves. If your boat or a person in the water is near the entrance, you can ask it to wait, tell 29500 to keep clear, or ask its lookouts to watch. It says no when it is too late or too windy. The review mentions it and never changes points for it.

## Build 11: progress is kept, and other apps' audio

- Heather: "Make updates not clear progress." From now on every build must open what every earlier build saved. `SavesTests` opens and plays on cases written by each build's own code. Add new files from every build that is uploaded, and never change an old one.
- 580 cases written by builds 1 to 10 all opened in build 10, so the format did not cause a loss that we can repeat.
- A file that can't be read is never written over. A copy named "unread" stays in the app's folder, and each start tries it again. The record of finished cases is read item by item, so one bad item costs only itself.
- New saved parts must be optional or read with `part`, and must keep a usual value when they are missing.
- Deleting the app from the phone still deletes the progress with it. Apple's system does that, not the game.
- Heather: "Support background audio. Pause it for voices and then auto resume it. Have a way to play reading only." Music or a podcast plays on during the game. It pauses when a voice starts and goes on about a second and a half after the last call, so that calls close together don't switch it on and off. The static between calls never pauses it. Whether the other app really goes on is up to that app.
- SETTINGS has Voices. Off means no radio sound at all, and other audio is never touched.

## Build 11: the rest

- **Radio wording.** Every call was checked against published manuals. 29500 is "five zero zero" once in contact, the aircraft is "Rescue six zero three three", an expanding square is "Sierra Sierra", "stand by" became "wait, out" (Sector says "stand by" again since build 20, see below), and calls end without chat. On the telephone nobody says "over". Life jackets are recommended in the words of the Search and Rescue Mission Coordination manual.
- **Not confirmed in any manual, kept for now:** "unable", "broken and weak", the spoken name for a parallel track, whether a crew's bearing is true or relative, and the words of the station's loudspeaker.
- **Docks.** Boats start and end at their own docks, at 7 knots going in. 12 knots going out on a case is a guess.
- **The ferry** is on the chart all year, at its Ludington dock or in Manitowoc, and drops its starboard anchor to turn before it backs in.
- **Tow.** The towed boat is drawn on its line behind the tower at every zoom. The line is longer than life so the two don't overlap. Its real length of 60 meters and the towing speeds are guesses.
- **Alarms.** The station's alarm sounds before the order to launch, and the air station's as Sector says the aircraft is launching. Hearing the second one is for the game. Both sounds are made from scratch by `tools/sound/alarms.py`. See the notes there for which is measured.
- **Speed.** Calls play in real time, then the player's own speed comes back. It stays at real time while a question that matters is open, unless the player presses FAST again.
- **Scores.** Points follow how soon and how well each decision was made. Parts of a case that never came up don't count, and what is left scales to 100. Sending the suggested plan unchanged earns 85% of that item. The cut-offs are guesses, set by measuring five levels of play with `simcase spread`.
- **A call never ends another call.** It waits its turn and is named under WAITING.
- **Moved to build 12:** tapping a radio term to learn it, and Ludington's second boat.

## Planned: tap a chart symbol

Heather, December 28, 2026, after asking what the red shape at the harbor was: tapping chart symbols to see what they mean "could be useful."

- A tap opens a short note beside the symbol: its name, then one plain sentence. Tapping elsewhere closes it.
- On the plan page a tap already moves the search, so there it takes a touch and hold. Touch and hold works on every other page too.
- Printed symbols to cover: the lights, the depth numbers (6 with a small 5 is 6 fathoms 5 feet, or 41 feet), the dotted depth lines, the fine lines along the shore (decoration), the breakwaters, the compass rose and the latitude and longitude lines.
- A note says only what is printed on the chart. It gives no hint about the case.

## Left out on purpose

- Losing a crew member, the inquiry, named crew and fatigue. They belong to phase 3.
- Helicopters and more kinds of calls. Also phase 3.

## Ranks, the world map and weekly events

Heather approved building these on December 29, 2026, apart from build 10.

| Choice | Why | Change it in |
| --- | --- | --- |
| A service year is six passed cases, which is 65 or more. The first board meets after eight (see Little Creek below). Until build 15 it met after six. Each kind is played once, or until it is passed | Heather: "Should only play once. But have to replay if you fail until you pass sorted by difficulty." | `Rank.swift` |
| The board weighs failed tries. The first failed try of a kind is free, each later one of that kind counts one, and going wrong in the same part as in an earlier failed try counts one more. Four or more since the last board is a no. The letter then sends back the one or two kinds that cost the most, and the board meets again when they are passed. Tries saved before build 13 have no kind and are not held against anyone. GUESS for the numbers | Heather: "Board should take into account failed cases." Without the cases sent back, a no would leave nothing to improve on. It reads decisions only, never how a case ended | `Rank.swift` |
| A board meets for every rank up to captain: after 8 passed cases, then 12, 18, 24 and 24 more. The postings those ranks open stay closed until they are built, and the letter says so | Heather, January 1, 2027: "No reason not to build all boards even if levels not unlocked. Just can't access anything." The years are the law's, at six cases a year | `Rank.swift` |
| With Ludington's 12 cases and Little Creek's 10, lieutenant can be reached and the later ranks can't yet. The service record then says how many cases are left and that more come with new stations | Each kind counts once at each station | `ServiceRecord.casesLeft` |
| Anyone who had already passed enough gets the letter when the update opens. The board meets as of the case that was enough, so the ones passed since count toward the next | Heather: "Make updates not clear progress." | `ServiceRecord.meet` |
| A board sends back only cases of the station served at. If all the trouble was at an earlier station, the weakest case passed at this one goes back. Nobody can move while cases are sent back | Another station's calls can't come in here | `Rank.swift` |
| The same number of failed tries is allowed at every board, so the later ones are stricter: they read more cases | A guess. Real boards pick a smaller share at each rank | `Rank.swift` |
| Letters, reviews and the service record say how each part went in words: excellent, good, fair, needs work or missed, with a bar. Only the score of a whole case is a number. Letters from older versions are reworded when they are read | Heather: "Use the word points less if at all." The words are ours, and "fair" starts where the board's limit for search planning is | `Rank.swift`, `Pages.swift` |
| Cases from before ranks existed count, by their score | Nobody loses what they have played | `CareerModel.swift` |
| Outside a case there is no radio. The menu is a short list over a picture of the sea, and each thing has one home: the case, the event, the world map, the service record and the settings. Every BACK leads to the menu | Heather, playing build 12: "Main screen with world map shouldn't use radio. Make it more menu-y. Too repetitive. Navigation is a bit confusing." They picked "At sea" from three drafts | `MainMenu.swift`, `tools/menu` |
| The world map fills the screen. A place opens on a page over its right side, and the map moves so the place stays in sight. Markers stand where the places are, except three that would cover a neighbor | The same note, and the event markers of build 12 stood too far off | `WorldMap.swift` |
| The promotion board's answer comes as a sealed letter over the whole screen. Opening it shows the decision, then the reasons. A promotion has the insignia, the dressed ship and "Attention to orders". A no is on plain paper with the reason first | Heather, playing build 12: "Rank up should be a little more pompous with a pop up. Maybe always a pop up and then click to reveal board decisions with rationale." On the draft: "Use the word points less if at all. Don't let text overlap envelop lines." "Attention to orders" is said before orders are read at military ceremonies, and "special trust and confidence" stands in real certificates of appointment | `BoardStage.swift` |
| All the way out, the world map shows only colored symbols. Closer in, each has its name and nothing more. A posting above the player's rank is pale with a lock. Its work and the rank it needs are on the page a tap opens | Heather, December 29, 2026: "World map should be colored symbols only zoomed out", and playing build 12: "Don't show station synopsis or rank on map just name. Just show as locked if they cant access more info on click." The colors and shapes are Claude's | `WorldMap.swift` |
| The key to the symbols shows at every zoom | Heather, playing build 12: "Also should always show key" | `WorldMap.swift` |
| The map zooms in until a phone shows about 300 km, one station and its coast. The coast is then drawn from outlines on another thread, so it stays sharp and a pinch doesn't wait for it | Heather, playing build 12: "World map stutters on zoom" and "World map should be able to zoom furrher". The limit is Claude's: closer in, the outlines' own corners would show | `WorldCoast.swift`, `tools/world/make_coast.py` |
| Pinching is the only way to zoom the world map, and it zooms where the fingers are. There are no plus and minus keys. VoiceOver has its own zoom action, and every marker reads its full details at any zoom | Heather, December 30, 2026: "Don't need plus minus buttons on map with pinch to zoom." | `WorldMap.swift` |
| The instructor's key is on the world map too. There the talks are about promotion, insignia, postings and the event. They are read until they are recorded | Heather, December 30, 2026: "Should still have teacher button." The topics are ours | `Lesson.swift` |
| Each rank's metal insignia appears once it is earned: beside the rank, in the promotion letter and in the service record. Insignia not yet earned are pictured in one place only: beside the rank a posting needs | Heather, December 30, 2026: "Ranks should show insignia as earned.", and playing build 12: "Required rank should show symbol to left." | `CareerPages.swift` |
| The insignia are the plain bars, oak leaves and eagle, drawn from scratch after the pictures in the published uniform regulations (redrawn when Heather found the first leaves and eagle "Not realistic enough"). Shoulder boards are left out because they carry the service's shield | The rule against the emblem. 18 U.S.C. 701 also covers insignia of a design an agency prescribes, so ask a lawyer or the service before a store release | `tools/art/insignia.py` |
| Postings that are not built say "Coming later" | The map never promises something you can't play | `Posting.swift` |
| Weekly events move to places that are not postings, starting with Marquette on Lake Superior. The map marks the event at Marquette, and the week's case brings Marquette's own chart, names, harbors, roads and dispatch center. Only the empty kayak case is played there. The Wolverine and Harbor One are Ludington's, so they are absent | Heather, December 29, 2026: "Weekly events should typically not be at bases you can play." Marquette is Claude's pick: a real station, colder water and no real tide | `WeeklyEvent.swift`, `tools/chart/place_grid.py` |
| Rank, postings, letters and event scores are read part by part, and saved files from this version are frozen in the tests, so a later version that can't open them fails its tests | Heather: "Make updates not clear progress." | `Rank.swift`, `CareerTests.swift` |
| The rescue boat at Marquette is still 29500, a 29-foot boat | Reuses the crew's recordings. News reports show a 45-foot boat at the real station, so this is a simplification that could change | `Script.swift` |
| Marquette's radio lines are Ludington's with the names and the things in sight swapped. All 115 new clips are recorded, with the same speakers | One script to keep | `CoastWords.swift` |
| Everything the rules know about a place is in one `Coast`. The open case sets which coast is in play. Ludington's numbers are unchanged, so saved cases there still match | A second chart needs its own harbor, lights, launch sites, water and wind | `Coast.swift` |
| No helicopter can be asked for at Marquette yet, and no other ships pass there | Traverse City covers Lake Superior too, but its longer flight and the airport it would use are not worked out. Build 11's wide chart, close harbor chart, docks and breakwaters are drawn for Ludington only | `Game.onlyLudington` |
| Every part of a review belongs to one of the four skills a board reads, found by its title. Answering calls promptly and keeping the aircraft informed count as getting help moving | Reports saved by build 11 have no skill in them, so this reads them too | `Skill.measured` |
| The board still asks for an average of 65 after build 11's harder scoring | In test games careful play averages about 85 and hesitant play about 55, so the line still separates them | `Rank.swift` |
| If a career file can't be read, the copy that got further wins: the higher rank, then the most cases. Event scores are never replaced | Heather: "Make updates not clear progress." | `Store.swift` |
| Marquette plays only the empty kayak case | The other kinds of case are written for Ludington's towboats, ferry and neighbors | `WeeklyEvent.swift` |
| Each case uses a real day of wind and visibility recorded at the event's own harbor between May and October, from 52 recorded weeks. No day comes back for seven years | Heather: "Could use past ship traffic with past real weather for shared events" | `tools/events/make_events.py` |
| Past ship traffic is not in yet | The chart has no other ships to show it with | |
| One case a week, one play, one weekly leaderboard. Leaving resumes it. Once the week closes, last week's case can be replayed unscored | Heather, December 30, 2026: "All event leaderboards should be weekly for weekly events. One play." This replaces a case and a board for every day. The replay is from December 29 | `WeeklyEvent.swift`, `GameCenter.swift` |
| The week changes on Monday at 08:00 UTC, so 3 or 4 AM in Michigan | One moment for every player, as the leaderboard needs | `WeeklyEvent.swift` |
| Clearing all progress keeps this week's play used. Deleting the app does not | There is no server | `GameModel.swift` |
| The sign-in page for Game Center appears only when you ask for the scores | Full play without it | `GameCenter.swift` |
| Four boards for the whole game: Career standing (rank, then the best passing score of each kind of case added up), Best year (the best six of those in a row), Event season (a year's weekly scores added up, one board for each year, made each December) and Made It Count | Heather: "Make other game wide leaderboards such as max score. Ranks. Etc." and "No weeks in a row but need a 4th option". A max score board would be all ties at 100. These compare careers, not one same case, so rule 18 is wider now | `Standings.swift`, `GameCenter.swift` |
| Made It Count takes 2 points off a case for each boat, aircraft or team sent, then adds up the best six in a row. Only cases played from build 13 on count | Heather: "Highest score with least assets?" The name is Heather's pick. Two points is Claude's: a test shows that leaving out needed help always costs more in the review. Marine Patrol in the kayak case costs 2 and earns nothing back | `Standings.swift` |
| A Game Center activity opens this week's event page, and never starts the case by itself | Heather: "Make weekly events links that user can click on to go directly there." The case is the week's one play, so the player starts it. iOS 26 or later | `GameCenter.swift` |
| Friends can be challenged on the week's case. The challenge is tied to the weekly board and not repeatable | Apple gives everyone one try then, and a score already sent that week counts. The button shows only once Game Center offers the challenge | `GameCenter.swift` |
| A change to how cases are made changes the weekly cases, so scores from two versions of the app would not compare | Start a new leaderboard in the version that does it. Build 10's new kinds of case are not used in events: they are written for Ludington | `WeeklyEvent.swift` |
| Special events and their dates are one list in `EventCalendar.swift`. The App Store version always keeps the dates. Test copies ignore them unless `locksTestCopies` is true. An event whose case isn't built shows only in test copies | Heather, December 30, 2026: "For testing all special events should be playable all the time but with a different marker on world map. Should have easy to configure prebuilt date locks prior to launch." The purple pennant is Claude's | `EventCalendar.swift` |
| The weekly event takes turns between four kinds of case at Marquette: the kayak, a boat taking on water, a dead engine with a front coming, and someone swept off the breakwater. Each plays on a real day that suits it, and seven years pass before a day comes back | Heather: "Why is the fishing vessel also second wind in weekly event? Awefully repetitive." and "Yes, new cases and new people" | `WeeklyEvent.swift`, `tools/events/make_days.py` |
| Marquette has a 45-foot boat with its own published limits, speed and tank. The aircraft flies there from Traverse City in about an hour and lands at Sawyer. The fire department's jet ski goes by day and near shore. No towing company was found there | Heather: "Marquet rescue boat same numbers as Ludington?" Sources are beside the numbers | `Tuning.swift`, `CoastWords.swift`, `Lift.swift` |
| Test copies can play this week's case any number of times. It has no score, leaderboard or flag, and waits while the one real play is open | The same message. There is one saved event at a time | `CareerModel.swift` |
| Every weekly case finished hoists one more signal flag on the player's own ship. 40 flags dress it, so 12 weeks can be missed. The score and how the case ended never matter | Heather: "Need screen to show and incentivize yearly weekly participation." Rule 14. The flags are A to Z, 1 to 0, the substitutes and the answering pennant, in that order so they are easy to learn. The Navy's own order for dressing ship mixes them and uses flags the public never sees | `EventYear.swift`, `tools/flags` |
| The ship is a large white cutter with no name, number, emblem or stripe | Heather: "Make it more realistic and as a large coast guard ship", then "Much better!" Rule 20 | `tools/flags/make_year.py` |
| The yearly ship shows only the flags earned, in the order they were earned, starting at the bow | Heather, playing build 12: "Don't show greyed out flags. Only show flags if earned in order earned." | `YearView.swift` |
| The masthead flies the flag of the region set on the phone. The stern keeps the US ensign. Only member states of the United Nations are included, without Afghanistan, whose flag is disputed. For every other region the masthead stays empty | Heather: "Consider changing country flag based on player localization." and "No flag at top if not part of un". A dressed ship honors another nation this way | `YearView.swift`, `tools/flags/nations.py` |
| The shared picture holds the ship, flags, weeks in a row and rank, with its insignia to the left (Heather: "Show rank insignia next to rank name, left"). It has no score and no case. The game's link is one setting, `AppInfo.gameLink`, left out until there is an App Store page | Heather: "Easy share picture via text or socials with game link and progress info." Rules 14 and 20 | `SharePicture.swift` |
| The App Store name is "Victor Sierra: Adrift". The shared picture and its message use it. The icon and the first page keep "Victor Sierra" | Heather, December 30, 2026: "Victor Sierra: Adrift is App Store name" | `AppInfo.storeName` |
| The app icon is the rescue boat drawing the Victor Sierra pattern with its white wake on dark water | Heather, December 30, 2026, picked "Drawn by the wake" from the drafts | `tools/icon` |

## After the build 12 playtest: the chart, the tow and the weather page

| Choice | Why | Where |
|---|---|---|
| Ludington's printed chart runs from Holland to Traverse City and shows both shores of the lake. The rules still use the smaller depth grid, which is unchanged, so saved cases match | Heather: "Map looks broken here". The print stopped at 43° 27' N, and boats come from beyond it | `tools/chart/extend_grid.py`, `ChartSheet.swift` |
| Lakes that the survey covers only in part, such as Muskegon Lake, are drawn as inland lakes. Deep inland the sharpest chart squares are left out and the next softer ones are used | A survey's straight edge looked like a cut. Nobody looks closely at farmland, and it saves space | `tools/chart/sheet.py`, `Tile.isThere` |
| A boat that comes to tow is on the chart from the moment it says yes, at its own dock, with its course in black. On the way out the line ends where the station last heard the drifting boat was | Heather: "Tow boat not on map". Its position comes from AIS. Rule 3: the line must not give away where they really are | `Game.courseAhead` |
| Tapping a countdown moves the chart to that boat | The tow boat starts 40 miles away | `ChartView.swift` |
| A towed boat is pulled along by its line, so it cuts inside the turn. The boat towing turns a little at a time | Heather: "Should curve to follow course." The Boat Crew Seamanship Manual warns against sharp turns in a tow. The width of the turn is a guess | `Towline`, `Router.rounded` |
| The wind, waves and water strip is a button that opens the weather in every kind of case and in the weekly event | Heather: "Should be a button to show current weather and forecast on any mission without calling sector." | `WeatherPage.swift` |
| The forecast is the latest one issued before now, worded like the National Weather Service's. It is a few knots and degrees off, more for later periods, and never changes the case. How far off is a guess | Rule 4 | `Forecast.swift` |
| In the engine case the forecast says that storms are likely, without a time. The radar on the chart shows where they are, and working out when is up to the player | Otherwise the button would spoil the decision | `Forecast.swift` |
| Forecast days of the week are those of 2026, and the ice case still names the nearshore zone | A case has no year, and nearshore forecasts may stop for the winter | `Forecast.swift` |
| Each kind of station case is played until it is passed, easiest first, and never comes back after that | Heather: "Should only play once. But have to replay if you fail until you pass sorted by difficulty" | `NextCase.swift` |
| Passing is a score of 65, "mostly sound decisions". The review says whether it was passed and what to work on. A kind that comes in again has another place, time and weather | Claude's choices. The line judges decisions, never the outcome (rule 14) | `Review.verdict` |
| Cases passed in earlier builds stay passed. When all six are, the menu offers the past cases until new ones are added | Heather: "Make updates not clear progress." | `GameModel.stationIsDone` |
| A promotion board that says no picks what comes in next: the kinds it names, before anything else | Heather: "Board should take into account failed cases." | `NextCase.swift` |
| The order of decisions is a part of the grade, "First things first". Only orders that matter are judged, only between two things that were both done, and 20 seconds apart counts as together | Heather: "Order of decisions should also play into score." The orders come from the published check sheets | `Sequence.swift` |
| "Nobody left waiting" replaces "Keeping the search moving" and is in every kind of case. It counts the time the boat stands by, the aircraft waits to be released, or a call waits for an order. The first two minutes are free, and refueling, pausing and the first launch never count | Heather: "Time left idle should count against player score." The first launch has its own part, so nothing is charged twice | `Waiting.swift` |
| The aircraft asks to be released and stays until the station does it. Only fuel sends it home, and it says so first. When a case closes, the station releases it with its last calls | Heather: "Should be cleared by station." That the station passes on Sector's release is a simplification | `Waiting.swift` |
| Answers come a breath after the station's own call. The harbor check takes 8 to 13 minutes, the phone company 5 to 10 and the harbor office about a minute. The screen lists who will call back and about when | Heather: "Overdue sailboat has a few delayed responses." The times are guesses | `StoryPlay.swift`, `Conversation.swift` |
| Positions are said with "degrees" and "minutes", and longitude has no zero in front | The standard for 911 centers, see SOURCES | `Script.figures` |
| The tow request opens "All stations, Station Ludington, on channel one six" | Heather's words | `StoryScript.swift` |
| With a dead engine, a pan-pan can be sent once the station has been told of danger: the anchor let go, it is rough, or the storm is less than an hour off. A tug that didn't answer before may come | A tow for people who are safe is not an urgency. How likely the tug is, is a guess | `StoryPlay.isUrgentNow` |
| After an interruption the radio asks for the speaker again every two seconds, keeps a call it could not play, and tries again to hand the speaker back to music | Heather: "sounds pauses but not always resumes". The phone does not always say that an interruption is over | `RadioVoice.swift` |

## Six more Ludington cases

| Choice | Why | Where |
|---|---|---|
| They come after the first six, easiest first: tug, pier, raft, fire, mayday, overboard. A kind that a promotion board names still comes before them | Heather: "Go ahead and build the Ludington cases in another thread", and cases sorted by difficulty | `CaseKind.swift`, `NextCase.swift` |
| On the tug, the flight surgeon decides about the hoist. Asking first is graded, and so is following the answer | Rule 14, and check sheet K-7 | `LudingtonPlay.swift` |
| At the pier the number of people is only what someone said. It is right once they are counted by name or the owner's list is read | The case turns on noticing who is missing | `LudingtonPlay.swift` |
| If the raft is found empty, the search goes on upwind for the children | They drift slower than the raft | `Story.newerPlace` |
| In the fire, staying or leaving is right or wrong by what they said about the fire, never by how it turned out | Rule 14 | `StoryReview.swift` |
| The strange mayday is real one time in four, and stopping is graded by what had been checked, not by whether anyone was there. The title and the screens never call it false | Rule 3 and rule 14. Ignoring a call must never be the right answer | `StoryReview.swift` |
| For the crewman overboard, stopping is right after about half a day, four searches and a third of the likely water. Nobody can clear a line that long. The numbers are guesses | The best play never got below about half | `StoryReview.swift` |
| The crewman overboard fell, and nobody saw it. Nothing suggests anything else | Rule 13 | `LudingtonScript.swift` |
| The tug and the ship are drawn on the chart. Smoke shows downwind of the burning boat. The raft and the mayday have only a ring | What was reported there may be gone by now | `Plot.swift` |
| New callers use voices the game already has | 29 of 30 voice slots are used | recordings repository |

## Little Creek

| Choice | Why | Where |
|---|---|---|
| The real Station Little Creek, at the mouth of the bay | Heather's pick | `Coast.swift` |
| Ten cases, each from a real rescue | Heather: "Yeah do 10" | `LittleCreek.swift` |
| Lieutenant (junior grade) opens the posting, and Ludington's board first meets after eight of its twelve cases are passed | Heather: "After passing 8 of 12", and rank decides, as planned. A rank earned under the old count of six stays | `Rank.swift`, `Posting.swift` |
| Passing every case at a station lets you ask to move at once, also back to a station with cases left | Ours. Ten cases can never fill a three-year tour, so without it the way back would be closed | `Rank.swift` |
| An open case is finished before a move | Ours. It belongs to the station it began at | `CareerModel.swift` |
| On the world map, a blue ring fills clockwise as a station's cases are passed, and turns gold when all are | Heather: "Change map symbol when all cases mastered" and "Maybe another ring color for in progress?", then picked both from drafts. Blue and gold also stay apart in color-blind views | `WorldMap.swift` |
| Testers who don't command the station yet can still try its cases from "Pick a case". Those never count | It lets Heather test without playing eight cases first | `Pages.swift` |
| The current differs from place to place and turns with the tide | It is the thing this station teaches | `Tide.swift` |
| Tired sailors told to sail on end up in the channel again | A poor decision should have a cause and an effect, not a penalty out of nowhere | `LittleCreekPlay.swift` |
| Local voices match the area's people, and no group is kept to one kind of role. The cruise ship is Norwegian and the coal ship Filipino | Rule 23 | `cast-littlecreek.json` in the recordings repository |
| The station and the helicopter keep their voices | The station is the player, and it is the same aircraft | `CoastWords.swift` |

## Morse and older radio, for events set in the past

- Heather: "Be able to programmatically generate Morse code. For distress calls." `Morse.swift` turns any text into Morse in the app, so a new message needs no recording. `OldRadio.swift` makes the sound, for Morse and for voices on AM.
- Nothing in the game uses either yet. An event chooses them.
- On the Great Lakes, Morse fits events from about 1910 to 1939. After that ships used voice. For November 1975 use the game's present FM sound on channel 16, or AM on 2182 kHz.
- To hear any text: `simcase morse "<SOS> DE WXYZ" out.wav tone 750 15 0.8`. Letters inside < > run together as one sign.
- Heather: "Morse sounds great. Should change with squelch setting." `OldRadio` takes the squelch knob's setting and uses the same strengths as the voice radio. Open, the static never stops and weak calls get through. Closed, the static goes quiet between words. Tight, weak calls are cut off. The words stay in the log either way.
- Whether radios of 1910 to the 1950s had a squelch is not confirmed, so this is a simplification.

## Charts drawn on the phone

| Choice | Why | Change it in |
|---|---|---|
| Only the squares with a shoreline are pictures in the app. Open water, depth lines and the country behind the shore are drawn on the phone | Heather, December 30, 2026: "at sea it should all look the same except depth markers which you can store programmatically", and "Keep coastline tiles" | `pack_sea.py`, `ChartInk.swift` |
| The rules for which squares show at which zoom haven't changed | Heather: "Zoom would just keep same rules we've already set but with layer over layer" | `ChartSheet.swift` |
| The station's chart is drawn once, when the station is chosen, and kept until the station changes. A weekly event or a trial case somewhere else gets its own when it is loaded, beside the station's. If that place becomes the station, its chart moves over | Heather: "save until the station changes", and for the weekly mission "Just build it when you load the mission" | `ChartBuilder.swift`, `ChartShelf.swift` |
| Lights and place names are data, each with its place, what is known about it and the source. The app sets the names in type | Heather: "Other non depth markers can be stored programmatically with details and coordinates" | `<place>-marks.json`, `ChartMarks.swift` |
| Every square is HEIC, in the app and on the phone | Heather: "one tile format for saved tiles. Modern format". A phone can write HEIC on every iOS the app runs on. It can't write WebP | `ChartInk.swift` |
| The squares for the two farthest zooms stay pictures, also at sea | They are few, and they show underneath while a sharper square is being drawn, so nothing is ever blank | `pack_sea.py` |
| What is on the screen is drawn first, then the rest from the harbor outward, three at a time, or one in Low Power Mode. It waits while the phone is hot | The player never waits for the whole chart | `ChartBuilder.swift` |
| Saved squares lie outside the phone's backup, but not in the folder that iOS empties by itself. Anything missing or damaged is drawn again | They can always be made again, but shouldn't vanish in the middle of a case | `ChartShelf.swift` |
| The window's squares go before the quiet drawing, on threads of their own | A test showed the coast blurry for many seconds while the rest was being drawn | `ChartBuilder.swift` |
| Every saved square ends in a mark | A picture whose file was cut off still opens, with a part missing, so opening it proves nothing | `ChartShelf.swift` |
| The stain and grain of the paper are worked out with the same published noise that the tool's browser used | A drawn square has to meet a picture without a seam, and it takes no room in the app | `OldPaper.swift` |

To add a place: draw its tiles with `make_chart.py` into a folder of its own, run `pack_sea.py` on that folder, copy the result into `App/Resources/Art`, and write its marks file.

## The station between cases

| Choice | Why | Change it in |
|---|---|---|
| A finished case leads to the station's screen, not the menu. So do the promotion board's letter, the week's flags and the event page when they follow a case | Heather, December 31, 2026: "Don't go back to main menu between missions" | `GameModel.hub`, `CareerModel.afterReview` |
| Each case that was played has its name, its level and whether it is passed. A tap opens the latest review. The others are only a number and a question mark, also to VoiceOver | Heather: "Have station screen showing progress. Case scores. Type of case once run. Otherwise mystery" | `StationStage.swift`, `StationCase` in `NextCase.swift` |
| The case of a crewman lost from a ship at night is called "Person overboard" | Heather, January 2, 2027: the longer name took two lines. Saved progress goes by the kind of case, not its name | `CaseKind.title` |
| The number of cases at a station is shown | Ours. Progress needs an end, and the number gives nothing away about them | `StationStage.swift` |
| When no case is open, the menu's first entry is YOUR STATION. Before the first case it is still NEW CASE, and with one open it is CONTINUE | Ours. Otherwise the screen could only be seen right after a case | `MainMenu.swift` |
| The cases stand on the right, in two columns | Heather's pick from two drafts | `StationStage.swift` |
| Once every case at a station is passed, a tap on any of them starts a new one of that kind. It is practice: it counts toward the level shown there, and no record, rank or leaderboard changes. Past reviews are still in the service record | Heather: "Once all cases passed allow click any to replay", and rule 18 | `GameModel.replay` |
| Four levels stand in place of the score: Trainee under 40, Crew member from 40, Coxswain from 65 and Surfman from 85. Passing is where a coxswain begins. The review still shows the number | Heather: "Instead of score maybe divide scores into four groups mastery grading wise", and the names and icons are their pick from three sets | `Mastery.swift`, `MasteryMark.swift` |
| Repeated tries at a case are graded by a decaying average: the newest counts 65%, the result so far 35% | Heather's pick from three methods in use: this, the average of the last three, and the best | `Mastery.newest` |
| A passed case never shows less than Coxswain, whatever the average is | One good try passes a case for good, so a lower level would contradict it. Heather was told with the choice | `Mastery.init(tries:isPassed:)` |
| One replay is open at a time, and none while this week's event is open | Ours. They share one saved file, and the event has only one play | `GameModel.canReplay` |
| Behind it is a photograph of the station's own waters, in the public domain, with no readable boat name | Heather: "Should have local nautical imagery but not named boats. Public access" | `StationPicture` |

## Fixes from playing build 18

| Choice | Why | Change it in |
|---|---|---|
| Every ambulance County or Sector says is coming is drawn on its road: to the beach for the ice, to the dock for the first ones found, and to the airport for the aircraft. Two drive to the beach, because County sends two | Heather, December 31, 2026: "Ice rescue Ludington ambulances don't show on map" | `Game.landVehicles`, `Roads.swift` |
| Anyone the station speaks to directly answers as soon as the station has finished, and a breath. Only a call to everyone at once, and answers someone has said they will call back with, take longer. A test asks for everything in every case | Heather: "some replies don't come right away as they should" | `BeachTests`, `answerTime` |
| The best estimate and the shaded area go away as soon as someone is looking at the people: the crews on the ice, or the aircraft over them. Their mark then says "in sight" and is kept up to date | Heather: "best estimate shouldn't show once they are found" | `Game.isInSight` |
| The ice team can give the aircraft the place itself, as an order. The aircraft then flies straight there and doesn't search. Without the order, the ice team calls it by itself once it is overhead and still looking | Heather: "ice team can see them so why did helicopter have to search?" and "audio of ice team updating helo maybe an order set?" | `guideHelo` |
| When a thank you, a roger or a goodbye is all that is left to say, the station says it by itself and the call ends. A call that came through broken can still be asked for again, so there the player chooses | Heather: "Calls that just have a thank you option left should auto select that and end game wide" | `signOff` in `Conversation.swift` |
| Asked for the aircraft for the sick crewman, Sector gets the flight surgeon on the line itself once the tug has said how he is, and sends the aircraft if the surgeon recommends it. Before that it says what it needs | Heather: "sector won't send helicopter even after learning about his condition" | `heloAnswer` |
| An ice rescue or a sick crewman left open in an earlier build starts again from its first call, once, with the same people, place and weather. Every other open case plays on. Finished cases, rank and letters stay, and one that wasn't passed comes in again anyway | Heather: "Ok reset case with correction" | `Game.startedAgain` |
| Sector says "Stand by. Out." when it leaves the radio to get an answer. The handbook has no "stand by" for this: its words are "wait" for a few seconds and "wait out" for longer. The station still says "wait, out" to its own boat | Heather, playing build 19: "Sector would stay stand by not wait" | `LudingtonScript.swift` |
| The aircraft alarm is three whoops before Sector's call, for every case and every station. At stations whose calls aren't recorded yet it sounds too | Heather: "No sar alarm on aircraft launch." There was one whoop, quieter and easy to miss, and none at all where Sector's call had no recording | `RadioVoice.swift`, `tools/sound/alarms.py` |
| Everything about the aircraft is violet: its countdown, track, course line, label and orders | Heather: "No specific color for aircraft timer, tracks, and orders." The old blue was close to the ink of 29500 | `ChartView.swift` (`Ink.air`, `Ink.range`), `Display.swift` |
| The Dorothy Kane turns bow first, about 30 degrees a minute, slows to 7 knots inside the breakwaters and 3 beside the wharf, and ties up on Pere Marquette Lake. Before, she stopped at the harbor entrance | Heather: "She should navigate like a real ship" | `LudingtonPlay.swift`, `Harbor.swift` |
| She arranges her own berth. The station hears the hail on channel 16, the talk moves to channel 10, and she reports what she got | Heather: "Probably should call harbor master to arrange temporary dock". The docks for big vessels are private, and a federal rule names a Ludington harbormaster, so the harbormaster here finds her a private wharf. That a harbormaster would do this is a GUESS | `LudingtonScript.swift` |
| Called up, she answers "Go ahead" and nothing more | Heather: "she assume I'm going to give her such orders before I actually say them" | `LudingtonScript.swift` |
| Once she is inside the breakwaters the aircraft is no longer offered | There is no room to turn into the wind, and the ambulance is minutes away | `LudingtonPlay.swift` (`tugIsIn`) |
| The station keeps to its real place at every zoom, and turns into a small house when its model would cover the harbor. The house is ours, not a printed chart symbol | Heather: "Station Ludington building moves on map on zoom. Should convert to symbol like ships when zoomed out" | `Plot.swift`, `Sea.swift` (`landmarks`) |
| Whoever calls is on the chart. The sailing vessel (Kestrel, Halcyon, Sandpiper) is out from the first minute in every case where she could report, whether or not she will, so seeing her hints at nothing. She sails to a thing before she reports it, so the call can come a little later. An empty kayak at Little Creek that has drifted beyond her is never reported | Heather, playing build 19: "When halycon reports cushions and oil location of that vessel and sighting should show on map. Vessel and other normal traffic should probably already show." | `Sailer.swift` |
| A sighting is marked where it was reported, not where the rules know it to be, and the mark says who reported it | The same note, and rule 3 | `Game.reported` |
| Marquette and Little Creek have ordinary traffic. It changes nothing in a case: none of it answers a broadcast yet. In the cases about one ship in the channel, other ships stay away | The same note | `OtherTraffic.swift` |
| Mason County Airport is on the chart, and Manistee's, the other field the aircraft may use | Heather: "Need to add mason county airport to map" | `ludington-marks.json` |

## Lighthouses

| Choice | Why | Change it in |
|---|---|---|
| Every lighthouse stands on its real spot, modeled on the real tower, from the same zoom as the station's model. Farther out only the printed magenta flare shows. A lighthouse that is out of service has its tower and no light | Heather, December 31, 2026: "Would be cool if lighthouses were visible on zoom in with light and fog horn is applicable" | `Lights.swift`, `tools/art/lighthouses.py` |
| After dark and in fog each lamp keeps its real color and rhythm, in real seconds even when the clock runs fast. While time is stopped, or with Reduce Motion or Low Power Mode on, it shines steadily | A frozen lamp would look broken half the time | `Lamp.brightness` |
| A light with a red sector is drawn white | Which color is seen depends on where from | `Lamp.color` |
| Horns sound when the visibility is under one nautical mile. Really a mariner has to call for most of them by radio | Rule 4: the horn is a real aid, and somebody would have called for it. GUESS: the limit | `Horn.fog` |
| A horn is heard only when its light is on the screen and zoomed in, louder the closer the chart is, and never over a call. Other apps' music plays on. With Voices off there are only the rings | Heather: "Support background audio. Pause it for voices" | `GameModel.soundHorns`, `RadioVoice.blast` |
| The horn is a real recording, not computed. Through build 21 it was made from sine waves at 300 Hz, the note of today's electronic horns | Heather, January 1, 2027: "Fog horn noise is too high pitched and not realistic", and of three computed ones, "Too not real" | `RadioVoice.hornTakes`, `tools/sound/foghorn.py` |
| Close in, the chart prints what each light shows, such as "Iso G 6s 55ft HORN" | Heather: "Jargon is a fun game thing to learn" | `ChartMark.short` |
| Algoma's light is only a printed mark, because the tower went ashore for repairs in June 2026. Take out `isAway` once it is back | What is really there | `ludington-marks.json` |

## Weather on the chart

| Choice | Why | Change it in |
|---|---|---|
| A cloud key on the chart's edge opens RADAR and CLOUDS, and both can be on together. The weather page has the same two switches | Heather, December 31, 2026: "You should be able to trigger Doppler and cloud overlay on map with airport metar info" | `ChartKeys.swift`, `WeatherPage.swift` |
| Everything is worked out on the phone from the case's own weather, date and dice. Nothing is downloaded or stored, and it is the same whenever it is looked at | Heather: "Should all be programmatically generated" | `Sky.swift` |
| The radar is the real one nearest the station. Its picture is two to seven minutes old, coarser far away, and blind to rain under its beam | Rule 4: every source has real range, error and failure | `RadarSite`, `SkyView.echo` |
| The satellite sees by daylight, and by heat at night, when fog and low cloud hardly show | The same | `SkyView.picture` |
| An airport's dot is green, blue, red or deep pink for how good the weather is to fly in. Pilots know the last as magenta | Violet belongs to the aircraft | `Metar.Category.color` |
| The layers don't show anything about the people, and looking at them changes neither the case nor the score | Rules 3 and 14 | `Game.skyView` |
| The station no longer asks Sector for the forecast, or for the weather at the airports, and the review no longer counts it. The layers show what there is and never say when a storm will arrive. A case saved with the question already asked still gets its answer | Heather, December 31, 2026: "With this weather view should be no reason to call sector for weather but will require real interpretation" | `storyOrders`, `StoryReview.swift` |
| A slider goes from two hours ago up to now, one real picture at a time, and a key plays it. The airports show the reports of that time too. It ends at the newest picture | Heather: "Probably a slider to see past and present weather and cloud changes animated over time." Two hours is ours | `WeatherTime`, `SkyView.times` |
| While a layer is on, the wind takes the place of the depth numbers, drawn as wind barbs over the water. The depths come back when both layers are off | Heather, December 31, 2026: "Weather view should show wind instead of depth readings on map. All programmatic." | `Print.swift`, `WindMap.swift` |
| The wind is a map's estimate: made every 15 minutes, out 15 minutes later, and a few knots off in patches. In a storm its wind is drawn where the line of storms is | Rules 3 and 4. How far off is a GUESS | `SkyView.wind` |
| Two keys under RADAR and CLOUDS pick what the water shows: WIND or SEAS. Seas are wave heights in whole feet, in the depths' own lettering, and the wind marks are as light. The unit stands once, on the panel (Heather, December 31, 2026: "Wave height doesn't need repeat units" and "Wind and wave height text should match depth text"). The sea map is made every hour, and is blank in the ice case | Heather, December 31, 2026: "Maybe wind/sea height toggle?" Starting with the wind is ours | `ChartKeys.swift`, `Winds.swift`, `SkyView.seas` |
| The instructor has a second short talk, on reading wind and sea marks | Rule 16 | `Lesson.swift` |
| The moving waves run with the wind of each place and are as rough as the seas there, with or without a layer on. Boats rock with them too. The look Heather approved on December 28 hasn't changed, only what drives it | Heather, December 31, 2026: "Use that wind and wave height to drive wave simulation over map" | `Water`, `Sea.swift`, `Sea.metal` |
| Out on the water the waves follow the two maps, late and a little off as those are. Within about 5 miles of the harbor they follow the station's own readings, which fade out by 24 | Rule 3: the water never shows weather the station couldn't know about. The distances are GUESSES | `Water.near`, `Water.far` |
| Waves run in one of 24 directions and 7 lengths, and one set fades into the next | Waves that bend with the wind would stretch and slide all over the chart whenever it changed | `Sea.metal` |
| The boat with the dead engine may be called in an urgency broadcast once the storm is within an hour, without saying so | The station used to learn that from Sector. Now the radar shows it. An hour is a GUESS | `isUrgentNow` |
| The instructor has a talk on reading radar, clouds and airport reports, in every kind of case | Rule 16 | `Lesson.swift` |
| The forecast's first period now names showers, rain or dense fog when the case has them | Otherwise it would disagree with the radar | `Forecast.swift` |

## The aircraft's heat camera and searchlight

| Choice | Why | Where |
| --- | --- | --- |
| The crew picks its own light, goggles and camera. There is no order for them | Rule 8: crews choose their own gear | `NightSearch.swift` |
| The best single sensor counts, never two added together | The search manual favors the most effective one, and adding them would promise too much | `Spotting.airAided` |
| "Nightsun" is a registered trademark, so the app says "searchlight". "FLIR" is used only as the crews' word for the heat camera | Rule 21 | `Lesson.aircraft` |
| On the night chart the searchlight takes the dark away where it falls: water, shore, boats, buoys and marks show in their daytime colors. It lights only what is already on the chart | Heather, January 1, 2027: "Night sun can light up dark scenes at night". Rule 3 | `Searchlight.swift` |
| The beam sweeps by the clock, and the heat picture shows only water until the crew has called someone in | Rule 3 | `Searchlight.swift`, `HeatPicture.swift` |
| The talk "What the aircraft can see" is read, not heard, until Heather has read it | The same as the other new talks | `Lesson.aircraft` |

## Real buoys

| Decision | Why | Where |
|---|---|---|
| Buoys are printed symbols when zoomed out. They turn into the buoys themselves at the zoom where the lighthouses do, and bob with the waves there | Heather, January 1, 2027: "Can you also plot real buoys? Marker out and then actual buoy bobbing to wave conditions when zoomed in?" | `Buoys.swift` |
| Each is in the water only on its real dates. Some give way to a plain can or nun in winter | The Light List has the dates, so an ice case has an emptier harbor than July | `Buoy.seen` |
| Waves are smaller for a buoy close under the land or inside a harbor | The chart's waves don't know about shelter that small | `Buoy.waves` |
| A crowded channel fills in as you zoom, lighted buoys first | 290 symbols at once would hide the chart | `zoom` in `<coast>-buoys.json` |
| The floating buoys are vector models drawn in code, one for each real shape. The Light List entry sets the colors, number, lantern and bell, and the lamp keeps its real rhythm after dark and in fog | Heather, January 1, 2027: "Buoys should be vector graphics too with programmatic color and light changes as appropriate". The light is the same as on the vector boats. Heather, same day, on the first drawing: "Buoys looks much too toy like and not real and weathered." So each follows photos of the real steel types, and wears by its own number in the list | `BuoyArt.swift`; `tools/art/buoy-preview` draws them all without a Mac |
| A buoy waits while a printed name lies on its place, until the chart is close enough for both | A buoy on top of a name hides both | `Floats.isCovered` |
| The number painted on a buoy and the one the chart prints beside it are the same piece of data, `tag` in `<coast>-buoys.json`. A new Light List changes both, and a test compares them for every buoy | Heather, January 1, 2027: "Should be able to programmatically update letters numbers on buoys to match charts." | `BuoyArt.Plate`, `BuoyTests` |
| No rule, route or score looks at a buoy | They were asked for as something to see | `Buoy.swift` |
| The Light List's own file is read by a tool, never by hand | It comes out every week, so a new one takes a minute to bring in | `tools/chart/make_buoys.py` |

## Fixes from playing build 21

| Decision | Why | Where |
|---|---|---|
| PAUSE stops the voice, its words, the fog horn, the static and the water, and PLAY goes on from there. The instructor may still talk, and a tapped call may be heard again | Heather, January 1, 2027: "Clicking pause should pause game including text and audio" | `RadioVoice.isHeld` |
| REPLY stays dark until the call has been said to the end. That wait is never counted against the player | Heather: "Don't allow reply until message complete." | `GameModel.canReply`, `heard(through:)` |
| The case runs in real time until a conversation is over, the other side's answer included. FAST pressed meanwhile is remembered. Pressed again while a question waits in silence, it goes on unanswered | Heather: "Don't resume fast speed until conversation over. Including reply back and forth." | `isTalking` |
| An order by radio to somebody else waits until the conversation is over, and SEND NOW sends it at once. The telephone is another line. The log keeps each conversation in one piece | Heather: "need way to keep conversations separate". The Radiotelephone Handbook says to listen first and that distress comes first. What to tell an interrupted vessel was not found, so nothing is made up | `Exchange.swift` |
| On scene and endurance are one call | Heather: "can use one message for on scene and endurance instead of 2" | `Script.swift` |
| The aircraft is always on the list of orders, with the true reason when it can't come | Heather: "Always now aircraft but if unavailable button can say on another mission or down for maintenance" | `aircraftAway` |
| 29500 goes out in up to 10 foot seas and 40 knots, and stays out in 12 and 45, slower and after Sector clears it. The boat's usual limits are 6 feet and 25 knots | Heather: "shouldn't often refused due to weather". The manuals allow a waiver of a boat's limits. Our numbers are GUESSES between the usual limits and those of a heavy weather crew | `Tuning.boatSeaMostFeet` |
| When another boat has the people from a burning boat, 29500 carries on and asks: take them aboard, stand by, or come home. Harbor One goes back to the fire | Heather: "They could go pickup crew or help with fire." | `FirePlay.swift` |
| The burned boat is towed by Muskegon Tow or Marine Patrol, or left to its owner with a broadcast notice. Sector asks after 15 minutes and takes over after 45, both GUESSES | Heather: "Also need to arrange tow for boat." | `FirePlay.swift` |
| A find stops the search, and the player may resume where it stopped or send a new plan | Heather: "should pickup where it left off or option for new plan" | `Order.resume` |
| Marine Patrol, Harbor One and nearby boats can be asked in the fog off the breakwater | Heather: "Why is harbor and marine boats not options in this case?" | `LudingtonPlay.swift` |
| An event frames only what it concerns and never pulls the player out of a closer view. Whoever calls from out of view is shown, or marked at the edge | Heather: "Zoom keep zooming me out too far on this case with events." and "Maybe when they call auto zoom to show them" | `ChartView.swift` |
| The aircraft's sign at the edge is violet all over, with black letters, like its countdown. Its name is violet on the radio too: in the log, on its page, over its replies and on the CALL sign | Heather, January 1, 2027: "The recipe arrow card should match color of all aircraft things." (read as the rescue aircraft's) |
| The signs at the edge stand clear of every key, the weather legend, the countdowns, the radio and, where there is room, the boats in view. Lettering on the chart goes round them. One with no clear place is left out | Heather: "Those direction markers and floating under buttons. Seems wrong." They were laid out from the middle of a sheet that runs on under the radio, so they stood too far right |
| Boats, lighthouses and the station turn into symbols at one zoom | Heather: "Why are these boats not converting to symbols on zoom out?" | `SeaLook.symbols` |
| Orange and the other bright marks soften at night | Heather: "Orange count down should dull slightly at night. Same with similar." | `Plot.dusk` |
| The weather row is gone from the radio. FORECAST is under the chart's weather key, and the tide stands by the channel number where there is one | Heather: "Don’t need weather row with new weather overlays. That’s gives more space." | `ChartKeys.swift` |

## Notes from playing builds 21 and 22

Heather's words are all from January 1, 2027.

| Decision | Why | Where |
|---|---|---|
| An aircraft's countdown stands over its base while the base is in view, and in the top right corner when it isn't | "Why doesn't aircraft time float over aircraft when base is in site?" | `Countdowns.over` |
| "Clear of the breakwaters" is said once the boat is past the lights at their ends. With nowhere to go yet, it runs out of the harbor and holds there. A boat turned back before that never says it | "Our boat says clear of breakwaters when it isn't and just leaving dock." | `Game.sayClear`, `Harbor.isClear` |
| A boat that called itself ready in the last 30 minutes casts off in 2 minutes, both GUESSES. Any other launch takes 10 | "If crew is relieved and refueled then why still 10 min launch timer?" | `Tuning.readyLaunchMinutes` |
| The review says when and where 29500 was left without orders, and its chart marks each place with a small clock | "Says boat waited 33 min for orders but not sure when and where that happened." | `Waiting.swift`, `Plot.waits` |
| False sightings come about once in five hours of searching, at least an hour apart, and all four kinds come up before one repeats. All GUESSES. The old ones were random with nothing between them: 11 of 750 played cases had five within two and a half hours | "Feels too often", "They found a bunch of old balloons 3 times for some reason" and "Make sure it's doing the math right." | `Game.nextFalse`, `Game.nextJunk` |
| Time without news for the aircraft counts only while "Update Rescue 6033" is offered. A log or gulls that 29500 has checked are no news | "Points off for not updating aircraft but no option." | `Game.noteNews` |
| The distance on a sign at the edge is from the middle of the chart in view | From the scene, a ship off the chart could read 0.4 nm | `EdgeMarks.swift` |
| Lettering keeps off the dashed lines to where boats are going, and the north pierhead light is named on its harbor side from zoom 13 | The station stood on its name | `Plot.labels` |

## A pump from the aircraft

Heather approved this on January 1, 2027.

| Choice | Why | Change it in |
| --- | --- | --- |
| Nobody has to ask for the pump before the aircraft launches | The published gear list has one aboard | `AirPump.swift` |
| Over the boat, the crew asks: lower the pump, or hoist everyone off. Neither starts without your order. It asks again every three minutes, and every minute once there is no time for a pump. If the boat goes down first, it turns to the people in the water | Heather: "Should require an order and not be automatic. Aircraft crew can ask." | `AirPump.swift` |
| A running pump keeps the boat up, and the aircraft holds over it until 29500 is there to tow | The aircraft can't tow | `AirPump.swift` |
| With 29500 alongside, waiting for the aircraft's pump is a third choice, in any seas | 29500 can't pass its own in seas over four feet | `AirPump.swift` |
| The score doesn't favor the pump or the hoist | Both are sound, and which one works is partly luck | `StoryReview.swift` |

## Boats and aircraft together

For the build after 22. Heather, January 1, 2027: "Do more research on how coast guard boats and air assets work together and coordinate joint searches. Add findings to training and bring to me with suggestions for game."

| Choice | Why | Change it in |
| --- | --- | --- |
| Two talks: "Boats and aircraft together" and "Who is in charge out there". They are listed once the aircraft is on a case with a search in it | Rule 16: teach inside real cases, when it helps | `TeamSearch.swift` |
| The first one goes near the top of the list while the boat has no orders and the aircraft is still searching | Heather's own case: 29500 waited 33 minutes | `Lesson.together` |
| Both are read, not heard, until Heather has read them | The same as the other new talks, and few recording credits are left until January 30 | `isUnvoiced` |

Heather picked from the suggestions the same day: "Build the first three together". For build 23.

| Choice | Why | Change it in |
| --- | --- | --- |
| A key on the search plan gives the aircraft the water around 29500. The aircraft's lanes show in violet, with a ring to drag them by. The player can also leave the key off, and then the aircraft searches the whole area as before | Two searchers over the same water waste one of them | `SearchPlan.around`, `JointSearch.swift` |
| The station only suggests the split where 29500 would look over its part at least 90% as well as the aircraft. GUESS | A boat's crew often sees a head in the water only from close by. Suggesting it every time cost lives: of 300 practice cases of a person overboard, 202 were found well instead of 224. With this rule, in the finished build, it was 222 | `Tuning.splitShare` |
| After one pass around the boat the aircraft takes the whole area, and says so | The same practice cases: the likeliest water shouldn't be left to the slower of the two for long | `Game.wentAround` |
| With or without the split, 29500's suggested plan counts the water the aircraft is about to search as searched. A plan is graded by what it adds to the aircraft's search, and the chance in the review is the plain one | So that the two don't follow each other, and the number stays honest | `Game.takenWater`, `Game.send` |
| The aircraft calls a bearing and a distance to 29500 at first contact and each time the distance has halved, until the crew has them in sight. The chart shows it as a violet line | How often, and the wording, are GUESSES. What it says is from the manual | `Game.leadBoat` |
| When 29500 finishes first it asks: next area, stand by near the aircraft, or come in for fuel. Standing by on that order never counts as waiting, and the crew asks again when the aircraft is done | Heather's own case, 33 minutes without a word | `Game.askAfterSearch` |
| "Give them the next search area" opens the planner | The player has just promised a plan | `GameModel.reply` |

## Boats from nearby stations

For build 23. Heather, January 1, 2027: "Boat returned for crew hours limit. Is that a real thing? Can other nearby stations send boats to aid search?" and then "Ok fix as much as possible for 23".

| Choice | Why | Change it in |
| --- | --- | --- |
| You ask Sector, and Sector picks the station that can be there first, or says it has nobody free | Sector sends boats, a station doesn't | `NearbyBoats.swift`, `askNearby` |
| Two at most: Manistee's 47-foot motor lifeboat and a 45-foot boat from Muskegon | The next stations north and south | `Neighbor.Home` |
| Each searches an area of its own, or takes over from 29500 where it is in its pattern. You can change your mind on the way | Heather's crew ran out of hours | `choose`, `relieve` |
| Only in the six Ludington searches: kayak, sinking boat, overdue sailboat, children on a raft, possible hoax, person overboard | The others are over before a boat could come, or have their own help | `hasNeighbors` |
| A boat far off leaves the best water to whoever gets there sooner, and picks its area when it is about 12 minutes out | Much can be searched in an hour | `Tuning.neighborNear` |
| The crews lay out their own areas | You plan for 29500. Planning three boats would be too much at once | `nextArea` |
| Gray boats, never orange | Only the station's own boat is orange | `Fleet.swift` |
| Text only | Few recording credits are left until January 30 | `Script.unrecorded` |
| Not at Marquette or Little Creek yet | Their neighbors have not been researched | `hasNeighbors` |

## Search patterns for everyone

For build 24. Heather, January 1, 2027: "Allow user to set search patterns for all boats and aircraft. They are ic." And about the sheriff's boat: "Maybe an order to marine patrol like search along the shore or breakwater etc".

| Choice | Why | Change it in |
| --- | --- | --- |
| The player can give Rescue 6033, 47284 and the Muskegon boat a Victor Sierra, an expanding square or parallel tracks, with the same planner as 29500. The crew's name at the top of the plan picks who it is for. The order "Plan a search for" and the SEARCH key on their card open it too | The one who runs the search gives each unit its area and its pattern | `SearchUnits.swift`, `Planner` |
| They can be given one once they are under way, until they have found somebody or are going home | Before that there is no crew on the radio yet | `Game.canSearch` |
| With no pattern from the player they do what they did before | Nobody has to plan for everyone | `Game.heloArea`, `Game.nextArea` |
| The order goes by radio, waits for a conversation with somebody else, and is read back with the time they will be there | The same as 29500's | `Game.send(_:to:)` |
| When they have run it, the aircraft goes back over the whole area and a boat picks its next area, and both say so | No crew should wait without a word | `Game.finishedPattern`, `choose` |
| After fuel, the aircraft goes back to the pattern it was given. "Update Rescue 6033" takes it off the pattern, and the order says so first | The player chose the pattern, and only the player drops it | `Game.backFromFuel` |
| A crew turns down shoal water, a search longer than its fuel or hours, and a Victor Sierra on top of another boat's. 29500 turns down the last one too | The first two as 29500 does. The third is in the manual | `Game.refusal` |
| The aircraft takes a pattern longer than its fuel, and the planner says how much of it there is fuel for | Its usual lanes over a big area are often longer than one tank. It flies until it has to leave | `Game.caution` |
| These plans are graded with 29500's, by the chance that they find somebody the others would miss, against what the station would have suggested. The suggestion as it stands costs nothing here | Rule 14: graded on decisions. Leaving the crews to it is never marked down | `Grade.plans` |
| Marine Patrol gets an area in plain words: close to the beach, around the kayak or whatever was last seen, or around the breakwaters. It can be sent somewhere else while it is out. Harbor One chooses between the beaches by the harbor and the breakwaters | Heather's idea. They aren't the station's crews, so they are asked, and lay it out themselves | `Game.areas` |
| Until they reach the water they search, Marine Patrol and Harbor One answer "En route to the search area", and their cards say so | They said "still searching" while still in the harbor. The wording is a GUESS | `Patrol.isOnTheWay` |
| To move them, call them: they say how it goes, and the places are the answers | No new orders on the list | `Game.askArea` |
| Passing boats keep watch and come to help, and get no pattern | They can be asked, but published guidance is to use them "sparingly" for long searches and to watch closely how those without training do. Left out until Heather wants it | |

## Closer airports for fuel and ambulances

Heather, January 1, 2027: "Could rescue refuel closer like at Ludington airport?", then "Always add closer airports like this as an option game wide. Both for refuel and EMS". Standing rule: every new station lists its closer airports in `Airfield.here`.

| Choice | Why | Change it in |
| --- | --- | --- |
| Fifteen minutes before it has to leave, the crew asks whether to refuel at the nearest open airport and come back. With no answer, or when told to go home, it searches until bingo fuel and goes home as before | Heather approved the question. Going home is the crew's own choice when nobody answers | `AirFuel.swift` |
| Only an airport closer than the air station, and only while it is staffed. When none is open the crew says so, and the nearest open one may be another town's | Someone has to pump jet fuel | `AirFuel.swift` |
| One stop is usually all. A crew flies 8 hours at most | The published limit | `AirFuel.swift` |
| It isn't asked while the aircraft holds over a boat or people. It still leaves those at bingo fuel | Leaving people to fetch fuel is another decision | `StoryPlay.swift` |
| After handing people over with someone still missing and no fuel to go back, it can refuel where it stands | The truck is already there | `deckFuel` in `AirFuel.swift` |
| The choice isn't scored | No published rule says which is right | |
| Survivors can go to the nearest airport, or the next one when it is no more than five minutes farther. The tug case keeps its own two | More names would crowd the page | `putLift` in `Lift.swift` |
| An ambulance from another county is asked for through Sector | The game's County is Ludington's. GUESS | `liftEvent` in `Lift.swift` |

## A civilian medical helicopter, as a rare option

Heather, January 1, 2027: "Could potentially even meet civilian MedEvac", then the option "Add it as a rare option" on a card.

| Choice | Why | Change it in |
| --- | --- | --- |
| Offered beside the ambulance, only for someone alive and badly off, once in a case, and only at airports far from a big hospital | Rare, as Heather chose. A short drive is quicker than a flight | `offersMedevac` in `Medevac.swift` |
| The ambulance always comes too. With someone still missing, the aircraft goes back to the search. Otherwise it waits with the patient, and the case closes once the medical helicopter has them | The ambulance is nearly always there first. Without the wait, the case was over before the player saw the helicopter | `Lift.swift` |
| It can say no: away on another flight, or weather below its limits | GUESS for one in four being away | `medevacBusy` in `Medevac.swift` |
| It changes no points and not whether anyone lives | No published rule says which is right | |
| No company is named, and the chart shows a plain H in a box | Rights. The same as the ambulance's A | `Roads.swift` |

## The same orders at every station

Heather, January 1, 2027: "a launch station boat order is programatically the same for every station with a boat. Case rule sets can choose what order types are available", and "Should have launch boat 1, launch boat 2 for station with multiple boats. Same with aircraft. Launch ice." Heather approved the plan the same day, first step only.

| Choice | Why | Change it in |
| --- | --- | --- |
| Every order is written once, with one lasting name in saved cases. The button's words come from the station and the case | The same order can be compared from one station to the next | `OrderBook.swift` |
| Boats and aircraft go by their names in every order, such as "Launch 29500" and "Ask for Rescue 6033". No order has "boat 1" or "aircraft 1" in it. The page that compares stations says "Launch the boat" and "Ask for the aircraft" | Heather, January 2, 2027, from playing build 24: "Don't need aircraft 1 labeled just name it" | `orderTitle` in `OrderBook.swift` |
| What a station has is one sheet: boats, aircraft, ice team, agencies. An order for something it doesn't have never shows | A new station fills in a sheet, not code | `StationSheet.swift` |
| Each case has a sheet that switches every order on, off, or on once something has happened | Heather's "case rule sets". A case builder can write the same sheets later | `case-sheets.json`, read by `CaseSheet.swift` |
| The old `request1` and `request2` became divers, medics, a beach rescue, a beacon check, a cutter, tugs, the tide and the surgeon. A saved case is matched by its kind | They meant something else in every case | `Order.saved` in `OrderBook.swift` |
| An order that a case switches off can't cost points in its review | Nobody is graded on what they couldn't do | `ungraded` in `CaseSheet.swift` |
| A second boat or aircraft is ready in the code, but no real station shows one | No published source shows a second one sent from either station now. See SOURCES | `SecondCrews.swift` |
| A second aircraft reports and holds over the people it finds, and doesn't hoist | A simplification, until a station has one | `SecondCrews.swift` |
| A finished case keeps each order, when it was given, to whom, and a yes, a no or something found. Nothing that was said is kept | Heather: "Don't save case radio log" | `OrderHistory.swift` |
| The stats page shows the middle time to the first use of an order. Cases finished before this build have no orders to show | One slow case doesn't spoil a middle as it does an average | `StatsPage.swift` |

## Each station's boats and aircraft

Heather, January 1, 2027: "Station pages should list assets. Maybe as symbols?", then "Show boats and aircraft only with count but better icons. On click open submenu listing all with better images and details. Type, ownership, stats, etc." and, to the second draft, "Nice. Let's do it."

| Choice | Why | Change it in |
| --- | --- | --- |
| The station screen and the station's page on the world map show how many boats and aircraft there are, each with a picture. A tap lists them | Heather | `AssetsStage.swift` |
| The count takes in what the station can ask for, not only what it owns. Each card says whose it is, and not how to ask for it | The own boat alone would be a list of one. Heather, January 2: "Don't need ask sector etc. just information." | `StationAssets.swift` |
| The ice team and the county airboat have cards. The team is not in the count of boats, and its card says how far it goes out and how many it brings back instead of a speed and a range | Heather, January 2: "Add ice team, air boat, and c-130 to game and card if appropriate". Both were already in the ice case | `StationAssets.swift` |
| No tow boats or tugs | They are businesses that come only in some cases | `StationAssets.swift` |
| Every boat shows the same four figures: top speed, range, rated seas and crew. Where none is published, an estimate from a similar boat stands with a "~" | Heather, January 2, 2027: "For boat make them all show the same stats" and "Don't need things like busiest etc" | `StationAssets.swift` |
| The boats are the chart's own models, seen from lower down. The helicopter is its painting | One set of art. The helicopter's model is made to be seen from above | `Fleet.portrait` |
| Where the station screen has no room, a smaller strip stands beside MENU | A long board message on a finished station | `StationStage.swift` |

## The November storm

| Choice | Why | Change it in |
| --- | --- | --- |
| Fiction "inspired by true events", with an invented ship, the Aiden Marsh. The real ship is named only on the history page, and the real crew nowhere | Heather, December 30, 2026 | `StormScript.swift` |
| The storm has rules of its own beside `Game` | The player holds a search desk over 100 miles of lake for three days, not a boat station. No other case or save is touched | `StormCase.swift` |
| She goes down about 7:12 PM whatever is ordered. The first aircraft can be there at 8:08 | The real delays of that night, added up. Nothing cheats: `StormTests` plays the best game there is, and it scores 92 | `StormCase.swift`, `StormUnits.swift` |
| The real wreck is never marked, and the last known position is miles from it | Respect, and the plan | `StormCase.swift` |
| Losing the lifeboat costs points for the order, not for the death | Rule 14 | `StormReview.swift` |
| In the week of November 10 it is the week's event, with that week's one play, flag and leaderboard. The week after, it can be replayed for practice | Heather: "Can serve as a weekly event that week every year", "One play" | `SpecialEvent.takes` |
| Test copies can play it at any time, and all four kinds of Marquette case | Heather, January 1, 2027: "All weekly events stay unlocked for now" | `EventCalendar.swift` |
| A call, an open question and picking an area hold the speed at live. FAST pressed again goes on without the answer | As in the other cases | `StormDesk.swift` |
| The music stays off while another app plays sound, and has a switch in SETTINGS | Not asked for | `StormMusic.swift` |
| The music follows the story as in the sample Heather approved, on the bar, and dies away in one last bar when her last call breaks off. All five parts are heard at every speed | Heather, December 30, 2026: "Love it", and January 2, 2027: "put this in" | `StormScore.swift` |
| The music is heard with the phone on silent, as the radio is | Not asked for. Someone who wants quiet can turn off Music in SETTINGS | `StormMusic.swift` |

## Ludington's aircraft is Rescue 6059

| Choice | Why | Change it in |
| --- | --- | --- |
| Ludington's and Marquette's aircraft is Rescue 6059 instead of the invented 6033 | Heather, January 1, 2027, on real numbers: "All three published numbers". 6059 flew with a Traverse City crew. See SOURCES | `StationSheet.swift`, the scripts |
| Little Creek's stays Rescue 6033, on screen and in its voices, until its own number, 6024, is recorded | The voice and the screen always say the same number | the last swaps in `littlecreekNames`, `CoastWords.swift` |
| Only the call signs were recorded again, 11 pieces, and the rest of the 28 calls is the old recordings | Heather: "not waste credits" | private repository, `voices/takes-6059` |
| A case saved before this keeps the old number in the calls already in its log. Those calls show as text and can't be heard again | Their recordings are no longer in the app | |

## The search plane

| Choice | Why | Change it in |
| --- | --- | --- |
| A long-range search plane, Rescue 2017, can be asked for through Sector in two cases: the sinking far offshore at Little Creek and the overdue sailboat at Ludington | Heather, January 2, 2027: "Add ice team, air boat, and c-130 to game and card if appropriate". Published searches show it in both kinds | `case-sheets.json` |
| At Ludington it comes half of the time and takes over two hours. At Little Creek it mostly comes, within the hour | It flies from North Carolina | `planeFree`, `Hercules.swift` |
| No other case has it. Most are close to shore or over in an hour, and a plane is weak at finding one person in the water | Claude's reading of "if appropriate" | `case-sheets.json` |
| The crew picks radar or eyes and says why | Heather: "C130 should have good search capabilities too". The player never manages sensors, as with the helicopter | `PlaneLook` |
| A radar contact is only an echo until the crew has flown over. Other vessels give the same call as the real one | Information has real error, and nothing may hint at the true position | `turnsTo` |
| It can't pick anyone up. It circles over them, keeps their position fresh and brings the boats and the helicopter in | That is what it does in life | `identifies` |
| It takes a search pattern from the player, but not a Victor Sierra, and the planner warns about lanes under a mile | It can't turn tightly enough | `refusal`, `SearchUnits.swift` |
| It drops no rafts, pumps or marker buoys | Drops were asked for as a later mission. A marker buoy's drift would change next to nothing in these two cases | |
| Its calls are text only | No recording was approved | `planeLines` |
