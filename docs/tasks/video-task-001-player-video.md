# Video task 001: The video in the player

- Decision: musicindex ADR 0165 R-VIDEO-1 to R-VIDEO-3. [ADR 0058](../adr/0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md)
  items 97 to 100 give the form in this app.
- Status: the code exists. The visual check for the operator is open.
- The source line and the source menu (R-SELECT-1 to R-SELECT-5) are not in this task. The owner is `source-task-001-line-and-menu.md`.

## Goal

The player screen shows the picture of a source with video, in the cover square and in full screen.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Player | extend | Rainbrook/RadioPlayer.swift | It tells if the item has a picture. |
| Cover square | reuse | Rainbrook/PlayerView.swift | |
| Corner radius | reuse | Rainbrook/ArtCorners.swift | |
| Picture layer and full screen | new | Rainbrook/PlayerVideo.swift | Searched Rainbrook/ and ~/build/musicindex-lib for AVPlayerLayer, fullScreenCover and presentationSize. No code shows a picture. |

## Operator choices

- Each item is a choice of the Rainbrook session, open for the operator.
- The app does not use `AVPlayerViewController`. Its controls pause the player without `RadioPlayer`, and the app then
  starts the recovery of a drop.
- [Video task 002](video-task-002-full-screen-controls.md) adds the playback controls to the full screen.

## Acceptance criteria

Mechanical: `scripts/check.sh` passes. The Core tests on Linux cannot use AVFoundation, so no test examines the layer.

Visual: the two video items of ADR 0058 §Visual, for the operator on an iPhone. Also, VoiceOver must read **Full
Screen** on the video and **Close** on the full screen. The simulator tool could not read the full screen.
