# Tile task 001: A tile cover stays square in its column

- Decision: none. This is a defect correction. ADR 0044 gives the tiles view of a Library list, and musicindex ADR
  0148 R-UICHECK-5 gives the UI test.
- Source: a message from the orchestrator session on 2026-12-18. The operator sent a screenshot of Library >
  **Releases** with tiles. The tile of "HeyCitizen's Test Album", a private feed, was wider than its column.
- Status: done on 2026-12-18.

## Cause

`BrowserArtwork` in `Rainbrook/BrowserPages.swift` had a `ZStack` with `.frame(width: size, height: size)`. The tile
gives no size, so this frame set no dimension. `Image.resizable().scaledToFill()` with a square proposal becomes wider
than the square for a wide image, and taller for a tall image. The `ZStack` took that dimension, and `.clipped()`
clipped to that larger box.

`.aspectRatio(1, contentMode: .fit)` in `ListControls.swift` proposed a square, but did
not make the view square. The private mark was not the cause. A public release with a wide or tall cover had the same
defect.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Cover view | extend | Rainbrook/BrowserPages.swift | `BrowserArtwork` gives each cover of the lists and the pages. |
| Tile view | extend | Rainbrook/ListControls.swift | The tile no longer sets its own aspect ratio, because the cover view makes the square. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | The test data of UI check task 003 gets two releases and their covers. |
| Cover cache | reuse | Rainbrook/Core/CoverDiskCache.swift | The test data writes the two covers into the cache, so no network is necessary. |
| List settings | reuse | Rainbrook/Core/ListPreferences.swift | The test data sets the tiles view of **Releases**. |
| UI test | extend | UITests/RainbrookUITests/LibraryPlaylistsUITests.swift | The test opens **Releases**, audits it and examines the tiles. |

## Design

1. `BrowserArtwork` makes its box first: a square of the proposed width when it has no size, or the fixed size. The
   cover image or the mark shape is an overlay on the box, and the box clips it. Thus a wide or tall cover fills the
   square and does not make it larger.
2. The fixed sizes stay: 44 and 48 for a row, and 160 for a page header. Only the tile gives no size.
3. The test data of UI check task 003 also stores two releases. "Wide Cover" has a cover of 600 by 200 pixels, and
   "Tall Cover" has a cover of 200 by 600 pixels. The covers are BMP files in the cover cache at the reserved host
   `covers.invalid`. **Releases** shows tiles.
4. The UI test opens **Releases**, audits it as the screen `library-releases`, and attaches a screenshot with the
   name `library-release-tiles`. Then it examines the two tiles:
   - The two tiles are in one row, each tile is at the left of the next tile, and they have the same width.
   - The width of a tile is not more than half of the window.
   - The two tiles have the same height. The texts of the two tiles have the same lines, so the wide cover and the
     tall cover have the same box.

## Acceptance criteria

Mechanical:

1. `UITestLaunchDataTests` (Linux): the reset stores the two releases and **Releases** has the tiles view. The
   covers in the cover cache have 600 by 200 and 200 by 600 pixels.
2. `testPlaylistsSegmentIsSelected` fails with the `BrowserArtwork` of commit d9ebc98 at the tile check.
3. `testPlaylistsSegmentIsSelected` passes with the new `BrowserArtwork`.
4. `scripts/check.sh` passes.

Visual:

1. On an iPhone, the tile of a private feed with a wide cover stays in its column, and the cover is square. The
   operator does this check with "HeyCitizen's Test Album".

## Results

- `UITestLaunchDataTests` passed on Linux, and `scripts/check.sh` passed with 548 tests.
- The UI test ran on the device `uitest`, which was made for the UI tests, with the fidelity "high".
- With the `BrowserArtwork` of commit d9ebc98, the tile check failed. The tile of the wide cover was 483 points
  wide, but the column was 161 points. The tile of the tall cover was 580 points high, but the tile of a square cover
  is 258 points high.
- With the new `BrowserArtwork`, the test passed. Each tile was 161 by 258 points.
- The new screen `library-releases` gave 9 baseline lines with their cause comments. The baseline has 20 lines.
