# Library state icon task 001: One icon gives the Library and download state

- Decision: musicindex ADR 0126 R-LIBRARY-1 to R-LIBRARY-5, in
  `~/build/musicindex/docs/adr/0126-one-icon-gives-the-library-and-download-state.md`.
  [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 15, 16, 51 and 52, as the
  main session changes them in the same commit.
- Source: the brief `~/build/musicindex-research/research_notes/ui-design/library-download-icons-app-brief.md` at
  research commit `e7e1933`.
- Operator choice, 2026-12-08, relayed by the orchestrator session: the plus of "Not in the Library" shows on each
  track row and each release row. When a row has no track data, the app reads the feed first and then adds.

## Goal

A track row, a release row and the release page show one icon for the Library and download state. The icon has the
symbol, the color, the tap and the VoiceOver word of ADR 0126 R-LIBRARY-2 and R-LIBRARY-3. One Core function gives
the state. One Core function gives the items of an add from a row.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Download state | extend | Rainbrook/Core/DownloadQueue.swift | `DownloadDisplay` becomes the seven states. Remove the old type. Do not keep two types. |
| Library add from a row | extend | Rainbrook/Core/LibraryTrackSource.swift | It already reads the feed of a track. Add the target of a row and the read of a release. |
| Release context load | reuse | Rainbrook/Core/BrowserContext.swift | `BrowserContext.load` and `BrowserContext.queueItem` give the release and the track data. |
| Library release and track | reuse | Rainbrook/Core/LibraryStore.swift | `LibraryRelease(feedGuid:context:)` and `LibraryTrack(item:release:)`. |
| Color tokens | extend | Rainbrook/Core/ColorTokens.swift | Add the warning color of musicindex ADR 0068 R-STATUS-1 from `tokens.json`. |
| Download model | extend | Rainbrook/DownloadModel.swift | The progress of each running download, the stop and the retry. |
| Row label | extend | Rainbrook/ListControls.swift | `LibraryItemLabel` shows one state icon with a tap. Remove `InLibraryIcon` and `DownloadStateIcon`. |
| Library action | extend | Rainbrook/LibraryActions.swift | `libraryActionMessage` gives the message of an add from a row. |
| Action message row | reuse | Rainbrook/ActionMessageViews.swift | `ActionMessageRow` and `clearsActionMessage` show the message of an add. |
| Release page | extend | Rainbrook/BrowserPages.swift | `ReleaseLibraryAction` and `BrowserTrackRow` show the state. |

## Files to read

- ADR 0126 and the brief. ADR 0044 items 15, 16, 19, 31 to 33 and 50 to 53.
- `Rainbrook/Core/DownloadQueue.swift`, `Rainbrook/Core/LibraryTrackSource.swift`, `Rainbrook/Core/BrowserContext.swift`,
  `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/ColorTokens.swift`.
- `Rainbrook/DownloadModel.swift`, `Rainbrook/ListControls.swift`, `Rainbrook/LibraryActions.swift`,
  `Rainbrook/ActionMessageViews.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/SearchView.swift`,
  `Rainbrook/LiveView.swift`, `Rainbrook/QueueView.swift`, `Rainbrook/PersonalPlaylistPage.swift`,
  `Rainbrook/LibraryView.swift`, `Rainbrook/SelectionBar.swift`.
- `Tests/RainbrookCoreTests/DownloadQueueTests.swift`, `Tests/RainbrookCoreTests/ItemRowTests.swift`, the token test
  that reads `Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json`, and a test with a fake
  `MusicIndexHTTP` (for example `MusicIndexAPITests.swift`).

## Files to change

- The files of the table above with the status `extend`.
- The screens that show a row with the state: `SearchView.swift`, `LiveView.swift`, `QueueView.swift`,
  `PersonalPlaylistPage.swift`, `LibraryView.swift` and `BrowserPages.swift`.
- New: `Tests/RainbrookCoreTests/LibraryItemStateTests.swift` and `Tests/RainbrookCoreTests/LibraryAddTargetTests.swift`.
- `Tests/RainbrookCoreTests/DownloadQueueTests.swift` and `Tests/RainbrookCoreTests/ItemRowTests.swift`: change the
  tests of the removed names.

## Do not touch

- Each document, `Package.swift`, `Vendor/`, `scripts/` and musicindex-lib.
- The icons of `SelectionBar.swift` (ADR 0126 §What This Record Leaves Open item 1). Change that file only if it uses
  a removed name.
- `Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json`.

## What to build

1. **The state** (R-LIBRARY-1, R-LIBRARY-2, R-LIBRARY-3). In `Rainbrook/Core/DownloadQueue.swift`, replace
   `DownloadDisplay` with `public enum LibraryItemState: Equatable, Sendable`:
   - Cases: `notInLibrary`, `inLibrary`, `queued`, `downloading(fraction: Double)`, `partly(downloaded: Int, of: Int)`,
     `downloaded`, `failed`.
   - `symbol: String?`: `plus.circle`, `checkmark.circle`, `circle.dashed`, nil, nil, `arrow.down.circle.fill`,
     `exclamationmark.circle`. Nil means that the app draws the ring.
   - `colorRole: ColorRole` with the cases `secondary`, `accent` and `warning`: secondary for `notInLibrary`, warning
     for `failed`, accent for each other state.
   - `tap: Tap` with the cases `addToLibrary`, `more`, `stopDownload` and `retryDownload`: add for `notInLibrary`,
     stop for `queued` and `downloading`, retry for `failed`, more for each other state.
   - `word: String`: "Not in Library", "In Library", "Queued", "Downloading, N percent", "N of M downloaded",
     "Downloaded", "Download failed". N is the rounded fraction times 100.
   - `pageWord: String` for the release page: "Add to Library" for `notInLibrary`, "Partly downloaded" for `partly`,
     "Downloading" for `downloading`, and `word` for each other state.
   - `static func track(inLibrary: Bool, hasFile: Bool, job: DownloadJobState?, fraction: Double?)`: `queued` for
     `.queued`, `downloading(fraction ?? 0)` for `.running`, `failed` for `.failed`. With no job: `downloaded` when
     `hasFile`, else `inLibrary` or `notInLibrary`.
   - `static func release(inLibrary: Bool, tracks: [LibraryItemState])`: the first match of this sequence:
     1. A track is `downloading`: `downloading` with the fraction (downloaded tracks + the sum of the fractions of the
        running tracks) / the track count.
     2. A track is `queued`: `queued`.
     3. A track is `failed`: `failed`.
     4. Each track is `downloaded`: `downloaded`. Some tracks are `downloaded`: `partly`.
     5. Else `inLibrary` or `notInLibrary`. A release with no tracks follows this item.
2. **The color.** Add `ColorTokens.warning = Pair(dark: "#ff9f0a", light: "#a05a00")`, from `status.dark.warning` and
   `status.light-icon-and-text.warning` of `tokens.json`. When a test compares `ColorTokens` with `tokens.json`, add
   the pair to it.
3. **The progress.** `DownloadModel` publishes the fraction of each running download from
   `urlSession(_:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:)`. Publish a change only when
   the whole percent changes. An unknown total gives no fraction. Remove the fraction when the job ends.
   `state(trackGuid:)` and `state(release:)` return `LibraryItemState` and read the Library of `LibraryModel` for
   `inLibrary`. Keep the rule that a pending deletion has no download.
4. **The stop and the retry.** `DownloadModel.stop(_ guids: Set<String>)` calls `cancelAndDelete` only for the GUIDs
   with the job state `queued` or `running`. A downloaded file of a release stays. The retry calls `enqueue` with the
   tracks of the row: a failed job starts again, and a track with a file is not enqueued.
5. **The add from a row** (operator choice above). In `Rainbrook/Core/LibraryTrackSource.swift`:
   - `public enum LibraryAddTarget: Sendable` with the cases `release(LibraryRelease)`, `tracks([LibraryTrack])`,
     `releaseFeed(feedGuid: String)` and `track(feedGuid: String, trackGuid: String)`.
   - `public enum LibraryAddItems: Equatable, Sendable` with the cases `release(LibraryRelease)` and
     `tracks([LibraryTrack])`.
   - `public static func items(for target: LibraryAddTarget, client: MusicIndexClient, now: Double) async throws ->
     LibraryAddItems`. The first two cases make no request. `releaseFeed` calls `BrowserContext.load(kind: .album, ...)`
     and `LibraryRelease(feedGuid:context:)`. `track` reads `.feed(guid:)` and `.track(feedGuid:trackGuid:)`, then
     uses `BrowserContext.Release(feed:)`, `BrowserContext.queueItem` and `LibraryTrack(item:release:)`. A release
     that cannot play, or a track that cannot resolve, throws a new error case.
6. **The row.** `LibraryItemLabel` replaces `inLibrary` and `downloadState` with `state: LibraryItemState?` and
   `stateTap: ((LibraryItemState.Tap) -> Void)?`.
   - The label shows one icon in the place of the old icons, in the rows view and in the tiles view. A nil state shows
     no icon (a playlist, a curator or an artist row).
   - The icon is a `Button` with `.buttonStyle(.borderless)` and a 44 point touch target, so that a tap on the icon
     does not open the row. With no `stateTap`, it is an image.
   - `downloading` draws a ring with a stroke of 2 that fills with the fraction, with a small filled square in the
     center. `partly` draws the full ring at rest with no square, and the count "N of M" beside it. The ring does
     not turn. Use the size of the SF Symbols of the other states.
   - The color: `.secondary`, `ColorTokens.accent` or `ColorTokens.warning`.
   - `accessibilityLabel` is `state.word`. Add an `accessibilityHint` for the tap: "Adds to the Library", "Opens More",
     "Stops the download", "Starts the download again".
7. **The wrappers.** `TrackRowLabel` and `ReleaseRowLabel` compute the state with `DownloadModel` and get an
   `addTarget: LibraryAddTarget?`. The tap of each state:
   - `addToLibrary`: one shared `@MainActor` app function in `LibraryActions.swift` calls `LibraryTrackSource.items`,
     then `libraryActionMessage(.addToLibrary, ...)`. It gives the `ActionMessage`, or the failure text "musicindex is
     not available" as the release page gives it today. The plus stays until the add ends. A second tap during the add
     does nothing.
   - `more`: the More sheet of the row, where the screen has one. Where a screen has no More sheet for the row, the
     `more` tap does nothing and the icon is an image.
   - `stopDownload`: `DownloadModel.stop` with the track GUIDs of the row.
   - `retryDownload`: the retry of item 4 with the tracks of the row.
8. **The screens.** Give each row its `addTarget` and its More tap:
   - Search: a track row gives `.track(feedGuid:trackGuid:)` from its target and `trackGuid`. A release row with the
     route `.release` gives `.releaseFeed`.
   - Live (**New from your artists**), artist and curator pages: `.releaseFeed` for a `.release` route.
   - Queue: `.track(feedGuid:trackGuid:)` from the `QueueItem`.
   - Personal playlist page: `.tracks([entry.track])`.
   - Release page: `ReleaseLibraryAction` shows the symbol or the ring and `pageWord`, with the tap of the state.
     `BrowserTrackRow` gives `.tracks` with the `LibraryTrack` of its item and the release of the context.
   - Library: each row is in the Library, so it never shows the plus.
   - A screen that gets an `ActionMessage` or a failure from an add shows it with `ActionMessageRow` at the row, with
     the anchor ID of the row and `clearsActionMessage`, as `BrowserPages.swift` does. Use one shared view modifier
     or function for this. Do not copy the code into each screen.
9. **The tests.**
   - `LibraryItemStateTests`: each of the seven states gives the expected symbol, color role, tap and word. A track in
     the Library with a file gives `downloaded`. The release precedence of item 1, with the fraction.
   - `LibraryAddTargetTests` with a fake `MusicIndexHTTP`: a `.tracks` target makes no request and gives the tracks. A
     `.track(feedGuid:trackGuid:)` target reads the feed and the track and gives one `LibraryTrack` with the release
     data. A `.releaseFeed` target gives a `LibraryRelease`. A failed read throws.
   - Change `testDownloadDisplayPrecedenceAndWords` and the `ItemRowTests` name list to the new names.

## Acceptance criteria

Mechanical:

1. `LibraryItemStateTests` proves the symbol, the color role, the tap and the word of each of the seven states, and
   that an item in the Library with a file gives the one state `downloaded` (brief mechanical criteria 1 and 2).
2. `LibraryAddTargetTests` proves an add from a row with track data and from a row without track data.
3. A search of `Rainbrook/` for `DownloadDisplay`, `InLibraryIcon` and `DownloadStateIcon` finds nothing.
4. `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes with the xtool iPhone build.
5. The report gives the test count before (826) and after, and each changed or deleted test.

Visual, for the operator, open until a person checks them: the visual criteria of the brief and of ADR 0126.

## Checks

- `swift build` and `swift test`. Then `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Write each comment in Simplified Technical English: `~/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave each change in the working tree. Report the files, the tests and the counts.
- If the feed read needs a change in musicindex-lib, or a rule of ADR 0126 does not fit, stop and report.
