# Header Count Task 001: The Count Of A Partly Downloaded Release In The Page Header

Owner: musicindex ADR 0126 R-LIBRARY-2, the row "Partly downloaded": the ring at rest with the count, for example
"2 of 3". Rainbrook for Android has the same change in dbe535f and 48475d8.

Source: the orchestrator session, 2026-12-20.

Status: done.

## Defect

On x86sim, the header of a private release with 1 of 8 tracks downloaded shows the Library button at the right of
**Play** as an empty ring with no count. The row icon (`LibraryStateIcon` in `Rainbrook/ListControls.swift`) shows
the count, but the header button (`ReleaseLibraryAction` in `Rainbrook/BrowserPages.swift`) draws only
`LibraryStatePicture`.

## Changes

1. `Rainbrook/ListControls.swift`: make `countText` of the private `LibraryItemState` extension available to
   `ReleaseLibraryAction` (for example, move it out of the private extension). Do not copy it.
2. `Rainbrook/BrowserPages.swift`, `ReleaseLibraryAction`: when `state.countText` is not nil, show the count below the
   round button, centered, with `.font(.caption)`, `.monospacedDigit()`, `.lineLimit(1)`, `.fixedSize()` and the
   state color. Android puts it below the button, because a count such as "2 of 20" beside the button did not fit
   beside **Play**. The count is not a second accessibility element: the button label already says
   "1 of 8 downloaded". Keep the button frame of 44 by 44 points. Find each caller of `ReleaseLibraryAction` and make
   sure that the action row keeps its alignment.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Count text | extend | Rainbrook/ListControls.swift | The row icon already makes the count text. |
| Header Library button | extend | Rainbrook/BrowserPages.swift | `ReleaseLibraryAction` is the button that needs the count. |

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes.

Visual (the main session does this on x86sim):

1. The header of a release with 1 of 8 tracks downloaded shows "1 of 8" below the ring, and Play does not cut it.

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md` or this task file. Write comments in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.
