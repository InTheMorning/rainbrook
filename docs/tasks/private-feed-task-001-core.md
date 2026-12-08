# Private feed task 001: The Core model, the fetch and the boost value of a private feed

- Decision: [ADR 0045](../adr/0045-a-private-feed-in-the-library.md). musicindex ADR 0124 R-PRIVATE-1 to
  R-PRIVATE-5 in `~/build/musicindex/docs/adr/0124-a-client-app-adds-a-private-feed-by-its-url.md`.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/private-feed-rainbrook-brief.md`,
  §Step 2.
- Depends on: commit `a6c4b47`. It moves the binding to musicindex-lib `16077c6`. `parsePrivateFeed(text:url:)`
  and `itemTypeWord(medium:)` are in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`.
- Task 002 does the app layer after this task. This task changes no file in `Rainbrook/` outside
  `Rainbrook/Core/`.

## Goal

`Rainbrook/Core/` gets each part of a private feed that a Linux host test can reach. These parts are the stored
source, the fetch values and the local keys. They also include the add, the refresh, the fetch, the error texts,
the rows and the boost value. The app layer of task 002 only connects these parts to the screens.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Feed parse | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `parsePrivateFeed` of musicindex ADR 0124 R-PRIVATE-1. The app keeps no parse code. |
| Library store | extend | Rainbrook/Core/LibraryStore.swift | Add the source, the fetch values, the medium and the value blocks. Keep old files readable. |
| Library lists | extend | Rainbrook/Core/LibraryLists.swift | A show is in Releases only. A private item has no Artists row. |
| Library artists | extend | Rainbrook/Core/LibraryArtists.swift | A private item adds no artist row (ADR 0045 item 10). |
| Value play of a track | extend | Rainbrook/Core/MusicIndexAPI.swift | `TrackResponse.valuePlay` gives the pattern. A private track makes a `RelayTrackPlay` from its stored blocks. |
| Boost record | reuse | Rainbrook/Core/BoostRecord.swift | It writes `payload.feedGuid` as `guid`. Do not change it. |
| HTTP fetch with a conditional request | new | Rainbrook/Core/PrivateFeedFetch.swift | Searched Rainbrook on 2026-12-07: no `ETag`, `Last-Modified`, `If-None-Match` or `If-Modified-Since`. Searched musicindex-lib: `musicindex-fetch` uses `reqwest`, which musicindex ADR 0121 R-IO-1 forbids in a client crate. |

## Files to read

- `docs/adr/0045-a-private-feed-in-the-library.md` (all of it) and `docs/adr/0044-the-library-holds-items-downloads-and-personal-playlists.md` items 2 to 9
- `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/LibraryLists.swift`, `Rainbrook/Core/LibraryArtists.swift`,
  `Rainbrook/Core/MusicIndexAPI.swift` (`MusicIndexHTTP`, `TrackResponse.valuePlay`), `Rainbrook/Core/BoostRecord.swift`,
  `Rainbrook/Core/DownloadStore.swift` lines 85 to 95
- In `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`: `PrivateFeed`, `PrivateFeedItem`,
  `PrivateFeedValueBlock`, `PrivateFeedRecipient`, `PrivateFeedError`, `parsePrivateFeed`, `itemTypeWord`,
  `trackCreditLine`, `RelayTrackPlay`, `RelayRoute`, `payableDestination`, `onDemandPayload`
- `~/build/musicindex-lib/feed/cases/private-feed-cases.json`
- `Tests/RainbrookCoreTests/LibraryStoreTests.swift`, `LibraryListsTests.swift`, `BoostRecordTests.swift`, and the
  test resources folder `Tests/RainbrookCoreTests/Vectors/`

## Files to change

- `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/LibraryLists.swift`, `Rainbrook/Core/LibraryArtists.swift`
  when it is necessary for the Artists rule
- New: `Rainbrook/Core/PrivateFeedFetch.swift`, `Rainbrook/Core/PrivateFeedLibrary.swift`,
  `Rainbrook/Core/PrivateFeedText.swift`
- New tests: `Tests/RainbrookCoreTests/PrivateFeedLibraryTests.swift`, `Tests/RainbrookCoreTests/PrivateFeedFetchTests.swift`
- New test resource: `Tests/RainbrookCoreTests/Vectors/private-feed-cases.json`, a byte copy of the file in
  musicindex-lib

## Do not touch

- Each document, each file in `Rainbrook/` outside `Rainbrook/Core/`, `Package.swift`, `Vendor/`, `scripts/`,
  `BoostRecord.swift` and musicindex-lib.

## What to build

The names are a proposal. If an existing type already has one of these names, stop and report.

1. **The source** (ADR 0045 items 1 and 2). `LibraryRelease` and `LibraryTrack` get optional fields. A missing field
   in a stored file decodes as an index item. Add these:
   - `source: LibrarySource?`. `LibrarySource` is `index` or `privateFeed(PrivateFeedSource)`. Nil means index.
   - `PrivateFeedSource` holds `url: String`, `etag: String?`, `lastModified: String?`, `lastFetch: Date?` and
     `lastResult: PrivateFeedFetchResult?` (`added`, `changed`, `notModified`, `failed`) (ADR 0045 item 21).
   - On a private release: `medium: String`, `feedGuid` of the feed as `podcastGuid: String?`, the channel value
     blocks. On a private track: `match: String` (the item `guid`, else the enclosure URL), `podcastGuid: String?`,
     `medium: String`, the item value blocks.
   - A Codable copy of `PrivateFeedValueBlock` and `PrivateFeedRecipient`, because the binding types are not Codable.
2. **The keys** (ADR 0045 items 4 to 6). The `feedGuid` of a private release and of its tracks is
   `"private:" + UUID().uuidString`. The `trackGuid` of each private track is a different `"private:" + UUID`. A
   key holds no data of the feed. Inject the key maker, so that a test gives fixed keys.
3. **The add** (ADR 0045 items 1 to 3, 8 and 9). A function makes a `LibraryRelease` from a `PrivateFeed` and the
   fetch values, and `LibraryContents` adds it. Use these values:
   - The title, or "Untitled feed" when the feed has none. The artist is the feed `author`, or "" .
   - The type word: `releaseTypeWord(medium:releaseKind:nil,trackCount:)` with the medium of the feed. It gives
     "Show" for a medium that is not `music` or `musicL`. `itemTypeWord(medium:)` gives the word of an item, for
     example "Episode". Do not use it for the release.
   - Each item with its title, its `author` as the artist, the enclosure URL as `audioURL`, the image URL, the
     duration and the date.
   - Two private feeds with the same `podcastGuid` give two items. A private item never replaces an index item.
4. **The refresh** (ADR 0045 items 19 and 20). A function takes the stored release, a new `PrivateFeed`, the fetch
   values and the set of downloaded track keys. A track with the same `match` keeps its `trackGuid`. A new item gets
   a new key. An item that left the feed leaves the release, but a track with a downloaded file stays. The order is
   the feed order, then the kept downloaded tracks.
5. **The lists** (ADR 0045 items 8 to 10). `LibraryLists.tracks` gives no episode of a show. A show is a private
   release with a medium that is not `music` or `musicL`. `LibraryLists.releases` gives the show. The Artists model
   gets no row from a private item.
6. **The row text** (musicindex ADR 0124 R-PRIVATE-4). A function gives the row text of a Library release and track:
   the title, the second line and `isPrivate`. A private item gives `isPrivate == true`, and the mark text is
   `PrivateFeedText.rowMark` ("Private"). An episode row uses `trackCreditLine(medium:trackArtist:)`. When it gives
   nil, the second line has no credit. An index item keeps the text of `Rainbrook/LibraryView.swift` lines 294 and 324.
7. **The fetch** (`PrivateFeedFetch.swift`, ADR 0045 items 19 and 21, musicindex ADR 0124 R-PRIVATE-2).
   - A protocol `PrivateFeedHTTP` with one function: a GET of a URL with request headers. It gives the status, the
     `ETag`, the `Last-Modified` value and the body. Task 002 writes the `URLSession` adapter.
   - An actor `PrivateFeedFetcher` with `add(url:now:)` and `refresh(source:now:)`.
   - `add` accepts only an `https` URL. Else it gives the `unreadable` error and sends no request.
   - `refresh` sends no request when `lastFetch` is less than one hour before `now`. Else it sends `If-None-Match`
     with the stored `ETag` and `If-Modified-Since` with the stored `Last-Modified` value. A `304` gives
     `notModified`, and the stored item stays.
   - A `200` gives the body to `parsePrivateFeed(text:url:)`. A body that is not UTF-8 is `unreadable`.
   - `now` is a `Date` that the caller gives.
8. **The error texts** (`PrivateFeedText.swift`). Copy each text from the brief §Screen Words: the alert title
   "Rainbrook cannot add this feed", and the texts of `NoMedium`, `NoAudioEnclosure` and `Unreadable`. A network
   failure or a status other than `200` and `304` gives "Rainbrook cannot reach this address. Check the network
   connection and try again." Also give the sheet texts: "Add Feed by URL…", "Add Feed by URL", "Feed URL", "Add"
   and "Copy RSS URL".
9. **The boost value** (ADR 0045 item 7, musicindex ADR 0124 R-PRIVATE-4 item 6). A function on a private
   `LibraryTrack` gives a `RelayTrackPlay` from the stored item blocks, else from the channel blocks, as
   `TrackResponse.valuePlay` does. `feedGuid` is the `podcastGuid`, or "" when the feed has none. `itemGuid` is the
   item `guid`, or "". Never put a local key or a URL in the play. The crate keeps an empty `feedGuid` in the
   payload. After `onDemandPayload`, set `payload.feedGuid` to nil when it is empty, and `payload.itemGuid` to nil
   when it is empty. Both are optional `var` fields of `RelayValuePayload`.

## Acceptance criteria

All are mechanical. The host tests prove them.

1. A test adds a private item from the case "a feed with the medium music…" of `private-feed-cases.json`, with no
   index data. The release has the source `privateFeed`, the prefix `private:` on each key, and the tracks of the
   case.
2. A test gives the `NoMedium` error for the case with no medium tag, and the contents have no new item.
3. A fetch test with a fake `PrivateFeedHTTP`: the second refresh sends the stored `ETag` and `Last-Modified`
   values. A `304` keeps the item. A refresh less than one hour after the last fetch sends no request.
4. A test of a private track gives a `RelayTrackPlay` with the destinations of its stored blocks. The test needs
   no `MusicIndexClient`.
5. A test makes a boost record from the payload of item 9 with `BoostRecord`. Its JSON text has no `private:` key
   and no part of the feed URL. A feed with no `podcast:guid` gives a record with no `guid`.
6. A test of the row text: a private item gives `isPrivate` and the mark "Private". The case with the medium
   `podcast` gives the type word "Show" and no row in `LibraryLists.tracks`.
7. A test reads a Library file from before this task, and each item is an index item.
8. Two private feeds with the same `podcast:guid`, and an index item with that GUID, give three items.
9. The refresh test: a matched track keeps its key, a left item goes, a left item with a download stays.
10. `swift test` passes in the package.

## Checks

- `swift build` and `swift test` in `~/build/xcode/rainbrook`. They need `Vendor/musicindex-ffi/`, which commit
  `a6c4b47` built. Do not run `scripts/build-musicindex-ffi.sh` again.
- Write each comment in Simplified Technical English: `~/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave each change in the working tree and report the files and the test count. The main session
  reads the diff, runs `scripts/check.sh` and commits.
- If a choice changes a rule of ADR 0045 or musicindex ADR 0124, stop and report.

## Operator choices

- Main session, 2026-12-07, after the first run: the release type word comes from `releaseTypeWord` with the medium,
  and the Swift side sets an empty `feedGuid` and `itemGuid` of the payload to nil. Neither choice changes a rule.
