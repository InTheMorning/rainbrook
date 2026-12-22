# Cover copies task 001: Load the copies from the image cache

- Decision: musicindex ADR 0161 R-COVER-1 and R-COVER-11 (`~/build/musicindex/docs/adr/`), and
  [ADR 0049](../adr/0049-the-shared-cover-loader.md) items 1, 2, 6 and 19 to 25.
- Source: `research_notes/performance/cover-copies-app-brief.md` of `../musicindex-research`, at commit `668dcf9`.
  The operator approved the work on 2026-12-21 (through the orchestrator session).

## Goal

A cover with the source "index" loads as a WebP copy of 192 or 512 pixels from the image cache of the node. A private
feed and a relay image never cause a request to the image cache. A copy that fails gives the original.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Copy address | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `coverAddress(base:coverUrl:side:)` of the binding. Write no hash in Swift. |
| Cover and request | extend | Rainbrook/Core/Cover.swift | Add the exact address text, the kind (original or copy) and the copy address. |
| Cover downloads | extend | Rainbrook/Core/CoverStore.swift | Add the copy load, the time limit and the failure rules. |
| Cover formats | extend | Rainbrook/Core/ArtworkPolicy.swift | Add WebP for a copy only. |
| Decode and memory cache | extend | Rainbrook/ArtworkLoader.swift | Load the copy, then the original. Read the WebP frame delays. |
| Node services | extend | Rainbrook/Core/NodeSettingsModel.swift | Give each change of `services.imageCache` to the loader. |
| Player images | extend | Rainbrook/TrackInfoModel.swift | Show the copy, then the original. |
| Animated view | reuse | Rainbrook/Artwork.swift | `AnimatedArtwork` plays the frames. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | Add an animated WebP copy with no original. |

## Files to read

- `docs/adr/0049-the-shared-cover-loader.md`, `docs/adr/0055-covers-from-memory-and-animated-covers.md`.
- Each file of the table, `Tests/RainbrookCoreTests/CoverStoreTests.swift`, `CoverTests.swift`,
  `ArtworkPolicyTests.swift`, `EntityArtworkTests.swift`, `NodeSettingsModelTests.swift` and the UI test that uses
  `-RainbrookUITestAnimatedCover`.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Do not touch

- Each document except §Result of this file. `Package.swift`, `Vendor/`, `scripts/`, `AGENTS.md`.
- Do not commit, push or stage. Do not put a fixed service host in `Rainbrook/`.

## What to build

1. **The exact text.** `Cover` gets `address: String`, the unchanged text, next to `url` and `source`. Replace
   `init(_ url: URL?, source:)` with `init?(_ address: String?, source:)`. `url` comes from the text without white
   space at its two ends, and the initializer gives nil when that text is no URL. Do not keep an initializer that
   takes a `URL`, because `absoluteString` can differ from the text of the index.
   - Give each caller the text that the binding gives (`row.imageUrl`, `artworkUrl` and so on). Do not go through
     `URL`. This includes `PageLink`, `imageURLs` of `BrowserPages`, `EntityArtworkInput` (own image, candidates,
     `namedArtist`) and `LibraryTrack.queueItem`, which must copy the text of `artworkUrl` into `imageUrl`.
   - Delete each `imageURL` and `artworkURL` property that nothing uses after that change.
2. **The sources.** Examine each `Cover(` call. An item that can come from a private feed must give `.privateFeed`.
   `LibraryShowRow.cover` always gives `.index` now. Use `isPrivateKey(key: feedGuid)` there.
3. **The request.** `CoverRequest` gets a kind: `original` (the default) or `copy`. A `copy` member gives the copy
   request of the same cover with the side 192 for a side of 192 or less, else 512, and nil when the source is not
   `.index`. `downloadURL(imageCache:)` replaces `downloadURL`. For an original, it gives `cover.url`. For a copy, it
   calls `coverAddress` with `cover.address`, and gives nil with no base, with an error or with a source that is not
   `.index`.
4. **The policy.** `ArtworkFormat` gets `webp` (`RIFF`, 4 bytes, `WEBP`). `accepts(_:for:)` still refuses WebP for a
   relay image and for a URL original. A new function accepts only WebP for a copy, with `urlMaximumBytes`.
5. **The store.** `CoverStore` gets:
   - `nonisolated func setImageCache(_ base: String?)`, with a lock, so the first view already has the base.
   - `func copy(for request: CoverRequest, use: Use) async -> CoverFile?`. It reads the disk cache first, then starts
     or joins the download. It gives nil when the caller must load the original.
   - The accept rule of a copy: status 200, item 4 and `isImage`. This applies to a download and to a check of an old
     file. The check of an old copy obeys the pause below.
   - A limit of 2 seconds from the start of the HTTP request. After it, `copy` gives nil, the download releases its
     place in the limit of 6 and continues to the disk cache. A caller that comes later while that download runs gets
     nil immediately. A playback caller has the same limit. Inject the wait, so a test does not sleep.
   - After a 404, no request for that copy address for one hour (`now`).
   - After three connection errors in sequence, no request to the image cache for five minutes. A connection error is
     an error of `http.get` with no HTTP answer. A cancellation and `dataLengthExceedsMaximum` do not count. An answer
     with a status sets the count to zero. After the five minutes, the count starts at zero.
   - Keep one download path. Do not copy `download`, `fetch` or `check` for copies.
6. **The loader.** `ArtworkLoader.cover` loads the copy request through `viewLoads`, then the original request when
   the copy gives nil. The two requests are different keys. A copy that does not decode leaves the disk cache, and the
   original loads. `cachedCover` reads the copy key, then the original key. `latestCachedCover` finds the two kinds.
   A cancelled caller must not start the original. A nonisolated `setImageCache` calls the store.
   - `frameDelay` also reads the WebP delays (`kCGImagePropertyWebPDictionary`,
     `kCGImagePropertyWebPUnclampedDelayTime`, `kCGImagePropertyWebPDelayTime`).
   - A new function gives the player the decoded copy of 512 pixels for a `Cover`, with the player decode. It gives
     nil when the source is not `.index`, when the copy does not load, or when the original is in the memory cache of
     the player or in the disk cache. It never loads the original.
7. **The player.** `loadLiveItemImage` and `loadQueueArtwork` show the copy, then load the original with
   `playbackImage`. When the original gives nil, the copy stays. Put the sequence in one shared function. Do not show
   a result for an older item. The relay and station loads do not change.
8. **The base.** `NodeSettingsModel` gets a callback for the image cache address. The app sets it, and gives the
   stored value, in `FollowsModel.init` before a view loads a cover. Each saved change, a reset and the start read
   give the new value. A change of only the image cache also gives it.
9. **The UI test.** A new launch argument stores an animated release whose original is not in the cache. It stores the
   image cache override `https://images.invalid/art` in the node settings, and an animated WebP copy of 192 and 512 in
   the cover cache at the address of `coverAddress`. ImageIO cannot write WebP, so make a small WebP of two frames with
   Python PIL and put its base64 text in the source. Add a UI test that finds the animated view in the row, the page
   header and the player, as the present test does. Share its steps with the present test. Do not run the UI test.

## Acceptance criteria

Mechanical, each with a test in `Tests/RainbrookCoreTests/`:

- M1. An index cover requests the address of `coverAddress` with the base of the node.
- M2. A private cover and a relay cover give no copy request and no copy address.
- M3. A side of 192 or less gives the copy of 192. Each larger side gives the copy of 512.
- M4. A 404 gives nil, and no second request for that copy in one hour. After one hour, the store asks again.
- M5. A copy that does not arrive in 2 seconds gives nil and releases its place. A late copy goes to the disk cache.
- M6. Three connection errors in sequence give no copy request for five minutes. An answer between errors resets the
  count.
- M7. With no image cache address, there is no copy request. A changed setting changes the base.
- M8. The policy accepts a still and an animated WebP as a copy, and refuses WebP for a URL original and a relay image.
  The UI test of item 9 proves the frames.
- M9. The text that goes into `coverAddress` is equal to the text of the index, also with a space and with a non-ASCII
  character. Test `Cover`, `LibraryTrack.queueItem` and `EntityArtworkInput`.
- `swift test` passes. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

Visual, for a person. These gates stay open:

- V1. The lists and the grids show covers with no visible quality loss against the originals.
- V2. A release with an animated cover moves in a row, the page header and the player.
- V3. With the phone offline from the image cache only, the covers still load from the originals.

## Result

- `scripts/check.sh` passed in the main session on 2026-12-21. `swift test` ran 664 tests with no failure.
- An independent review found these defects, and the main session corrected them:
  - A slow check of a copy left the limit of 2 checks (ADR 0049 item 10).
  - The player did not show the copy when the original on the phone had a format that the player refuses.
  - Two cover addresses that differ only in their Unicode form had one entry in the memory of the player.
  - A view with no width did not use the last decoded cover (ADR 0055 item 11).
- Two of these corrections have a test in `CoverStoreTests`: the limit of checks and the format of the player. The other
  two are in `ArtworkLoader`, and a Linux test cannot use UIKit.
- Operator choice: none. The review also found an old race. A view that stops can still start a download that goes to the
  disk cache. This task did not change it.
- Measurement with `curl` on 2026-12-21, for the covers of the 20 newest music releases: the originals had 11,970,872
  bytes and the copies of 192 pixels had 166,164 bytes. This is not a measurement in the app.
- Animated cover of the check: the release "Disco Swag - The Album". The original GIF has 5,005,699 bytes. Its copy of 192
  pixels has 590,676 bytes and 41 frames.
- `CoverDisplayUITests` passed on the x86sim device `uitest` with the fidelity "high": the animated copy plays in a row, in
  the page header and in the player. The first run stopped with a time limit error of the accessibility audit while the
  full gate used the computer. The second run had no code change and passed.
- Open: V1 to V3. A person must do these checks on an iPhone.
