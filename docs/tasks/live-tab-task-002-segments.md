# Live tab task 002: The Live tab has the segments My Stations, Music and Podcasts

- Decision: [ADR 0051](../archive/adr/0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md) items 1 to 10. It
  applies musicindex ADR 0140 (`~/build/musicindex/docs/adr/0140-the-live-tab-has-three-segments-and-stations-from-a-feed.md`).
- Crate: musicindex-lib `0889329`, the pin of `scripts/build-musicindex-ffi.sh`. The binding is built. Read lib files
  only with `git -C ~/build/musicindex-lib show 0889329:PATH`. The design is in `docs/tasks/api-task-027.md`, §The
  Live tab.
- Before: [task 001](live-tab-task-001-stations-on-the-crate.md) gives the app model of the crate station list. This
  task uses that model for **Add** and **Added**.

## Goal

The Live tab shows the segmented control with the segments of `LiveTabView.segments`. **My Stations** shows the
station list and the followed sections. **Music** and **Podcasts** show the live items of the index, with **Add** or
**Added** on each row. The app stores the last selected segment.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Live tab list | reuse | /home/citizen/build/musicindex-lib/api/src/live_tab.rs | The crate owns the segments, the reads and the sort (musicindex ADR 0140 R-STATION-4 item 1). |
| Segmented control | reuse | Rainbrook/SegmentedControl.swift | The control of ADR 0041, as `LibraryView` and `SearchView` use it. |
| Live item rows | extend | Rainbrook/LiveView.swift | `LiveItemsSection` gets **Add** and **Added** for a row of **Music** or **Podcasts**. |
| Live tab model | extend | Rainbrook/FollowsModel.swift | `openLive` sends the stored segment. It sends `Stations` after a change of the station list. |
| Stored list setting | extend | Rainbrook/Core/ListPreferences.swift | It keeps the sort of a list. It gets the last Live segment. |
| Station list model | reuse | Rainbrook/StationsModel.swift | **Add** sends `AddFeed` to it. |

## Files to read

- ADR 0051 and musicindex ADR 0140 §R-LIVETAB-1 to §R-LIVETAB-3.
- `docs/tasks/api-task-027.md` at `0889329`, §The Live tab.
- The binding names: `LiveTabList`, `LiveTabEvent` (`segment`, `stations`, `open`), `LiveTabView` (`segments`,
  `segment`, `music`, `podcasts`), `LiveSegment`, `LiveSegmentView`, `LiveTabRow` (`group`, `added`,
  `showsLiveDot`, `canPlay`, `id`, `feedGuid`, `title`, `imageUrl`) and `MediumGroup`.
- `Rainbrook/LiveView.swift`, `FollowsModel.swift`, `SegmentedControl.swift`, `LibraryView.swift` (the control),
  `Core/ListPreferences.swift`, `Core/SearchListRunner.swift`.
- `Tests/RainbrookCoreTests/SearchListRunnerTests.swift` (`checkLive`, `checkMyStations`).
- The model of the station list from task 001.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- `Rainbrook/LiveView.swift`, `Rainbrook/FollowsModel.swift`, `Rainbrook/Core/ListPreferences.swift`, and each other
  file that the compiler names.
- `Tests/RainbrookCoreTests/SearchListRunnerTests.swift` or a new Core test file.
- This file: write only the result section.

## Do not touch

- `Vendor/`, `scripts/`, `Package.swift`, musicindex-lib, `AGENTS.md` and each document except this file.
- The station rules and the station model of task 001, except a call from **Add**.
- `TrackInfoModel` and the player.

## What to build

1. **The segment control (ADR 0051 item 1).** At the top of the Live tab, show `SegmentedControl` with the segments of
   `LiveTabView.segments`, with the titles **My Stations**, **Music** and **Podcasts**. The selected value is
   `LiveTabView.segment`. A tap sends `Segment` with the time.
2. **The stored segment (ADR 0051 item 2).** Store the segment that the person tapped in `rainbrook.live.segment`
   through `ListPreferences`. `FollowsModel.openLive` sends `Segment` with the stored segment before `Open`. With no
   stored segment, it sends no `Segment`. Put the choice of the event in a Core function, so a test can reach it.
   Remove the fixed `Segment(.myStations)` of commit `32b254c`.
3. **My Stations (ADR 0051 item 10).** Show the station list of task 001 first. Under it, show **Live now**,
   **Starting soon**, **Recently live** and **New from your artists** of the top-level fields of `LiveTabView`, as
   now. Keep the text "Follow an artist in Search to see their live items here." for a person who follows nothing,
   under the station list.
4. **Music and Podcasts (ADR 0051 items 4 to 7).** Show `LiveTabView.music` or `.podcasts`: the filter line, the
   failure text of `state`, **Live now** from `liveNow`, then **Starting soon** from `startingSoon`. A section with no
   row does not show. With no row in the two sections and no read in progress, show "Nothing is live or starting
   soon.". Use `LiveItemsSection` for the rows.
5. **Add and Added (ADR 0051 items 8 and 9).** A row of **Music** or **Podcasts** shows a button **Add** when `added`
   is false. It shows **Added**, not active, when `added` is true. **Add** sends `AddFeed` to the station model with
   a new UUID text as id, and the `feedGuid`, `group`, `id` (the live item GUID), `title` and `imageUrl` of the row.
   The crate error text of a full list shows as the station editor shows it. After each change of the station list,
   send `Stations(feedGuids: StationListView.feedGuids)` to the Live tab runner, also once after `Open`.
6. **The live item status.** `player.updateLiveItemStatus` gets the rows of each shown segment: the top-level
   `liveNow`, `music.liveNow` and `podcasts.liveNow`.
7. **The tests (ADR 0051 mechanical criteria 2 to 4).**
   - Keep `checkMyStations`.
   - A Core test: the function of step 2 gives a `Segment` event for a stored segment and no event without one.
   - A Core test with the binding: `AddFeed` with the fields of a `LiveTabRow` gives a station from a feed in the
     station list. `Stations` with its `feedGuids` then gives `added` true on that row of `LiveTabList`. Use the
     answers of `checkLive`.
8. If a rule cannot move as this file says, or a choice changes the behavior, stop and report it. Write no Swift copy
   of a crate rule (musicindex ADR 0117 R-CORE-1).

## Rules for the implementer

- Do not commit. Leave the change in the working tree. The main session reads the diff, runs the gate and commits.

## Acceptance criteria

Mechanical:

1. `swift test` passes on Linux, with the tests of step 7.
2. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes, with the iPhone build in Swift 6 language mode.
3. `git grep -n "segment: .myStations" Rainbrook` gives no line.

Visual (open, for a person on an iPhone):

1. The segmented control with three segments on a small phone, and with two segments on a node with no group
   `podcast`.
2. A row with **Add**, and the same row with **Added** after the tap.
3. The followed sections under the stations in **My Stations**.

## Result

Implemented on 2026-12-11. No commit was made.

- The Live tab uses the segments and selected segment of the crate view.
- `ListPreferences` stores the selected segment in `rainbrook.live.segment` and gives the optional `LiveTabEvent` before `Open`.
- **My Stations** shows the stations before the followed sections and the text for a person who follows nothing.
- **Music** and **Podcasts** show their filter, error text, sections and empty text from the crate view.
- **Add** sends the row fields to `StationsModel`. **Added** is disabled. A station error uses `stationErrorText`.
- The Live runner receives the station feed GUIDs after `Open` and when those GUIDs change.
- The player receives the live rows of all three segments.

Extended components: `LiveItemsSection`, `FollowsModel` and `ListPreferences`. The catalog sections and station Add row are views in `LiveView.swift`.
The existing station model and segmented control were reused. No new base component or Swift station rule was added.

Checks:

- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed, with 825 Core tests and the iPhone build in Swift 6 language mode.
- The tests cover stored segments, no stored segment, feed station fields, **Added** after **Add** and **Add** after deletion.
- The existing `checkMyStations` test remains.
- `git grep -n "segment: .myStations" Rainbrook` gave no line. `git diff --check` passed.

The three iPhone visual checks remain open.
