# ADR 0035: Transport, seek and the HLS window

- Status: accepted. Each source has code. The visual acceptance criteria are open.
- Date: 2026-12-02
- Changed by: [ADR 0047](0047-boosts.md). The player shows the auto-boost heart, not the line (item 8).
- Changed by: [ADR 0053](0053-a-pause-limit-and-an-offline-drop-limit.md). A pause has a limit of 300 s. At the limit,
  the app releases the item, the relay clients and the audio session, and keeps the position (§Pause and Stop).
- Revised: 2026-12-03. §Previous and Next of a track items 2 and 4: with **Previous**, the item that the listener leaves goes back to its place, not into the history. Before this change, two taps on **Previous** went back and forth between two items. The operator chose this in this session.
- Revised: 2026-12-22. §The sources and §The songs of an episode: the episode source has code, and each episode has the
  skips until the song list has code. The crate `musicindex-api` gives the controls of each source.
- Revised: 2026-12-25. §The sources and §The songs of an episode: **Previous**, **Next** and the shown song have code. A
  song starts at `start_time`, because `start_time_secs` has only full seconds. Items 8 to 10 are new
  ([plan](../plans/2026-12-25-episode-songs.md) rule 9).
- Revised: 2026-12-25. §The songs of an episode: the song list and the marks have code. Item 4 gives a title to a song
  that musicindex does not have. Items 11 to 14 are new.
- Revised: 2026-12-25. §The player screen item 4: the seek row has a slot of constant height, and the slot is empty for
  a source with no seek range and no window. No element moves between Icecast and HLS (musicindex ADR 0165 R-VIDEO-4
  items 1 and 2).
- Revised: 2026-12-26. §Previous and Next of a track items 2 and 4: an item from an earlier context plays with the
  origin history, and **Previous** does not put it into **Queue** (musicindex ADR 0170 R-QUEUEROW-1 item 8).
- Revised: 2026-12-26. The section **Up Next** has the name **Queue** (musicindex ADR 0171 R-QUEUELOOK-2).
- Operator choice, 2026-12-25: the row of a song that musicindex does not have shows "Unknown song". The website shows
  "Track not indexed" for the same split. The alternatives were that text and no row (§The songs of an episode item 4).
- Operator choice, 2026-12-25: a button below the seek bar opens the song list in a sheet. The alternatives were a
  section in the queue screen and a list in place of the cover.
- Bar: crosses modules. The controls of each source set the player screen, the lock screen commands, Now Playing,
  the stall rules and the auto-boost moment.
- Revised: 2026-12-29. §The songs of an episode item 7 and §The seek of an on-demand item: the player screen has the
  seek bar and the lens of musicindex ADR 0176 in place of the system slider.
- Operator decision, 2026-12-29, relayed by the orchestrator session: the look of the seek bar is a setting (§The seek
  of an on-demand item item 6), and its default is **Plain**. Choices of the orchestrator session, open for the
  operator: the name, the two values, the French texts, and no calculation of the colors with **Plain**. Choice of the
  app sessions, also open: the line below the name and the place on the screen **Playback**.
- Operator decision, 2026-12-29, relayed by the orchestrator session: a pull up opens the lens, and a hold opens nothing
  (§The seek of an on-demand item item 7).
- Changes: [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md) §Decision items "One status line" and "One Play or
  Stop button". The screen adds the controls of §The sources and §The player screen. It also adds the live line of
  §The HLS window and the auto-boost line of ADR 0036 §The signals.
- Changes: [ADR 0020](0020-stream-quality-and-hls-live-offset.md) §The HLS live offset item 2. **Go live** also
  moves playback to the configured offset.
- Changes: [ADR 0021](0021-stalls-on-a-bad-network.md) §The stall budget. A wait after a seek is not a stall.
- Revised: 2026-12-02. §The HLS window items 8 and 9: the distance line shows with **Go live** only, and a station
  shows no live dot. The first text gave a station the dot of a live item. §The lock screen: the Icecast row names
  the pause command that it already described.
- Operator choice, 2026-12-02: the operator approved the transport, the seek and the HLS window concepts of the
  playback mockup in this session (the private artifact "Rainbrook browser layout", boards 6 to 10).
- Class: situational. Supersede this record when a source gets different controls, or when the HLS window of the
  station changes its form.
- Related:
  - [ADR 0034](0034-the-playback-queue.md): the queue that Previous and Next move in.
  - [ADR 0047](0047-boosts.md): a seek and a skip change the counted play time of an auto-boost.
  - [ADR 0011](0011-icy-sync-of-the-relay-display.md) and [ADR 0030](0030-the-hls-segment-frame-releases-the-display-state.md):
    the display sync after a seek.
- Evidence:
  - The station HLS on 2026-12-02: `aac_mid.m3u8` had 30 segments of 4 s, a window of 120 s, and
    `#EXT-X-TARGETDURATION:4`. The master playlist had three variants (140800, 105600 and 52800).
  - Apple Human Interface Guidelines, "Playing audio": "Avoid redefining the meaning of an audio control." A custom
    skip interval is permitted.
  - `~/build/musicindex-research/reports/2026-11-26-homegrown-hits-split-overlaps.md`: adjacent value time splits of
    an episode overlap, because each duration includes the full song.
  - `~/build/musicindex-research/reports/2026-11-27-homegrown-hits-160-live-and-published.md`: an episode client needs
    the published splits, not the live start times.

## Context

The app has one control today: Play or Stop (ADR 0014). The lock screen enables play, pause, stop and
toggle play pause. A pause stops the stream. Next, previous and the change of the play position are disabled
(`RadioPlayer.swift:781`). Now Playing sets `MPNowPlayingInfoPropertyIsLiveStream` to true and gives no elapsed
time.

ADR 0034 adds on-demand items: a track of an album or a playlist, and an episode. A music episode can have songs.
musicindex gives them as value time splits with a remote item
(`/podcast/v1/feeds/{guid}/tracks/{track_guid}?include=value_time_splits`). Each split has `start_time_secs` and
`duration_secs`. The API has no field for a `podcast:chapters` file on 2026-12-02.

An HLS station keeps a window of audio on the server. The app reads `seekableTimeRanges` only in the diagnostics
today. ADR 0020 starts each item at the **HLS buffer** offset behind the live edge.

## Decision

### The sources

The app has five sources. The crate `musicindex-api` gives the controls of each source:

| Source | Main control | Previous and Next | Seek |
| --- | --- | --- | --- |
| A track of an album or a playlist | Play or Pause | Tracks of the queue | The track |
| An episode with songs | Play or Pause | Songs of the episode | The episode, with song marks |
| An episode with no songs | Play or Pause | Back 15 s and forward 30 s | The episode |
| An Icecast station | Play or Stop | None | None |
| An HLS station or live item | Play or Pause | Back 15 s | The server window |

An episode has songs when musicindex gives a minimum of one value time split with a remote item for it.

The app reads the songs when the play of an episode starts. Until it has them, and after a failed value read, the
episode has the controls of an episode with no songs. The app does not read the songs of a private feed, so a private
episode has these controls too. An
episode that ends goes to the next item of the queue (ADR 0034). The medium of a private item comes from its Library
track. A private item with no known medium is an episode.

### Previous and Next of a track

1. **Previous** goes to the start of the current track when the position is more than 3 s. Else it plays the
   newest item of the history of the queue again, and removes it from the history. With an empty history, it goes to
   the start of the current track.
2. When that item came from the context, the context position moves to it. When it came from **Queue**, it plays
   with the origin **Queue**, and the context position goes back to its value when that item played. So **Next**
   then plays the context item after it (ADR 0034). An item from an earlier context plays with the origin history, and
   the context position does not change.
3. **Next** plays the first item of **Queue**. When **Queue** is empty, it plays the next track of the context.
   At the end of the context, ADR 0034 §The end of the queue applies.
4. With **Next**, and at the end of an item, the item that the listener leaves goes into the history of the queue.
   With **Previous**, it goes back to its place. An item from the context stays at its position in the context. An
   item from **Queue** goes to the start of **Queue**. An item with the origin history does not go into
   **Queue** (musicindex ADR 0170 R-QUEUEROW-1 item 8).

### The songs of an episode

1. Each value time split with a remote item gives one song. The song starts at `start_time`, with its
   fraction of a second.
2. For Previous, Next and the song list, a song ends at the start of the next song, or at the end of the episode.
   This is the navigation range. Adjacent splits overlap, so `duration_secs` does not give it.
3. The payable range of a song is different. ADR 0047 §Auto-boost of an on-demand item owns it.
4. The app gets the title and the artist of a song from its remote item. A remote item that musicindex cannot
   resolve still gives a song. Its row shows the title "Unknown song" in the muted color. While a song is not
   read, or after a failed read, its row shows only the start time.
5. **Previous** goes to the start of the current song when the position is more than 3 s after that start. Else it
   goes to the start of the song before it. Before the first song, it goes to the start of the episode.
6. **Next** goes to the start of the next song. After the last song, it plays the next item of the queue.
7. The seek bar shows one mark at the start of each song, also on the full screen video. The marks are not a control. On
   the player screen, they are below the bar. A list of the songs opens from the player. A tap on a row goes to the
   start of that song.
8. The player, the mini player and Now Playing show the title, the artist and the cover of a song in its payable range.
   Outside each payable range, and for a song that musicindex cannot resolve, they show the episode.
9. A song with no image shows the cover of the episode. A song with no artist shows no artist line.
10. The elapsed time and the duration stay those of the episode. The info menu and the Library state icon keep the
    episode.
11. A button between the two times of the seek bar opens the song list in a sheet. The button shows the current song in
    its navigation range, for example "Song 2 of 19". Before the first song, it shows "Songs".
12. The button shows only on the player screen, and only for an episode with songs. The full screen video does not have
    it.
13. The list has one row for each song, with the cover, the title, the artist and the start time. The current song has
    the bars icon on its cover (musicindex ADR 0141 R-TRACKROW-3) and a semibold title.
    A song with no image has the logo shape of musicindex ADR 0122 R-CLIENT-5 there, not the cover of item 9.
14. The sheet opens at the current song. It stays open after a tap on a row, and it closes when the episode ends.

### The seek of an on-demand item

1. The seek bar shows the elapsed time at the left side and the remaining time at the right side.
2. A drag moves the position when the listener releases the bar. Playback continues in the state that it had.
3. The times have the form of musicindex ADR 0085 R-DATE-1. During a touch, they show the position of the touch.
4. On the player screen, musicindex ADR 0176 owns the look of the bar (R-MOODBAR-2, R-MOODBAR-3) and the lens of a
   pull up (R-SEEKZOOM-1). Each track has the gray bar until the app has the colors. The full screen video keeps the
   system slider (R-MOODBAR-2 item 5).
5. A drag that starts on the bar does not move the sheet of the player.
6. The setting **Seek bar** has the values **Colors** and **Plain**. The default is **Plain** (musicindex ADR 0176
   R-MOODBAR-4). **Colors** gives the look of item 4. With **Plain**, each track on the player screen has the slider of a
   station, and the bar and the lens show no colors. The touch and the lens of item 4 do not
   change. The app then calculates no colors, but the audio cache operates and the stored color records stay. A change
   applies immediately, and **Colors** starts the calculation for the current track.
7. The visible bar is 28 points high. The limits of R-SEEKZOOM-1 thus start 12 points above and below it, also with
   **Plain**. The bar of a station and the bar of the full screen video are system sliders. They have no lens and no
   release without a seek.

### The HLS window

1. The seek range is the last range of `seekableTimeRanges` of the item. The live edge is the end of that range.
   When the item has no seek range, the player shows no seek bar, no **Back 15 s** and no **Go live**.
2. The **effective offset** is the larger of the **HLS buffer** setting of ADR 0020 and three target durations. It is
   never more than the length of the seek range. With the station of 2026-12-02, three target durations are 12 s.
3. The app keeps the position a minimum of three target durations before the live edge (RFC 8216 §6.3.3). When the
   seek range is shorter than three target durations, the position stays at the start of the range.
4. A new player item starts with the **HLS buffer** setting of ADR 0020, because the app does not know the target
   duration before the playlist loads. RFC 8216 §6.3.3 tells a client not to start less than three target durations
   from the end. It is an inference that AVPlayer obeys this at the start. A device test must confirm it.
5. **Back 15 s** moves the position 15 s back. It stops at the start of the window.
6. A drag on the bar moves the position in the window when the listener releases the bar.
7. **Go live** moves the position to the effective offset behind the live edge. It does not move to the edge, so
   the buffer of ADR 0020 stays.
8. When the distance behind the live edge is more than the effective offset plus two target durations, the player
   shows the distance, for example "1:05 behind live", and **Go live**. At a smaller distance, it shows no distance
   and no **Go live**.
9. A station shows no live dot and no **Live now**. The glossary row "Live now" names a `podcast:liveItem`, and red
   is only for a live item that is live now (musicindex ADR 0067 items 39 to 48). A live item shows the dot and
   **Live now** at the effective offset (musicindex ADR 0045 R-LIVE-1).
10. **Pause** keeps the position. The live edge continues to move, so the distance grows. When the position is no
    longer in the window, the next **Play** makes a new item with the setting of ADR 0020 (item 4).

### Pause and Stop

1. An Icecast stream has no window. Its main control stays **Play** or **Stop** (ADR 0014).
2. An HLS stream and an on-demand item have **Play** or **Pause**. **Pause** keeps the item and its position.
3. The connection time limit and the chime of ADR 0014 and ADR 0021 apply only while the app connects. A pause is
   not a connection.

### A seek is not a stall

1. A wait for audio after a seek does not start the stall budget of ADR 0021. It does not play the chime.
2. A wait that continues 20 s after a seek is a stall from that time. Then the rules of ADR 0021 apply.

### The display after a seek

1. After a seek on HLS, the app reads the ID3 text of the new position (ADR 0025). The ICY sync of ADR 0011 selects
   the display state for that text.
2. When the sync holds no state for that text, the player shows the lines of the ICY text.
3. Inference: the display states that the relay sent for the window can be released already. The display can then
   show the ICY text lines after a seek back. A device test must confirm this.
4. The waiting display states, value ends and relay payloads wait on an audio clock, not on the phone clock. A pause
   stops the audio clock until the audio plays again. A seek moves it by the distance of the seek.
5. A new item after a pause (§The HLS window item 10) plays at the start offset, as at the first **Play**. Each
   waiting time then changes to its time of arrival plus its delay.
6. After a seek, the app does not know which relay payload plays. A heard dead block of ADR 0047 §Manual boost stops
   until its audio plays again, because a disabled Boost during a song is incorrect.

### The lock screen

The app enables only the commands of the source that plays. Each command keeps its standard meaning.

| Source | Commands |
| --- | --- |
| A track | play, pause, toggle play pause, next track, previous track, change playback position |
| An episode with songs | play, pause, toggle play pause, next track and previous track (songs), change playback position |
| An episode with no songs | play, pause, toggle play pause, skip backward 15 s, skip forward 30 s, change playback position |
| An Icecast station | play, pause, stop, toggle play pause. Pause stops the stream, as today. |
| An HLS station or live item | play, pause, toggle play pause, skip backward 15 s |

For an on-demand item, Now Playing gives the elapsed time, the duration and the rate, and
`MPNowPlayingInfoPropertyIsLiveStream` false. For a station and a live item, it stays true.

### The player screen

1. The main control is the only filled button of the screen (musicindex ADR 0080 R-ACT-1).
2. Previous, Next, **Back 15 s**, **Forward 30 s** and **Go live** are round icon buttons without a fill
   (musicindex ADR 0080 R-ACT-2).
3. Each control has a touch target of 44 points (musicindex ADR 0068 R-TARGET-1). The seek bar has a touch height of
   44 points.
4. The buttons keep their positions when the source changes. A control that a source does not have is not shown, and
   no other control moves into its position. The seek row has a slot with the height of the seek bar and one text line,
   for each source and each transport state. With an accessibility text size, the slot has one more line for the songs
   button. For Icecast, the slot is empty, takes no touch and has no accessibility element (musicindex ADR 0165
   R-VIDEO-4 items 1 and 2). A station and a live item also keep the space of the source line, because only an HLS
   source has the group **Quality** (ADR 0058 item 124).
5. Color is never the only sign of the live state. The dot has the word **Live now** (musicindex ADR 0068
   R-STATUS-1).
6. The live dot uses `entity.dark.live` (#ff453a) and `entity.light.live` (#d70015) of
   `~/build/musicindex-assets/tokens/tokens.json`. Red is only for a live item that is live now (musicindex ADR 0067
   items 39 to 48). With Reduce Motion, no item pulses (musicindex ADR 0068 R-A11Y-1).
7. VoiceOver reads the elapsed time and the remaining time as the value of the seek bar.
8. Below the controls, the player shows the auto-boost heart of ADR 0047 §The signals.

### The words

The player shows these new words: **Previous**, **Next**, **Pause**, **Back 15 s**, **Forward 30 s**, **Go live**,
"behind live", **Songs** and **Song**. Each word needs a glossary row, or an entry in "Shown Words With No Row",
before it ships (musicindex ADR 0087 R-WORD-13). The glossary has no "Song" row on 2026-12-02. musicindex commit `78d20a0` adds the row "Song, Songs" and puts the controls in "Shown Words With No
Row" ([request](../reviews/2026-12-02-shown-words-of-adr-0034-to-0036.md)). musicindex commit `1ff7d96` puts "Go
live" and "behind live" in "Shown Words With No Row". They give the position in the HLS window, not a
`podcast:liveItem` (operator choice, 2026-12-02).

### Open points

- No musicindex rule owns a seek mark, a "behind live" text or a lock screen command. This record uses the system
  tint for the song marks. A shared rule is a decision of the website session.
- Rainbrook has no copy of `tokens.json` and no check of it (musicindex ADR 0032 R-DOT-2). The change that adds the
  live dot adds the copy and the check.
- An episode with a `podcast:chapters` file and no value time splits gets no songs. musicindex gives no chapters
  address. A field for it crosses repositories and needs a musicindex ADR.

## Alternatives considered

- **Next and Previous for skip 30 s and 15 s on an episode with songs.** The listener then cannot go to the next
  song from the lock screen. A song of a music episode is a track, so the track commands keep their meaning.
- **Next on a station that goes to the next station.** This redefines the meaning of a track command. The HIG says
  not to do this.
- **Go live to the live edge.** The buffer of ADR 0020 is then zero, and the next network problem gives a stall.
- **Seek to the edge minus one segment.** RFC 8216 §6.3.3 tells a client not to start less than three target
  durations from the end of the playlist. Less audio ahead also gives a stall sooner.
- **Pause on Icecast.** A paused Icecast connection keeps the audio in the buffer, and the server can close it. The
  stream then starts again with a gap that the listener does not expect.
- **Song ends from `duration_secs`.** Adjacent splits overlap, so two songs can be current at the same time.

## Consequences

- A listener can go back in the station window, for example to hear a song name again.
- After a seek back, the station display can show the ICY text lines in place of the relay lines. See §The display
  after a seek.
- A paused HLS stream can need a new item when the listener comes back after more than the window.
- The lock screen changes its buttons when the source changes.
- An episode without value time splits has no song marks.

## Invariants

These rules apply while this decision is current. The case files of `musicindex-api` test the
rules of the crate. `TransportControlsTests` tests the source of a queue item and the side buttons.
`EpisodePlaySongsTests` tests that the app gives the answers of the crate to the player and to the song list:

- The controls and the lock screen commands of each source.
- The slot of the seek row for each source, and its height (`PlayerLayoutTests`).
- The 3 s rule of **Previous** for a track and for a song.
- The end of a song is the start of the next song.
- The effective offset, the clamp of three target durations before the live edge, and the **Go live** position.
- The **Go live** threshold of the effective offset plus two target durations.
- Previous within 3 s plays the newest history item, and an item from **Queue** keeps the context position.
- A wait after a seek does not start the stall budget for 20 s.

Manual check: the lock screen commands that `RadioPlayer` enables follow `transportLockCommands`. A test cannot examine
`MPRemoteCommandCenter` on Linux.

## Acceptance criteria

### Mechanical

- The case files of the crate and `TransportControlsTests` test each invariant above.
- The transport model exposes four values for each of the five sources: the main control, the Previous and Next
  action, the seek range and the lock screen commands. A test reads each value.
- `SeekPressTests` tests the two sides of each limit, the drag, the release position and the texts of the lens
  (musicindex ADR 0176 R-SEEKZOOM-1). A canceled touch has no test, because UIKit reports it to the view.
- The song list model exposes one song for each value time split with a remote item. The end of each song is the
  start of the next song. A test uses the 14 splits of the Two For Tunestr episode "Digital Disk"
  (feed `fafd2bfc-98ac-5010-9fcb-7403abfd420a`, track `a1715b0b-adb8-568b-acda-5e7e3528fd00`).
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- On an album track, **Previous** after 3 s goes to the start of the track, and within 3 s it goes to the track
  before it.
- On an episode with songs, the seek bar shows the song marks, and **Next** goes to the next song.
- On an episode with songs, the player, the mini player and the lock screen change to each song. Between the songs, they
  show the episode.
- On the lock screen, the commands follow the table of §The lock screen for each source.
- On the HLS station, **Back 15 s** goes back, and the player shows the time behind live. **Go live** comes back to
  the offset with no stall.
- A seek on HLS does not play the chime.
- With **Seek bar** set to **Plain**, a track shows the slider of a station. A tap, a drag and the lens operate, and no
  color shows. With **Colors**, the colors show again immediately.
- Change a typed station with two streams from HLS to Icecast in the source line. The cover, the title and the buttons
  do not move.
- On a live item, the live dot and **Live now** show at the offset, in light mode and in dark mode. A station shows
  no live dot.
