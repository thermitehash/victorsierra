# Victor Sierra

An iPhone game where you run a small rescue station on Lake Michigan. You work the radio and the chart, plan searches and send crews. You never steer the boats.

**This is a game. Never use it for navigation or in a real emergency.** Its radio is simulated and it never transmits. Station Ludington and the car ferry Badger are real, but the people, the other vessels and the cases are fictional. It is not affiliated with or endorsed by any government agency or the Badger's owners.

"Victor Sierra" is a working title, after the sector search pattern.

## What's here

| Folder | What it is |
| --- | --- |
| `Packages/StationCore` | The rules: weather, drift, survival, search patterns, radio log, scoring. No screens, so it tests on any machine. |
| `App` | The iPhone app, in SwiftUI: chart table, marine radio, planning and review. |
| `AppTests`, `AppUITests` | Tests that run in the iPhone simulator. |
| `tools` | Scripts that made the chart and the art. |
| `docs` | Sources, licenses, decisions, status and playtest notes. |

## Building

Open `VictorSierra.xcodeproj` in Xcode 16 or later. To run on a phone, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and put your Apple team ID in it. Git ignores that file.

Test the rules without Xcode:

```
cd Packages/StationCore
swift test -c release -Xswiftc -enable-testing -Xswiftc -DDEBUG
swift run -c release simcase 40        # plays 40 cases and prints how they ended
```

Never commit keys, signing files or voice recordings here. This repository is public.
