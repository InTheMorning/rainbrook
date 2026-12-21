# Player row task 001: The song state icon and the info menu groups

- Decision: [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) items 39, 49, 50 and 51, and
  the operator choice line of 2026-12-12. ADR 0031 items 17 and 18 give the state of the links. musicindex
  ADR 0126 gives `LibraryItemState`.
- The orchestrator sent this task on 2026-12-12. The operator saw no mockup and asked for none.

## Goal

The player button row has no **Support links** button. Its place shows the Library state icon of the song that
plays, with the image, the states and the taps of a track row. The info menu gets two groups: **Song: TITLE** first,
with **Open Release**, and **Support links** after **Now playing**, with one entry for each link.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Info menu groups | extend | Rainbrook/Core/InfoMenu.swift | Add the song group, the support links group and the release action. |
| Info menu tests | extend | Tests/RainbrookCoreTests/InfoMenuTests.swift | Add the cases of the new groups and the group sequence. |
| Track row state and taps | extend | Rainbrook/ListControls.swift | Move the state and the tap handler of `TrackRowLabel` into one shared part. `TrackRowLabel` and the player icon use it. Do not copy the handler. |
| State icon view | reuse | Rainbrook/ListControls.swift | `LibraryStateIcon` draws the icon. |
| Row more sheet | reuse | Rainbrook/MoreSheet.swift | `rowMoreSheet(for:isPresented:)` gives **Remove from Library** and **Download** or **Remove Download**. |
| Track actions | extend | Rainbrook/Core/TrackActions.swift | It holds the support links of ADR 0031 items 17 and 18. Add the song identity of the shown track if the state belongs there. |
| Player screen | extend | Rainbrook/PlayerView.swift | Replace the **Support links** button with the icon. Give the new groups to `PlayerInfoMenu`. |
| Tab route action | extend | Rainbrook/RootView.swift | `BrowserTabRoot` and `OpenBrowserRoute` open a page in one tab. Let the player sheet send a route to the selected tab. |
| Release route | reuse | Rainbrook/Core/BrowserRoute.swift | `BrowserRoute.release(feedGuid:title:)` is the page of **Open Release**. |

## Files to read

- `docs/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md` items 37, 39 and 49 to 51.
- `docs/adr/0031-episode-date-and-support-links.md` items 14 to 20.
- `docs/adr/0047-boosts.md` §Manual boost (the payload of the shown track).
- `Rainbrook/Core/InfoMenu.swift`, `Tests/RainbrookCoreTests/InfoMenuTests.swift`, `Rainbrook/Core/TrackActions.swift`,
  `Rainbrook/PlayerView.swift`, `Rainbrook/ListControls.swift` (`TrackRowLabel`, `LibraryStateIcon`),
  `Rainbrook/MoreSheet.swift`, `Rainbrook/BoostModel.swift` (how it pairs the relay track with a payload, and the
  queue play), `Rainbrook/TrackInfoModel.swift` (`nowPlayingInfo`), and how the app opens a `BrowserRoute` from the
  player (search `BrowserRoute` in `Rainbrook/RootView.swift` and `Rainbrook/PlayerView.swift`).
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- `Rainbrook/Core/InfoMenu.swift`, `Tests/RainbrookCoreTests/InfoMenuTests.swift`.
- `Rainbrook/Core/TrackActions.swift` and its tests in `Tests/RainbrookCoreTests/`, if the song identity goes there.
- `Rainbrook/ListControls.swift`, `Rainbrook/PlayerView.swift`, `Rainbrook/RootView.swift`, `Rainbrook/TrackInfoModel.swift`,
  `Rainbrook/BoostModel.swift`, and each other file that the compiler names.
- This file: write only the §Result section.

## Do not touch

- Each document except this file. `Package.swift`, `Vendor/`, `scripts/`, `AGENTS.md`.
- The boost rules in `Rainbrook/Core/` (`BoostTrigger`, `BoostPlan`, `BoostPairing` and the other boost files).
  Another task moves them to musicindex-lib. Read them, and call them where you must, but do not change them.
- The **Support links** button of a page and its sheet (ADR 0048 item 37). They stay.

## What to build

1. **The song identity.** The player has one optional song: the feed GUID, the item GUID and the title.
   - A queue track gives `feedGuid`, `trackGuid` and `title` of the `QueueItem`.
   - A live song gives `feedGuid` and `itemGuid` of the payload that pairs with the shown relay track, or of the
     Socket.IO payload. Use the payload that the manual boost uses for that track (ADR 0047 §Manual boost). Both
     GUIDs must be present and not empty. The title is the title of the shown track.
   - Else (an ICY text only, a dead block, a value block that ended) there is no song.
   - Put the selection in `RainbrookCore` where a test can reach it. The app glue only gives the values.
2. **The info menu.** `InfoMenu.groups` gets the song and the support links as inputs. The group sequence is
   **Song: TITLE**, **Now playing: TITLE**, **Support links**, **Station: NAME**.
   - **Song: TITLE** has one entry **Open Release**. Its action opens `BrowserRoute.release(feedGuid:title:)`. Use
     the song title as the route title if the release title is not known.
   - **Support links** has one entry for each link of `TrackActions.supportLinks`, in the sequence of `funding`. An
     entry shows the label, else the host name. A tap opens the URL in the browser. No links, no group.
   - `isActive` stays: the button is not active when no group has an entry.
3. **The icon.** In `PlayerView`, the place of the **Support links** button shows the Library state icon of the
   song. The state, the image and each tap come from the same code as a track row (`TrackRowLabel`): add the song,
   stop or retry a download, or open the row more sheet. The add target is `.track(feedGuid:trackGuid:)`. With no
   song, the icon shows the state "not in Library" and is not active. The icon keeps the size of the AirPlay
   button, so the row does not move. Its accessibility label names the state, as on a track row.
4. **Delete** the player **Support links** button, `shownSupportLinks` and `SupportLinksSelection` in
   `PlayerView.swift` if nothing else uses them.
5. **Open Release.** The player has no path to a tab page now. Add this path (operator choice relayed by the main
   session, 2026-12-12):
   - `RootView` keeps one optional route request: an id, the tab and the `BrowserRoute`.
   - `RootView` sets `openBrowserRoute` in the environment of the player sheet. The action closes the player sheet
     and sends the request to the selected tab. When **Settings** is selected, it selects **Library** first and sends
     the request to **Library**.
   - `BrowserTabRoot` gets the request. When the request is for its tab and has a new id, it appends the route to
     its `path`.
   - `PlayerInfoMenu` reads `openBrowserRoute` from the environment and calls it for the **Open Release** entry.

## Acceptance criteria

Mechanical:

1. `InfoMenuTests` proves the group sequence with all four groups, the song group with **Open Release** and its
   route, the support links group with a label and with no label, and no support links group with no links.
2. A Core test proves the song selection: a queue track, a live payload with both GUIDs, a payload with no item
   GUID, and no payload.
3. `rg -n "Support links" Rainbrook/PlayerView.swift` gives only the menu group text, or no result.
4. `swift build` and `swift test` pass. Give the test count before and after.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

Visual (the main session or the operator, on an iPhone build):

1. The button row shows AirPlay, the info button, the state icon and **Boost**. The row does not move when the
   song changes.
2. The icon of a queue track and of a relay song shows the same state as the track row of that song.
3. **Open Release** opens the release page.

## Report

Write §Result: the changed files, the result of each mechanical criterion and each open point. Do not commit. Leave
each change in the working tree. The main session reads the diff and makes the commit.

## Result

Implemented on 2026-12-12. No commit was made.

Changed files:

- `Rainbrook/Core/InfoMenu.swift`: added the song group, the release route and the **Support links** group.
- `Rainbrook/Core/TrackActions.swift`: added song selection from the queue or the manual boost payload.
- `Rainbrook/ListControls.swift`: moved the track state, tap handler and row sheet into `TrackStateControl` for the track row and the player.
- `Rainbrook/PlayerView.swift`: replaced the **Support links** button with the shared state control and connected the menu actions.
- `Rainbrook/RootView.swift`: added route requests from the player to the selected tab, with Library as the Settings destination.
- `Rainbrook/TrackInfoModel.swift`: gives the selected song to the player.
- `Tests/RainbrookCoreTests/InfoMenuTests.swift`: added group sequence, release route, **Support links** and menu activation tests.
- `Tests/RainbrookCoreTests/PlayerScreenModelTests.swift`: added queue song, live song, missing identity, ended value and dead block tests.
- `Tests/RainbrookCoreTests/ItemRowTests.swift`: updated the source checks for the shared track control and the player icon.
- `docs/tasks/player-row-task-001-song-state-icon.md`: wrote this result section only.

Mechanical criteria:

1. Passed. `InfoMenuTests` checks all four groups, the release route, the link label, the host name and no **Support links** group.
2. Passed. Core tests check queue and live song selection, the two GUIDs, no payload, ended value and a heard dead block.
3. Passed. `rg -n "Support links" Rainbrook/PlayerView.swift` gave no result.
4. Passed. `swift build` passed. The baseline had 805 tests with no failures. The changed code has 810 tests with no failures.
5. Passed. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` completed with `==> All checks passed`, with the iOS build.

The first test run found two source checks that required the track row to own its sheet. The updated checks pass.
The FFI build used its existing output. No boost rule, page **Support links** button or other document was changed.

Extended components: `InfoMenu`, `TrackActions`, `TrackRowLabel`, `PlayerView`, `RootView`, `BrowserTabRoot` and `TrackInfoModel`.
`TrackStateControl` holds the existing track row code for reuse. It has no copy of the tap handler.
The player reuses `LibraryStateIcon`, `rowMoreSheet` and `BrowserRoute.release`.

Open points:

- The iPhone checks remain open: button row position, queue and relay icon states, and **Open Release** navigation.
- No iPhone visual check was performed in this run.
