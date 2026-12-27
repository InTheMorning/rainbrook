# Player line task 001: The artist line and the album line open their pages

- Decision: musicindex ADR 0173 (`~/build/musicindex/docs/adr/`).
- The shared logic is in musicindex-lib `aed4402`. The binding has this revision.

## Goal

A tap on the artist line or the album line of the player screen opens its page. During a live stream, a line that opens a
page has the accent color. The crate gives each page and each color.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-27 and is open for the operator.

- A music track of the queue had no album line. It now shows the title of its feed. An episode, a song in an episode and
  a private track have no album line. The two phone apps use the same rule.
- A live track with no album keeps no album line (ADR 0019).
- The track title has no tap (musicindex ADR 0173 §Open Points item 1). Thus the artist line has the minimum touch height
  of 28 points (musicindex ADR 0068 R-TARGET-1 item 1), and its touch area does not cover the title. The touch area of the
  album line has 44 points and continues over the line below it. A source line above an album line also has 28 points.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Pages and colors of the lines | reuse | ../../musicindex-lib/ffi/src/player.rs | The crate holds each rule. |
| Feed request | reuse | Rainbrook/Core/MusicIndexAPI.swift | `playFeed` throws for a status that is not 200. |
| Song payload | extend | Rainbrook/Core/TrackActions.swift | It gives the feed of the live song from the payload of the info menu. |
| Page route | extend | Rainbrook/Core/LibraryPlatform.swift | The artist route and the release route give a `BrowserRoute`. |
| Feed of the play | new | Rainbrook/Core/FeedOfPlay.swift | Searched Rainbrook/TrackInfoModel.swift, Rainbrook/BoostModel.swift and Rainbrook/Core/BoostShowState.swift. The read of the info menu moves to this file, and the live song uses it also. |

## Mechanical acceptance criteria

`Tests/RainbrookCoreTests/PlayerLinesTests.swift` proves items 1 to 4.

1. The app reads the feed one time for each new source. After a failed read, a new song of the same feed reads again.
   This also applies when the new song starts before the read fails. A different index node reads again.
2. An answer of an earlier source gives no value.
3. A live payload gives the feed of its song. A queue track, a dead block and a value that ended give no live song feed.
4. The album line of a queue track is the title of the feed answer of that track.
5. `UITests/RainbrookUITests/PlayerLineUITests.swift` taps the two lines of a queue track and finds each page.
   A tap on the title opens no page.

## Open Items

- The pairing of the crate gives only a payload with payment recipients. Thus a live song with no recipients has no page,
  also when its payload has a feed GUID. R-PLAYERLINK-4 item 1 names each song with a feed GUID.
- A live track with no block GUID gets its payload from the crate by title. Thus a song with the title of an earlier song
  can get the page of that song. The boost button and the info menu use the same payload.
- `Rainbrook/BoostModel.swift` reads the feed of a live payload for the boost record. Thus the app can send two requests
  for the feed of one live song.
- No UI test covers a live stream, because the test data has no relay.

## Visual acceptance criteria

The checks of musicindex ADR 0173 §How This Decision Is Checked, Visual 1 to 3, are open. They need an iPhone.
