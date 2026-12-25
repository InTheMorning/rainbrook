# Plan: The Songs Of An Episode

- Status: Accepted by the orchestrator on 2026-12-25. The musicindex-lib work and packets 1 and 2 have code.
  Packet 3 waits for the layout that the operator selects.
- Request: operator, 2026-12-25: "i expect VTS to work for podcast episodes in rainbrook".
- Rules: [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The songs of an episode,
  [ADR 0047](../adr/0047-boosts.md) §Auto-boost of an on-demand item and §The value of an on-demand item,
  musicindex ADR 0114 (the amounts), ADR 0146 (the boost record) and ADR 0117 (the logic is in musicindex-lib).

This plan is advisory. Each rule goes into its record with the code.

A **split** is one `podcast:valueTimeSplit` of the episode. It is an established term of the specification.

## Facts

Each fact comes from musicindex.org on 2026-12-25 or from the named source.

- Episode 163 of Homegrown Hits has 16 splits, and Episode 164 has 19. Each has `remotePercentage` 99. None is local.
- One `POST /v1/track-batch?include=payment_routes` gave the routes of 16 of 16 songs and 18 of 19 songs. The
  missing one is split 6 of Episode 164. This closes the open point of ADR 0047 about the route.
- Two splits of Episode 163 and seven of Episode 164 overlap the next split, by 0.9 s to 4.6 s.
- The podcast read gives no title for the songs. The batch read gives the titles.
- `start_time` has fractions of a second. `start_time_secs` has only full seconds.
- The specification says nothing about an overlap (`docs/tags/value-time-split.md`). Its `startTime` is the time to
  stop the active recipients and start those of the split.
- `split_amount` pays nothing to a song block with no recipient. With 99 % for the song, the episode then gets 1 %,
  and the app does not send 99 %. Thus the caller must remove such a block.

## Rules That The Records Get

1. **Payable range.** A split pays from `start_time` to the earlier of `start_time` plus `duration` and the start of
   the next split. The start is in the range, and the end is not. With no duration, the range ends at the next start
   or at the end of the episode.
2. **Overlap.** The split that starts later pays from its start. The earlier split does not start again after it.
   When two splits have the same start, the last one in the feed pays. The publisher uses the same end (its ADR
   0045), and it agrees with the text of `startTime`.
3. **Boost in a split.** The song gets `remotePercentage`, and the episode gets the remainder, after the fees of the
   episode (ADR 0114 R-AMOUNT-4). A percentage below 0 is 0, and above 100 is 100, as the specification says.
4. **Boost in a split with an unknown song.** The song is not in the index, or it has no recipient that the app can
   pay. The recipients of the episode get the full amount, and the boost sheet says so. An auto-boost does not occur
   for this split.
5. **Boost after a failed read.** A failed read is not an unknown song. The app reads again at the start of the
   split and when the boost sheet opens. **Boost** is gray until the read is complete.
6. **Boost between the splits.** A manual boost pays the episode. No auto-boost occurs (ADR 0047).
7. **Local split.** A split with its own recipients pays them as a song block of 100 %. It is not a song, so it has
   no row and no auto-boost. It ends the payable range of the split before it.
8. **Boost record.** `episode` is "<song title> on <show title>" (musicindex ADR 0146 R-BOOSTSONG-2 item 6 and
   R-BOOSTSONG-3 item 3). For an unknown song and for a local split, the record names the episode (R-BOOSTSONG-4).
9. **Shown song.** The player and Now Playing show the title, the artist and the cover of the song during its payable
   range. Outside each range, they show the episode. An unknown song shows the episode.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Amounts | reuse | `~/build/musicindex-lib/value/src/amount.rs` | `split_amount` has the song block. |
| Batch read of tracks | extend | `~/build/musicindex-lib/api/src/feed_page.rs` | `send_track_batch` and `read_track_batch` are internal to the crate. |
| Value read of a track | extend | `~/build/musicindex-lib/api/src/boost/track_value.rs` | It reads the splits only for `has_songs`. |
| Shares and parts of a boost | extend | `~/build/musicindex-lib/api/src/boost/plan.rs` | `boost_shares` gives each recipient to the episode block. |
| Value of each play | extend | `~/build/musicindex-lib/api/src/boost/play_values.rs` | It has one payload for each play. |
| Play counter | extend | `~/build/musicindex-lib/api/src/player/on_demand.rs` | It counts one item, not each song. |
| Permission of an auto-boost | extend | `~/build/musicindex-lib/api/src/boost/overrides.rs` | `on_demand_permitted` refuses an episode with songs. |
| Boost record | extend | `~/build/musicindex-lib/api/src/boost/record.rs` | It has no show source for an episode. |
| Transport source | reuse | `~/build/musicindex-lib/api/src/player/transport.rs` | `on_demand` reads `has_songs`. |
| Split rows of the information sheet | reuse | `~/build/musicindex-lib/api/src/information.rs` | They hold shown text, not times and routes. The sheet does not change. |
| Position and boost moments in the app | extend | `Rainbrook/RadioPlayer.swift` | It sends each position to the play counter. |
| Value and heart in the app | extend | `Rainbrook/BoostModel.swift` | It reads the value when a play starts. |
| Transport buttons in the app | extend | `Rainbrook/Core/TransportControls.swift` | `hasSongs` is always nil. |

## Lib Brief

Goal: one result for both phone apps. The names are proposals, and the lib session can change them.

1. **Read.** `track_value_url` also asks for `local_value_time_splits`. `read_track_value` gives the splits: start,
   duration, percentage, and the remote GUIDs or the local recipients. It sorts them by `start_time`.
2. **Song read.** Give the batch request for the songs of an episode with `include=payment_routes`, and read the
   answer. Group: no medium group, as the information sheet does. A node with no `track_batch` gets one read for each
   song. Read the same song only one time. A result with `track` null and `superseded_by` gets one more read with
   the new feed GUID. The result of each song is: known, unknown or failed.
3. **Ranges.** One type gives, for a position: the split that pays (rules 1, 2 and 7), the shown song (rule 9), and
   the navigation song (ADR 0035 items 2, 5 and 6). It gives the target of **Previous** and **Next**: a position in
   the episode, or the next queue item.
4. **Amounts.** The payload of a split holds the song recipients, the percentage and the episode recipients.
   `boost_shares`, the preview, the routing fee and the decisions use `split_amount` with one song block (rules 3
   and 4). The identity of the payload is the song, so **Once per song each day** applies.
5. **Counter.** `OnDemandPlays` counts each song in its payable range. A boost moment occurs when the position leaves
   the navigation range: at the end, with **Previous** or **Next**, or with a seek. One event can give more than one
   moment, for example a song and the item, so the result is a list. A return to a song starts a new count. A seek
   in the same song gives no moment. The threshold uses the length of the payable range.
6. **Permission.** `on_demand_permitted` gives true for a known song of an episode. The episode itself gets no
   auto-boost when it has songs.
7. **Record.** Add a show source for an episode: "<song title> on <show title>" (rule 8).
8. **Text.** One text for rule 4 in the boost sheet, for example "This song is not in the index. The boost pays the
   show."

Cases in a shared case file:

- the overlap of splits 1 and 2 of Episode 164 (550.844 plus 290.12, then 839.001)
- the unknown song in split 6 of Episode 164, between two known songs
- 1,000 sats to a song with 99 %, with a fee recipient in the episode, and with the fee recipient of split 14
- a percentage of 0, of 120 and of none
- two splits with the same start, a split with no duration, and a local split
- a seek out of a song and back, a pause, and the end of the episode in a song
- a failed batch read, then a correct one

## Rainbrook Packets

1. **Boost.** The new pin, the song read, the song moments in `RadioPlayer` and `BoostModel`, the target of the boost
   sheet, and ADR 0047 with rules 1 to 8. The tests come first.
2. **Player.** The shown song in the player and in Now Playing, the real `hasSongs`, **Previous** and **Next**, and
   ADR 0035. Before the read is complete, the episode has the skips of 15 s and 30 s.
3. **Song list and marks.** Two or three layouts as screenshots for the operator. No record changes before the
   operator selects one.

## Layouts Of Packet 3

A prototype showed three layouts in the simulator with the 19 songs of Episode 164. Each has the same marks below the
seek bar and the same row: cover, title, artist and start time. The song that plays has a bold title and a speaker. A
tap on a row goes to the start of the song. The prototype is not in Git.

| Layout | Position of the list | For | Against |
| --- | --- | --- | --- |
| A | A section **Songs** in the **Up Next** sheet, below the item that plays | No new control. The cover keeps its size. | Nothing in the player names the songs. The next items of the queue are below 19 rows. |
| B | A button "Song 2 of 19" between the two times. It opens a sheet **Songs**. | The player shows the songs and the place in the episode. The queue does not change. | The cover is approximately 30 points smaller. |
| C | A button in the toolbar. The list replaces the cover. | The controls stay in view. | Only four rows show. The toolbar has two list icons that look almost the same. |

The recommendation is B. The operator has not selected a layout.

A song that musicindex does not have shows only its start time (ADR 0035 §The songs of an episode item 4). The row looks
empty. The website shows "Track not indexed" for the same split. The recommendation is to use that text and to change
item 4 with the code.

## Open Points

- **An episode of a private feed.** The app does not read its songs. ADR 0047 §Open Points has this default.
- **The lock screen.** An episode with songs gets **Previous** and **Next** in place of the skips (ADR 0035). The
  listener then has no skip of 15 s or 30 s for the talk between the songs. This is the rule of today, but no
  person has seen it with an episode.
- **ADR 0146.** The orchestrator selected the words of rule 8. The operator can change them.
