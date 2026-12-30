# ADR 0054: Stations and the sequence of their sources

- Status: accepted on 2026-12-19. The orchestrator session relayed the operator choice to consolidate the station
  decision. The visual acceptance criteria are open.
- Date: 2026-12-19
- Revised: 2026-12-24, item 17. The source line of the player replaces the text "Alternate stream" (musicindex ADR 0165
  R-SELECT-5 item 3).
- Revised: 2026-12-24, items 10, 16 and 17 and the new items 19 to 21. A typed station keeps the stream that the
  listener selected (operator choice, relayed by the orchestrator session: "A but also remember", musicindex ADR 0165
  R-SELECT-6).
- Revised: 2026-12-24, item 13 and the new items 22 to 24. A typed station keeps the selected quality, and a failed
  quality goes back to the usual quality first (musicindex ADR 0165 R-SELECT-7, ADR 0140 R-STATION-3 item 5 and
  ADR 0150 R-SOURCEORDER-2 item 6).
- Supersedes: [ADR 0017](../archive/adr/0017-stations-with-alternate-stream.md), Stations with an alternate stream.
  This record restates each live rule of ADR 0017. It includes the changes of [ADR 0029](0029-the-app-name-is-rainbrook.md)
  Decision 5, [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) items 6 to 10,
  [ADR 0051](../archive/adr/0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md) and musicindex ADR 0150.
- Changes: [ADR 0051](../archive/adr/0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md) item 17. The candidates of
  the play result go to `SourceTrial` in their sequence. The words "primary stream" and "alternate stream" mean the
  first source and each source after it.
- Uses:
  - musicindex ADR 0150 (`docs/adr/0150-a-client-tries-each-media-source-and-each-live-value-in-order.md` in
    musicindex) R-SOURCEORDER-1, R-SOURCEORDER-2 and R-SOURCEORDER-3 items 4 and 5.
  - musicindex ADR 0140 R-STATION-1 to R-STATION-4 (the station rules in the crate `musicindex-api`).
  - musicindex ADR 0165 (`docs/adr/0165-the-phone-apps-show-video-and-let-the-listener-select-a-source.md` in
    musicindex) R-SELECT-1 item 6, R-SELECT-3 item 3 and R-SELECT-6 and R-SELECT-7 (the selected stream and quality
    of a typed station).
- Related:
  - [ADR 0011](0011-icy-sync-of-the-relay-display.md): a change of source starts a new ICY session.
  - [ADR 0047](0047-boosts.md): a change of source ends the trigger session.
  - [ADR 0021](0021-stalls-on-a-bad-network.md): the stall budget of a stream that played.
  - [ADR 0053](0053-a-pause-limit-and-an-offline-drop-limit.md): the offline drop limit.
  - [ADR 0006](0006-audio-session-off-main-thread.md): blocking work stays off the main thread.
- Class: situational. Supersede this record when the station data, the source sequence or the position of the
  station list changes.

## Context

ADR 0017 gave a station a primary stream and one second stream. ADR 0029, ADR 0048 and ADR 0051 then changed
its first start rule, its list and its data. musicindex ADR 0150 gives each record a list of candidates, and the
crate `SourceTrial` gives the sequence of the sources. The fallback of ADR 0017 is one condition of that sequence.
ADR 0017 had three "Changed by" lines, so this record restates its live rules in one record.

## Decision

### The station

1. A typed station has these fields:
   - **Name**: 1 to 40 characters. An empty name gives the host of the first stream.
   - **Stream**: the first stream URL. It is necessary.
   - **Alternate stream**: an optional second stream URL. It must not be equal to the first stream.
   - **Live value address**: an optional relay event URL, with the rules of `parseRelayEvent` (ADR 0008).
2. The crate `musicindex-api` checks the fields and keeps the station rules (ADR 0058 items 87 and 94). Swift keeps
   no station rule.
3. The app keeps a maximum of 20 stations of each kind together. The crate refuses a 21st station (ADR 0058
   item 90).
4. The app has no first start rule. With no stored station list, the list is empty and no station is selected
   (ADR 0029 Decision 5).

### The station list

5. The station list is in the Live tab, in **My Stations** (ADR 0058 items 84 to 90). ADR 0058 items 6 to 10 give
   the rows, the plus button, the more button and **Delete Station**.
6. A tap on a station selects it and starts its playback. A station from a feed waits for the read of its feed. A
   failure of the source that played before does not end this wait.
7. The editor has **Save**. **Save** is not active while the stream field is empty. If a field is not correct,
   **Save** shows the error and does not save.
8. A delete of the selected station stops the playback, and no station is selected.
9. The App Intents and the `rainbrook://play` URL play the selected station.

### The source sequence

10. The play result of a station gives its candidates. A typed station has one candidate for each stream. The
    selected stream is first, and the other stream follows it (item 19). A station from a feed has the candidates of
    its feed (ADR 0058 item 91, musicindex ADR 0150 R-SOURCEORDER-3 item 4).
11. The app gives its list of playable types to the crate. The crate removes the candidates that the app cannot
    play. A candidate with no type stays in its position (R-SOURCEORDER-1 item 3, R-SOURCEORDER-3 item 5).
12. The player tries each source in the sequence of `SourceTrial` (R-SOURCEORDER-2). Each source has 15 seconds for
    the first audio. When a source fails before its first audio, the player tries the next source.
13. A source fails when one of these occurs:
    - The player item fails.
    - The source gives no audio in its 15 seconds.
    - The stream ends.

   After a selected quality fails, item 23 applies first.
14. A drop of a source that played starts the stall budget of ADR 0021 and the drop limit of ADR 0053. When the
    budget or the drop limit ends with no playback, the player tries the next source (R-SOURCEORDER-2 item 4).
15. After the last source, playback stops with the load error.
16. The player does not go back to an earlier source in the same playback session, unless the listener selects it in
    the menu of the source line. The next **Play** starts with the first source of item 10 again.
17. The source line of the player names the entry that plays (ADR 0058 items 111 and 112). For a typed station with two
    streams, the entries are "Stream" and "Alternate stream", in the sequence of the fields (R-SELECT-6 item 1).
18. For the ICY sync and the boost trigger, a change of source is a new session:
    - The ICY sync has no ICY text until the first text of the new source. Its list of display states stays,
      because those states arrive before the audio.
    - The trigger drops its candidate. The paid blocks and the payloads stay.
    - The relay connection does not change.

### The selected stream of a typed station

19. When the listener selects an entry of a typed station, the player sends `selectStream` to the crate station list.
    The crate stores the stream in the station record (musicindex ADR 0140 R-STATION-3 item 4). With no stored stream,
    the first stream is first.
20. A failure of a source does not send this event, so the next **Play** starts with the selected stream again
    (R-SELECT-6 item 4). A station from a feed and a live item store no selection (R-SELECT-3 item 3).
21. The station editor reads `stream` and `alternateStream` of the row, not the candidates. The row in **My Stations**
    shows the host of the first stream, also when the alternate stream is selected. **Copy Stream URL** copies the
    selected stream. The last two rules are choices of this session, open for the operator.

### The selected quality of a typed station

22. When the listener selects a variant in the group **Quality** (ADR 0058 item 124), the player sends `selectQuality`
    to the crate station list. The crate stores the bandwidth in the station record. The next **Play** uses it as the
    maximum bandwidth, for each of the two streams. A station from a feed and a live item store no quality.
23. When a source fails with a selected quality, the player starts the same source with the usual quality. When that also
    fails, the next source of item 12 starts. The stored value does not change.
24. A selection of **Usual quality** removes the stored value. After a failure, this entry already has the check mark. A
    tap on it then removes the value, and the sound continues with no new start.

## Alternatives considered

- **A list of stream URLs only.** The **Live value address** then does not follow the station.
- **Go back to the first source after a time.** Each change between HLS and Icecast repeats or misses audio,
  because the two streams have different delays.
- **Keep the ICY session across a change of source.** The streams have different delays, so the trigger can see a
  change back as a repeat or as a new track. A new session can miss one auto-boost, but it does not pay two times.
- **Keep the sequence of the sources in Swift.** musicindex ADR 0150 puts the sequence in the crate, so that the two
  apps use the same sequence.

## Consequences

- When the first source fails, it costs a maximum of 15 seconds before the next source starts.
- After a change of source, the display shows the default text until the first title of the new source arrives.
- A long drop with no network tries each source in turn before the load error shows.

## Open Points

1. **A change of source keeps the newest display state as the timed relay track.** Deferred on 2026-11-24 (operator
   choice, relayed by the orchestrator session), see the payment risk. The two streams have different delays.
   During that difference, a manual boost to the newest display state can pay the artist of an incorrect song. A
   time with no target cannot pay an incorrect artist.

## Invariants

These rules apply while this decision is current.

- The station field rules, the limit of 20 and the selection rules. The case files of `musicindex-api` and
  `StationStoreTests` enforce them.
- The source sequence and the 15 seconds. The case files of `SourceTrial` in musicindex-lib and `TrackSourcesTests`
  enforce them.
- One session for each source, and the new ICY and trigger session after a change. Manual check: examine
  `RadioPlayer` and `TrackInfoModel`.

## Acceptance criteria

### Mechanical

- Each invariant test above exists and passes.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- A tap on a station plays it. The artwork and the title of that station show.
- Give a station a first stream that does not play. The station plays the second stream after a maximum of 15
  seconds.
- Tap a station with a stream that does not play. Immediately tap a station from a feed that answers slowly. The second
  station plays when its feed answers. A test cannot make this check, because `RadioPlayer` is not in `Rainbrook/Core/`
  and the data of the UI tests has no slow feed answer.
- The HLS stream shows the title and the artwork of the track.
- Siri and the Shortcuts **Play** action play the selected station.
