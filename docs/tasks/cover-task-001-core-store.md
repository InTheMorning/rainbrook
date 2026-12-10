# Cover task 001: The cover store in Core

- Decision: [ADR 0049](../adr/0049-the-shared-cover-loader.md). ADR 0033 §The shared load does not change.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not change an ADR, `AGENTS.md` or a file outside §Files to change.

## Goal

`Rainbrook/Core/` gets the parts of the shared cover loader that need no Apple framework. Linux tests prove them.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Entry cache | extend | Rainbrook/Core/LRUCache.swift | It gets a cost limit. |
| Shared load | extend | Rainbrook/Core/CachedLoads.swift | It gets a cost limit and an optional stop when the last caller stops. |
| Byte and format rules | reuse | Rainbrook/Core/ArtworkPolicy.swift | `urlMaximumBytes` is the limit of a cover. |
| Cover value and sides | new | Rainbrook/Core/Cover.swift | Searched Rainbrook/Core and ~/build/musicindex-lib. No type holds an image address with its source. |
| Cover store | new | Rainbrook/Core/CoverStore.swift | Searched Rainbrook/Core (DownloadStore keeps audio with no limit and no validation) and ~/build/musicindex-lib. No image disk cache exists. |

## Files to change

- `Rainbrook/Core/LRUCache.swift`, `Rainbrook/Core/CachedLoads.swift`, `Rainbrook/Core/LibraryPlatform.swift`,
  `Rainbrook/Core/PlaybackQueue.swift` (the `cover` property only)
- New: `Rainbrook/Core/Cover.swift`, `Rainbrook/Core/CoverDiskCache.swift`, `Rainbrook/Core/CoverStore.swift`
- Tests: `LRUCacheTests`, `CachedLoadsTests`, new `CoverTests.swift` and `CoverStoreTests.swift`

## Steps

1. `LRUCache`: add `init(capacity: Int, costLimit: Int)` and `insert(_:for:cost:)` and `removeAll()`. The oldest
   entry goes until the two limits are true. A value with a cost above the limit is not stored, and an older value of
   that key goes away. The present API and tests do not change.
2. `CachedLoads`: keep `init(capacity:)` and its behavior. Add
   `init(capacity: Int, costLimit: Int, stopsWithLastCaller: Bool, cost: @escaping @Sendable (Value) -> Int)` and
   `removeAll()` (it empties the cache only, and running loads continue).
   - Add a parameter `keepsRunning: Bool = false` to `value(for:...)`. With `stopsWithLastCaller`, a canceled caller
     gets nil immediately. When the last caller stopped and no caller had `keepsRunning`, the load task is canceled
     and the key is free. A caller with `keepsRunning` is not removed by its cancellation and gets the result.
   - After a canceled load, a new request for that key starts a new load. The end of the old task must not change the
     entry of the new load. Identify each load with a number.
   - A caller that is canceled before it enters must not start a load, except with `keepsRunning` or in the old mode.
   - The result of a canceled load never goes into the cache.
3. `Cover.swift`:
   - `enum CoverSource: Sendable, Hashable { case index, privateFeed, relay }`.
   - `struct Cover: Sendable, Hashable { let url: URL; let source: CoverSource }` with
     `init?(_ url: URL?, source: CoverSource)` that gives nil for a nil URL.
   - `LibraryRelease.cover`, `LibraryTrack.cover` (source from `isPrivate`), `LibraryArtistRow.cover` (index) and
     `QueueItem.cover` (private feed when `feedGuid` or `trackGuid` starts with `private:`, else index).
   - `enum CoverSide` with `all = [192, 512, 768, 1024]`, `glow = 192`, `side(forPixels: Double) -> Int` (the next
     larger one, or 1,024) and `decodedLongestEdge(width: Int, height: Int, side: Int) -> Int`: the longest edge that
     makes the shorter edge equal to `side`, with a maximum of 1,024 and of the original longest edge. For a square it
     gives `min(side, width)`. For a width or a height of 0 or less it gives `side`.
   - `struct CoverRequest: Sendable, Hashable { let cover: Cover; let side: Int }` with `var downloadURL: URL`. It is
     the one location of the app that selects the address (ADR 0049 rule 2).
4. `CoverDiskCache` (a struct or final class that only the `CoverStore` actor owns, or an actor):
   - `init(folder: URL, maximumBytes: Int = 200_000_000)`. It uses `Foundation` only.
   - One entry has a data file and a small JSON file: the address, the `ETag`, the `Last-Modified` value and the time
     of the last check. The two files count for the limit.
   - The file name is a stable 128-bit FNV-1a hash of the address, as two 64-bit values with different offset bases,
     in hexadecimal. The read compares the stored address with the asked address. A difference is a miss.
   - The order of use survives a new start: set the modification date of the data file at each read. Keep the index
     in memory after the first folder read, so a read does not list the folder.
   - The total is at or below the limit after each write. Remove the oldest use first. Do not write an item that is
     larger than the limit. Remove a data file or a JSON file that has no partner at the first folder read.
   - A missing folder, or a file that the system removed, is a miss and not an error. The next write makes the folder.
5. `CoverStore` (actor):
   - `protocol CoverHTTP: Sendable { func get(_ url: URL, headers: [String: String], maximumBytes: Int) async throws
     -> CoverHTTPResponse }`. The response has `status`, `etag`, `lastModified`, `cacheControl` and `body: Data`.
     A body that is too large throws.
   - `init(disk: CoverDiskCache, http: any CoverHTTP, maximumLoads: Int = 6, isImage: @escaping @Sendable (Data) ->
     Bool, now: @escaping @Sendable () -> Date = { Date() })`.
   - `enum Use: Sendable { case view, playback }`.
   - `struct CoverFile: Sendable { let data: Data; let cameFromDisk: Bool }`.
   - `func file(for url: URL, use: Use) async -> CoverFile?`, with this order: the disk, or one shared download.
   - Use `CachedLoads` with capacity 0 and `stopsWithLastCaller` for the shared download. `.playback` uses
     `keepsRunning`.
   - A download accepts the status 200, a body of a maximum of `ArtworkPolicy.urlMaximumBytes` bytes and data for
     which `isImage` is true. It then writes the disk entry, except when `Cache-Control` has `no-store` (compare the
     directives without case). With `no-store`, an old disk entry for the address goes away.
   - A disk entry older than 7 days comes back immediately. One request to the host starts in the background, with
     `If-None-Match` or `If-Modified-Since`. Status 304 sets the check time. Status 200 replaces the entry. Each other
     result keeps the entry, and the app does not ask for that address again before one hour passed. A maximum of one
     check runs for one address.
   - A maximum of `maximumLoads` `.view` downloads and checks run at the same time. The other ones wait in order. A
     canceled one leaves the line and starts no request. A `.playback` download does not use a place. When
     `.playback` joins a `.view` download that waits, that download starts immediately. It then holds no place.
   - `func remove(_ url: URL)` removes the disk entry. The loader calls it when the data does not decode.

## Acceptance criteria

Mechanical. Each one is a test on Linux with a test double for `CoverHTTP` and a temporary folder:

- A1: a second `CoverStore` on the same folder gives the cover with no request.
- A2: a response with no `Cache-Control` goes to the disk. One with `no-store` (also `No-Store, private`) does not.
- A3: 48 points at scale 3 select 192. A 1400 x 1400 original then gives a longest edge of 192. 2800 x 1400 gives
  384. 160 points at scale 3 select 512.
- A4: two requests at the same time give one request to the host. The same for one `.view` and one `.playback`.
- A5: after each of many writes, the files in the folder have a total at or below the limit, and the oldest use went
  first, also after a new start.
- A6: the cover of each release, track and queue item from a parsed private feed has the source `privateFeed`. Items
  of the index have `index`.
- A7: a failed load gives nil, and the next request asks the host again. Data for which `isImage` is false is a
  failed load and is not on the disk.
- The 7 day check: 7 days minus 1 s gives no request, 7 days gives the old data and one request with the validator.
  304, 200 and an error each have a test.
- The stop: one of two canceled callers does not stop the request. The last one does. A canceled waiting request
  sends nothing. A canceled `.playback` caller does not stop the request.
- The limit: 10 `.view` requests give a maximum of 6 at the same time, and all 10 end. A `.playback` request starts
  while 6 run, also when it joins one that waits.
- All present `CachedLoadsTests` pass without a change.
- Tests use no fixed sleep for synchronization. Use gates as in `CachedLoadsTests`.

## Checks

- `swift test` of this package does not compile in the sandbox on its own. Run `scripts/build-musicindex-ffi.sh`
  first if `Vendor/` is missing. Then run `swift test --filter 'Cover|CachedLoads|LRUCache'`, and `swift test`.
