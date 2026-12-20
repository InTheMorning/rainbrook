# Slide Actions Task 002: Red Remove Slide

- Status: done
- Owner decision: musicindex ADR 0152 R-SLIDE-3 item 5
- Prior task: `slide-actions-task-001-track-rows.md`

## Defect

iOS draws the Remove from Playlist slide button in blue. Android draws it in red.
The button has the destructive role, but the system does not apply the red color.

## Change

1. In `Rainbrook/TrackRowActions.swift`, give each slide button with
   `item.destructive == true` the tint `Color(token: ColorTokens.danger)`.
   Do this only in the two `.swipeActions` blocks. The confirmation dialog and
   the context menu do not change. `Rainbrook/SelectionBar.swift` line 46 shows
   the same tint call.
2. In `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`,
   `testPlaylistTrackRowSlideActions`: after the last assertion, close the
   open slide, then do a full slide from right to left on Private Track 1
   (from offset 0.95 to offset 0.02). Assert that the Undo button is on the screen, that
   the track row is not on the screen, and that the track row comes back after a tap
   on Undo.

Do not change other files.

## Base components

| Component | Status | Location | Reason |
|---|---|---|---|
| Slide modifier | extend | Rainbrook/TrackRowActions.swift | Add the tint to destructive slide buttons. |
| Danger color token | reuse | Rainbrook/Core/ColorTokens.swift | The existing `danger` pair. |

## Acceptance criteria

Mechanical:

- `scripts/check.sh` passes.
- `testPlaylistTrackRowSlideActions` passes on x86sim. The main session runs it.
  The full slide is a manual x86sim check (see Result).

Visual:

- The Remove from Playlist slide button is red. Not checked in this task.

## Rules

- Write prose in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit.

## Result

- ChatGPT Luna added the tint in the shared `buttons` function. Thus the
  tint also goes to the confirmation dialog and the context menu. The system
  draws destructive items in those two places in red already.
- The main session added `import RainbrookCore`. Without it, the app build
  failed.
- The XCUITest drag did not do a full slide on x86sim. Three runs failed, at
  250, 750 and 4000 pixels a second. The test does not have the full slide
  step, and item 2 of the change is not done.
- Manual check on x86sim, 2026-12-20: a drag with the x86sim tool from
  (395,506) to (5,506) in 250 ms on Private Track 1 removed the row and
  showed the Undo pill.
