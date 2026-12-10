# Cover task 002: The shared loader in the app

- Decision: [ADR 0049](../adr/0049-the-shared-cover-loader.md). ADR 0033 and ADR 0015 §Display do not change.
- Depends on: [cover task 001](cover-task-001-core-store.md).
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not change an ADR, `AGENTS.md`, the README of the ADRs or `docs/architecture/overview.md`.
- The smallest system is iOS 17. `Rainbrook.xcodeproj` finds a new file of `Rainbrook/` itself.

## Goal

Each cover of the lists, the pages, the glow and the player comes from one `ArtworkLoader`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Artwork loader | extend | Rainbrook/ArtworkLoader.swift | It gets the cover path, the side and the disk cache. |
| Cover view | extend | Rainbrook/BrowserPages.swift | `BrowserArtwork` uses the loader and not `AsyncImage`. |
| Cover store | reuse | Rainbrook/Core/CoverStore.swift | Task 001 adds it. |
| Cover value | reuse | Rainbrook/Core/Cover.swift | Task 001 adds it. |
| Shared load | reuse | Rainbrook/Core/CachedLoads.swift | One instance for the player, and one for the list covers and page covers. |
| Cover requests with URLSession | new | Rainbrook/URLSessionCoverHTTP.swift | Searched Rainbrook (`URLSessionPrivateFeedHTTP` has no byte limit and permits only https) and ~/build/musicindex-lib. The byte stream code moves here from `ArtworkLoader`. |

## Steps

1. `URLSessionCoverHTTP` implements `CoverHTTP`. Move `download` and `readBody` from `ArtworkLoader` into it, with
   the 20 s timeout, the two byte checks and the cancellation. It uses one session with no `URLCache` and no cookies,
   and the policy `reloadIgnoringLocalCacheData`. It gives each HTTP status to the caller. A 304 has an empty body.
2. `ArtworkLoader`:
   - `static let shared`. The default argument of `TrackInfoModel` uses it. Delete `HeaderArtworkLoader`.
   - It owns one `CoverStore` (folder `Covers` in `.cachesDirectory`). `isImage` asks ImageIO for the type and a
     minimum of one frame, with no decode.
   - Keep the player path: `CachedLoads(capacity: 8)`, the decode of ADR 0015, `ArtworkPolicy.accepts` and the
     playback log lines.
   - The player function gets a source. Its signature becomes `playbackImage(for: RelayArtwork, source: CoverSource, event:)`. A
     `.url` artwork gets its data from the store with `.playback`, through `CoverRequest.downloadURL`. A `.relay`
     artwork gets its data directly from the HTTP type, with the relay byte limit and no disk. The log tells if the
     data came from the disk: "Artwork from the phone: 18432 KB, decode ok in 0.1 s".
   - Add `func cover(_ request: CoverRequest) async -> UIImage?` for lists, pages and the glow. It uses a second
     `CachedLoads` with a cost limit of 64 MiB, `stopsWithLastCaller` and the cost
     `bytesPerRow * height` of the `CGImage`. The data comes from the store with `.view`. The decode is a thumbnail
     of frame 0 with `CoverSide.decodedLongestEdge`. An EXIF rotation of 90 degrees does not change that edge. The
     decode runs off the actor.
   - When the data does not decode in one of the two paths and the task is not canceled, call `store.remove`. Do not
     call it when `ArtworkPolicy` rejects the format, because a list can show that image.
   - On `UIApplication.didReceiveMemoryWarningNotification`, empty only the second cache.
   - `sample(for: Cover)` uses `cover(_:)` with `CoverSide.glow`.
3. `BrowserArtwork` gets `cover: Cover?` in place of `url: URL?`.
   - It selects the side from its points and `\.displayScale`. With `size == nil`, it measures its width with
     `onGeometryChange` and loads only after it has a width.
   - It loads in `.task(id:)` with the `CoverRequest`. It shows an image only for its present address. A change of
     the side keeps the old image until the new one is there. A canceled load changes nothing.
   - The look does not change: the logo shape before the load, with no cover and after a failure.
4. Replace `artworkURL: URL?` by `cover: Cover?` in `LibraryItemLabel`, `TrackRowLabel`, `ReleaseRowLabel` and
   `PageHeaderView`, and `imageURLs: [URL]` by `covers: [Cover]` in `PageHeaderView` and its glow. Change each caller:
   - A `LibraryRelease`, a `LibraryTrack`, a `LibraryArtistRow` and a `QueueItem` give their own `cover`.
   - A value of the index (search, Live, follows, browser pages) gives `Cover(url, source: .index)`.
   - No view makes a `Cover` from an `artworkURL` of a Library item or from an `imageURL` of a `QueueItem`.
5. `GlowImage` uses `cover(_:)` with `CoverSide.glow`.
6. `TrackInfoModel`: the queue item gives its `cover.source`, the live item gives `.index`, and a relay state, a
   Socket.IO state and the station image give `.relay`.
7. Add to `CoverTests` one test that reads the sources (as `ItemRowTests` does): no file of `Rainbrook/` contains
   `AsyncImage(`. The message names ADR 0049 and `BrowserArtwork`. Adapt `ItemRowTests` only if it needs it.

## Acceptance criteria

Mechanical:

- `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.
- No `AsyncImage(` and one `ArtworkLoader()` in `Rainbrook/`.

Manual checks of the main session:

- ADR 0049 rules 5 to 8 in `ArtworkLoader`.
- The source of each cover in a private feed page, its glow and the player.

Visual. The main session examines screenshots, then a person does:

- The search list, a release page, a grid and the player look as before.
- An animated cover moves in the player.
