# Track Tile Task 001: A Track Tile With No Visible Controls

Owner: Rainbrook ADR 0044 item 13, as this task changes it.

Source: the orchestrator session, 2026-12-20.

Operator choice, 2026-12-20: option C of
`/home/citizen/build/musicindex-research/check-apks/tile-mockups/tiles.png`. A track tile has no visible controls,
and a long press opens the menu.

Status: done.

## Defect

In the tile view of Library **Tracks**, `LibraryTrackRow` (`Rainbrook/LibraryView.swift`) puts a `MoreButton`
beside the tile in each grid cell. The cover is then about 2/3 of the column. The tile branch of `LibraryItemLabel`
(`Rainbrook/ListControls.swift`) shows 7 or more lines, and the type word breaks ("Al-bum").

## Changes

1. `Rainbrook/ListControls.swift`, `LibraryItemLabel`: add a track tile form, for example a property
   `var trackTile = false`. When `view == .tiles` and `trackTile` is true, the tile shows these parts, in this sequence:
   1. The artwork. It fills the column, as an artist tile does.
   2. The title, with a maximum of 2 lines.
   3. The subtitle, with a maximum of 1 line. The caller gives "artist · release".
   4. The type line, with 1 line: the type dot, then for a private track a small `lock.fill` image in place of the
      line "Private", then "Track · duration" (for example "Track · 3:45"). Use the existing duration format of the
      label. With no duration, the line shows "Track" only. The lock has no own accessibility element. The
      accessibility label of the tile still says that the track is private.
   The track tile shows no "Private" line, no state icons, no date line and no separate duration line. Do not change
   the row form or the tile of other items.
2. `Rainbrook/LibraryView.swift`, `LibraryTrackRow`: when `view == .tiles`, give `trackTile: true` to the label, and
   show no `MoreButton`. The type word of the type line is "Track" for each track in this form. The row form does not
   change.
3. `Rainbrook/TrackRowActions.swift`: the `.contextMenu` of the modifier already gives the crate menu on a long press.
   Make the same menu available to VoiceOver as custom actions on the tile (`.accessibilityActions`). Extend the
   existing modifier, for example with a parameter that is true only for the track tile. Do not copy the button list.
4. `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`: add one test. Launch with the fixed test data, open
   Library, **Tracks**, and set the view to **Tiles** (use the same steps as the other tile tests). Then examine:
   1. The tile button of "Private Track 1" has the width of one grid column. Compare it with the width of a release
      tile button in Library **Releases**. The difference is at most 1 point.
   2. No button with the label "More" is in the tile cell of "Private Track 1".
   3. A long press (`press(forDuration: 1.0)`) on the tile shows the first item of the crate menu. Find its label in
      `~/build/musicindex-lib/api/src/download/track_actions.rs`.
   The gate does not run this test. The main session runs it on x86sim.
   Open: the platform audit (`performAccessibilityAudit`) stopped with "Audit failed to complete in time" on this
   screen in three runs on x86sim, also with no custom actions. The audit passes on Library **Releases** tiles. The
   x86sim audit found no issue on the tiles. The test therefore has no audit of this screen.
5. Add a unit test in `Tests/RainbrookCoreTests/` only if a function in `Rainbrook/Core/` changes.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Item label | extend | Rainbrook/ListControls.swift | `LibraryItemLabel` already draws each tile. |
| Track row | extend | Rainbrook/LibraryView.swift | `LibraryTrackRow` puts the More button beside the tile. |
| Track menu | extend | Rainbrook/TrackRowActions.swift | The modifier already holds the crate menu and the context menu. |
| Private row text | reuse | Rainbrook/LibraryView.swift | `privateTrackRow(track:).secondLine` gives "artist · release". |
| Tile UI test helpers | reuse | UITests/RainbrookUITests/LibraryPlaylistsUITests.swift | The file has the launch and tile steps. |

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes.
2. The UI test of change 4 compiles. The main session runs it on x86sim.

Visual (the main session does this on x86sim):

1. In Library **Tracks** with **Tiles**, the cover of a track tile fills the column, and the tile has three text
   parts as in panel C of the mockup.

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md`, the ADRs or this task file. Write comments in Simplified Technical
  English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.
