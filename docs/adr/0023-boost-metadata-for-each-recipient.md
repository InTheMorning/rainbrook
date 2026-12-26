# ADR 0023: Boost metadata for each recipient

- Status: accepted
- Date: 2026-10-07
- Class: situational. Supersede this record when the boost record, the payment path of a lightning address, or the receivers that the app supports change.
- Changed by: musicindex ADR 0145 (`docs/adr/0145-the-about-screen-and-the-boost-text-notice-of-the-phone-apps.md`
  in musicindex), R-ABOUT-5: **Your name** gives the default sender name, and the boost sheet can change it for one boost.
- Changed by: musicindex ADR 0146 (`docs/adr/0146-the-boost-record-of-a-song-names-the-song-and-the-show.md` in
  musicindex), R-BOOSTSONG-2 and R-BOOSTSONG-3: §The boost record gives `podcast` and `episode` of a song payload, and
  the show comes from the source that plays.
- Related:
  - [ADR 0047](0047-boosts.md) §The payment: it restates the boost record and the payment of a lightning address part of this record.
  - [ADR 0047](0047-boosts.md) §The retry and §The failure reason: the retry data and the failure reasons.
  - [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md): the station name.
- Task: [boost metadata task 001](../tasks/boost-metadata-task-001-record-and-keysend-first.md)

## Context

On 2026-10-07 the operator asked the app to send correct boost metadata, so that Helipad can read it.

Facts on 2026-10-07:

- **The record of a keysend part** (TLV 7629169, bLIP-10) has `action`, `app_name`, `value_msat`, `value_msat_total`, `name`, `episode`, `guid`, `episode_guid`, `message`, `sender_name`, `event_guid` and `block_guid`.
  - bLIP-10 requires one of `podcast`, `feedID`, `url` or `guid`. The app sends `guid` only when the payload has a `feedGuid`. So a record can have no podcast identifier.
  - bLIP-10 recommends one `uuid` for each boost, the same in each split. The app sends none.
  - The app sends `action: "boost"` also for an auto-boost.
- **Helipad** (`Podcastindex-org/helipad`, `src/boost.rs`) reads these fields of the record: `action`, `app_name`, `message`, `sender_name`, `podcast`, `episode`, `value_msat`, `value_msat_total`, `remote_feed_guid` and `remote_item_guid`.
  - It knows the actions `boost`, `stream` and `auto`, and lists `auto` as a boost.
  - It keeps TLV `696969` as the key of a custodial wallet.
  - For an invoice with no record, it shows the memo as the message, with the sender "Lightning Invoice". A comment `rss::payment::<action> https://<domain>/…` gives a full record only for the domains of its list.
- **A lightning address part** pays an LNURL invoice with a comment: the message, else "Boost from" and the app name. The recipient gets no record and no sender name.
- **Castamatic** pays a lightning address by keysend when the address offers keysend, else by LNURL-pay.
  - Alby gives `https://getalby.com/.well-known/keysend/<name>` with `status`, `tag: "keysend"`, `pubkey` and `customData` (`customKey` `696969` and a `customValue`).
  - `phafe.com` gives no keysend answer.
  - Alby gives this answer for each account. It does not tell if the node accepts keysend. LND accepts keysend only with `accept-keysend=true`.
- LUD-18 lets a payer send `payerdata` with a name, when the `payRequest` lists `payerData.name`. Alby lists it.

## Decision

### The boost record

- `podcast` of a song payload: the `podcastName` of the payload, else the index `feed_title` of its `feedGuid`
  (musicindex ADR 0146 R-BOOSTSONG-3). With no title, the record has no `podcast`.
- `episode` of a song payload: the song title with the show, for example "Jeff Across The Street LIVE on Homegrown
  Hits" (musicindex ADR 0146 R-BOOSTSONG-3 item 3). The show comes from the source that plays: the live item, the
  last show payload, then the station that plays. A station that is only selected in the list does not play
  (R-BOOSTSONG-2).
- `podcast` of each other payload: the `podcastName` of the payload. If the payload has none, the name of the station
  that plays (R-BOOSTSONG-4).
- `uuid`: one random UUID for each boost, in lowercase text. Each split of the boost has the same value. A retry sends the same record, with the same value.
- `action`: `"auto"` for an auto-boost, `"boost"` for a manual boost.
- The show of a stream does not apply to an on-demand play, also when a stream starts before the boost is sent.
- ADR 0047 §The payment gives the other keys.

### A lightning address part

1. The app reads `https://host/.well-known/keysend/name`, with the time limit of an LNURL request.
2. A correct answer has status 200, `tag` equal to `keysend`, and a `pubkey` of 66 hexadecimal characters. Then the app pays the part by keysend to that key:
   - with the boost record of the part.
   - with each `customData` entry whose `customKey` is a decimal number, as one more TLV record. The value is the `customValue` in UTF-8.
3. Else the app pays the part by LNURL invoice, as ADR 0047 §The payment says.
4. The wallet can give a wallet error or "not supported" for the keysend payment. Then the app pays the same part by LNURL invoice, in the same boost. It never does this after an unknown result, and never after a confirmed result.
5. The part result keeps the path that paid it, or that failed last: keysend or invoice.
6. A retry of ADR 0047 §The retry does the steps 1 to 4 again for a lightning address part, with the same record.

### The LNURL invoice

- The comment does not change.
- If the `payRequest` lists `payerData.name`, and the boost has a sender name, the callback gets `payerdata` with the JSON `{"name": "<sender name>"}`.

## Alternatives considered

- **Keysend only for a lightning address.** A node that does not accept keysend never gets the payment.
- **Remember a failed keysend for each address.** The operator declined this. Each boost does the steps again.
- **A comment `rss::payment::boost https://…`.** Helipad reads it only for the domains of its list. The app has no server on that list.
- **The record as JSON in the comment.** No standard. Receivers show it as raw text.
- **`guid` and `episode_guid` for the show, and `remote_feed_guid` and `remote_item_guid` for the song.** These keys are not in bLIP-10, and the app does not know the GUID of the show feed. A later record can decide this.

## Consequences

- Helipad shows a boost from the app with the podcast, the track, the sender, the message and the app name. It shows an auto-boost with the action `auto`.
- A recipient on Alby gets the full record by keysend.
- A lightning address part can make one more request. A node that rejects keysend gets one failed keysend before the invoice. Nothing is paid two times.
- The history shows the path of each lightning address part.

## Invariants

These rules apply while this decision is current.

- The record keys `podcast`, `uuid` and `action`, and one `uuid` for all splits. `BoostRecordTests` enforces them.
- The `podcast` and `episode` of a song payload, and the show from the source that plays. `BoostShowStateTests` enforces
  them with the record case file of musicindex-lib.
- `ts`, `url` and `app_version` of a track, a song in an episode, a private item and a live item. `BoostShowStateTests`
  enforces the feed that the app gives and runs the record case file. `BoostModel` selects the position and the private
  state. The Core tests cannot compile that file, so the review of a diff in `BoostModel` checks these two inputs.
- The keysend answer rules and the `customData` records. `LightningAddressTests` enforces them.
- The path rules: keysend first, the invoice after a wallet error or "not supported", and no invoice after an unknown result. `BoostPayerTests` enforces them.
- `payerdata` only when the service lists `payerData.name`. `LightningAddressTests` enforces it.

## Acceptance criteria

### Mechanical

- Each invariant test above exists and passes.
- An old history file with lightning address parts still decodes. `BoostHistoryTests` enforces it.
- `scripts/check.sh` passes.

### Visual

A person must examine these items. Report each item as open until a person completes that check.

- A boost to a recipient with Helipad shows the podcast, the track, the **Your name** text, the message and "CitizenRadio".
- An auto-boost shows the action `auto` in Helipad.
- A boost to an Alby lightning address arrives as a keysend boost. The history shows the path "keysend".
- A boost to `mattfinlay@phafe.com` arrives by invoice with the comment. The history shows the path "invoice".
