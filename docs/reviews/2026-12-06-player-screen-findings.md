# Findings Of The Player Screen, 2026-12-06

- Date: 2026-12-06
- Commit: `7867a1c`, on the iPhone of the operator
- Source: the operator report and two screenshots of the full player, relayed by the orchestrator session
- This review states no rule. Each finding names the decision that owns it, or it is marked open.

## Finding 1: The Player Does Not Show The Type Of Source

- Status: open. The operator selects a design before a UI change.
- Owner: [ADR 0040](../adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) §The player screen items 39 and
  40. Item 40 gives the name of the source in the navigation bar. No item tells the listener the type of source.
- Evidence: one screenshot shows "The Heycitizen Experience", a release by HeyCitizen that plays on demand. The other
  screenshot shows "Azuratest hls", a live station. Nothing else on the two screens tells a release from a station.
  The orchestrator session could not tell the type from the screenshot.
- Operator words: "this should be clear from a screenshot".
- Acceptance criterion, visual: a person can tell a release from a station from one screenshot of the full player.

## Finding 2: Boost Is Gray While An On-Demand Track Plays

- Status: open. A fix needs a change of the decisions first.
- Owner: [ADR 0031](../adr/0031-episode-date-and-support-links.md) rules 17 and 18, and
  [ADR 0036](../adr/0036-boosts.md) §Manual boost.
- Evidence: the screenshot shows the track "The Platform" of the release "The Heycitizen Experience" at 0:07. The
  auto-boost line shows "333 sats when this song ends", so the play has a payable value. **Boost** is gray.
- Cause, from the code at `7867a1c`:
  - `TrackInfoModel.updateLines` calls `boost.selectedTrack(nil, valueEnded: false)` while a queue track plays. The
    line came with commit `4a90ceb`.
  - `TrackActions(track: nil, ...)` gives no boost target, so `isBoostActive` is false.
  - ADR 0031 rule 17 takes the condition of the button only from the relay track that ICY sync selected. ADR 0036 §Manual boost
    gives a manual target only for a station track. No decision gives a manual boost for an on-demand item.
  - The auto-boost of an on-demand item uses its own value (`BoostModel.playValues`), so it works.
- The commits `ed8f0ea`, `eb36210` and `7867a1c` did not cause this. `TrackResponse.valuePlay` gives the payload of
  the auto-boost, and the auto-boost line shows that this payload exists.

## Finding 3: No Seek Bar On The HLS Test Station

- Status: closed, not a defect. The screen follows
  [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The HLS window item 3.
- Evidence: the playlist of the test station has 5 segments of 4 s, a window of 20 s. The bar shows only when the
  play position can be more than 12 s (three target durations) before the live edge. The screenshot of
  "Azuratest hls" shows no seek bar.
- The check of 2026-12-06: the station `https://bastone.heycitizen.xyz/hls/live.m3u8`, with 30 segments, shows the bar on
  commit `7867a1c` (operator check, relayed by the orchestrator session).
- No change to ADR 0035 item 3 was requested.
