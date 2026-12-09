# Findings Of The Player Screen, 2026-12-06

- Date: 2026-12-06
- Commit: `7867a1c`, on the iPhone of the operator
- Source: the operator report and two screenshots of the full player, relayed by the orchestrator session
- This review states no rule. Each finding names the decision that owns it, or it is marked open.

## Finding 1: The Player Does Not Show The Type Of Source

- Status: open. The operator selects a design before a UI change.
- Owner: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) §The player screen items 39 and
  40. Item 40 gives the name of the source in the navigation bar. No item tells the listener the type of source.
- Evidence: one screenshot shows "The Heycitizen Experience", a release by HeyCitizen that plays on demand. The other
  screenshot shows "Azuratest hls", a live station. Nothing else on the two screens tells a release from a station.
  The orchestrator session could not tell the type from the screenshot.
- Operator words: "this should be clear from a screenshot".
- Acceptance criterion, visual: a person can tell a release from a station from one screenshot of the full player.

## Finding 2: Boost Is Gray While An On-Demand Track Plays

- Status: corrected and checked on the iPhone. The operator selected option A on 2026-12-06 (relayed by the orchestrator session).
- Owner: [ADR 0036](../archive/adr/0036-boosts.md) §Manual boost and [ADR 0031](../adr/0031-episode-date-and-support-links.md)
  rules 17 and 18. The two records are revised in place on 2026-12-06. No record got a new "Changed by" line, so
  ADR 0036 needs no consolidation.
- Evidence: the screenshot shows the track "The Platform" of the release "The Heycitizen Experience" at 0:07. The
  auto-boost line shows "333 sats when this song ends", so the play has a payable value. **Boost** is gray.
- Cause, from the code at `7867a1c`:
  - `TrackInfoModel.updateLines` calls `boost.selectedTrack(nil, valueEnded: false)` while a queue track plays. The
    line came with commit `4a90ceb`.
  - `TrackActions(track: nil, ...)` gives no boost target, so `isBoostActive` is false.
  - ADR 0031 rule 17 took the condition of the button only from the relay track that ICY sync selected. The
    conditions of ADR 0036 §Manual boost named only station tracks, and no rule gave the payload of a manual boost
    of an on-demand item.
  - The auto-boost of an on-demand item uses its own value (`BoostModel.playValues`), so it works.
- The commits `ed8f0ea`, `eb36210` and `7867a1c` did not cause this. `TrackResponse.valuePlay` gives the payload of
  the auto-boost, and the auto-boost line shows that this payload exists.
- Correction: `ManualBoostTarget` in `RainbrookCore` is a station track or the play of a queue track. `BoostModel`
  keeps the current play, and `TrackActions(onDemandTitle:artist:payload:)` gives a target only for a payable value.
- Test: `PlayerScreenModelTests.testOnDemandPlayWithPayableValueGivesBoostOn` failed before the correction and
  passes after it.
- Acceptance criterion, visual: while an album track with a payable value plays, **Boost** is active, and a manual
  boost pays the recipients of that track. Passed: the operator did the 4 steps on the iPhone on 2026-12-06, on
  commit `a7232ca` (relayed by the orchestrator session).

## Finding 3: No Seek Bar On The HLS Test Station

- Status: closed, not a defect. The screen follows
  [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The HLS window item 3.
- Evidence: the playlist of the test station has 5 segments of 4 s, a window of 20 s. The bar shows only when the
  play position can be more than 12 s (three target durations) before the live edge. The screenshot of
  "Azuratest hls" shows no seek bar.
- The check of 2026-12-06: the station `https://bastone.heycitizen.xyz/hls/live.m3u8`, with 30 segments, shows the bar on
  commit `7867a1c` (operator check, relayed by the orchestrator session).
- No change to ADR 0035 item 3 was requested.

## Finding 4: A Tap Does Not Open An Artist Or A Release In The Library

- Status: corrected and checked on the iPhone.
- Owner: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 64 (the message stays until
  the next action of the listener).
- Operator words: "navigating the library, opening an artist row requires a long press, and opening a release
  requires a long press and release".
- Cause, from the code:
  - `LibraryView.swift` line 113 applies `clearsActionMessage`. That modifier (`ActionMessageViews.swift`) put a
    `TapGesture` on the full `List` at all times, also with no message. It came with commit `56947e9`.
  - The artist row and the release row are `NavigationLink` rows. A track row is a `Button`, and the operator did
    not report it.
  - It is an inference, not measured, that the tap gesture on the `List` caused the long press.
- Correction: the tap gesture operates only while a message shows (`including: .subviews` when no message shows).
- No test: the cause is in the SwiftUI layer. A test on Linux cannot send a tap to a `List`. Manual check: on the
  iPhone, one tap opens an artist row and a release row.
- Passed: the operator did the 4 steps on the iPhone on 2026-12-06, on commit `89d3219` (relayed by the
  orchestrator session). One tap opens an artist row and a release row. A tap clears the action message. One tap
  opens a row while a message shows.

## Finding 5: The Mini Player Covers The Selection Bar

- Status: corrected in the code. The phone check is open.
- Owner: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) §The tabs item 2 and
  [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) §Selection items 19 and 20.
  Item 2 keeps the mini player above the tabs while a source is loaded, with no exception for the selection. So the
  selection bar must show fully above the mini player. To hide the mini player during the selection needs an operator
  decision and a change of item 2.
- Operator words: "Mini player covers the selection done."
- Evidence: a screenshot of the release page "The Heycitizen Experience" in the selection. The selection bar ends at
  the top of the tab bar. The mini player covers all of the bar except the top of the text, so the listener cannot
  tap **Done**.
- Cause, from the code at `ebcee9d`:
  - `RootView.swift` put the mini player in a `safeAreaInset` on each `BrowserTabRoot`, outside its
    `NavigationStack`.
  - The selection bar is a `safeAreaInset` on the page (`BrowserPages.swift`, `LibraryView.swift` and
    `PersonalPlaylistPage.swift`), inside the stack.
  - The screenshot shows that the inset outside the stack did not move the bottom edge of the page. It is an
    inference, not measured, that each page in the stack has the same fault.
- Correction: the root view of each tab and each page of `BrowserDestinations` put the mini player in their own
  bottom inset. The selection bar of a page is then above the mini player. The mini player now moves with a page when
  a page opens or closes.
- No test: the cause is in the SwiftUI layout. A test on Linux cannot measure a safe area. Manual check: on the
  iPhone, the selection bar shows fully above the mini player. Do the check on a release page, on the Library root
  and on a personal playlist page.

## Finding 6: The Subtitle Link Of A Page Header Goes To The Edges Of The Screen

- Status: corrected in the code. The phone check is open.
- Source: the screenshot of finding 5. The operator did not report this fault. The orchestrator session found it.
- Owner: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) §The page header items 31 to 33.
- Evidence: "HeyCitizen" starts at the left edge of the screen, and a disclosure arrow shows at the right edge.
- Cause: `PageHeaderView.swift` showed the subtitle as a `NavigationLink`. A `NavigationLink` in a `List` row fills
  the row and gets a disclosure arrow. The header row has no insets, so the link went to the edges of the screen.
- Correction: the subtitle is a `Button` that adds the route to the path of the tab. `BrowserTabRoot` gives that
  action in the environment value `openBrowserRoute`.
- The action row is not part of this fault. The row is wider than the screen at this text size. ADR 0040 item 33
  lets it scroll to the side. The screenshot shows the row scrolled to its end, so the left button is cut. It is an
  inference, not measured, that a scroll by the operator caused that position. If the row opens at its end, that is
  a different fault.
- No test: the cause is in the SwiftUI layout. A test on Linux cannot measure a `List` row. Manual check: on the
  iPhone, the subtitle is centered below the title with no arrow, and one tap opens the artist page.
