# Cover task 003: Covers from memory in the first frame, and animated covers

Status: done.

- Decision: [ADR 0055](../adr/0055-covers-from-memory-and-animated-covers.md). Also
  [ADR 0049](../adr/0049-the-shared-cover-loader.md).
- Source: `~/build/musicindex-research/research_notes/performance/cover-display-app-brief.md`, parts A and B.
- Implementer: ChatGPT through `/etc/aiwrap-gpt`. Do not commit. The main session reviews the diff and commits.

## Goal

1. A cover in the memory cache shows in the first frame of a new view (ADR 0055 items 10 to 12).
2. A download that started continues to the disk cache after its last view goes away. Only the decode stops
   (ADR 0055 item 14).
3. An animated cover moves in the list rows, the grid cells, the page header and the player. It does not move with
   Reduce Motion or Low Power Mode (ADR 0055 items 6, 15 to 17).

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Shared load and memory cache | extend | `Rainbrook/Core/CachedLoads.swift` | It has the memory cache of the view covers. Give it a cache that a caller can read synchronously. |
| Cache with a cost limit | reuse | `Rainbrook/Core/LRUCache.swift` | The capacity and the cost limit. Put it behind a lock. Do not copy it. |
| Cover store | extend | `Rainbrook/Core/CoverStore.swift` | The disk cache, the limit of 6 and the download. |
| Cover loader | extend | `Rainbrook/ArtworkLoader.swift` | The decode and the GIF frame plan. |
| Frame plan | reuse | `Rainbrook/Core/ArtworkFrames.swift` | The frame selection, the delays and the memory limit. |
| Cover view | extend | `Rainbrook/Artwork.swift` | `ArtworkImage` shows each list, grid and page cover. |
| Animated view | extend | `Rainbrook/PlayerView.swift` | Move `AnimatedArtwork` to `Rainbrook/Artwork.swift` and use it from the player and `ArtworkImage`. Do not copy it. |
| UI test data | extend | `Rainbrook/Core/UITestLaunchData.swift` | It puts test covers in the cover cache. Add one animated GIF cover. |

## Work

### Part A: the memory read before the first frame

1. Make the memory cache of `CachedLoads` readable synchronously from each thread. For example, put the `LRUCache`
   in a `final class` that is `Sendable` and has a lock (`NSLock` or `Mutex`). Add a `nonisolated` method, for
   example `cachedValue(for:)`, that reads the cache. The actor API and its behavior do not change.
2. Add a synchronous read to `ArtworkLoader`, for example `nonisolated func cachedCover(_ request: CoverRequest) ->
   UIImage?`. Also keep the last decoded image for each `Cover` (ADR 0055 item 11), for a view with no fixed width.
   This index uses no second copy of the image: it keeps the `CoverRequest` key, and the read goes through the one
   cache.
3. In `ArtworkImage`, the body shows the image in this order: the loaded image of the same cover, else the
   synchronous read of the request, else (when the width is not known) the last decoded image of the same `Cover`,
   else the placeholder. The `.task(id: request)` stays for a cover that is not in memory.
4. The view keeps its last image while the width changes (ADR 0055 item 12). Keep this behavior.
5. In `CoverStore.download`, the download that has a place in the limit runs in an unstructured `Task`, so the
   cancel of the caller does not stop it. That task stores the file and then releases the place. A download that
   waits for a place still stops when its caller stops. The caller still gets nil when it is canceled.
   The decode in `ArtworkLoader.cover` still stops with its last caller.

### Part B: animated covers

6. `ArtworkLoader.decodeCover` gives an animated image when ImageIO gives two or more frames. Find this from the
   bytes (`CGImageSourceGetCount`), not from the URL or the type. Each frame has the side of the request, and a
   maximum of `ArtworkFrames.animatedMaximumSide` on the longest side. Use `ArtworkFrames.plan` for the frames and
   the delays. Read the delay from the GIF dictionary. Do not add WebP to `ArtworkPolicy`.
7. The cost of an image in the view cache is the sum of the bytes of all its frames.
8. Add a function in `RainbrookCore`, for example `ArtworkMotion.animates(frameCount:reduceMotion:lowPower:) ->
   Bool`. It gives true only for two or more frames, with Reduce Motion off and Low Power Mode off.
9. Move `AnimatedArtwork` from `PlayerView.swift` to `Artwork.swift` with its comment and the `animationImages`
   rule (ADR 0055 item 16). It shows the first frame when it must not animate. Use it in the player and in
   `ArtworkImage`. Read Reduce Motion from `@Environment(\.accessibilityReduceMotion)`, and Low Power Mode from
   `ProcessInfo.processInfo.isLowPowerModeEnabled` with `NSProcessInfoPowerStateDidChange`.
10. Now Playing keeps the first frame. Do not change it.

### Tests

11. Add `Tests/RainbrookCoreTests/CoverMemoryTests.swift` (or extend `CachedLoadsTests`): the synchronous read gives
    a value after the load ends, gives nil before, obeys the cost limit, and is empty after `removeAll`.
12. Extend `CoverStoreTests`: a download that started and whose last caller stops puts its file in the disk cache.
    A download that waits in the limit and whose caller stops does not call the network. The limit of 6 stays.
13. Add `Tests/RainbrookCoreTests/ArtworkMotionTests.swift` for item 8.
14. Add one animated GIF cover to the UI test data. Make it in code with ImageIO (two frames of different colors),
    and store it in the cover cache in the same way as `wideCover`. Give it to one test release, for example
    "Animated Cover".
15. Add a UI test, for example `UITests/RainbrookUITests/CoverDisplayUITests.swift`:
    - Open the Library, open a release with a cover, go back, and open it again. Immediately after the tap, the
      cover image shows in the page header (the first screenshot or query after the push).
    - The release with the animated cover gives an animated image view in its row and its page header. Give
      `AnimatedArtwork` an accessibility identifier such as `animatedArtwork`, and keep the image hidden from
      VoiceOver as now.

## Limits

- Do not change `scripts/check.sh`, the ADRs, `AGENTS.md` or `README.md`. The main session owns them.
- Keep the rules of ADR 0049: the byte limits, the format checks, the source of each cover and the private feed rule.
- Write comments and prose in ASD-STE100 (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put a build of more than 100 MB in `.build/`. Delete your temporary files.
- Do not commit. Do not push.

## Checks

- `cd /home/citizen/build/xcode/rainbrook && PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`
  passes. Give the number of tests.

## Acceptance Criteria

Mechanical:

- A1. `CoverMemoryTests` proves the synchronous read. The UI test of item 15 proves the first frame in x86sim.
- A2. `CoverStoreTests` proves that a started download puts its file in the disk cache after its caller stops.
- A3. The UI test of item 15 finds `animatedArtwork` in a row and in the page header of the animated release.
- A4. `ArtworkMotionTests` proves the still image with Reduce Motion or Low Power Mode.
- A5. `scripts/check.sh` passes.

Visual (the main session and a person): V1 to V3 of the brief.

## Result

- The cover view reads the memory cache before it shows the first frame.
- The Library release header uses the saved cover while it waits for the index.
- A started download counts against the limit until it finishes. It saves the file when the disk cache rules permit it.
- The rows, tiles, page headers and player use the same animation view. The view obeys the system settings for movement and power.
- `scripts/check.sh` passed. The host ran 619 tests with no failures.
- One x86sim UI test passed. It found the animated cover in the row, the reopened release header and the player.
- The UI test audit counts the same artist contrast issue when x86sim reports it with or without an element.
- The visual checks remain open for a person on an iPhone.
