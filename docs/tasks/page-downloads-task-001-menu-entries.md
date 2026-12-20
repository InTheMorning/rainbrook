# Page Downloads Task 001: The Download Entries Of A Release Menu And A Playlist Menu

Owner: musicindex ADR 0153 R-GROUPDL-1 to R-GROUPDL-4 (musicindex commit a1ee175). The crate part is musicindex-lib
c6a4f62. Its rules are in `~/build/musicindex-lib/docs/tasks/api-task-068.md`. The words and the confirmation rule are
open for the operator.

Source: the orchestrator session, 2026-12-20.

Status: done.

## Goal

The ⋯ menu of a release page, a public playlist page and a personal playlist page shows the download entries that
`pageActions` gives. The app gives the download state of each track of the page. **Download** downloads all tracks of
the page, as now. **Remove Downloads** removes the downloads of all tracks of the page, shows the undo pill of ADR 0139
and asks for no confirmation.

The main session already changed `scripts/build-musicindex-ffi.sh` to `lib_revision=c6a4f62` and built
`Vendor/musicindex-ffi`. Do not change the pin.

## Crate Interface (c6a4f62)

- `pageActions(kind:canPlay:hasFunding:trackCount:downloads:)`. `downloads: PageDownloads?` has the default nil.
- `PageDownloads(complete: Bool, states: [LibraryItemState?])`. `complete` is true when the app has each track of the
  page. A nil state is a state that the app does not know.
- `PageActions` has the new fields `downloadWord: String?` and `removeDownloadsWord: String?`.
- `PageMenuItem` has the new case `.removeDownloads`.

## Changes

1. `Rainbrook/Core/`: add one function that makes the `PageDownloads` of a page from its track GUIDs, the count of all
   tracks of the page and a state function, for example
   `pageDownloads(trackGuids: [String], trackCount: Int, state: (String) -> LibraryItemState?) -> PageDownloads`.
   `complete` is `trackGuids.count == trackCount`.
2. `Rainbrook/PageHeaderView.swift`, `PageHeaderMenu`: show `.download` with `downloadWord` and `.removeDownloads`
   with `removeDownloadsWord` of `PageActions`. Do not write these two words in Swift. Give `PageHeaderMenu` the words
   (or the `PageActions`) from each caller.
3. `Rainbrook/PersonalPlaylistPage.swift`: call `pageActions` with `downloads:` from the function of change 1, with
   `downloads.state(trackGuid:library:)` for each row. `.removeDownloads` runs `act(.removeDownload, on: rows)`.
4. `Rainbrook/BrowserPages.swift`: for a release page and a public playlist page, call `pageActions` with
   `downloads:` and use its result in place of `page?.header?.actions`. Keep the other inputs equal to the inputs that
   the crate used for `page.header.actions` (read `api/src/feed_page.rs` in the crate). An artist, publisher or curator
   page keeps its current actions. The track count is the count of tracks of the page. A row with no track item has
   a nil state. `.removeDownloads` runs the existing remove download code on all page rows (`MoreAction.removeDownload`
   through `performLibraryAction`).
5. Remove Downloads must also stop a `Queued` or `Downloading` track (api-task-068 decision 4). Read
   `performLibraryAction` case `.removeDownload` in `Rainbrook/LibraryActions.swift`. If `hasDownload` is false for a
   queued or running track, extend that case so that it also stops these tracks (`DownloadModel.stop` or
   `markForDeletion`, whichever the crate model accepts for a running job). Keep one undo pill.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page menu | extend | Rainbrook/PageHeaderView.swift | `PageHeaderMenu` shows the items of `pageActions`. |
| Library action | extend | Rainbrook/LibraryActions.swift | `performLibraryAction` has the remove download code and its undo pill. |
| Download state | reuse | Rainbrook/DownloadModel.swift | `state(trackGuid:library:)` gives the state of each track. |
| Page menu tests | extend | Tests/RainbrookCoreTests/TrackSectionTests.swift | It already calls `pageActions`. |

## Acceptance Criteria

Mechanical:

1. A test in `Tests/RainbrookCoreTests/` for each place that calls `pageActions` with downloads: a release page, a
   public playlist page and a personal playlist page. Each test makes the input with the function of change 1 and
   checks the menu items and the two words. Include a partly downloaded page (both entries), a page with each track
   downloaded (only the remove entry) and a page where `complete` is false (both entries).
2. A test of the function of change 1: `complete` and the states.
3. Each `switch` on `PageMenuItem` handles `.removeDownloads`.
4. `scripts/check.sh` passes.

Visual (the main session does these on x86sim):

1. The ⋯ menu of a partly downloaded release page shows the crate words of both entries.

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md`, the pin or this task file. Write comments in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.
