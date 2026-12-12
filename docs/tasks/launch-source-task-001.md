# Launch source task 001: the mini player shows the last source after a restart

- Owner: [ADR 0034 §Persistence](../adr/0034-the-playback-queue.md), revision of 2026-12-12.
- Date: 2026-12-12
- Prose rule: write comments and the report in Simplified Technical English. The skill is
  `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Commit rule: do not commit. Leave the change in the working tree. The main session reads the diff, runs the gate
  and commits.
- Host rule: do not run `xtool` and do not run `scripts/check.sh`. The main session runs them. Put no file of more than
  100 MB in `/tmp`. Delete your temporary files at the end.

## Goal

After a restart, the mini player shows the source that the listener started last: a station, a live item or the
queue. Before this task, the app stored only the queue, so the mini player always showed the current queue item.
Playback does not start by itself.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue file store | extend | Rainbrook/Core/PlaybackQueue.swift | Add the launch source store next to `PlaybackQueueFileStore`, with the same atomic write. |
| Player launch | extend | Rainbrook/RadioPlayer.swift | `init` loads the queue. It also loads the launch source and applies the rule. |
| Live item status | extend | Rainbrook/RadioPlayer.swift | `updateLiveItemStatus` gets the live rows. It resolves a stored live item. |
| Station list | reuse | Rainbrook/StationsModel.swift | `StationsModel.shared.view.rows` tells if a station exists. |
| Launch source rule | new | Rainbrook/Core/PlaybackLaunchSource.swift | Searched Rainbrook/Core, Rainbrook/RadioPlayer.swift and ~/build/musicindex-lib/api/src (queue, station, live_tab): no type stores or resolves the last source. |

## Files to read

- `docs/adr/0034-the-playback-queue.md` §Persistence. It gives the five items of the rule.
- `Rainbrook/RadioPlayer.swift`: `init` (about line 197), `lastSource`, `playLiveItem`, `updateLiveItemStatus`,
  `play(liveRow:station:)` (about line 760), `startTrack` (about line 416), `playbackID`.
- `Rainbrook/Core/PlaybackQueue.swift`: `PlaybackQueueFileStore`.
- `Rainbrook/StationsModel.swift`, `Rainbrook/RootView.swift` (`miniPlayer`, `MiniPlayer`), `Rainbrook/LiveView.swift`
  (the call of `updateLiveItemStatus`).
- `Tests/RainbrookCoreTests/` for the test style.

## Files to change

- New: `Rainbrook/Core/PlaybackLaunchSource.swift`.
- New: `Tests/RainbrookCoreTests/PlaybackLaunchSourceTests.swift`.
- `Rainbrook/RadioPlayer.swift`.

## Do not touch

- `docs/adr/`. The main session owns the ADR text.
- `Vendor/`, `scripts/`, `xtool/`.
- The lib binding types.

## What to build

1. `Rainbrook/Core/PlaybackLaunchSource.swift` (RainbrookCore, no UIKit):
   - `public enum PlaybackLaunchSource: Codable, Equatable, Sendable { case queue, station(id: String), liveItem(id: String) }`.
   - `public enum PlaybackLaunchShown: Equatable, Sendable { case station(id: String), liveItem(id: String), queueItem, nothing }`.
   - `public static func shown(stored: PlaybackLaunchSource?, stationIDs: Set<String>, liveNowIDs: Set<String>?, queueHasCurrent: Bool) -> PlaybackLaunchShown`.
     - `.station(id)` gives `.station(id)` when `stationIDs` has `id`.
     - `.liveItem(id)` gives `.liveItem(id)` when `liveNowIDs` has `id`. `liveNowIDs == nil` means that the live rows
       are not known yet. Then the result is the fallback of item 4.
     - `.queue` and `nil` give `.queueItem` when `queueHasCurrent`, else `.nothing`.
     - Each other case gives the fallback: `.queueItem` when `queueHasCurrent`, else `.nothing`.
   - `public actor PlaybackLaunchSourceFileStore` with `init(fileURL:)`, `load() async -> PlaybackLaunchSource?` and
     `save(_ source: PlaybackLaunchSource) async`. JSON with `JSONEncoder`. A missing or bad file gives `nil`.
     Write atomically, as `PlaybackQueueFileStore` does.
2. `Rainbrook/RadioPlayer.swift`:
   - Add a `launchSourceStore` with the file `last-source.json` in the folder of `queue.json`.
   - Save `.station(id:)` when `play(liveRow:station:)` starts a station with a station id. Save `.liveItem(id:)` when
     it starts a live row. Save `.queue` in `startTrack` where `lastSource = .track` is set. Save only on a change.
   - In `init`, load the queue and the launch source in the same task. Compute `shown` with the station ids of
     `StationsModel.shared.view.rows`, `liveNowIDs: nil` and the queue. Keep the guard on `queueRevision` and
     `playbackID`.
     - `.queueItem`: do what `init` does now (set `.track`, position, duration, transport, now playing).
     - `.station`: do not set `.track`. The mini player shows the station as before.
     - `.nothing`: do not set `.track`.
     - When the stored source is `.liveItem`, also keep its id in a private `pendingLaunchLiveID`, and show the queue
       item until the live rows come.
   - In `updateLiveItemStatus(_ rows:)`: when `pendingLaunchLiveID` is set and `playbackID` is still the launch value,
     clear it. If a row with that id is in `rows` and `row.canPlay`, then show the live item with no playback:
     set `liveItem = row`, `liveItemIsLiveNow = true`, `lastSource = .icecastStation`, `transport = .icecastStation`,
     `trackDuration = nil`, and call `updateNowPlaying()` if the station path calls it. Do not change `request` and do
     not start a player. Else keep the queue item. If the listener started playback before the rows came, clear
     `pendingLaunchLiveID` and do nothing.
   - Read the play path of the mini player button (`playFromControls`, `playOrResume`) and confirm that **Play** then
     starts the shown live item, the shown station or the shown queue item. Report what you find. Do not change it
     unless a source cannot start.
3. `Tests/RainbrookCoreTests/PlaybackLaunchSourceTests.swift`: a host test for each item of ADR 0034 §Persistence:
   station kept, station deleted with and without a queue item, live item live, live item not live, live rows not
   known, queue, `nil` (no file), and a file round trip of each case plus a bad file.

## Acceptance criteria

### Mechanical

1. `swift build --build-tests` and `swift test` pass on Linux. Give the test count.
2. `PlaybackLaunchSourceTests` proves each of the five items of ADR 0034 §Persistence through `shown(...)`.
3. `PlaybackLaunchSourceTests` proves that the file store gives back each saved case, and `nil` for a missing file and
   a bad file.
4. `RadioPlayer.swift` calls `PlaybackLaunchSource.shown` in `init`, and it calls it again in `updateLiveItemStatus`
   for a pending live item. A search for `PlaybackLaunchSource.shown` gives these two results.

### Visual (a person on the iPhone, open until checked)

1. Play a station, close the app with the app switcher, open the app: the mini player shows the station.
2. The same with a live item that is live: the mini player shows the live item.
3. The same with a track: the mini player shows the track.
4. In each case, no playback starts until a tap on **Play**.

## Report

Write `## Result` at the end of this file: the changed files, the test count, the play path finding of item 2, and
each point that you could not do.

## Result

The launch source rule and file store are complete. `RadioPlayer` stores each source change and restores the source without playback.
Source writes run in sequence. The background task waits for the queue write and the source write.
The launch guards prevent a stored source from replacing playback that the listener started.

Changed files:

- New: `Rainbrook/Core/PlaybackLaunchSource.swift`.
- New: `Tests/RainbrookCoreTests/PlaybackLaunchSourceTests.swift`.
- Updated: `Rainbrook/RadioPlayer.swift`.
- Updated: `docs/tasks/launch-source-task-001.md`, this result.

The new components are `PlaybackLaunchSource`, `PlaybackLaunchShown` and `PlaybackLaunchSourceFileStore`.
The store uses the atomic write pattern of `PlaybackQueueFileStore`. The player launch and live item status components were extended.
The station list is reused without changes.

Checks:

- `swift build --build-tests` passed on Linux.
- `swift test` passed: 669 tests, with 10 new tests and zero failures.
- The new tests cover each persistence rule, each stored source, missing files and bad files.
- `PlaybackLaunchSource.shown` has two calls in `RadioPlayer.swift`: launch and pending live item resolution.
- `git diff --check` passed.

The mini player calls `playFromControls`, which calls `playOrResume`.
For a queue item, `playOrResume` calls `startTrack`. For a live item, it calls `play(liveRow:)`.

For a station, it calls `play()`, which requests `StationsModel.shared.playSelected()`.
The station row selects the station before playback. The station store keeps that selection across restarts.

These paths can start each restored source. The controls needed no changes.

Open checks:

- The iPhone visual checks remain open: station, live item, queue item, and no playback before **Play**.
- iOS compilation remains open. The Linux host build excludes the iOS player code.
- `xtool` and `scripts/check.sh` were not executed, as this task requires. The primary session must execute the gate.

No commit was made. No `.git` file was changed. No temporary file remains from this task.

### Main session

- The main session read the full diff. A station play saves `StationPlay.id`. `StationsModel` matches a play result to
  the row id with the same value, so the stored id is a station row id.
- The **Play** path of a restored station starts the selected station, not the stored station. The mini player also
  shows the selected station, so the shown station and the started station are the same.
- `MUSICINDEX_LIB=/home/citizen/build/musicindex-lib MUSICINDEX_ASSETS=/home/citizen/build/musicindex-assets
  APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed: 669 tests, 0 failures, with the xtool iPhone build.
- After the gate, `xtool/Rainbrook.app` was restored to the operator build of `3ff3291`.
