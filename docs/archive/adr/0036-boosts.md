# ADR 0036: Boosts

- Status: superseded by [ADR 0047](../../adr/0047-boosts.md) on 2026-12-09. Before that: accepted. §Where auto-boost applies has code for a station and a live item, and **Once per song each
  day** has code. §Auto-boost of an on-demand item, §Overrides and §The signals have code for a queue track (app
  task 007). The route of an episode song has no code. The visual acceptance criteria are open.
- Date: 2026-12-02
- Supersedes: [ADR 0013](0013-boosts.md), Boosts. ADR 0013 had three "Changed by" lines (ADR 0024,
  ADR 0026 and ADR 0028). The on-demand trigger and the overrides are a fourth change. This record restates each live
  rule of ADR 0013, with the changes of those three records, and keeps its section names.
- Supersedes: [ADR 0016](0016-boost-switch-back-play-time-and-retry.md), Boost switch back, minimum
  play time and retry. This record restates each of its rules and keeps its section names.
- Changed by: [ADR 0038](../../adr/0038-socket-io-timing-and-auto-boost.md)
- Changed by: [ADR 0039](../../adr/0039-a-custom-daily-limit-and-no-limit.md)
- Changed by: [ADR 0040](0040-the-tabs-settings-pages-player-and-boost-sheet.md)
- Changed by: [ADR 0048](../../adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md)
- Revised: 2026-12-04. §The split, §The limits and §The history give each part in millisats (musicindex ADR 0114).
- Revised: 2026-12-04. §The routing fee: the listener pays each routing fee on top of the boost, and the boost sheet
  and the Auto-boost screen show an estimate (musicindex ADR 0114 R-AMOUNT-6 and R-AMOUNT-7).
  The orchestrator session relayed the operator acceptance of musicindex ADR 0114.
- Revised: 2026-12-04. §Overrides item 10: the app keeps an artist target by the key of a follow, because an
  artist with a `name` row has no feed GUID.
- Revised: 2026-12-04. §The value of an on-demand item item 5 names the route of a track. §Overrides item 11 gives
  the targets of a track of an album or a playlist. Stophammer `docs/API.md` at `e829451` and an answer of the live
  node on 2026-12-04 are the evidence.
- Revised: 2026-12-06. §Manual boost gives the manual target of a queue track: the value of its play. Before this
  change, **Boost** was gray while a queue track played
  ([findings of 2026-12-06](../../reviews/2026-12-06-player-screen-findings.md), finding 2).
- Changes: [ADR 0028](../../adr/0028-station-title-and-image-from-the-dead-block.md) rule 7, and the **Boost** item of
  §Consequences. The dead block stops a manual boost only from the moment that the listener hears it
  (§Manual boost).
- Operator choice, 2026-12-02: the operator stated that a **Boost** button that turns gray before the song ends for
  the listener is wrong.
- Operator choice, 2026-12-06, relayed by the orchestrator session: a manual boost of a queue track pays the value
  of its play. A play with no payable destination keeps **Boost** gray.
- Operator choice, 2026-12-02: the operator approved the auto-boost defaults, the scope switches and the overrides of
  the playback mockup in this session (the private artifact "Rainbrook browser layout", boards 11 and 12).
- Class: situational. Supersede this record when the app pays by a different trigger, by a different method, or from
  a different value source.
- Plan: [auto-boost phase plan](../../plans/auto-boost-plan.md)
- Related:
  - [ADR 0007](../../adr/0007-nwc-wallet-configuration.md): the wallet connection, the secret and the daily limit.
  - [ADR 0011](../../adr/0011-icy-sync-of-the-relay-display.md): the ICY text tells when the listener hears a track.
  - [ADR 0014](0014-player-screen-with-boost-button.md): the player screen and its **Boost** button.
  - [ADR 0023](../../adr/0023-boost-metadata-for-each-recipient.md): the keys `podcast`, `uuid` and `action`, and the keysend
    path of a lightning address.
  - [ADR 0024](../../adr/0024-song-line-is-the-icy-key.md) §The Chapter Change: a chapter change of an episode file.
  - [ADR 0026](../../adr/0026-dead-block-title-and-artist-title-payload.md): the dead block and the title pairing.
  - [ADR 0028](../../adr/0028-station-title-and-image-from-the-dead-block.md): the manual target when a value block ended.
  - [ADR 0032](../../adr/0032-curiohoster-socket-io-live-value.md): a Socket.IO source starts no auto-boost.
  - [ADR 0034](../../adr/0034-the-playback-queue.md): the queue of on-demand items.
  - [ADR 0035](../../adr/0035-transport-seek-and-the-hls-window.md): Previous, Next, seek and the songs of an episode.
- Evidence:
  - musicindex `docs/glossary.md`: "Auto-boost" is a payment with the bLIP-10 field `action` `auto`, that the app
    sends at the end of a track.
  - `~/build/musicindex-research/research_notes/music-feeds/v4v-music-podcast-feeds.md`: the identity of a song in an
    episode comes from the value time splits of the feed.

## Context

ADR 0013 added the manual boost and the auto-boost of a station track. ADR 0016 added the switch back, the minimum
play time and the retry. ADR 0023, ADR 0024, ADR 0026 and ADR 0028 changed parts of them.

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
- The daily limit has the choices 100, 500, 1,000, 2,500, 5,000 and 10,000 sats. The default is 1,000.
- The app has no override.

## Decision

### Settings

The Wallet section of the settings sheet has these boost items. They are active only when a wallet is connected:

- **Auto-boost**: a row that opens the Auto-boost screen of §Where auto-boost applies. It shows "On" or "Off".
  The default is off.
- **Boost amount**: a whole number of sats from 1 to 100,000. The default is 100. Auto-boost pays this amount when
  no override applies. A manual boost starts with this amount.
- **Boost message**: the message of each auto-boost. A maximum of 200 characters. The default is empty.
- **From**: the sender name in each boost. A maximum of 64 characters. The default is empty.
- **App name**: the app name in each boost. A maximum of 64 characters. The default is "Rainbrook" (ADR 0029). An
  empty value gives the default.
- **Boost history**: a link to the history screen.
- The result of the last boost.

**Save** applies the settings, with the other settings of the sheet. **Save** is not possible while the amount is
not a whole number from 1 to 100,000.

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
9. A Socket.IO source gives no ICY text to the trigger, so it starts no candidate (ADR 0032 rule 12).

### The switch back

- The trigger keeps the `blockGuid` of the newest selected track for the present text and for the text before it.
- A change of the ICY text from T back to P, while a candidate for T runs:
  - A switch back has two known blocks that are different: the block of the earlier play of P, and the block of the
    selected track for the new P. The candidate for T completes, and a new candidate for P starts.
  - Else it is a reconnect repeat. The candidate for T is dropped.

So a switch back gets an auto-boost only when the publisher gives a new block. An unknown block stays a repeat. This
can miss an auto-boost, but it never pays twice.

### Auto-boost of an on-demand item

`PlayedAudio` in `Rainbrook/Core/` counts the audio that played for each on-demand item and each song of an episode.

1. The count adds only the time that the player played at a rate more than zero. A seek adds no time. A seek back
   and a second play of the same audio add time.
2. The count of a song in an episode adds only the audio in the payable range of that song. The payable range starts
   at `start_time_secs`. It ends at the earlier of `start_time_secs` plus `duration_secs` and the start of the next
   song. Talk outside each payable range adds no time.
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
   its own count, from zero. A play gets a maximum of one auto-boost.
8. A pause is not a boost moment. A station or a live item that starts from an on-demand item is not a boost moment.
   The play waits, and it continues with its count when the queue plays again (ADR 0034 §A station and a live item).
9. A stop of the app drops the count.

### The value of an on-demand item

1. A track of an album or a playlist pays the value recipients of that track, from musicindex.
2. A song in an episode pays the value time split of that song. musicindex ADR 0114 R-AMOUNT-4 gives the part of
   the recipients of the remote item and of the episode.
3. An episode with no songs pays the recipients of the episode.
4. §Payable destinations, §The split and §The payment apply to each of these recipients.
5. A track of an album or a playlist reads its recipients from
   `GET /v1/feeds/{feed_guid}/tracks/{track_guid}?include=payment_routes`. Stophammer `docs/API.md` at `e829451`
   (lines 2423 to 2430) says that `payment_routes` gives only the routes that a client can pay, and that a track with
   no stored route gets the routes of its feed. `route_type` is the `type` of §Payable destinations.
6. Open point: the route that gives the value time splits of an episode song is not selected. The plan that adds the
   episode names it.

### Where auto-boost applies

The Auto-boost screen has four groups. The words are the shown words of the mockup.

1. **Auto-boost**:
   - **Auto-boost**: on or off. The default is off.
   - **Boost amount**, the same setting as in §Settings.
   - **Minimum play time**, from §The minimum play time.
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
3. **Limit**: the daily limit of ADR 0007, with the sats sent today. It is the same setting as in the Wallet section.
4. **Overrides**: one row for each override, with its amount or "Off". A tap opens the override sheet.

Talk between songs of an episode gets no auto-boost.

### Overrides

1. An override has one of three choices: **Use the default**, **A different amount** or **Never auto-boost**.
   **Use the default** removes the override.
2. An override applies to one of these targets: a release, an episode, an artist, a show or a station.
3. First, the switch of §Where auto-boost applies must permit the item. Then the app selects the most specific
   override:
   1. the release of the track, or the episode,
   2. the artist of the release, or the show of the episode,
   3. the station that plays,
   4. else the **Boost amount**.
4. For a song in an episode, the episode and the show are the targets, because the boost pays the split of the
   episode.
5. For a station track, the release target is the `feedGuid` of the payload. The artist target applies only when
   the app knows the artist of that release from musicindex.
6. **Never auto-boost** gives no auto-boost for that target. A manual boost still works.
7. The amount of **A different amount** follows the limits of **Boost amount**.
8. The daily limit applies to each override (§The limits).
9. The override sheet opens from the auto-boost line of the player and from the page of the target. The Auto-boost
   screen lists each override.
10. The app stores the overrides in `UserDefaults` with the other boost settings. It keeps a release by its feed
    GUID and an episode by its item GUID. It keeps an artist by the key of a follow (ADR 0037 §Follows item 3), and
    a station by its station identifier.
11. For a track of an album or a playlist, the release target is the `feed_guid` of the track. The artist target is
    the `publisher` artist whose key is the `publisher_feed_guid` of that feed. When the feed has no
    `publisher_feed_guid`, it is the followed `name` artist whose followed feeds include that feed. Else the track
    has no artist target. The station target does not apply, because no station plays.

### The signals

An auto-boost is an automatic payment. The app shows it before and after it occurs.

1. **Before**: while an auto-boost can occur for the item that plays, the player shows one auto-boost line. Before
   the threshold, the line gives the amount and the play time that remains, for example "100 sats when this song
   ends, after 0:26 more". After the threshold, it gives "100 sats when this song ends".
2. When no auto-boost can occur, the line says why, for example "Auto-boost is off for this artist".
3. **After**: a second line shows the newest result, with the title of the item, the amount and the recipients. It
   stays until the next result. The entry is in **Boost history**.
4. A failed auto-boost says what failed and what the listener can do, at the same line (musicindex ADR 0085
   R-MSG-1).
5. The app shows no transient toast (musicindex ADR 0026 R-NOTICE-1). Color is never the only sign of the result
   (musicindex ADR 0068 R-STATUS-1).
6. A tap on the line opens the override sheet of the item.

### Manual boost

- The player screen has a **Boost** button (ADR 0014). It is active when the track that the listener hears has a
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
- A Socket.IO payload already waits with its state (ADR 0032 rule 11), so the listener hears it at once.
- While a queue track plays, the manual target is the current play of that track. The payload is the value of the
  play (§The value of an on-demand item), which the auto-boost of the play also uses. There is no manual target while
  the app reads the value, and when the value has no payable destination. The auto-boost does not make **Boost**
  gray. The target goes away only when the play ends: the track ends, or the listener goes to a different item. The
  next play gives its own target. The station conditions above do not apply to a queue track.
- The pairing of a payload to a track does not wait. The auto-boost of the song that ended does not use these
  conditions.
- The button opens a boost sheet with the amount, from **Boost amount**, and an empty message. The listener can
  change both, then tap **Send**.
- A manual boost pays the payload of the track that the listener hears when the sheet opens.
- The sheet shows the split before **Send**. Each payable recipient shows its name, its `split` value in
  parentheses, its percentage and its sats for the amount that the sheet shows. The percentage comes from the
  `split` values with the shares method, with 0 to 2 decimals. The sats are what the app pays, after §The split. A
  recipient with no payment shows 0 sats.
- Below the split, the sheet shows the estimate of the routing fees of §The routing fee, before **Send**.
- The app shows the result in the sheet, and adds it to the history.
- After the boost, the sheet shows **Payment details**, a link to the history entry of that boost. **Close** in the
  toolbar closes the sheet.
- A manual boost does not use the trigger, the overrides or the paid block set of auto-boost.

### The pairing

`BoostPairing` in `Rainbrook/Core/` selects the payload to pay for a relay track.

- The app keeps the last 8 payloads of the session, newest first, without a duplicate `blockGuid`.
- If the relay track has `value.blockGuid`, the app pays only the payload with that `blockGuid`. If the app does not
  hold it, there is no boost.
- Else the app pays a payload by the title pairing of ADR 0026: first a `title` equal to the key of the relay track,
  then a `title` equal to its title.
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
5. The sheet shows the percentage of each entry with the shares method, and the sats that the app pays, with 0 to 3
   decimals.

Main session choice, 2026-12-04: items 2 to 5. musicindex ADR 0114 R-AMOUNT-1 item 3 lets a payment method with no
millisats round to full sats. The orchestrator session asked which path sends millisats.

### The payment

The app pays each part in sequence over one NWC connection:

- **Keysend:** NWC `pay_keysend` with `amount` in millisats, `pubkey` equal to the address, and `tlv_records`:
  - Type `7629169`: the boost record, a JSON object in UTF-8 with `action`, `app_name` (the **App name** setting),
    `value_msat_total`, `value_msat`, `name` (the destination name), `episode` (the payload title), `guid`
    (`feedGuid`), `episode_guid` (`itemGuid`), `event_guid`, `block_guid`, `message`, `sender_name`, `podcast` and
    `uuid`. ADR 0023 §The boost record gives `podcast`, `uuid` and `action`. A key with no value or an empty text is
    left out.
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
  - `BoostModel` checks and adds the key in one step on the main actor, before the first part. So two auto-boosts with
    the same key cannot both start.
  - A skipped auto-boost adds no record. An auto-boost that started keeps its record, also when a part fails or is
    unknown, because §The retry can pay the part later.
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
- The **Boost history** screen shows the entries. An entry opens its message and its part results.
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

The Auto-boost screen and the player show new words. The group and switch words are **Once per song each day**,
**Where it applies**, **Stations and live items**, **Songs in podcast episodes** and **Episodes without songs**. The
override words are **Overrides**, **Use the default**, **A different amount** and **Never auto-boost**. The glossary
meaning of "Auto-boost" says "at the end of a track". The boost moment of §Auto-boost of an on-demand item also
includes Next and a seek, so the request also asks for a change of that meaning. Each word needs a glossary row, or an entry in "Shown
Words With No Row", before it ships (musicindex ADR 0087 R-WORD-13). musicindex commit `78d20a0` changes the meaning of "Auto-boost" and puts the other words in "Shown Words With
No Row" ([request](../../reviews/2026-12-02-shown-words-of-adr-0034-to-0036.md)).

## Alternatives considered

- **Add a fourth "Changed by" line to ADR 0013.** The global `CLAUDE.md` §Consolidate A Changed Decision does not
  permit it.
- **Count the clock time of an on-demand item.** A seek forward then gives an auto-boost for audio that the listener
  did not hear.
- **Use the position at the end of the item.** A seek to the last second then gives an auto-boost.
- **A fixed minimum play time for a short song.** A song of 45 s then never gets an auto-boost with the default of
  60 s.
- **One amount for each artist only.** A show or a station that the listener likes more than the default then needs
  an override for each artist of it.
- **Auto-boost on for each episode with no songs.** A talk episode of one hour then pays at its end with no song the
  listener selected. The operator approved the default off.
- **A toast after each auto-boost.** musicindex ADR 0026 R-NOTICE-1 does not permit a transient toast. The line on
  the player stays where the listener looks.

## Consequences

- A track heard for the minimum play time gets one auto-boost of the amount that the override gives, split among
  its recipients.
- A song on repeat gets one auto-boost each day when **Once per song each day** is on.
- The listener can stop auto-boost for one artist, show or station and keep it for the others.
- A manual boost can make the total of a day more than the daily limit. Auto-boost then stops for the rest of that
  day.
- If the same station track plays again directly after a track that was not completed, the trigger can drop it as a
  repeat. This is a missed auto-boost, never a double payment.
- Two recent V4V tracks with the same title can make the title pairing pay the newer block. The block ID of relay
  ADR 0005 removes this risk.
- A retry can occur after the next track starts. The recipient sees the boost late.
- A wallet that answers with an error after it paid can make a retry pay a part two times. NIP-47 gives an error only
  for a payment that failed, so this is improbable.
- The history file grows to a maximum of 200 entries. It keeps the TLV records of each retryable part.
- A message is not secret. Each recipient and the wallet can see it.

## Invariants

These rules apply while this decision is current.

- The trigger rules, the switch back and the play time of a station candidate. `BoostTriggerTests` enforces them.
- The pairing rules and the payable destination rules. `BoostPairingTests` and the case file
  `live-value-cases.json` of musicindex-lib enforce them.
- The split rules. The binding test of musicindex-lib runs each case of the case file, and `BoostSplitTests`
  enforces §The split items 1 to 4.
- Each payment of a boost sends the full part of its entry. The boost sheet state holds the routing fee estimate.
  `BoostPayerTests` and `BoostRoutingFeeTests` enforce them.
- The boost record keys and the LNURL checks. `BoostRecordTests` and `LightningAddressTests` enforce them.
- The app never pays the dead block. The case file `live-value-cases.json` of musicindex-lib enforces it.
- No manual target while the value block ended, or while the newest heard payload is the dead block. A dead block
  that the listener does not hear yet keeps the manual target of the song. A newer payload and a repeat do not change
  an audio time. A replay after a snapshot keeps the current song heard. `StationIdentityTests` and `JingleReplayTests`
  enforce it. The wait for the display delay is in `TrackInfoModel`, which uses UIKit. Manual check: read the diff,
  and find "Dead block held:" in the playback log on the phone.
- No auto-boost exceeds the daily limit, and the minimum play time check. `BoostPlanTests` enforces them.
- The settings limits: the amount, the minimum play time, the message, the sender name and the app name.
  `BoostSettingsTests` enforces them.
- The history keeps 200 entries and maps each outcome to its result. The retryable rule, the stored payment data and
  the update of an entry. `BoostHistoryTests` and `BoostPayerTests` enforce them.
- A retry never pays a part with the result unknown. `BoostPayerTests` enforces it.
- The retry schedule, the one retry for each entry, and the limit check of an automatic retry. Manual check: examine
  `BoostModel`. The schedule uses time in the app target.
- The secret, the NWC requests, the LNURL requests and the history file stay off the main actor. Manual check:
  examine `BoostModel`, `BoostPayer` and the history store.
- The scope of a station candidate is its value at the start, and **Once per song each day** uses the daily song
  record. `BoostTriggerTests`, `BoostPlanTests` and `DailySongRecordTests` enforce them.
- The manual target of a queue track: a payable value gives a target, and a value with no payable destination or
  no value gives none. `PlayerScreenModelTests` enforces it. The selection of the current play is in `BoostModel`
  and `TrackInfoModel`, which use UIKit. Manual check: read the diff.
- The rules of §Auto-boost of an on-demand item and §Overrides have no code. The change that adds them adds
  `PlayedAudioTests` and `BoostOverrideTests`.

## Acceptance criteria

### Mechanical

- Each invariant test above exists and passes.
- `PlayedAudioTests` shows that a seek adds no time and that a restart with Previous keeps the count. It also shows
  that a song of 45 s that plays to its end reaches the threshold with the default of 60 s.
- `BoostOverrideTests` shows the sequence of §Overrides item 3 and the targets of an episode song. It shows that a
  chapter song on a station gets no auto-boost when **Stations and live items** is off. It also shows that
  **Never auto-boost** gives no auto-boost while a manual boost stays possible.
- `PlayedAudioTests` shows that talk outside the payable range of a song adds no time, that a station start keeps
  the count of the play that waits, and that a new play of the same item starts from zero.
- `BoostTriggerTests` shows that a pause on HLS stops the play time of a candidate, and **Play** continues it. It
  also shows that a new player item after a pause drops the candidate.
- `BoostPlanTests` shows that the daily limit stops an auto-boost with an override amount. It also shows that **Once
  per song each day** stops a second auto-boost of the same song identity on the same day, also after a restart of the
  app. It shows that the record of an earlier local day does not stop an auto-boost.
- `BoostPlanTests` shows for each of the three records that a second auto-boost with the same key does not start
  while the first runs, that a skipped auto-boost adds no record, and that a failed or unknown part keeps the record.
- The boost settings model exposes the four groups of §Where auto-boost applies with their defaults. A test reads
  each default.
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
- After a manual boost, **Payment details** opens the history entry of that boost.
- The history shows each recipient with **confirmed**, **failed** or **unknown**, and a failed part shows its reason.
- A failed keysend part is sent again after about 1 minute, and the history entry shows the new result.
- **Retry** in a history entry sends the failed parts again.
- On an album track, the auto-boost line shows the amount and the time that remains, then the result after the
  track ends.
- An override of **Never auto-boost** for an artist stops the auto-boost of a track of that artist, and the line
  says why.
