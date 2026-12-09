# Browser Task 006: The Fallback Title And The Track GUID Of Lib 43051d6

Status: done.

## Source

- Sender: the orchestrator session, 2026-12-09.
- Record: `~/build/musicindex-research/research_notes/client-apps/rainbrook-port-status.md`
  (musicindex-research `2862824`).
- Model: musicindex-lib `802743d` (`docs/tasks/api-task-008.md`) and `43051d6` (`docs/tasks/api-task-009.md`).

## Owning Records

- musicindex ADR 0122 R-CLIENT-3 item 3: a fallback text has the muted color of the app.
- musicindex ADR 0125 R-VIEW-4 item 2 and ADR 0121 R-IO-1: the feed page model.
- Rainbrook ADR 0044 items 7 and 45: the Library add of one track.

## Goal

1. `scripts/build-musicindex-ffi.sh` uses lib `43051d6`.
2. A public playlist row with no title and no resolved track shows "Track not indexed" in the muted color. The model
   gives this title and `titleIsFallback`.
3. A fallback credit line of a page row also shows in the muted color. The model gives `artistIsFallback`, but the
   page rows at `43e7e2f` do not read it.
4. Each page call sends `.open(kind:feedGuid:trackGuid: nil)`.
5. `LibraryTrackSource` sends the GUID of its track. The model then reads the feed pages and only that track. When
   the view has no row with an item for that GUID, `LibraryTrackSource` throws `unresolvedTrack`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Binding build | extend | scripts/build-musicindex-ffi.sh | `lib_revision` changes to `43051d6`. |
| Page model | reuse | ~/build/musicindex-lib/api/src/feed_page.rs | `titleIsFallback`, `artistIsFallback` and `trackGuid`, through the binding. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | `resolved(kind:feedGuid:trackGuid:)` sends the track GUID. Add `FeedPageRowText` adjacent to the other `FeedPageRow` values. |
| Library track source | extend | Rainbrook/Core/LibraryTrackSource.swift | It gives the track GUID to `resolved`. |
| Row label | extend | Rainbrook/ListControls.swift | `LibraryItemLabel` and `TrackRowLabel` get `titleIsMuted`, the same as `subtitleIsMuted`. |
| Page rows | extend | Rainbrook/BrowserPages.swift | `BrowserTrackRow` reads `FeedPageRowText`. |

## Mechanical Criteria

1. The existing tests pass in `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
2. A test proves that `LibraryTrackSource` sends the track GUID: the fake HTTP client gets the feed request and the
   request of that track only, for a release with three tracks.
3. A test proves that `LibraryTrackSource` throws `unresolvedTrack` when the view has no rows for the GUID.
4. A test proves that `FeedPageRowText` of a row with `titleIsFallback` has `titleIsMuted` set to `true`. The test also
   examines `subtitleIsMuted` for a row with `artistIsFallback`.

## Visual Criteria

1. Rows 33 and 35 of the public playlist `8a9e6834-f8cc-4b85-ac85-2cc718f6d04f` show "Track not indexed" in the
   muted color, in light and dark. The orchestrator examines the screenshots.

## Result

- Mechanical criterion 1: the gate exited 0. 885 core tests passed.
- Criterion 2: `LibraryAddTargetTests.testTrackTargetSendsItsGuidAndReadsOnlyThatTrack`.
- Criterion 3: `LibraryAddTargetTests.testTrackTargetWithNoEntryForItsGuidThrowsUnresolvedTrack`.
- Criterion 4: `FeedPageTests.testFallbackTextHasTheMutedStyle`.
- `LibraryTrackSource.tracks(for:)` sends the GUID of the first item of each feed. The release record does not
  change with the GUID, so the cache of one release for each feed stays correct.
- A second model (gpt-6-astra, high) examined the diff and found no defect.

## Screenshots

The app is at commit `3eaa615`, and the version line in Settings has no "-dirty" mark. Mock answers gave the live
API, feed and image data, because the simulator phone p3 has no internet.

- `docs/reviews/2026-12-09-browser-task-006/light-playlist-not-indexed.png`
- `docs/reviews/2026-12-09-browser-task-006/dark-playlist-not-indexed.png`

Rows 33 and 35 show "Track not indexed". Visual criterion 1 stays open until the orchestrator examines the
screenshots.
