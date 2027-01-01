# Library Pin 110a0a3 Task 005: The State Icons Of New And The Icon Columns

This task corrects four results of the review of tasks 001 to 004. The Orchestrator session gave the decision on 2027-01-01.
These rules apply:

- musicindex ADR 0179 R-LIBRARY-1
- musicindex ADR 0155 R-NEW-4 and R-NEW-7
- musicindex ADR 0141 R-TRACKROW-3
- Rainbrook ADR 0044 items 15 and 52

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Track row label | extend | Rainbrook/ListControls.swift | `TrackRowLabel` takes the feed GUID. The rows of New use it. |
| Release row label | reuse | Rainbrook/ListControls.swift | `ReleaseRowLabel` gives the state icon of a release row of New. |
| Library item of a row | extend | Rainbrook/Core/LibraryRequests.swift | `NewRow.libraryAdd` follows the same pattern as the Search rows. |
| Dot of a new track | reuse | Rainbrook/BrowserPages.swift | `LibraryNewDot` stays. A row that is not new keeps its space. |
| More column | extend | Rainbrook/ListControls.swift | `moreColumn()` applies to all results of Search. |
| Playing track | extend | Rainbrook/Core/ItemRow.swift | `PlayingTrack` compares the two GUIDs in one function. |

## Work

1. A release row and a track row of Library **New** show the state icon. The state "In the Library" has an empty slot, as in each Library list.
   The label of the crate replaces the spoken words of the row, so the accessibility value gives the word of the state.
2. On a release page and a public playlist page with a new track, each row keeps the space of the dot. A page with no new track has no such space.
3. In Search, an arrow always has the width of **More**. Thus the state icons of release rows and track rows are in one column.
4. The playing row compares the feed GUID and the track GUID. Tests of behavior replace the two tests that read source text.

## Acceptance criteria (mechanical)

1. A Core test gives the Library item of each kind of New row.
2. A Core test gives no playing row when only one of the two GUIDs is equal.
3. A Core test gives the layout of each track of a personal playlist page.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual, at the default text size and at an accessibility text size)

1. In **New**, the icons of a release row and a track row are in one column, and a saved row has an empty slot.
2. On a release page with new tracks and other tracks, the state icons are in one column.
3. In Search with no track of the Library in the results, the state icons of release rows and track rows are in one column.

## The menu of a right tile

`TileRows` puts two tiles in one list row, and the system gives a context menu and slide actions to the full row.
Thus the tiles of Library **Releases**, **Tracks** and **Playlists** had these defects:

- A long press on the right tile opened the menu of the left tile. A long press on "Private Track 2" and then
  **Remove from Library** removed "Private Track 1".
- A slide on a track tile showed the slide actions of the two tracks, and the buttons did not name the track.
- A slide on a tile of a personal playlist showed two **Delete Playlist** buttons, and they did not name the playlist.

The correction is `TileButtonStyle` in `Rainbrook/ListControls.swift`. Each tile has its own long press, and a tile has no slide
action (ADR 0044 item 13). The menu has the same actions. The menu of a playlist tile has **Delete Playlist**. The UI test
`testTheMenuOfARightTileIsTheMenuOfThatTile` examines the three lists.

## Open

- ADR 0044 item 45 gives **Delete Playlist** to the page of a personal playlist. The page does not have it, because
  `PageMenuItem` of the crate has no such item. The list of the playlists has the action.
- The audit reports the clipped second line of a New row with no element. Two lines with the element "none" replace the
  four lines with the text of the rows. The cause is not known. The accessibility value of the row
  has no effect, because the result is the same without it.
- In the full run of the UI tests, the audit of `live-reminders-notifications` in `testBellAndNotificationsSettings` can
  give four Dynamic Type issues. The same test passes when it runs alone. The cause is not known.
