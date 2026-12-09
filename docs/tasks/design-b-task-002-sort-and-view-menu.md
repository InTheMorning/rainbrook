# Design B task 002: The Sort and View menu and Add Private Feed…

- Decision: [ADR 0046](../adr/0046-design-b-tabs-library-segments-and-one-list-menu.md) items 6 to 16. It changes
  [ADR 0045](../adr/0045-a-private-feed-in-the-library.md) item 11.
- Source: `~/build/musicindex-research/research_notes/ui-design/design-b/README.md` items P-6 and P-7. The boards B2
  and B3 are in `.../design-b/boards/`. The yellow labels on a board are change marks. Do not draw them.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file. A new file in `Rainbrook/Core/` needs no change of that file.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).

## Operator choices

Each choice is selected by Rainbrook on 2026-12-09 (ADR 0046 §Open Points).

- The empty state of a **Show** filter is "No release matches this filter." with the button **Show All Releases**.
- **Show** applies only to **Releases**. **Downloaded only** uses the release state **Downloaded** or
  **Partly downloaded** (`LibraryItemState.downloaded` or `.partly`).
- When a filter hides a release that the listener adds with **Add Private Feed…**, the filter changes to
  **All releases**. Thus the row shows the message of ADR 0045 item 14 with **Undo**. The review of packet 2 found
  this defect.

## Goal

The Library title row has only the title **Library**, **Select** and one **Sort and View** menu button. The menu holds
the sort, the **Show** filter of **Releases** and the view. **Add Private Feed…** is the last row of **Releases** and
replaces the leading `plus` button.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| List IDs and sorts | reuse | Rainbrook/Core/ListSort.swift | `ListID.sorts` and `defaultView` give item 12. |
| List preferences | extend | Rainbrook/Core/ListPreferences.swift | It also keeps the **Show** entry of **Releases**. |
| Library lists | extend | Rainbrook/Core/LibraryLists.swift | `releases` gets a filter for the **Show** entry. |
| Release state | reuse | Rainbrook/Core/DownloadQueue.swift | `LibraryItemState.release` gives **Downloaded** and **Partly downloaded**. |
| List controls | extend | Rainbrook/ListControls.swift | The three buttons become one **Sort and View** menu. |
| Library view | extend | Rainbrook/LibraryView.swift | The title row, the **Show** filter, the empty state and the last row of **Releases**. |
| Playlists content | extend | Rainbrook/PlaylistsView.swift | It uses the new menu with no **Show** group. |
| Private feed sheet | reuse | Rainbrook/PrivateFeedSheet.swift | **Add Private Feed…** opens it. |
| Private feed words | extend | Rainbrook/Core/PrivateFeedText.swift | The row word **Add Private Feed…**. |
| Accent row | reuse | Rainbrook/StationsSection.swift | **Add Station** is the example of an accent row at the end of a list. |
| Menu model | new | Rainbrook/Core/ListMenu.swift | Searched Rainbrook/Core and musicindex-lib. No model gives the groups of a list menu. |

## Files to read

- ADR 0046 §The Library and §The Sort and View menu. ADR 0045 items 11 to 15. ADR 0044 items 10 to 15.
- `Rainbrook/LibraryView.swift`, `Rainbrook/ListControls.swift`, `Rainbrook/PlaylistsView.swift`,
  `Rainbrook/StationsSection.swift` lines 40 to 56, `Rainbrook/DownloadModel.swift` lines 75 to 90.
- `Rainbrook/Core/ListSort.swift`, `Rainbrook/Core/ListPreferences.swift`, `Rainbrook/Core/LibraryLists.swift`,
  `Rainbrook/Core/PrivateFeedText.swift`, `Rainbrook/Core/DownloadQueue.swift` lines 105 to 195.
- `Tests/RainbrookCoreTests/ListPreferencesTests.swift`, `Tests/RainbrookCoreTests/LibraryListsTests.swift`.

## Steps

1. New `ReleaseShow` enum in Core with `all`, `downloadedOnly`, `privateOnly`, in that sequence. The titles are
   "All releases", "Downloaded only" and "Private feeds only". `all` is the default.
2. New `ListMenu` model in `Rainbrook/Core/ListMenu.swift`. For a `ListID`, it gives the groups in this sequence:
   - **Sort**: the entries of `list.sorts`.
   - **Show**: only for `.releases`, the three entries of `ReleaseShow`.
   - **View**: **Rows** with the symbol `list.bullet`, and **Tiles** with the symbol `square.grid.2x2`.
   Each group has a heading word ("Sort", "Show", "View"). Keep the model free of SwiftUI.
3. `LibraryLists`: a function that filters releases for a `ReleaseShow`. It takes the release state as a closure
   `(LibraryRelease) -> LibraryItemState`, so Core does not need `DownloadModel`. **Downloaded only** keeps
   `.downloaded` and `.partly`. **Private feeds only** keeps `release.isPrivate`.
4. `ListPreferences`: `show(for:)` and `setShow(_:for:)`, with the key pattern of the present sort and view. A list
   with no **Show** group always gives `.all`.
5. `ListControls` becomes one `Menu` with the label `Image(systemName: "arrow.up.arrow.down")` in a 44 by 44 point
   frame. The VoiceOver name is "Sort and View". Each group of `ListMenu` is a `Section` with its heading. A check
   mark shows the current entry of each group. It takes an optional binding of `ReleaseShow`. Delete the separate
   view buttons.
6. `LibraryView` title row:
   - Delete the leading `plus` `ToolbarItem`.
   - The trailing item keeps **Select** and the new menu. Keep the present selection behavior.
7. **Releases**:
   - Apply the stored **Show** entry. Store a change at once, as the sort and the view do.
   - The last row is a `Button` with the word **Add Private Feed…** in the accent color, with a minimum height of
     44 points. It opens the present `PrivateFeedSheet`. It does not show during a selection. It shows also when
     the list is empty.
   - When the **Show** entry is not `.all` and no release shows, the list shows "No release matches this filter."
     and the button **Show All Releases**, which sets `.all`. Then do not show the present empty text.
8. `PlaylistsView`: use the new menu with no **Show** group. **Playlists** keeps no **Select**.
9. `PrivateFeedText`: add `addRow = "Add Private Feed…"`. Keep `addAction` and `sheetTitle` if a live use stays. Else
   delete them. Update the comments that name the `plus` button.

## Acceptance criteria

### Mechanical

- `ListMenuTests`: for `.releases`, `ListMenu` gives the groups **Sort**, **Show** and **View** in that sequence.
  The entries are:
  - **Sort**: Newest, Oldest, A to Z, Z to A.
  - **Show**: All releases, Downloaded only, Private feeds only.
  - **View**: Rows, Tiles.
- `ListMenuTests`: for `.artists`, `.tracks` and `.playlists`, `ListMenu` gives only **Sort** and **View**. The sorts
  of `.artists` start with A to Z.
- `ListMenuTests`: use three releases: one downloaded, one partly downloaded, one private and not downloaded.
  - **Downloaded only** gives the first two.
  - **Private feeds only** gives the third.
  - **All releases** gives the three in the sequence of the sort.
- `ListPreferencesTests`: a stored **Show** entry stays when a new `ListPreferences` reads the same `UserDefaults`.
  With no stored entry, `show(for: .releases)` is `.all`. `show(for: .tracks)` is `.all`.
- `grep -rn '"plus"' Rainbrook/LibraryView.swift` finds nothing.
- `swift test` passes. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

The main session examines these on the simulator. The delegate does not report them as met.

- The Library title row shows only **Select** and the **Sort and View** button (board B2).
- The **Sort and View** menu shows the three groups with check marks (board B3).
- **Releases** ends with **Add Private Feed…** in the accent color (board B2). The row opens the sheet.
- **Downloaded only** with no downloaded release shows the empty state. **Show All Releases** shows all releases
  again.

## Checks

Run `swift test`, then `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` in `~/build/xcode/rainbrook`. Report each
result with its last lines of output. Report each file that you changed, added or deleted.
