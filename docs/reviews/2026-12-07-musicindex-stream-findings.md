# Findings Of The Move To musicindex-stream, 2026-12-07

- Date: 2026-12-07
- Commit: `979d8f0`, which calls the ICY and HLS text through the crate `musicindex-stream`
- Source: the review of the diff in the rainbrook session, and the review of its report by the orchestrator session
- This review states no rule. Each finding names the decision that owns it.

## Finding 1: The HLS Selection Can Select A Variant That The Player Cannot Play

- Status: corrected in the code.
- Owner: [ADR 0020](../adr/0020-stream-quality-and-hls-live-offset.md), stream quality. musicindex ADR 0117 R-CORE-1
  moves the parse to the crate and keeps the behavior.
- Evidence: before `979d8f0`, the app dropped each variant that gave no Foundation URL, and then it selected a
  variant. After `979d8f0`, the crate selects from all the variants. When the selected URL gives no Foundation URL,
  the app plays the master URL as a media playlist.
- Correction: `Rainbrook/RadioPlayer.swift` removes each variant that gives no Foundation URL before
  `hlsSelectVariant`. The selection then goes to the next variant that the player can play. The app has no new
  parse code.
- Check: no test reaches the selection in the app target. The crate case files test the selection.

## Finding 2: A Station Image That Cannot Load Starts A Load At Each Dead Block

- Status: corrected in the code. The manual check is open.
- Owner: [ADR 0028](../adr/0028-station-title-and-image-from-the-dead-block.md), station title and image.
- Evidence: after `979d8f0`, the crate gives the station image as a URL text. `ArtworkLoader` gives nil when the
  text gives no Foundation URL, before a network request. The reload condition in `TrackInfoModel.stationChanged`
  then starts a load at each dead block payload. Each load writes "Station image load: failed" to the playback log.
  Before `979d8f0`, the app made no load for that text.
- Correction: `TrackInfoModel.loadStationImage` starts no load when the URL text gives no Foundation URL. If the network
  load fails, the next load can start, as ADR 0028 item 11 requires.
- Check: the reload condition is in the app target, not in Core, so no test reaches it. The manual check replaces the
  test. Play a station whose dead block image text gives no Foundation URL, through two dead blocks. The playback
  log shows no "Station image load" line. No known test station has such a text, so this check is open.
