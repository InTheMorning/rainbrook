# ADR 0047: Boosts

- Status: accepted. The rules of ADR 0036 have code, as ADR 0036 gave. The heart of §The signals items 1 to 8 has code
  for an on-demand play and for a station candidate or a live item candidate. The boosts of the songs of an episode have code.
  The visual acceptance criteria are open.
- Date: 2026-12-09
- Supersedes: [ADR 0036](../archive/adr/0036-boosts.md), Boosts. ADR 0036 had three "Changed by" lines (ADR 0038,
  ADR 0039 and ADR 0040). The auto-boost heart of design B is a fourth change. This record restates each live rule of
  ADR 0036, with the changes of those three records, and keeps its section names.
- Changed by: musicindex ADR 0145 (`docs/adr/0145-the-about-screen-and-the-boost-text-notice-of-the-phone-apps.md`
  in musicindex), R-ABOUT-5 and R-ABOUT-6: §Settings has no **App name**, the sender name field is **Your name**, and §The payment sends the
  fixed app name. The name is the default of each boost, and the boost sheet has a name row (§Settings, §Manual boost).
- Changed by: musicindex ADR 0146 (`docs/adr/0146-the-boost-record-of-a-song-names-the-song-and-the-show.md` in
  musicindex), R-BOOSTSONG-3: §The payment gives `episode` of a song payload as the song title with the show.
- Changes: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 39. The player shows the
  auto-boost heart of §The signals, not the auto-boost line.
- Changes: [ADR 0035](0035-transport-seek-and-the-hls-window.md) §The player screen item 8. Below the controls, the player
  shows the auto-boost heart of §The signals.
- Operator choice, 2026-12-09: the operator selected design B. The orchestrator session relayed the choice and, on
  the same day, the timing of the heart: it fills during the minimum play time, stays full until the boost moment,
  and pulses at the send. The source is `research_notes/ui-design/design-b/README.md` of musicindex-research, item
  P-8 and §Auto-boost, commit `a185f5b`.
- Revised: 2026-12-25. §Auto-boost of an on-demand item, §The value of an on-demand item and §Manual boost give the
  boosts of the songs of an episode. The source is [the plan](../plans/2026-12-25-episode-songs.md), rules 1 to 8.
- Revised: 2026-12-22. §The limits: an auto-boost with no connected wallet adds no block and no song to the records.
- Operator choice, 2026-12-27, relayed by the orchestrator session: no boost pays a payload that matches only the title
  of the track. This changes §The pairing. ADR 0026 §The title pairing has the rule.
- Operator choice, 2026-12-20, relayed by the orchestrator session: with no wallet, a tap on the heart opens the
  wallet page (§The signals item 6). The source is the task
  [boost no wallet task 001](../tasks/boost-no-wallet-task-001-open-wallet.md).
- Operator choice, 2026-12-02: the operator stated that a **Boost** button that turns gray before the song ends for
  the listener is wrong.
- Operator choice, 2026-12-06, relayed by the orchestrator session: a manual boost of a queue track pays the value
  of its play. A play with no payable destination keeps **Boost** gray.
- Operator choice, 2026-12-02: the operator approved the auto-boost defaults, the scope switches and the overrides of
  the playback mockup (the private artifact "Rainbrook browser layout", boards 11 and 12).
- Operator choice, 2026-12-11, relayed by the orchestrator session: a `song` block of a Socket.IO source is a song,
  the same as `music` (defect correction). musicindex-lib `b688ce0` maps the two types to a song block.
- Operator choice, 2026-12-02: the listener selects which block types of a Socket.IO source get an auto-boost
  (ADR 0038).
- Operator choice, 2026-12-03: the listener can set the daily limit to a custom amount, or to no limit. The default
  is **No limit** (ADR 0039).
- Class: situational. Supersede this record when the app pays by a different trigger, by a different method, or from
  a different value source.
- Related:
  - [ADR 0007](0007-nwc-wallet-configuration.md): the wallet connection, the secret and the wallet budget.
  - [ADR 0011](0011-icy-sync-of-the-relay-display.md): the ICY text tells when the listener hears a track.
  - [ADR 0023](0023-boost-metadata-for-each-recipient.md): the keys `podcast`, `uuid` and `action`, and the keysend
    path of a lightning address.
  - [ADR 0024](0024-song-line-is-the-icy-key.md) §The Chapter Change: a chapter change of an episode file.
  - [ADR 0026](0026-dead-block-title-and-artist-title-payload.md): the dead block and the title pairing.
  - [ADR 0028](0028-station-title-and-image-from-the-dead-block.md): the manual target when a value block ended.
  - [ADR 0032](0032-curiohoster-socket-io-live-value.md) and [ADR 0038](0038-socket-io-timing-and-auto-boost.md):
    the Socket.IO source and its timing.
  - [ADR 0034](0034-the-playback-queue.md): the queue of on-demand items.
  - [ADR 0035](0035-transport-seek-and-the-hls-window.md): Previous, Next, seek and the songs of an episode.
  - [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md): the Boosts screen, the Auto-boost screen,
    the player and the boost sheet.
  - [ADR 0046](0046-design-b-tabs-library-segments-and-one-list-menu.md): design B.
- Evidence:
  - musicindex `docs/glossary.md`: "Auto-boost" is a payment with the bLIP-10 field `action` `auto`.
  - `~/build/musicindex-research/research_notes/music-feeds/v4v-music-podcast-feeds.md`: the identity of a song in an
    episode comes from the value time splits of the feed.

## Context

ADR 0036 gave the boosts on 2026-12-02. ADR 0038 gave the song key of a Socket.IO source and the block types. ADR 0039
gave the custom daily limit and **No limit**. ADR 0040 moved the boost settings to the Boosts screen and the
Auto-boost screen. It also removed the artist target of an override and gave the boost sheet. These three records changed
ADR 0036, so it had three "Changed by" lines.

On 2026-12-09 the operator selected design B (ADR 0046). Its item P-8 removes the auto-boost line from the player.
The **Boost** heart fills while the play time grows, and the amount shows below the heart. That is a fourth change.
Thus this record restates each live rule of ADR 0036 with the changes of ADR 0038, ADR 0039 and ADR 0040. It keeps
the section names of ADR 0036.

A reference to "ADR 0036 §NAME" in a current document reads as "ADR 0047 §NAME".

The history before 2026-12-02 follows. ADR 0013 added the manual boost and the auto-boost of a station track.
ADR 0016 added the switch back, the minimum play time and the retry. ADR 0023, ADR 0024, ADR 0026 and ADR 0028 changed
parts of them.

ADR 0034 and ADR 0035 add on-demand items: a track of an album or a playlist, an episode, and a song in an episode.
An on-demand item has no ICY text, so the trigger of a station does not apply to it. A listener can also seek or skip
in an on-demand item. The time of the clock is then not the time that the listener heard.

On 2026-12-02 the operator approved these additions in the playback mockup:

- An auto-boost of an on-demand item counts the audio that played.
- Switches that set where auto-boost applies.
- Overrides of the amount for one release, episode, artist, show or station.
- A signal before and after each auto-boost.

Facts on 2026-12-02 (`BoostSettings.swift`, `SpendingLimit`):

- Auto-boost is off by default. **Boost amount** is 100 sats. **Minimum play time** is 60 s.
- The daily limit had the choices 100, 500, 1,000, 2,500, 5,000 and 10,000 sats. ADR 0039 adds **Custom** and
  **No limit** (§The limits).
- The app has no override.

## Decision

### Settings

The boost items are on the **Boosts** screen and the **Auto-boost** screen of Settings (ADR 0058 §The Boosts screen
and §The Auto-boost screen). They are active only when a wallet is connected. Each change applies at once
(ADR 0058 §The save method). The items:

- **Auto-boost**: on or off. The default is off. It is on the Auto-boost screen.
- **Boost amount**: a whole number of sats from 1 to 100,000. The default is 100. Auto-boost pays this amount when
  no override applies. A manual boost starts with this amount.
- **Boost message**: the message of each auto-boost. A maximum of 200 characters. The default is empty.
- **Your name**: the default sender name of each boost, automatic and manual. It is not an auto-boost setting. A
  maximum of 64 characters. The default is empty. A manual boost starts with this name (musicindex ADR 0145 R-ABOUT-5
  items 6 and 9).
- The daily limit of §The limits. It is only on the Auto-boost screen.

The stored value of a number field stays the last valid value while the text is not valid (ADR 0058 item 17).

### The trigger

`BoostTrigger` in `Rainbrook/Core/` decides when the listener heard a station track from its start to its end. Its
inputs are the ICY texts of the session (ADR 0011) and the end of the session. Each ICY text comes with the relay
track that ICY sync selects for it.

1. The first ICY text of a session starts no candidate, because the listener joined in the middle of that track.
2. A change of the ICY text to a non-empty text T starts a candidate for T. The text before T is P.
3. While a candidate runs, the trigger keeps the newest relay track that ICY sync selected for T.
4. A change of the ICY text from T to a text that is not T and not P completes the candidate. An empty text also
   completes it.
5. A change of the ICY text from T back to P follows §The switch back.
6. The end of the session drops the candidate: Stop, a playback error, a change of the **Live value address**, or a
   seek in the HLS window (ADR 0035). A new player item after a long pause also drops it (ADR 0035 §The HLS window
   item 10). A pause on HLS that keeps the item does not drop the candidate (§The minimum play time).
7. A stall or a reconnect with no change of the ICY text does not change the candidate.
8. A chapter change of an episode file completes a candidate and starts a new one with no change of the ICY text
   (ADR 0024 §The Chapter Change).
9. A Socket.IO source gives a song key in the place of an ICY text (ADR 0038 items 4 and 5):
   - A state with a value identity, and with a block type that is on in §Where auto-boost applies, gives the key
     `eventGuid` and `blockGuid`. Each other state gives an empty key. A payload that gives no state gives no key.
   - The trigger uses the key as it uses an ICY text. The state is the selected track of that key.
   - A change back to the key before the current key is a repeat, because the two blocks are the same. The candidate
     is dropped.
   - When the Socket.IO client connects again, a key that does not change keeps the candidate (item 7). A different
     key ends the session of the trigger. The candidate is dropped, and the new key starts no candidate.

### The switch back

- The trigger keeps the `blockGuid` of the newest selected track for the present text and for the text before it.
- A change of the ICY text from T back to P, while a candidate for T runs:
  - A switch back has two known blocks that are different: the block of the earlier play of P, and the block of the
    selected track for the new P. The candidate for T completes, and a new candidate for P starts.
  - Else it is a reconnect repeat. The candidate for T is dropped.

So a switch back gets an auto-boost only when the publisher gives a new block. An unknown block stays a repeat. This
can miss an auto-boost, but it never pays twice.

### Auto-boost of an on-demand item

`OnDemandPlays` of musicindex-lib counts the audio that played for each on-demand item and each song of an episode.

1. The count adds only the time that the player played at a rate more than zero. A seek adds no time. A seek back
   and a second play of the same audio add time.
2. The count of a song in an episode adds only the audio in the payable range of that song. The payable range starts
   at `start_time`. It ends at the earlier of `start_time` plus `duration` and the start of the next split, remote or
   local. The start is in the range, and the end is not. With no duration, it ends at the next start or at the end of
   the episode. Talk outside each payable range adds no time.
   - When two splits overlap, the later split pays from its start. The earlier split does not start again after it.
   - When two splits have the same start, the last one in the feed pays.
3. The **boost moment** of a track is the time when the listener leaves it: the track ends, or the listener goes to a
   different item with Next, Previous or a tap. A restart of the same track with Previous is not a boost moment, and
   the count continues.
4. The boost moment of a song in an episode is the time when the position leaves the range of that song
   (ADR 0035 §The songs of an episode). This occurs when the song plays to its end, with Next or Previous, or with a
   seek.
5. The boost moment of an episode with no songs is the end of the episode, or the time when the listener leaves it.
6. The threshold is the smaller of **Minimum play time** and the duration of the item. At the boost moment, an
   auto-boost occurs when the count is a minimum of the threshold. Thus a song shorter than **Minimum play time** gets an auto-boost when it plays to its
   end.
7. A **play** of an item starts when the item becomes the current item, and ends at its boost moment. Each play has
   its own count, from zero. A play gets a maximum of one auto-boost. For a song in an episode, each visit is a play:
   it starts at the entry into the song and ends at its boost moment. Thus a return to a song starts a new count.
8. A pause is not a boost moment. A station or a live item that starts from an on-demand item is not a boost moment.
   The play waits, and it continues with its count when the queue plays again (ADR 0034 §A station and a live item).
9. A stop of the app drops the count.

### The value of an on-demand item

1. A track of an album or a playlist pays the value recipients of that track, from musicindex.
2. A song in an episode pays the value time split of that song. musicindex ADR 0114 R-AMOUNT-4 gives the part of
   the recipients of the remote item and of the episode. The song gets `remotePercentage`, limited to 0 to 100. The
   episode gets the remainder, after its fees.
3. An episode with no songs pays the recipients of the episode.
4. §Payable destinations, §The split and §The payment apply to each of these recipients.
5. A track of an album or a playlist reads its recipients from
   `GET /v1/feeds/{feed_guid}/tracks/{track_guid}?include=payment_routes`. Stophammer `docs/API.md` at `e829451`
   (lines 2423 to 2430) says that `payment_routes` gives only the routes that a client can pay, and that a track with
   no stored route gets the routes of its feed. `route_type` is the `type` of §Payable destinations.
6. The episode read gives its value time splits. `POST /v1/track-batch?include=payment_routes` gives the recipients of
   the songs in one request. `EpisodeSongs` of musicindex-lib owns the reads and gives the value for a position.
7. An **unknown song** is not in the index, or it has no recipient that the app can pay. A manual boost pays the full
   amount to the episode, and the boost sheet says so. No auto-boost occurs.
8. A failed read is not an unknown song. The app reads again when the position enters the split and when the boost
   sheet opens. No boost of that song occurs before a complete read. A song visit that ends while the read runs waits
   for its result. When the read ends after midnight, that visit gives no auto-boost.
9. Between the splits, a manual boost pays the episode, and no auto-boost occurs.
10. A **local split** has its own recipients. A manual boost pays them as a song block of 100 %. It is not a song, so it
    gets no auto-boost.
11. The boost record of a song names the song and the show (musicindex ADR 0146 R-BOOSTSONG-3). The record of an unknown
    song and of a local split names the episode.

### Where auto-boost applies

The Auto-boost screen has these groups. ADR 0058 item 29 gives the footers.

1. **Auto-boost**:
   - **Auto-boost**: on or off. The default is off.
   - **Minimum play time**, from §The minimum play time.
   - The group has no **Boost amount** row. Its footer gives the amount of §Settings.
   - **Once per song each day**: on or off. The default is on. When it is on, a song gets a maximum of one
     auto-boost in one local day. The song identity is the `feedGuid` and the `itemGuid` of its value. A value with
     no `itemGuid` has no song identity, and only the block rule of §The limits applies to it.
2. **Where it applies**:
   - **Stations and live items**: on or off. The default is on. It applies to each station track, also to each
     chapter song of an episode file on a station (ADR 0024).
   - **Songs in podcast episodes**: each song of an on-demand episode (ADR 0035 §The songs of an episode). It is
     always on when **Auto-boost** is on.
   - **Episodes without songs**: on or off. The default is off. When it is on, an episode with no songs pays the
     amount once at its boost moment.
   - A track of an album or a playlist always gets an auto-boost when **Auto-boost** is on.
3. **Live show blocks**, below **Stations and live items** (ADR 0038 items 9 to 11). One switch for each block type
   of a Socket.IO source:
   - **Songs**: the types `music` and `song`. The default is on.
   - **Chapters**: the type `chapter`. The default is off.
   - **Show**: the type `podcast`. The default is off.
   - **Other blocks**: each other type. The default is off.
   - The group is disabled while **Stations and live items** is off. A change of a switch applies to the next state.
     A candidate that runs does not change.
4. **Limit**: **Daily limit** and **Sats sent today** (§The limits). This is the only screen of the daily limit.
5. **Overrides**: one row for each override, with its amount or "Off". A tap opens the override sheet.

Talk between songs of an episode gets no auto-boost.

### Overrides

1. An override has one of three choices: **Use the default**, **A different amount** or **Never auto-boost**.
   **Use the default** removes the override.
2. An override applies to one of these targets: a release, an episode, a show or a station. An override has no artist
   target (ADR 0058 item 29). The app deleted each stored artist override at the first start of the version of
   ADR 0040.
3. First, the switch of §Where auto-boost applies must permit the item. Then the app selects the most specific
   override:
   1. the release of the track, or the episode,
   2. the show of the episode,
   3. the station that plays,
   4. else the **Boost amount**.
4. For a song in an episode, the episode and the show are the targets, because the boost pays the split of the
   episode.
5. For a station track, the release target is the `feedGuid` of the payload.
6. **Never auto-boost** gives no auto-boost for that target. A manual boost still works.
7. The amount of **A different amount** follows the limits of **Boost amount**.
8. The daily limit applies to each override (§The limits).
9. The override sheet opens from three places. These are the **Auto-boost** section of the boost sheet (ADR 0058
   item 56), **Auto-boost** of a release page (ADR 0058 item 32) and the Auto-boost screen. That screen lists each
   override.
10. The app stores the overrides in `UserDefaults` with the other boost settings. It keeps a release by its feed
    GUID, an episode by its item GUID, and a station by its station identifier.
11. For a track of an album or a playlist, the release target is the `feed_guid` of the track. The station target
    does not apply, because no station plays.

### The signals

An auto-boost is an automatic payment. The app shows it before and after it occurs. The player shows it on the
**Boost** heart, with no text line (ADR 0046 §Context, design B item P-8).

1. **Before**: while an auto-boost can occur for the item that plays, the heart of the **Boost** button fills from
   the bottom. The fill part is the play time divided by the threshold, from 0 to 1. The threshold of a station
   candidate is **Minimum play time**. The threshold of an on-demand play is the threshold of §Auto-boost of an
   on-demand item item 6.
2. When the fill part is 1, the heart stays full until the boost moment. The send occurs at the boost moment, as
   §The trigger and §Auto-boost of an on-demand item give. A full heart does not send.
3. While an auto-boost can occur, the amount of the auto-boost shows below the heart, for example "100". The
   amount is the override amount, else **Boost amount** (§Overrides item 3).
4. At the send, the heart gives one short pulse. Then it has no fill, and the next play fills it from 0.
5. When the auto-boost fails, the heart shows a red mark. The mark stays until the next play starts or the next
   result. The **Auto-boost** section of the boost sheet tells what failed and what the listener can do (musicindex
   ADR 0085 R-MSG-1).
6. When **Auto-boost** is off, or when no auto-boost can occur for the item, the heart has no fill and no amount.
   With no wallet, the heart is gray but active. A tap opens the wallet page of Settings in a sheet. The VoiceOver
   hint is "Set up a wallet to boost." With a wallet and no payable target, the heart is not active (ADR 0058
   item 2).
7. The VoiceOver label of the button is "Boost". Its value gives the auto-boost:
   - Before the threshold: "Auto-boost sends 100 sats when this song ends, after 36 more seconds."
   - After the threshold: "Auto-boost sends 100 sats when this song ends."
   - When no auto-boost can occur, the value is the reason, for example "Auto-boost is off for this release".
8. With Reduce Motion on, the fill changes in steps of one quarter, and the heart gives no pulse.
9. The **Auto-boost** section of the boost sheet shows the auto-boost line (ADR 0058 item 56). Before the threshold,
   the line gives the amount and the play time that remains, for example "100 sats when this song ends, after 0:26
   more". After the threshold, it gives "100 sats when this song ends". When no auto-boost can occur, the line says
   why, for example "Auto-boost is off for this release".
10. **After**: the section also shows the newest result, with the title of the item, the amount and the recipients.
    It stays until the next result. The entry is in **Boost history**.
11. The app shows no transient toast (musicindex ADR 0026 R-NOTICE-1). Color is never the only sign of the result
    (musicindex ADR 0068 R-STATUS-1): the red mark comes with the text of item 5 and the history entry.
12. A tap on the auto-boost line opens the override sheet of the item.

### Manual boost

- The player screen has a **Boost** button (ADR 0058 item 39). It is active when the track that the listener hears has a
  payable payload. The button follows what the listener hears, not what the station sends now. There is no manual
  target in these conditions:
  - The value block of the selected station track ended (ADR 0028 rule 6).
  - The newest payload that the listener hears is the dead block.
- The relay sends a payload before its audio plays. So each payload from the relay value client, also a snapshot and
  a replay, gets an audio time: the time of arrival plus the display delay of ADR 0028 rule 13.
  - At its audio time, a payload becomes the newest heard payload.
  - The audio plays in the sequence of arrival. A newer payload does not cancel the audio time of an earlier payload.
    When a newer payload gets an earlier time, for example after the buffer became shorter, each earlier payload
    played before it.
  - A repeat of the last payload keeps its first audio time. A payload after a different payload is a new occurrence,
    also with the same `blockGuid`, as at the next jingle or in the replay after a snapshot.
  - The dead block that the listener hears stays in effect also when the list of payloads removes it.
- A Socket.IO payload goes to the boost model when its state arrives, with no display delay (ADR 0038 items 1 and
  2). Thus **Boost** follows the shown state at once, also for a dead block.
- While a queue track plays, the manual target is the current play of that track. The payload is the value of the
  play (§The value of an on-demand item), which the auto-boost of the play also uses. There is no manual target while
  the app reads the value, and when the value has no payable destination. The auto-boost does not make **Boost**
  gray. The target goes away only when the play ends: the track ends, or the listener goes to a different item. The
  next play gives its own target. The station conditions above do not apply to a queue track.
- While an episode with songs plays, the target follows the position (§The value of an on-demand item items 2 and 7 to
  10). **Boost** is gray while the app reads the song at the position. After a failed read, **Boost** is active, and
  **Send** is gray until the new read is complete.
- The pairing of a payload to a track does not wait. The auto-boost of the song that ended does not use these
  conditions.
- The button opens the boost sheet of ADR 0058 §The boost sheet, with the amount from **Boost amount**, an empty
  message and the stored sender name. The listener can change each of them, then tap **Send**.
- The name row of the boost sheet applies to one boost. A change there does not change the stored name, and an empty row
  gives a boost with no sender name (musicindex ADR 0145 R-ABOUT-5 items 9 and 10). A retry sends the record of its
  boost, with the name of that boost.
- A manual boost pays the payload of the track that the listener hears when the sheet opens.
- The sheet shows the split before **Send**, in **Payments** (ADR 0058 item 55). The sats are what the app pays,
  after §The split. A recipient with no payment shows 0 sats.
- Below the split, the sheet shows the estimate of the routing fees of §The routing fee, before **Send**.
- The app shows the result in the sheet, and adds it to the history.
- After the boost, the sheet stays open, and **Boost history** opens with the new entry at the top (ADR 0058
  item 54).
- A manual boost does not use the trigger, the overrides or the paid block set of auto-boost.

### The pairing

`BoostPairing` in `Rainbrook/Core/` selects the payload to pay for a relay track.

- The app keeps the last 8 payloads of the session, newest first, without a duplicate `blockGuid`.
- If the relay track has `value.blockGuid`, the app pays only the payload with that `blockGuid`. If the app does not
  hold it, there is no boost.
- Else the app pays a payload by the title pairing of ADR 0026: the newest payable payload with a `title` equal to the
  key of the relay track. A `title` equal only to the title of the track gives no boost.
- No relay track gives no boost. A payload with no payable destination gives no boost.

`TrackDisplay` decodes the optional `value {eventGuid, blockGuid}` of a display track. A display track without it is
valid.

### Payable destinations

- A destination with `type` equal to `node` is a keysend destination. Its `address` must be 66 hexadecimal
  characters.
- A destination with `type` equal to `lnaddress` is a lightning address destination. Its `address` must have the form
  `name@host`.
- The app never pays a lightning address whose host ends in `.invalid`, `.example`, `.test` or `.localhost`, or is
  `example.com`, `example.net` or `example.org`. This rule excludes the dead block for each title (ADR 0026 §The
  dead block).
- The app never pays a payload with the default title "No V4V track playing". This rule is not sufficient alone,
  because the station can set a different title (ADR 0026).
- The app ignores a destination of a different type and a destination without a valid split. A JSON boolean is not a
  valid split.

### The split

`BoostSplit` in `Rainbrook/Core/` gets the part of each recipient entry in millisats from `musicindex-value`, through
the binding `MusicIndexFFI` (musicindex ADR 0117 R-CORE-8). The crate applies musicindex ADR 0114 R-AMOUNT-1 to
R-AMOUNT-5 with the shares method of musicindex ADR 0075 R-VALUE-5. This record does not restate those rules. The
binding runs the case file `value/cases/amounts.json` in musicindex-lib (musicindex ADR 0117 R-CORE-5 item 2).

1. A live payload gives the entries of one value block: its payable destinations, in payload order. A live payload
   has no app recipient and no value time split.
2. A keysend part pays its millisats.
3. A lightning address part pays its millisats rounded down to full sats, on the keysend path and on the invoice
   path. An LNURL server can refuse an amount that is not full sats, and the invoice amount must be equal to the
   requested amount (§The payment). One amount for each part keeps one amount in the retry data.
4. The app sends no payment for a part of 0 after step 3.
5. The sheet shows the percentage of each entry with the shares method and one decimal, and the sats that the app
   pays, with 0 to 3 decimals (ADR 0058 item 55).

Main session choice, 2026-12-04: items 2 to 5. musicindex ADR 0114 R-AMOUNT-1 item 3 lets a payment method with no
millisats round to full sats. The orchestrator session asked which path sends millisats.

### The payment

The app pays each part in sequence over one NWC connection:

- **Keysend:** NWC `pay_keysend` with `amount` in millisats, `pubkey` equal to the address, and `tlv_records`:
  - Type `7629169`: the boost record, a JSON object in UTF-8 with `action`, `app_name` (always "Rainbrook", ADR 0029 and musicindex ADR 0145 R-ABOUT-5 item 4),
    `value_msat_total`, `value_msat`, `name` (the destination name), `episode` (the payload title, or the song title with the show for a song payload,
    musicindex ADR 0146 R-BOOSTSONG-3), `guid`
    (`feedGuid`), `episode_guid` (`itemGuid`), `event_guid`, `block_guid`, `message`, `sender_name`, `podcast`,
    `uuid`, `ts`, `url` and `app_version`. ADR 0023 §The boost record gives `podcast`, `episode` of a song payload,
    `uuid` and `action`. A key with no value or an empty text is left out.
  - `ts` is the playback position in full seconds, for a track and for an episode. A manual boost has the position when
    the boost sheet opened. An auto-boost has the last position of the play. A station, a live item and a song in an
    episode have no `ts`.
    Operator choice, 2026-12-26, relayed by the orchestrator session: the record keeps `ts` while a version of a track
    plays (musicindex ADR 0165). The app does not correct the position for a version that does not agree with the main
    recording.
  - `url` is the RSS URL of the feed that `guid` names. The app starts the index read when the item, the song or the
    live payload plays, and a boost does not wait for it. Without a complete read, the record has no `url`. An example
    is a song in an episode with a value read that ends after the song. A private item has no `url`, and the app
    does not read its GUID in the index (musicindex ADR 0124 R-PRIVATE-3 item 2). A URL with a password is left out.
  - `app_version` is the version of the app, without the git revision.
  - `message` and `sender_name` lose the white space at their start and end. The comment and the payer name of a
    Lightning address payment also lose it.
  - The destination `customKey` with its `customValue` in UTF-8, if both are present and the key is a decimal number.
- **Lightning address:** the app first tries keysend to the key of the address, then an LNURL invoice (ADR 0023 §A
  lightning address part). The LNURL-pay steps (LUD-16 and LUD-06):
  1. `GET https://host/.well-known/lnurlp/name`. Only `https`.
  2. The answer must have `tag: "payRequest"`, and the amount must be between `minSendable` and `maxSendable`.
  3. `GET` the `callback` with `amount` in millisats. If `commentAllowed` is more than 0, add a comment, cut to that
     length. The comment is the boost message. With no message, it is "Boost from" and the app name. ADR 0023 §The
     LNURL invoice adds the payer name.
  4. The invoice amount must be equal to the requested amount. Else the app does not pay it.
  5. NWC `pay_invoice` with the invoice.
- The message is the **Boost message** setting for an auto-boost, and the text in the boost sheet for a manual boost.
- The wallet must list `pay_keysend` for a keysend part and `pay_invoice` for an invoice part. Else that part is not
  paid.
- Each NWC request has a time limit of 30 seconds. Each LNURL request has a time limit of 15 seconds.
- A failure of one part does not stop the other parts. §The retry gives the retry rules.

### The routing fee

1. The wallet pays each routing fee on top of the part. The app sends each part in full. It subtracts no routing
   fee from a part and gives no fee limit to the wallet (musicindex ADR 0114 R-AMOUNT-6).
2. The estimate of the routing fees of a boost (musicindex ADR 0114 R-AMOUNT-7) is 1,000 msat for each part that the
   app pays, plus 1 millionth of the part rounded down to a full msat, as LND calculates a fee. The total is rounded
   up to full sats. This is the default fee of one LND node (1 sat and
   1 ppm), and the example of R-AMOUNT-6 item 4. A route with more nodes costs more, so the screens say "About".
3. The boost sheet shows the estimate for the amount and the recipients of the sheet.
4. The Auto-boost screen shows, below **Boost amount**, that the routing fees are extra, about 1 sat for each
   recipient. The screen does not know the recipients of a subsequent auto-boost.
5. The daily limit counts the parts only. It does not count the routing fees, because the app does not know them.
   The wallet budget (ADR 0007) limits the parts and the routing fees.

Main session choice, 2026-12-04: the method of item 2, and items 4 and 5. musicindex ADR 0114 open item 5 lets each
app select the method.

### The limits

- The daily limit has these choices: 100, 500, 1,000, 2,500, 5,000 and 10,000 sats, **Custom** and **No limit**.
  The default is **No limit** (ADR 0039 items 1 to 5):
  - **Custom** shows one number field for the sats of each day, a whole number from 1 to 1,000,000. The field keeps
    the last valid value while the listener types an invalid value. **Custom** starts at 1,000 sats when no amount
    is stored.
  - The setting has a typed value in Core: an amount in sats, or no limit. It is not an amount with a special value.
  - The stored amount stays in its key, and a Boolean key stores **No limit**. A stored amount out of the range of
    **Custom** reads as 1,000 sats.
- **No limit**: the app does not check a day total before an auto-boost or before an automatic retry. The wallet
  budget stays in force (ADR 0007). The app records the sats of each paid part, and **Sats sent today** shows them.
  The status never says that the daily limit stopped an auto-boost.
- **Auto-boost:** before the first part, the app checks the full amount against `SpendingLimit` (ADR 0007), together
  with the amounts of the boosts that are still paying. If it does not fit, there is no auto-boost, and the result
  says so. This rule applies to each override.
- **Manual boost:** the daily limit does not stop it, because it is an action of the listener. Its sats count against
  the daily limit.
- After each payment, the app records in `SpendingLimit` the paid parts and the parts with an unknown result. It adds
  their millisats and rounds the total up to full sats, so the rounding never lets the daily limit pass. A part has an unknown result when the wallet did not answer in the time limit, or the connection
  failed after the request. The wallet can have paid such a part.
- The app keeps three records that stop a second auto-boost:
  - The **station block record**: auto-boost pays each `blockGuid` a maximum of one time in a session.
  - The **play record**: an on-demand play gets a maximum of one auto-boost (§Auto-boost of an on-demand item item 7).
  - The **daily song record**: with **Once per song each day** on, auto-boost pays each song identity a maximum of
    one time in a local day.
- These rules apply to each of the three records:
  - `BoostModel` checks and holds the key in one step on the main actor, before the wallet read. So two auto-boosts
    with the same key cannot both start.
  - A skipped auto-boost adds no record. An auto-boost that started keeps its record, also when a part fails or is
    unknown, because §The retry can pay the part later.
  - An auto-boost with no connected wallet did not start. The app releases its block and its song, so a later play can
    boost. The play record stays, because one play has one boost moment. `AutoBoostRecordsTests` enforces the rule for
    the block and the song.
- The daily song record also has these rules:
  - The app stores it in a file in its Application Support folder, so it stays after a restart of the app.
  - The local day of the boost moment is the day of the record. The app removes the records of earlier days.

### The minimum play time

- **Minimum play time**: a whole number of seconds from 0 to 600. The default is 60. The value 0 disables the check.
- The play time of a station candidate starts at its ICY text and stops at the ICY text that completes it. The app
  uses the monotonic clock of the phone, and it counts only the time while the player plays. A pause on HLS stops
  the count, and **Play** continues it. The ICY texts arrive with the audio, so this is the time that the listener
  heard the track. For a chapter candidate, the times are the times of the chapter change (ADR 0024).
- The play time of an on-demand item is the count of §Auto-boost of an on-demand item.
- A station auto-boost with a play time of less than the setting does not occur. An on-demand auto-boost with a
  count of less than the smaller of the setting and the duration does not occur. The result says so.
- A skipped auto-boost adds no block to the paid blocks and no song to the songs of the day. So a later full play
  can boost.
- A manual boost does not use this rule.

### The failure reason

Each failed part result keeps its reason:

- **Wallet error**: the NWC error code and message. The app keeps a maximum of 200 characters of the message.
- **Not supported**: the wallet does not list the method.
- **Bad answer**: the wallet answer was not valid.
- **Not sent**: the app sent no request for the part, for example after a connection failure.
- **Lightning address**: an LNURL request or check failed.

The history screen shows the reason of each failed part. No log contains the message.

### The retry

- A failed part is **retryable** when its reason is wallet error, not sent or lightning address. A part with the
  reason not supported or bad answer is not retryable. A part with the result unknown is never retried, because the
  wallet can have paid it.
- The history entry keeps the payment data of each retryable part:
  - A keysend part: the node address, the amount and the TLV records. A retry sends the same records, so the
    recipient gets the same boost.
  - A lightning address part: the name, the host, the amount and the comment. A retry does the steps of ADR 0023 §A
    lightning address part again, with the same record, and gets a new invoice.
  - The app removes the payment data when the part becomes confirmed, unknown or not retryable.
- **Automatic retry:** after a boost with a retryable part, the app sends the retryable parts again after 1 minute.
  If a part is still retryable, it sends it again after 10 more minutes. Then it stops. The automatic retry runs only
  while the app runs. It continues while the iPhone is locked.
- **Manual retry:** the history entry shows a **Retry** button when it has a retryable part and no retry of it runs.
  A tap sends the retryable parts again.
- A retry sends all retryable parts of one entry over one NWC connection, with the rules of §The payment.
- Only one retry of an entry runs at a time.
- The retry updates the part results of the same entry. It adds no new entry. Each part keeps its count of attempts.

### The limits of a retry

- The app records the paid sats and the unknown sats of a retry in `SpendingLimit`, as for each payment.
- Before an automatic retry of an auto-boost, the app checks the sum of its retryable parts against the daily limit.
  The amounts that are still paying count. If it does not fit, the app makes no more automatic retries of that entry.
- A manual retry, and an automatic retry of a manual boost, are not stopped by the daily limit. Their sats count.

### The history

`BoostHistory` in `Rainbrook/Core/` keeps the last 200 boosts, newest first. The app stores it in a file in its
Application Support folder.

- Each entry has: an identifier, the time, auto or manual, the track title and artist, the amount, the message, and
  one result for each part.
- Each part result has: the recipient name, the type (keysend or lightning address), the path (keysend or invoice),
  the millisats and the sats, the count of attempts, and the result: **confirmed**, **failed** or **unknown**.
  - **Confirmed**: the wallet answered with a `result`.
  - **Unknown**: the wallet did not answer in the time limit, or the connection failed after the request.
  - **Failed**: each other result, also an LNURL failure and a part that was not sent.
- A skipped auto-boost gives no entry.
- The boost sheet and the **Boost history** row of the Boosts screen show one history view (ADR 0058 items 28, 57
  and 58).
- The history stays on the phone. No log contains a title or a message.

### Threading and secrets

- `BoostModel` in the app target is `@MainActor`. It receives the ICY texts, the relay tracks, the payloads and the
  boost moments of on-demand items, and it starts each boost in a task.
- The Keychain read, the NWC payments, the LNURL requests and the history file read and write run off the main actor
  (ADR 0006).
- No log contains the secret, an invoice, a title, a message or a comment. The `boost` log category records the
  amount, the count of parts and the result of each part.

### The shared interface rules

These musicindex rules name only musicindex.org, Studio and HitIt. This record adopts them for the boost screens:

- musicindex ADR 0068 R-TARGET-1: each row and each button has a touch target of 44 points.
- musicindex ADR 0080 R-ACT-1: **Send** is the only filled button of the boost sheet.
- musicindex ADR 0085 R-CASE-1: buttons have title case. Rows have sentence case.
- musicindex ADR 0085 R-MSG-1 and ADR 0026 R-NOTICE-1: see §The signals.

### The words

The amount below the heart is a number with no unit. It is not a new word. The VoiceOver value of §The signals
item 7 uses the words of the auto-boost line.

The words below came with ADR 0036. The Auto-boost screen and the player show them.

- Group and switch words: **Once per song each day**, **Where it applies**, **Stations and live items**, **Songs in
  podcast episodes** and **Episodes without songs**.
- Override words: **Overrides**, **Use the default**, **A different amount** and **Never auto-boost**.

The glossary meaning of "Auto-boost" says "at the end of a track". The boost moment of §Auto-boost of an on-demand
item also includes Next and a seek. Thus the request also asks for a change of that meaning. Each word needs a
glossary row, or an entry in "Shown Words With No Row", before it ships (musicindex ADR 0087 R-WORD-13). musicindex
commit `78d20a0` changes the meaning of "Auto-boost". It also puts the other words in "Shown Words With No Row"
([request](../reviews/2026-12-02-shown-words-of-adr-0034-to-0036.md)).

## Open Points

- **The songs of an episode of a private feed.** To read the songs, the app must send their GUIDs to the public index.
  Default (orchestrator, 2026-12-25; the operator can change it): the app does not read them. The episode keeps the
  controls and the boost of an episode with no songs.
- Open for the operator: the heart rules of §The signals items 1 to 8 (design B open item 4). The orchestrator
  session selected them on 2026-12-09.
- Operator choice, selected by Rainbrook, 2026-12-09: the red mark stays until the next play starts or the next
  result (§The signals item 5). The fill of Reduce Motion has steps of one quarter (item 8).
- Operator choice, selected by Rainbrook, 2026-12-09: the mini player keeps its heart with no fill. Design B item
  P-8 names only the player screen.
- Operator choice, 2026-12-11, relayed by the orchestrator session (defect correction): the heart of a station
  candidate and of a live item candidate fills and shows the amount, as §The signals items 1 to 8 give. The operator
  saw an empty heart during a live show song that auto-boost paid. The trigger gives the running candidate, its play
  time and the scope from its start. No candidate gives the heart with no fill and no amount.

## Alternatives considered

- **Add a fourth "Changed by" line to ADR 0036.** The global `CLAUDE.md` §Consolidate A Changed Decision does not
  permit it.
- **Send the auto-boost when the heart is full.** The first README of design B said this. The send then occurs at
  the threshold, not at the boost moment. A listener who skips after the threshold then pays for a song that did not
  end. That changes the payment rule, so the orchestrator session did not select it on 2026-12-09.
- **Keep the auto-boost line on the player.** Design B removes the line from the player, because the heart and the
  amount give the same signal in less space. The boost sheet keeps the line.
- **Count the clock time of an on-demand item.** A seek forward then gives an auto-boost for audio that the listener
  did not hear.
- **Use the position at the end of the item.** A seek to the last second then gives an auto-boost.
- **A fixed minimum play time for a short song.** A song of 45 s then never gets an auto-boost with the default of
  60 s.
- **One amount for each artist only.** A show or a station that the listener likes more than the default then needs
  an override for each artist of it.
- **Auto-boost on for each episode with no songs.** A talk episode of one hour then pays at its end with no song the
  listener selected. The operator approved the default off.
- **A toast after each auto-boost.** musicindex ADR 0026 R-NOTICE-1 does not permit a transient toast. The heart
  on the player stays where the listener looks.

## Consequences

- A track heard for the minimum play time gets one auto-boost of the amount that the override gives, split among
  its recipients.
- A song on repeat gets one auto-boost each day when **Once per song each day** is on.
- The listener can stop auto-boost for one release, episode, show or station and keep it for the others.
- A manual boost can make the total of a day more than the daily limit. Auto-boost then stops for the rest of that
  day.
- If the same station track plays again directly after a track that was not completed, the trigger can drop it as a
  repeat. This is a missed auto-boost, never a double payment.
- Two recent V4V tracks with the same full key can make the title pairing pay the newer block. The block ID of relay
  ADR 0005 removes this risk.
- A payload with the title alone gives no boost for a track with an artist and no block ID. **Boost** is gray, the heart
  has no value, and the auto-boost skips.
- A retry can occur after the next track starts. The recipient sees the boost late.
- A wallet that answers with an error after it paid can make a retry pay a part two times. NIP-47 gives an error only
  for a payment that failed, so this is improbable.
- The history file grows to a maximum of 200 entries. It keeps the TLV records of each retryable part.
- A message is not secret. Each recipient and the wallet can see it.

## Invariants

These rules apply while this decision is current.

- The trigger rules, the switch back and the play time of a station candidate. `api/cases/boost/trigger-cases.json` of musicindex-lib enforces them.
- The pairing rules and the payable destination rules. `api/cases/boost/pairing-cases.json` of musicindex-lib and the case file
  `live-value-cases.json` of musicindex-lib enforce them.
- The split rules. The binding test of musicindex-lib runs each case of the case file, and `api/cases/boost/split-cases.json` of musicindex-lib
  enforces §The split items 1 to 4.
- Each payment of a boost sends the full part of its entry. The boost sheet state holds the routing fee estimate.
  `BoostPayerTests` and `BoostRoutingFeeTests` enforce them.
- The boost record keys and the LNURL checks. `BoostRecordTests` and `LightningAddressTests` enforce them.
- The app never pays the dead block. The case file `live-value-cases.json` of musicindex-lib enforces it.
- No manual target while the value block ended, or while the newest heard payload is the dead block. A dead block
  that the listener does not hear yet keeps the manual target of the song. A newer payload and a repeat do not change
  an audio time. A replay after a snapshot keeps the current song heard. `StationIdentityTests` and `api/cases/boost/pairing-cases.json` of musicindex-lib
  enforce it. The wait for the display delay is in `TrackInfoModel`, which uses UIKit. Manual check: read the diff,
  and find "Dead block held:" in the playback log on the phone.
- No auto-boost exceeds the daily limit, and the minimum play time check. `api/cases/boost/plan-cases.json` of musicindex-lib enforces them.
- The settings limits: the amount, the minimum play time, the message and the sender name. `BoostSettingsTests`
  enforces them. `BoostRecordTests` enforces the fixed app name.
- The history keeps 200 entries and maps each outcome to its result. The retryable rule, the stored payment data and
  the update of an entry. `BoostHistoryTests` and `BoostPayerTests` enforce them.
- A retry never pays a part with the result unknown. `BoostPayerTests` enforces it.
- The retry schedule, the one retry for each entry, and the limit check of an automatic retry. Manual check: examine
  `BoostModel`. The schedule uses time in the app target.
- The secret, the NWC requests, the LNURL requests and the history file stay off the main actor. Manual check:
  examine `BoostModel`, `BoostPayer` and the history store.
- The scope of a station candidate is its value at the start, and **Once per song each day** uses the daily song
  record. `api/cases/boost/trigger-cases.json` of musicindex-lib, `api/cases/boost/plan-cases.json` of musicindex-lib,
  `DailySongRecordTests` and `AutoBoostRecordsTests` enforce them.
- The manual target of a queue track: a payable value gives a target, and a value with no payable destination or
  no value gives none. `PlayerScreenModelTests` enforces it. The selection of the current play is in `BoostModel`
  and `TrackInfoModel`, which use UIKit. Manual check: read the diff.
- The fill part, the amount, the mark and the VoiceOver value of the heart (§The signals items 1 to 7).
  `api/cases/boost/heart-cases.json` of musicindex-lib enforces them.

## Acceptance criteria

### Mechanical

- Each invariant test above exists and passes.
- `api/cases/player/on-demand-cases.json` of musicindex-lib shows that a seek adds no time and that a restart with Previous keeps the count. It also shows
  that a song of 45 s that plays to its end reaches the threshold with the default of 60 s.
- `BoostOverrideTests` shows the sequence of §Overrides item 3 and the targets of an episode song. It shows that a
  chapter song on a station gets no auto-boost when **Stations and live items** is off. It also shows that
  **Never auto-boost** gives no auto-boost while a manual boost stays possible.
- `api/cases/player/on-demand-cases.json` of musicindex-lib shows that talk outside the payable range of a song adds no time, that a station start keeps
  the count of the play that waits, and that a new play of the same item starts from zero.
- `api/cases/boost/trigger-cases.json` of musicindex-lib shows that a pause on HLS stops the play time of a candidate, and **Play** continues it. It
  also shows that a new player item after a pause drops the candidate.
- `api/cases/boost/plan-cases.json` of musicindex-lib shows that the daily limit stops an auto-boost with an override amount. It also shows that **Once
  per song each day** stops a second auto-boost of the same song identity on the same day, also after a restart of the
  app. It shows that the record of an earlier local day does not stop an auto-boost.
- `api/cases/boost/plan-cases.json` of musicindex-lib shows for each of the three records that a second auto-boost with the same key does not start
  while the first runs, that a skipped auto-boost adds no record, and that a failed or unknown part keeps the record.
- The boost settings model exposes the groups of §Where auto-boost applies with their defaults. A test reads each
  default.
- `api/cases/boost/heart-cases.json` of musicindex-lib: the heart model gives the fill part from 0 to 1, the amount and the VoiceOver value of
  §The signals item 7. A full heart stays full until the boost moment, and the send gives no fill. A failed result
  gives the red mark. With **Auto-boost** off, the model gives no fill and no amount. With Reduce Motion, the fill
  is a multiple of one quarter.
- `api/cases/boost/trigger-cases.json` of musicindex-lib: the trigger gives no running candidate for the first text of a session, an empty text and
  after the end of the session. A running candidate gives its play time, its track and the scope from its start.
- `api/cases/boost/episode-songs-cases.json` of musicindex-lib shows the range, the read and the value of each split.
  `EpisodePlaySongsTests` shows that each song visit gives its own payment, also when its read ends after the episode.
  It also shows that an unknown song and a failed read give no auto-boost.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- With **Auto-boost** on, a V4V station track heard from its start to its end gives one boost. The wallet shows the
  payments, and the history shows the entry.
- A V4V station track joined in the middle gives no auto-boost.
- A station track that is not V4V gives no auto-boost, and the **Boost** button is not active.
- On HLS with **HLS buffer** 30 s, play a V4V track to its end and look at **Boost**. It stays active until the jingle
  or the next song plays, and it is gray during a jingle with no title. The playback log shows "Dead block held:" with
  a delay near the buffer length.
- With **Auto-boost** off, no auto-boost occurs.
- An auto-boost over the remaining daily limit does not occur, and the result says why.
- An auto-boost occurs also while the iPhone is locked.
- With **Minimum play time** 60, a V4V track played for 20 seconds gives no auto-boost, and the result says why.
- Set "Track duplicate distance" to 0 in Mixxx. Then a switch back to a V4V track gives an auto-boost, if the track
  plays for the minimum play time.
- A manual boost with a message pays the track that plays. A recipient sees the message and the sender name.
- While an album track plays, **Boost** is active, and the boost sheet shows the title and the recipients of that
  track. A manual boost pays them. Passed on 2026-12-06, on commit `a7232ca` (operator check, relayed by the
  orchestrator session).
- The boost sheet shows each recipient with its split value, its percentage and its paid sats, and these change when
  the amount changes. A recipient under 1 sat shows 0 sats.
- After a manual boost, the boost sheet stays open, and **Boost history** shows the new entry at the top.
- The history shows each recipient with **confirmed**, **failed** or **unknown**, and a failed part shows its reason.
- A failed keysend part is sent again after about 1 minute, and the history entry shows the new result.
- **Retry** in a history entry sends the failed parts again.
- In an episode with songs, the heart fills during a song, stays full to its end, and starts again with the next song.
  A song that plays to its end gives one payment and one history entry with the title of the song.
- In an episode with songs, the boost sheet shows the title of the song and the recipients of the song and of the show.
  For an unknown song, it shows the note and the recipients of the show.
- On an album track, the heart fills during the minimum play time and shows the amount below it, in dark and in
  light (board N1 of design B). At the end of the track, the heart pulses and becomes empty. The boost sheet shows
  the result.
- On a station and on a Socket.IO live show, the heart has no fill for the first song after the start. From the
  second song, the heart fills during **Minimum play time** and shows the amount. A block type that is off gives the
  heart with no fill.
- A failed auto-boost shows the red mark on the heart, and the boost sheet tells what failed.
- With Reduce Motion on, the heart fills in steps and does not pulse.
- An override of **Never auto-boost** for a release stops the auto-boost of a track of that release. The heart has
  no fill, and the boost sheet line says why.
