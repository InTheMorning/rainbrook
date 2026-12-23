# ADR 0055: Covers from memory and animated covers

- Status: accepted
- Date: 2026-12-20
- Supersedes: [ADR 0015](../archive/adr/0015-artwork-from-url-and-animated-gif.md). This record restates each live
  rule of ADR 0015, with the changes of ADR 0049 to it.
- Changes: [ADR 0049](0049-the-shared-cover-loader.md) items 5, 7 and 16.
- Operator choices, 2026-12-20 (through the orchestrator session): an animated cover moves in the large player, the
  page header and the visible list rows and grid cells. Send step 1 of the cover display plan to the app now.
- Revised: 2026-12-21. Items 2 and 7 give the format and the delay of a copy (musicindex ADR 0161 R-COVER-11 item 7).
- Revised: 2026-12-23. Item 15 permits a still copy of a heavy animated cover in the page header, the rows and the
  grid cells (operator choice of 2026-12-23, through the orchestrator session, musicindex ADR 0161 R-COVER-11
  item 8).
- Class: situational. Supersede this record when the artwork source, the image formats, the memory cache or the
  display of an animation changes.
- Source: `research_notes/performance/cover-display-app-brief.md` of `../musicindex-research`, at commit `d980e2d`.
- Related:
  - [ADR 0008](0008-relay-display-metadata.md) §Artwork: the relay images.
  - [ADR 0033](0033-early-artwork-download.md): the early download of a player image.
  - [ADR 0006](0006-audio-session-off-main-thread.md): blocking work stays off the main thread.

## Context

ADR 0015 animated a GIF only in the large player. Lists and pages showed the first frame (ADR 0049 item 5).

A row that comes back into view is a new view. The view started with no image and read the memory cache in a task
after the first frame. Thus the logo shape showed for one frame or more, also when the decoded cover was in memory.

When the last view of a list cover went away, the download stopped (ADR 0049 item 16). A fast scroll thus stopped
many downloads, and the next view of the same row started each download again.

## Decision

### Relay images

1. No change. A relay image (`sha256` and `mime`) must be JPEG or PNG and a maximum of 524,288 bytes.

### Images from a URL

2. The player accepts JPEG, PNG and GIF. Lists and pages accept each format that ImageIO decodes (ADR 0049
   item 6). The app finds the format from the first bytes, not from the header or the URL.
   - These formats are for an original. A copy (ADR 0049 §The copies) must be WebP, still or animated. WebP starts
     with `RIFF`, 4 bytes of size, then `WEBP`.
   - JPEG starts with `FF D8 FF`. PNG starts with `89 50 4E 47 0D 0A 1A 0A`. GIF starts with `GIF87a` or `GIF89a`.
3. The download limit is 41,943,040 bytes (40 MiB).
   - A `Content-Length` larger than the limit stops the download before the body.
   - The app reads the body as a stream, and stops when it gets more bytes than the limit. Then there is no image.

### The decode

4. The app decodes with ImageIO, in `ArtworkLoader`, off the main thread.
5. A still image, and an image with one frame:
   - In the player, the longest side is a maximum of 1,024 pixels.
   - In a list or a page, the side of ADR 0049 items 3 and 4 applies.
6. An animated image is an image with two or more frames. The decode finds this from the bytes, through ImageIO,
   not from the URL. Each place decodes the frames at its own side:
   - In the player, each frame has a maximum of 400 pixels on the longest side.
   - In a list or a page, each frame has the side of ADR 0049 items 3 and 4. The longest side is a maximum of 400
     pixels.
7. In a GIF and in a WebP, the delay of a frame is its unclamped delay, else its delay. A delay of less than 0.02 seconds becomes 0.1
   seconds, as browsers do.
8. The decoded frames of one image together use a maximum of 50,331,648 bytes (48 MiB), at 4 bytes for each pixel.
   If all frames do not fit, the app keeps frames at regular steps. The delay of a dropped frame goes to the kept
   frame before it, so the full play time stays the same. `ArtworkFrames` in `RainbrookCore` makes this plan.
9. A decode failure gives no image, and the placeholder stays.

### The memory caches

10. Decoded list covers and page covers use one memory cache of 64 MiB. The cost of an animated cover is the sum of
    its frames. The app empties the cache when the system has low memory.
11. A view reads this cache synchronously before its first frame. A cover in the cache shows in the first frame of a
    new view, with no logo shape before it. A view with no fixed width uses the last decoded cover of the same
    `Cover` until it knows its width.
12. A view keeps its last image while its width changes, until the image for the new side is ready.
13. The player images keep the cache of ADR 0033: 8 images, keyed by the SHA-256 or the URL.

### The downloads

14. When the last view that needs a list cover or a page cover goes away, the decode stops. A download that started
    continues, and puts its file in the disk cache. A download that waits for a place in the limit of 6 does not
    start. The limit of 6 counts each download that runs, also one with no view.

### The display

15. An animated cover moves in the large player, the page header, and each list row and grid cell that is visible.
    When the copy of a heavy animated cover is still (musicindex ADR 0161 R-COVER-2 item 6), the page header, the row
    and the grid cell show the still copy. The app does not load the original there to show the animation. The large
    player still loads the original, so the cover moves there.
16. The animated view plays the frames with `animationImages`. It never puts an animated `UIImage` in `image`.
    With an animated `image`, a layout change from the keyboard made UIKit stop the app on 2026-10-07
    (`-[UIImageView _setImageViewContentsForAnimatedImage:]`, a nil frame).
17. The first frame shows, with no animation, when Reduce Motion is on or Low Power Mode is on. The view changes
    when the setting changes.
18. Now Playing gets the first frame, because the lock screen and the car show a still image.

## Alternatives Considered

- **Keep the first frame in lists and pages.** Simpler, and it uses less memory. The operator wants the animation in
  the visible rows.
- **Stop each download with its last view.** A fast scroll then downloads the same cover again and again.
- **Start each waiting download also with no view.** A fast scroll through a long list then puts hundreds of
  downloads in the queue before the covers that the person sees.
- **A second memory cache for the synchronous read.** It keeps each decoded image two times. One cache with a lock
  keeps it one time.

## Consequences

- A row that comes back into view shows its cover in the first frame.
- A visible animated cover uses more memory than its first frame. The cache of 64 MiB can thus keep fewer covers.
- `animationImages` shows each frame for the same time. The full play time is correct, but a GIF with a different
  delay for each frame loses that timing.

## Invariants

- The format and size rules for each source. `ArtworkPolicyTests` enforces them.
- The frame selection, the delay rules and the memory limit. `ArtworkFramesTests` enforces them.
- The synchronous memory read and the last image of a `Cover`. `CachedLoadsTests` enforces them.
- A download that started continues to the disk after its last caller stops. `CoverStoreTests` enforces it.
- The rule for Reduce Motion and Low Power Mode. `ArtworkMotionTests` enforces it.
- The decode off the main thread, the cost of the frames, the read before the first frame and `animationImages`.
  Manual check: examine `ArtworkLoader` and `Artwork.swift`. A test on Linux cannot examine UIKit.

## Acceptance Criteria

Mechanical:

- The tests of §Invariants pass.
- A UI test in x86sim proves that a cover in the memory cache shows in the first frame of a new view, and that an
  animated cover gives an animated image view in a row, the page header and the player.
- `scripts/check.sh` passes.

Visual. A person must examine these items on an iPhone. Each item stays open until a person completes it:

- Scroll down a long list and back. No cover goes away.
- Start the app again and open the same list. The covers show with no visible delay.
- A release with an animated GIF moves in the row, the header and the player. A heavy GIF with a still copy moves
  only in the player.
- The lock screen shows the first frame of a GIF track.
- With Reduce Motion or Low Power Mode on, the GIF shows its first frame and does not move.
