# Reorder Task 001: Use The List Move Of iOS For A Playlist And Up Next

## Defect

Operator report of 2026-12-20: on a personal playlist page, the person can lift a row from the handle. The other rows
do not move aside, and the drop does not change the order.

Cause: `ReorderRow` (`Rainbrook/ReorderRow.swift`) uses its own `onDrag` and `onDrop` in a `List` row. The `List`
does not move its rows for that drag, and the drop of the row delegate does not call `move`.

## Change

1. Remove the `onDrag`, the `onDrop` and `ReorderDropDelegate` from `ReorderRow`. Also remove the insertion line
   overlays and the row height variable. Keep the handle image `line.3.horizontal` at the left side, with the label "Reorder", as the
   sign that the row can move (Rainbrook ADR 0044 item 43).
2. Remove the `draggedID` and `insertionIndex` parameters of `ReorderRow`, and the variables and `onChange` code for them
   in `Rainbrook/PersonalPlaylistPage.swift` and `Rainbrook/QueueView.swift`.
3. In `PersonalPlaylistPage.tracksSection`, put `.onMove(perform: move)` on the `ForEach` when the playlist has two
   entries or more. `move` sends `PlaylistsEvent.move` to the crate. The shown rows are the first rows of
   the playlist, so their indexes are the playlist indexes.
4. In `QueueView`, put `.onMove(perform: player.moveUpNext)` on the `ForEach` of **Up Next**.
5. Keep the VoiceOver actions **Move Up** and **Move Down** and the adjustable action.
6. Do not change the crate or the binding. The app does no sort or move of its own.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Reorder row | extend | Rainbrook/ReorderRow.swift | The playlist and Up Next share it. |
| Playlist move event | reuse | Rainbrook/PersonalPlaylistPage.swift | `move` sends `PlaylistsEvent.move`. |
| Up Next move | reuse | Rainbrook/RadioPlayer.swift | `moveUpNext` sends `QueueEvent.moveUpNext`. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | The reset adds the test data of a UI test. |

## Test Data And UI Test

1. Add the launch argument `-RainbrookUITestPlaylist` to `UITestLaunchData` (`playlistArgument`), in the form of
   `manyReleasesArgument`. With it, the reset makes one personal playlist "Test Playlist" with the tracks "Private
   Track 1", "Private Track 2" and "Private Track 3" of `UITestLaunchData.privateRelease`, in that order. Use the
   playlist store of the app (`PersonalPlaylistsModel`, `PlaylistsEvent.create`). Pass the flag from
   `Rainbrook/RainbrookApp.swift` as `manyReleases` is passed.
2. Add `testAPlaylistRowMovesToTheTop` to `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`. It launches with
   `-RainbrookUITestPlaylist`, opens Library, Playlists, then "Test Playlist". It drags the handle of the third row
   to the first row with `press(forDuration: 1, thenDragTo:)`. It goes back, opens the playlist again, and asserts
   the order "Private Track 3", "Private Track 1", "Private Track 2" from the top of the rows. The test has no audit.
   A failure message names this task file and `ReorderRow`.
3. Add a core test if `UITestLaunchData` gives the playlist from a function that a core test can call.

## Checks

- `swift build --build-tests` and `swift test --skip-build` pass.
- Do not run the UI test. The main session runs it on x86sim.
- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit. Do not change files that this task does not name. Temporary files of more than 100 MB go in
  `.build/`, not in `/tmp`.

## Acceptance Criteria

Mechanical:

1. `ReorderRow` has no `onDrag` and no `onDrop`.
2. The `ForEach` of the playlist rows and of **Up Next** has `onMove`.
3. `testAPlaylistRowMovesToTheTop` passes on x86sim (main session).
4. `scripts/check.sh` passes.

Visual (open until a person examines it):

1. During a drag, the other rows move aside, and the dropped row stays at its new place.

## Result

- Criteria 1, 2 and 4 are met. The gate ran 590 tests, and all of them passed.
- Criterion 3 is open. On x86sim, the XCUITest press and drag does not lift a List row, also with a hold of
  1.5 s and a slow move. The test skips with this reason when the row did not move.
- Manual check that replaces criterion 3 on x86sim (main session, 2026-12-20): the x86sim `drag` tool, from
  the handle of track 3 to the top, with a hold of 1.5 s. Then **Back** and open the playlist again. The order
  was 3, 1, 2. A hold of 1 s did not lift the row.
- Open point: with no edit mode, a long press anywhere on the row starts the drag, not only on the handle.
  musicindex ADR 0080 R-LIST-2 item 2 says that the drag starts only from the handle.
- Operator choice, 2026-12-20, relayed by the orchestrator session: the operator accepted the long press drag on
  the full row. The website session changes musicindex ADR 0080 R-LIST-2 item 2. The app does not change.
