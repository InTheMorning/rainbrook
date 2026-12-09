# Findings Of The Manual Check Of 2026-12-07

- Date: 2026-12-07
- Commit: `59c6e7d`, on the iPhone of the operator
- Source: the operator report during the manual check of the commits of 2026-12-07
- This review states no rule. Each finding names the decision that owns it, or it is marked open.

## Passed Steps

The operator reported each step as passed:

1. The saved wallet connection loads through `parseNwcUri` (commit `e7cd831`).
2. **Test Connection** gives the wallet name and its methods (commit `e7cd831`).
3. A manual boost pays through `nwcRequestEvent` and `nwcResponse` (commit `e7cd831`).
4. The Library type words have no "Release" and no empty separator (commit `39a84cd`).
5. The type word of the release page header agrees with the Library (commit `eff5748`).
6. A live item shows its current song, and **Boost** is available (commit `d3523b9`).
7. A new HLS item writes one "Seek bar" line (commit `44e2b72`). The live item "Homegrown Hits" gave "Seek bar
   shown: seek range 0.0 to 90.0 s (90.0 s), target duration 4.0 s, latest position 78.0 s" at 22:41:39Z.

## Finding 1: The Playback Screen Puts Each Explanation In One Footer

- Status: corrected by settings task 001. The visual check on the iPhone is open.
- Owner: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 23. Item 23 asks for one
  footer that tells when each change applies. The change revises item 23 in place.
- Evidence: `Rainbrook/PlaybackSettingsView.swift` has one footer paragraph below the five rows. A person cannot
  tell which sentence goes with which row.
- Operator words: "the paragraph of explanation for some of the options is bad, put a small explanation in its
  corresponding row".
- Proposed lines below the row names:
  - Chime while connecting: "Plays a sound until the stream starts."
  - At end of queue: "What plays after the last track of the queue."
  - Download what you add: "Downloads each release and track that you add to the Library."
  - Stream quality: "Sets one fixed bitrate for HLS streams. Applies at the next Play."
  - HLS buffer: "A larger buffer survives a longer network gap, but you hear the stream later. Applies at the
    next Play."
- Acceptance criteria, mechanical: the Playback screen has no footer.
- Acceptance criteria, visual: each row of the Playback screen shows its line below its name.

## Finding 2: "Then Play The Station" Does Not Tell What It Does

- Status: corrected by settings task 001. The visual check on the iPhone is open.
- Owner: [ADR 0034](../adr/0034-the-playback-queue.md) §The end of the queue item 2, and ADR 0040 item 22. The
  change revises the two items in place. The glossary row of **Then play the station** changes too.
- Operator choice of 2026-12-07: the switch becomes the setting **At end of queue**, with the options **Stop**,
  **Play selected station** and **Repeat**.
- Open points, with the recommended option:
  - **Repeat** plays the context again from its first item. **Up Next** is empty at the end of the queue, so it
    has nothing to repeat.
  - The default is **Stop**. The stored value of the switch moves to the new setting: on gives **Play selected
    station**, and off gives **Stop**.
  - With **Play selected station** and no selected station, playback stops, as the switch does now.
- Acceptance criteria, mechanical: a test of the end of the queue for each of the three options. A test of the
  move of the stored switch value.
- Acceptance criteria, visual: the Playback screen shows **At end of queue** with the three options.

## Finding 3: The Playback Log Repeats The Same ICY Line

- Status: corrected by settings task 001. The operator accepted the recommended correction on 2026-12-07. The
  visual check on the iPhone is open.
- Owner: [ADR 0022](../adr/0022-playback-log-and-artwork-retry.md) §The playback log.
- Evidence: the log of the live item "Homegrown Hits" has one "ICY" line each 4 seconds, with the same text. After a
  seek, five equal "ICY" lines have the same time. The log keeps a maximum of 500 entries
  (`Rainbrook/Core/PlaybackLog.swift`), so 500 entries hold approximately 33 minutes. The "Seek bar" line comes
  one time at the start of an item. In the first log of step 7, the repeated lines had pushed it out.
- Recommended correction: write an "ICY" line only when its text changes.
- Acceptance criteria, mechanical: a test that two equal ICY texts in sequence give one log entry.
