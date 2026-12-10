# Cover Loader Checks, 2026-12-10

This report is for [ADR 0049](../adr/0049-the-shared-cover-loader.md) and the tasks `cover-task-001-core-store.md`
and `cover-task-002-app-loader.md`. It makes no rule. It is advisory.

The main session did each check on the x86sim phone p3 (iPhone 17 Pro, iOS 27.2). The old build is `8aff1c2`. The new
build has the changes of the commit that adds this report. The phone has no internet. The mocks of x86sim gave the
recorded musicindex responses and the covers with their measured load times.

A result in this report is an agent result. It is not the check of a person, and each visual criterion stays open
for a person.

## Mechanical Criteria Of The Brief

| Criterion | Result | Evidence |
| --- | --- | --- |
| A1. No request after a new start | Pass | `testDiskSurvivesASecondStoreWithNoCacheControl`. On the phone, three new starts sent no cover request. |
| A2. A cover with no `Cache-Control` goes to the disk | Pass | The same test. The mocks also send no `Cache-Control`. |
| A3. The decoded side | Pass | `testSidesAndDecodedDimensions`: 1400 x 1400 gives 192 x 192. |
| A4. One download for two requests | Pass | `testViewAndPlaybackShareOneRequest`. On the phone, the list, the page and the glow caused one download. |
| A5. The disk limit | Pass | `testDiskLimitIncludesMetadataAndReadOrderSurvivesRestart` |
| A6. The source in a private feed page | Pass | `testPrivateFeedSourcesComeFromParsedItems`. The main session read the glow and the player code. |
| A7. A failed load | Pass | `testFailuresAndInvalidImagesAreNotCachedAndCanRetry`. Bush Storm has no mock and shows the logo shape. |
| A8. The gate | Pass | `scripts/check.sh` with 889 tests |

A3 has one limit. The side applies to the shorter edge (ADR 0049 rule 4). Thus a cover that is not square can have a
longer edge than the side. The maximum is 1,024 pixels.

## Load Times

The page is the release page of Digital Dust. The time starts at the first screen change after the tap and stops
when the header cover is stable. Each cell has three measurements.

| Open | Old build | New build |
| --- | --- | --- |
| First open after a start, no cover on the disk | 1.3, 1.4 and 1.5 s | 1.1, 1.0 and 1.1 s |
| Second open in the same start | 1.3, 1.7 and 1.4 s | 0.73, 0.80 and 0.87 s |
| Cover downloads of the first open | 6 | 0. The search list downloaded the cover one time. |
| Cover downloads of the second open | 5 | 0 |

The times include the page animation and the musicindex response (150 ms). They come from a simulator with recorded
load times. They are not times of an iPhone or of a mobile network. The frame rate of the capture is 30 each second.

## Screens

Each path is in `docs/reviews/2026-12-10-cover-loader/`.

| Screen | Old build | New build | Agent result |
| --- | --- | --- | --- |
| V1. Search list | `before-list.png` | `after-list.png` | Same look |
| V1. Release page | `before-release.png` | `after-release.png` | Same look |
| Library grid | `before-grid.png` | `after-grid.png` | Same look |
| V1 and V3. Player with a GIF | `before-player.png` | `after-player.png`, `after-player-later.png` | Same look. The image moves. |
| Private feed page with a GIF and a PNG of 1200 x 630 | None | `after-private.png` | The covers and the glow show. |
| Release page after a memory warning | None | `after-release-memory-warning.png` | The covers show again with no request. |

## Independent Review

The model `gpt-6-astra` reviewed the code. The main session examined its four findings in the code and corrected them:

1. A late check of an old cover could replace a newer cover. Test: `testALateCheckKeepsACoverThatADownloadStored`.
2. A decode failure of old data could remove the new cover. Test: `testARemoveOfAnOldFileKeepsTheReplacement`.
3. Checks of old covers could use all 6 download places. Test: `testChecksUseTwoPlacesAndViewsGoFirst`.
   The main session selected the maximum of 2 checks. A check does not stop when the view
   goes away.
4. A failed write removed the old cover. Test: `testAFailedReplacementKeepsTheOldCover`.

No reviewer examined these corrections a second time.

## Open Checks For A Person

- V1: the three screens look as before.
- V2: a fast scroll through a long list is smooth on an iPhone. The main session did not measure it.
- V3: an animated cover moves in the large player.

## Observations

- During the page animation, the logo shape can show for a moment before a cover from the memory cache. The old
  build also showed it.
- The download of "TEST Moving" for offline play did not complete on this phone. The download uses a background
  session, and the mocks probably do not reach it. This change does not touch `DownloadModel`.
