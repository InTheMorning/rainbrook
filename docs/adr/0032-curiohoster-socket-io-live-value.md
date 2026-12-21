# ADR 0032: The curiohoster Socket.IO live value

- Status: accepted
- Date: 2026-11-26
- Changed by: [ADR 0038](0038-socket-io-timing-and-auto-boost.md)
- Changed by: musicindex ADR 0150 (`docs/adr/0150-a-client-tries-each-media-source-and-each-live-value-in-order.md`
  in musicindex), R-LIVEORDER-1 and R-LIVEORDER-2: three connection errors in a row change the live value (item 6),
  and a document that the app cannot read is one connection error (items 13 and 14).
- Revised: 2026-12-07. §The live value of a live item adds items 13 to 15. They read the `musicindex` value of
  Studio ADR 0323 item 4 and relay ADR 0015. The orchestrator session relayed the task.
- Bar: opposite choice by mistake. The musicindex relay and curiohoster use the same address form
  `https://HOST/event?event_id=ID`. Without this record, an agent can send each such address to Socket.IO. Then the
  relay display features stop. An agent can also send each such address to the relay routes, as the app did before.
- Operator choice, 2026-11-26: for an address of the form `/event?event_id=ID`, the app reads the relay display route
  first. Only an answer that is not JSON selects Socket.IO ("Probe, then fall back").
- Class: situational. Supersede this record when the app gets a second Socket.IO server with a different contract.
  Also supersede it when the relay stops to serve its display route.
- Source: the advisory proposal of 2026-10-06 (`docs/proposals/curiohoster-live-value-support.md`, deleted in the
  commit of this record). This record replaces it. The proposal held each state until the ICY title named it. Rule
  9 replaces that point.
- Evidence:
  - `~/build/musicindex-research/reports/curiohoster-architecture.md` §3.1 and §3.2: the handshake query gives the
    event, and the server sends the stored value at each connect.
  - `~/build/musicindex-research/sources/captures/2026-11-26-homegrown-hits-live-item/`: Homegrown Hits 160, live.
    The ICY `StreamTitle` stayed "Homegrown Hits: HITSGIVING \*LIVE\* https://homegrownhits.xyz" for each song.
    curiohoster sent the current `remoteValue` again approximately each 5 seconds. The block types were `music`,
    `chapter` and `podcast`.
  - A request on 2026-11-27 at 01:40 UTC: curiohoster gave HTTP 404 with an HTML body for
    `/v1/liveitems/ID/display`, `/metadata` and `/events`.
- Related: [ADR 0008](0008-relay-display-metadata.md) (relay display), [ADR 0011](0011-icy-sync-of-the-relay-display.md)
  (ICY sync), [ADR 0047](0047-boosts.md) (boosts), [ADR 0055](0055-covers-from-memory-and-animated-covers.md) (URL
  artwork), [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md) (stations), [ADR 0018](0018-instant-snapshots-and-replay-on-connect.md)
  (value snapshot).

## Context

A live item can name its live value source with `podcast:liveValue protocol="socket.io"`. curiohoster serves the
value only through Socket.IO, on the namespace `/event`, with the event `remoteValue`. One payload gives the display
text and the value block. The app read only the musicindex relay, which gives a display state on `/display` and the
value payload on `/events`, with SSE.

## Decision

### The source

1. The relay address (`parseRelayEvent`) records its form: the relay form `/v1/liveitems/ID` or the query form
   `/event?event_id=ID`.
2. The relay form always uses the relay routes of ADR 0008 and ADR 0018.
3. For the query form, the app sends `GET /v1/liveitems/ID/display` before it starts a client. An answer with a JSON
   body, with any status, selects the relay. An answer with a body that is not JSON selects Socket.IO. A transport
   error selects the relay, and the relay client then does its backoff of ADR 0008.
4. The selection holds until playback stops or the event changes.

### The Socket.IO client

5. The client uses the Engine.IO version 4 polling transport. The crate `musicindex-relay-client` keeps the client
   state, and `RelayClientRunner` sends the requests with `URLSession` (musicindex ADR 0121). The app adds no library.
   1. `GET ORIGIN/socket.io/?EIO=4&transport=polling&event_id=ID`. The open packet `0{...}` gives `sid`,
      `pingInterval` and `pingTimeout`.
   2. `POST` the packet `40/event,` to the same URL with `&sid=SID`.
   3. Send `GET` polls in sequence with `&sid=SID`. Split each answer at the record separator `0x1E`.
   4. Answer each ping packet `2` with a `POST` of the pong packet `3`.
   5. Give each `42/event,["remoteValue",{...}]` payload to the app as one event. Ignore all other event names.
6. These conditions end the connection:
   - A poll gets no answer in `pingInterval + pingTimeout` seconds.
   - The server sends a close packet `1`, a namespace disconnect `41/event,` or a connect error `44/event,`.
   - A request gets an HTTP status other than 200, or a transport error.

   The client connects
   again after the backoff of ADR 0008 (1, 2, 4, 8, 16 and 30 seconds). A live connection sets the backoff to its start. A
   network change connects again immediately.
7. The client gives the same updates as the event stream client. Thus the value path of ADR 0047 and ADR 0018
   (`decodeLiveValue`, `BoostPairing`) does not change. The client replaces the two relay clients for this
   source. It does not run in addition to them.

### The display state

8. A payload gives a display state as follows:
   - An empty payload `{}`, or a payload with no `title`, gives no state. The screen keeps its state.
   - A `music` payload gives title `title`, artist `line[1]`, album `line[0]`, URL artwork `image` (ADR 0015) and the
     value identity `eventGuid` and `blockGuid`. A missing `line` item gives an empty artist or no album.
   - Each other type, such as `chapter` or `podcast`, gives title `title`, an empty artist, URL artwork `image` and
     the value identity. Its `line` is free text, for example "Text - click to edit", so the app does not show it.
   - A state has no `songLine`, `playId`, `funding` or `pubDate`.
9. The app does not hold a Socket.IO state for an ICY match. The ICY title of a curiohoster show can name the show
   and not the song. The app shows each new state after the delay of the buffered audio (the display delay of
   `musicindex-relay-client`), as for a relay stream with no ICY title. The first state of a playback session shows immediately, as a relay snapshot does
   (ADR 0008), because curiohoster sends the stored value at connect. Before the first state, the screen shows the
   ICY title.
10. A payload with the same value identity as the last state gives no new apply. curiohoster sends the same payload
    again each few seconds.

### The boost

11. The manual boost pays the block of the shown state through the pairing of ADR 0047. The state and the payload
    have the same `blockGuid`.
    - A state with no value identity gives the boost model no track. Thus the title pairing of ADR 0026 cannot select
      an older block with the same title.
    - The payload of a new state goes to the boost model when the state shows, not when it arrives. Thus a dead block
      (ADR 0028) cannot stop the boost of the shown state during the display delay. While a state waits, a repeat of
      its payload does not go to the boost model.
12. A Socket.IO source gives no ICY text to the boost trigger, so it starts no auto-boost. The trigger of ADR 0047
    needs an ICY text for each song, and a curiohoster show does not give one.

### The live value of a live item

13. A live item can have more than one live value. The app reads `live_values` of the stophammer row (stophammer
    ADR 0125). A row with no `live_values` gives the one value of `live_value_uri` and `live_value_protocol`. A null
    protocol gives an empty text. `selectLiveValue` of musicindex-lib selects the value (Studio ADR 0323 item 4). The
    app has no rule of its own for the selection.
14. A `socket.io` value gives the event of its address, the same as a station event (items 1 to 4). For a
    `musicindex` value, the app sends `GET` to the `uri` before it starts a client:
    - `parseLiveItemDocument` of musicindex-lib reads a `200` answer. The document URL is the URL of the response
      after each redirect (relay ADR 0015 R-MI-2).
    - A `404` with the error code `event_not_found` gives no event. The app then uses the static `podcast:value` of
      the item, and does not use the parser.
    - A transport error, a different answer or a document that the parser refuses gives the first `socket.io` value
      of the item. With no such value, the app has no event.
15. The URLs of the document replace the URLs that the app makes from the event id. The `socket_io_url` gives the
    origin and the polling URL of rule 5. A document with `display_url` and `display_events_url` selects the relay.
    A document with no display URL selects Socket.IO. No probe of rule 3 occurs.

## Consequences

- The app shows and pays a curiohoster show with no musicindex relay.
- A station address of the query form costs one more request at each playback start.
- The shown state can come early or late by the difference between the broadcast delay of the host and the buffer of
  the app. The app has no signal that places a block on the audio of the listener.
- Each listener adds polls on curiohoster.

## Open Items

- Auto-boost on a Socket.IO source. It needs a song signal other than the ICY title, for example the change of
  `blockGuid` after the display delay. A new record decides it.
- The WebSocket transport. The open packet of 2026-11-27 offered the upgrade. The polling transport is sufficient for
  one payload each few seconds.

## Acceptance Criteria

### Mechanical

- The Engine.IO codec splits a polling answer with more than one packet, reads the open packet, and finds the ping,
  the close, the namespace connect, the disconnect, the connect error and the `remoteValue` event
  (`engine-io-cases.json` of musicindex-lib).
- The Socket.IO client sends the handshake, the namespace connect and the pong, gives each `remoteValue` payload as
  an event, and connects again after the backoff (`socket-io-client-cases.json` of musicindex-lib).
- The relay address gives the form of each address (`relay-event-cases.json` of musicindex-lib).
- The source selection gives the relay for a JSON body with status 200 or 404, and Socket.IO for an HTML 404 (Core
  tests).
- The display state from a `music`, a `chapter`, a `podcast` and an empty payload of the 2026-11-26 capture follows
  rule 8 (Core tests).
- Items 13 to 15: `LiveItemEventTests` examines the plan of a live item and the event of each document. It also
  examines the `404`, the fallback and the URL after redirects.
- `scripts/check.sh` passes.

### Visual

- A station with the curiohoster address of a live show shows the song, the artist, the album and the image of each
  `music` block, at approximately the time that the song plays.
- A manual boost on such a station pays the recipients of the shown block.
- A live item with a `musicindex` value shows the relay display, and the playback log has the line
  "Live value document".
- A station with a relay address of the query form shows the relay display, as before this record.
