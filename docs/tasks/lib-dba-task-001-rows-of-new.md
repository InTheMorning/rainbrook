# Library Pin dba9b96 Task 001: The Rows Of New Draw Their Lines

The Orchestrator session gave this task on 2027-01-01. The packet is `docs/tasks/row-text-task-005.md` of
musicindex-lib. These rules apply:

- musicindex ADR 0180 R-ROWTEXT-1 (the lines of a row) and R-CLIENT-3 (the artist of a row)
- musicindex ADR 0155 R-NEW-4 (the texts of **New**)

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Row lines | extend | Rainbrook/Core/RowLineText.swift | It writes each part of a line. The part `newItem` is new. |
| Row label | reuse | Rainbrook/ListControls.swift | `LibraryItemLabel` draws the lines of each Library row. |

## Work

1. Set `lib_revision` in `scripts/build-musicindex-ffi.sh` to the full hash of `dba9b96`.
2. `RowLineText` writes the part `newItem` as plain text.
3. `LibraryNewView` draws `NewRow.lines`. `RowLineText.plain` has no other use, so delete it.
4. The tests compare `lines` and do not read the fields that the packet lists. The constructor
   arguments stay until the next pin.

## Acceptance criteria (mechanical)

1. `UITestLaunchDataTests.testRowsOfNewShowTheTrackArtistAndTheUnknownArtist` passes.
2. `RowLineTextTests.testEachPartHasScreenTextAndSpokenText` includes the part `newItem`.
3. No code in `Rainbrook/` or `Tests/` reads `NewRow.subtitle` or a group c field of the packet.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.
5. The full UI test suite passes.

## Acceptance criteria (visual, at the default text size and at accessibility-large)

1. A track row by a guest artist shows the guest artist.
2. A release row with no artist shows **Unknown artist** in the muted color.
3. Each other row of **New** shows the same text as before the pin.
