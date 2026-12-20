# Page Downloads Task 002: The Download Entries Of The Private Release Page

Owner: musicindex ADR 0153 R-GROUPDL-1 to R-GROUPDL-4 (musicindex commit a1ee175). The crate part is musicindex-lib
c6a4f62. Page downloads task 001 did the release page of the index and the playlist pages.

Source: the orchestrator session, 2026-12-20.

Status: done.

## Goal

The ⋯ menu of `Rainbrook/PrivateReleasePage.swift` uses `MoreSheet` and not `pageActions`. On x86sim, a partly
downloaded private release with 8 tracks shows "Download" and "Remove Download". It must show the entries and the
words that `pageActions` gives ("Download All" and "Remove All Downloads").

## Changes

1. `Rainbrook/MoreSheet.swift`, `MoreSheet`: add two optional parameters `downloadWord: String? = nil` and
   `removeDownloadsWord: String? = nil`. When a word is not nil, the button shows that word. When it is nil, the
   button keeps its current word. The other callers do not change.
2. `Rainbrook/PrivateReleasePage.swift`: make a `PageActions` with
   `pageActions(kind: .release, canPlay: !tracks.isEmpty, hasFunding: false, trackCount: UInt32(clamping: tracks.count),
   downloads: pageDownloads(trackGuids: tracks.map(\.trackGuid), trackCount: tracks.count) { downloads.state(trackGuid: $0, library: library) })`.
   Use the function `pageDownloads` of `Rainbrook/Core/TrackSection.swift`. Give `MoreSheet`:
   - `canDownload: actions.menu.contains(.download)` and `downloadWord: actions.downloadWord`.
   - `canRemoveDownload: actions.menu.contains(.removeDownloads)` and `removeDownloadsWord: actions.removeDownloadsWord`.
   The remove entry runs `act(.removeDownload, tracks: tracks, wholeRelease: true)`, as now. Do not change the other
   entries of the menu.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| More sheet | extend | Rainbrook/MoreSheet.swift | The private release page shows its menu with `MoreSheet`. |
| Page downloads input | reuse | Rainbrook/Core/TrackSection.swift | `pageDownloads` makes the input of `pageActions`. |

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes.

Visual (the main session does this on x86sim):

1. The ⋯ menu of a partly downloaded private release shows "Download All" and "Remove All Downloads".

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md`, the pin or this task file. Write comments in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.
