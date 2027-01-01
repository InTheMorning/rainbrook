# Library Pin fba6f1e Task 001: Delete Playlist On The Page And The Matched Episode

The Orchestrator session gave this task on 2027-01-01. These rules apply:

- musicindex ADR 0166 R-PAGEHEADER-1 item 3 (the sequence of the page menu)
- musicindex ADR 0180 R-ROWTEXT-4 (the lines of a show in **In your Library** of Search)
- Rainbrook ADR 0044 items 45 to 49 (the red action, the pill and **Undo**)

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page menu | extend | Rainbrook/PageHeaderView.swift | `PageHeaderMenu` draws each item of the crate. |
| Menu glyphs | extend | Rainbrook/Core/PageMenuGlyph.swift | The item uses the glyph value of `RemovalAction.deletePlaylist`. |
| Undo of a playlist | reuse | Rainbrook/Core/ActionMessage.swift | `Undo.playlists` has the page that opens again. |
| Route of a page | extend | Rainbrook/RootView.swift | `openRoute` opens a page in the tab on the screen. |
| Row lines | reuse | Rainbrook/Core/RowLineText.swift | The app draws each line of the crate. |

## Work

1. Set `lib_revision` in `scripts/build-musicindex-ffi.sh` to the full hash of `fba6f1e`.
2. The page of a personal playlist has **Delete Playlist** as the last, red entry of its menu, also with no tracks. The
   entry has only its text. The page closes, and the pill shows **Undo**.
3. **Undo** opens the page again in the tab on the screen. `RootView` does this, because the player can open the page in
   each tab. Before, only the list of the playlists in the Library did it.
4. A show in **In your Library** of Search shows the title of the matched episode as its last line. The app code does not change.

## Acceptance criteria (mechanical)

1. `RowLineTextTests.testLibraryShowGivesTheMatchedEpisodeItsOwnLine` passes.
2. `PageMenuGlyphTests` gives text only for the new item.
3. The UI test `testThePageOfAPlaylistDeletesItAndUndoOpensThePageAgain` passes for a playlist with tracks and for an empty playlist.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual, at the default text size)

1. **Delete Playlist** is red and is the last entry of the menu.
2. A show in **In your Library** of Search shows the matched episode below its other lines.
