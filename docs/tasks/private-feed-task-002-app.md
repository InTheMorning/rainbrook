# Private feed task 002: The app layer of a private feed

- Decision: [ADR 0045](../adr/0045-a-private-feed-in-the-library.md) items 3, 7, 9, 11 to 20. musicindex ADR 0124
  R-PRIVATE-2 to R-PRIVATE-5 in `~/build/musicindex/docs/adr/0124-a-client-app-adds-a-private-feed-by-its-url.md`.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/private-feed-rainbrook-brief.md`,
  §Step 2 items 2 to 7.
- Depends on: [task 001](private-feed-task-001-core.md), commit `5567639`. Use its Core API. Do not make a second
  copy of a Core function in the app layer.

## Goal

The listener adds a private feed from the Library and sees it with the mark "Private". The listener opens its
page, plays it, boosts it and copies its URL. The app refreshes each private feed when the Library opens and on a pull to refresh. The app
makes no index request for a private item.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Private feed Core | reuse | Rainbrook/Core/PrivateFeedLibrary.swift | Task 001: the add, the refresh, `valuePayload` and the keys. |
| Private feed fetch | reuse | Rainbrook/Core/PrivateFeedFetch.swift | Task 001: `PrivateFeedFetcher` and `PrivateFeedHTTP`. |
| Private feed texts | reuse | Rainbrook/Core/PrivateFeedText.swift | Task 001: each shown text and the row text. |
| Index client | extend | Rainbrook/Core/MusicIndexAPI.swift | `MusicIndexClient` refuses a route that holds a `private:` key, as a guard for R-PRIVATE-3 item 4. |
| Browser route | extend | Rainbrook/Core/BrowserRoute.swift | Add the case `privateRelease(feedGuid:title:)`. |
| HTTP adapter | extend | Rainbrook/FollowsModel.swift | `BrowserHTTP` gives the `URLSession` pattern for `PrivateFeedHTTP`. |
| Library model | extend | Rainbrook/LibraryModel.swift | Add, refresh and Undo through `change`. |
| Library screen | extend | Rainbrook/LibraryView.swift | The `plus` button, the sheet, the alert, the refresh and the mark. |
| Row label | extend | Rainbrook/ListControls.swift | `LibraryItemLabel` gets the mark "Private". |
| More sheet | extend | Rainbrook/MoreSheet.swift | Add **Copy RSS URL**. |
| Boost value read | extend | Rainbrook/BoostModel.swift | A private item takes `valuePayload` from Core and reads no index. |
| Release page | extend | Rainbrook/BrowserPages.swift | A private release page from the stored values. |

## Files to read

- `docs/adr/0045-a-private-feed-in-the-library.md` and `docs/tasks/private-feed-task-001-core.md`
- The task 001 files: `Rainbrook/Core/PrivateFeedLibrary.swift`, `PrivateFeedFetch.swift`, `PrivateFeedText.swift`
- `Rainbrook/LibraryView.swift`, `Rainbrook/LibraryModel.swift`, `Rainbrook/ListControls.swift`,
  `Rainbrook/MoreSheet.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/BoostModel.swift` lines 260 to 310,
  `Rainbrook/FollowsModel.swift` lines 100 to 130, `Rainbrook/DownloadModel.swift`, `Rainbrook/RootView.swift`
- `Rainbrook/Core/MusicIndexAPI.swift` (`MusicIndexClient.response`), `Rainbrook/Core/BrowserRoute.swift`

## Files to change

- The files of the table above with the status `extend`.
- New: `Rainbrook/PrivateFeedSheet.swift`, `Rainbrook/URLSessionPrivateFeedHTTP.swift` and
  `Rainbrook/PrivateReleasePage.swift`.
- `Rainbrook.xcodeproj/project.pbxproj`: add the three new app files to the target, as the other app files are.
- Tests: `Tests/RainbrookCoreTests/MusicIndexAPITests.swift` for the guard. Add a test file for each new Core
  function.

## Do not touch

- Each document, `Package.swift`, `Vendor/`, `scripts/`, the three task 001 Core files except for a necessary
  addition, and musicindex-lib.

## What to build

1. **The guard** (R-PRIVATE-3 item 4). `MusicIndexClient` throws `MusicIndexError.privateItem` and sends no request
   when the URL of a route contains `private:`. Add the case. A test proves that the fake HTTP gets no call.
2. **The HTTP adapter.** `URLSessionPrivateFeedHTTP` implements `PrivateFeedHTTP` with `URLSession.shared`. It sends
   the headers of the call, and reads `ETag` and `Last-Modified` from the answer. It sets no cookie and no other
   header.
3. **The model.** `LibraryModel` owns one `PrivateFeedFetcher`.
   - `addPrivateFeed(url:)` calls `add(url:now:)`. On success it adds the release through `change`, so that the
     message "Added NAME to the Library." with **Undo** shows (ADR 0045 item 14). On an error it gives the error to
     the sheet.
   - `refreshPrivateFeeds()` calls `refresh(source:now:)` for each private release, one at a time. It applies each
     outcome with `applying(_:downloadedTrackKeys:)`, with the keys of `DownloadModel`. It saves without a message
     and shows no alert (ADR 0045 item 19). A refresh that removes a track also removes the track from
     `singleTracks` when it is there.
4. **The screen** (ADR 0045 items 11 to 15).
   - The `plus` button in a `ToolbarItem(placement: .topBarLeading)` of `LibrarySegment`, with
     `accessibilityLabel(PrivateFeedText.addAction)` and a 44 point frame. It does not show while
     `selection.isActive`.
   - `PrivateFeedSheet`: a `NavigationStack` with the title `PrivateFeedText.sheetTitle`, **Cancel**, **Add** and one
     `TextField` with the label `PrivateFeedText.urlLabel`. Use `.keyboardType(.URL)`, no autocorrection and no
     capitalization. **Add** is not active while the trimmed text is empty or a fetch runs. A `ProgressView` shows in
     place of **Add** during the fetch. **Cancel** cancels the fetch task and closes the sheet.
   - On success the sheet closes. On an error the sheet stays open with the text, and an alert shows the title
     `PrivateFeedText.alertTitle`, the error text and **OK**.
   - The Library calls `refreshPrivateFeeds()` in a `.task` when it opens. `.refreshable` calls it on each segment,
     and on **Artists** it also keeps the current artist reload.
5. **The rows.** `LibraryItemLabel` gets `var isPrivate = false`. When it is true, the row shows the text
   `PrivateFeedText.rowMark` as a small secondary label after the title line. VoiceOver reads it in the label.
   Each Library release and track row of a private item uses `PrivateFeedText.row` for the second line and sets
   `isPrivate`.
6. **The page** (ADR 0045 item 3). A tap on a private release opens `BrowserRoute.privateRelease`.
   `PrivateReleasePage` reads only `LibraryModel.contents`. It shows the header with the artwork, the title, the
   type word and **Play**, and the track rows. It has no **Follow** and no artist link. A tap on a track plays the
   release from that track. It reads no index.
7. **More** (ADR 0045 item 18). `MoreSheet` gets `var copyURL: String?`. When it is set, **Copy RSS URL** shows
   after **Add to Playlist…** and puts the URL on `UIPasteboard.general`. Set it for a private release, a show and
   a private track.
8. **The boost** (R-PRIVATE-4 item 6). In `startOnDemandPlay`, when `item.feedGuid` has the prefix `private:`, find
   the track in `LibraryModel.contents` and use `valuePayload(playID:)`. Make no index read. A track with no
   destinations has no recipient, as an index item with no value block.
9. Find each other call that reads the index with the feed GUID of a queue item or a Library item. Examples are
   the artwork, the info menu and the support links. Skip a private item there. List each place in the report.

## Acceptance criteria

Mechanical:

1. `MusicIndexAPITests`: a route with a `private:` key throws `privateItem`, and the fake HTTP gets no call.
2. `swift test` passes, and `scripts/check.sh` passes with the iPhone build of xtool.
3. A search of the app files finds no call of `parsePrivateFeed` outside `Rainbrook/Core/PrivateFeedFetch.swift`.

Review, by the main session: no send of the URL, no index request for a private item, no parse code in the app.

Visual, for the operator, open until a person checks them: the visual criteria of ADR 0045 and of the brief.

## Checks

- `swift build` and `swift test` in `~/build/xcode/rainbrook`. Then
  `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`. Do not change `scripts/build-musicindex-ffi.sh`.
- Write each comment in Simplified Technical English: `~/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave each change in the working tree and report the files, the test count and the list of item 9.
- If a decision changes a rule of ADR 0045 or musicindex ADR 0124, stop and report.
