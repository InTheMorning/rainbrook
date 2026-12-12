# ADR 0038: The timing and the auto-boost of a Socket.IO source

- Status: accepted. The visual acceptance criteria are open.
- Date: 2026-12-02
- Bar: opposite choice by mistake. ADR 0036 assumes that a relay payload arrives before its audio. Without this
  record, an agent can add the display delay of the app to a curiohoster payload. The host sends that payload after its
  own delay.
- Operator choice, 2026-12-11, relayed by the orchestrator session: a `song` block of a Socket.IO source is a song,
  the same as `music` (defect correction). musicindex-lib `b688ce0` maps the two types to a song block.
- Operator choice, 2026-12-02: the operator stated that the curiohoster Socket.IO endpoint sends each payload after a
  delay. The app assumes that each payload is in sync with the audio.
- Glossary: musicindex commit `2a69043` gives a row for each shown word of rule 9 (musicindex ADR 0087 R-WORD-13).
- Operator choice, 2026-12-02: the listener selects in the auto-boost settings which block types get an auto-boost.
  A different block after a reconnect drops the candidate. The operator accepted this record on the same day.
- Changes: [ADR 0032](0032-curiohoster-socket-io-live-value.md) rules 9, 11 and 12, and its open item "Auto-boost on
  a Socket.IO source".
- Changes: [ADR 0036](../archive/adr/0036-boosts.md) §The trigger item 9, the Socket.IO item of §Manual boost, and §Where
  auto-boost applies.
- Class: situational. Supersede this record when curiohoster stops to delay its payloads. Also supersede it when the
  app gets a signal that puts a block on the audio of the listener.
- Related:
  - [ADR 0011](0011-icy-sync-of-the-relay-display.md): the ICY text tells when the listener hears a track.
  - [ADR 0028](0028-station-title-and-image-from-the-dead-block.md): the dead block.
- Evidence:
  - `~/build/musicindex-research/reports/curiohoster-architecture.md` §6.3: the host dashboard waits
    `settings.broadcastDelay` seconds before it sends each value block. The report infers that this delay makes the
    change come when the listener hears it.
  - `~/build/musicindex-research/sources/captures/2026-11-26-homegrown-hits-live-item/`: the ICY `StreamTitle` stayed
    the same for each song, and curiohoster sent the current `remoteValue` again approximately each 5 seconds.

## Context

ADR 0032 shows each Socket.IO state after the delay of the buffered audio, as for a relay. A relay sends a payload
before its audio, so the app must wait. curiohoster waits for the broadcast delay of the host before it sends a
payload. Thus a second delay in the app shows the state late.

ADR 0032 also gives no auto-boost to a Socket.IO source. The trigger of ADR 0047 needs an ICY text for each song.
The ICY title of a curiohoster show names the show and not the song. A payload that arrives with its audio can
tell the trigger when a song starts and when it ends.

## Decision

### The timing

1. The app shows each Socket.IO state when it arrives. It adds no display delay. The first state of a playback
   session shows immediately, as before. Before the first state, the screen shows the ICY title.
2. The payload of a state goes to the boost model when the state arrives. Thus the **Boost** button follows the shown
   state immediately, also for a dead block (ADR 0028). The rule of ADR 0032 rule 11 for a state with no value identity
   does not change.
3. A repeat payload with the same value identity gives no new apply (ADR 0032 rule 10).

### The song key

4. The app makes a song key from each Socket.IO state:
   - A state with a value identity, and with a block type that is on in rule 9, gives the key `eventGuid` and
     `blockGuid`.
   - Each other state gives an empty key. Examples are a state with a block type that is off, and a state with no
     value identity.
   - A payload that gives no state gives no key (ADR 0032 rule 8).
5. The app gives each new key to the trigger of ADR 0047. The trigger uses the key as it uses an ICY text. The
   state is the selected track of that key.

### The trigger

6. The rules of ADR 0047 §The trigger, §The switch back and §The minimum play time apply to the key with no change:
   - The first key of a session starts no candidate, because the listener joined in the middle of that block.
   - A change to a non-empty key starts a candidate. A change to a different key or to an empty key completes it.
   - The play time starts when the key arrives and stops when the key that completes it arrives. The count includes
     only the time while the player plays.
   - A change back to the key before the current key is a repeat, because the two blocks are the same. The candidate is
     dropped.
7. When the Socket.IO client connects again, curiohoster sends its stored value. A key that does not change keeps the
   candidate (ADR 0047 §The trigger item 7). A different key ends the session of the trigger. The candidate is
   dropped, and the new key starts no candidate, because the app does not know when the block changed.
8. The switch **Stations and live items** of ADR 0047 §Where auto-boost applies controls this auto-boost.

### The block types

9. The Auto-boost screen gets the group **Live show blocks** in §Where it applies of ADR 0047, below **Stations and
   live items**. It has one switch for each block type of a Socket.IO source:
   - **Songs**: the types `music` and `song`. The default is on.
   - **Chapters**: the type `chapter`. The default is off.
   - **Show**: the type `podcast`. The default is off.
   - **Other blocks**: each other type. The default is off.
10. The group is disabled while **Stations and live items** is off.
11. A change of a switch applies to the next state. A candidate that runs does not change.

## Alternatives considered

- **Keep the display delay of ADR 0032 rule 9.** The state then shows late by the buffer of the app, and each
  auto-boost candidate starts and ends late by the same time.
- **Start a candidate at a change of `blockGuid` after the display delay.** ADR 0032 proposed this signal. The delay
  is not necessary, because curiohoster sends the payload after its own delay.
- **Give an auto-boost to song blocks only.** The operator wants the listener to select the block types. A
  `podcast` block pays the host of the show, and some listeners want to pay the host.

## Consequences

- A curiohoster show gets an auto-boost for each block of a selected type that the listener heard from its start for the minimum
  play time.
- The shown state and the auto-boost come before or after the audio by the difference between `broadcastDelay` and the
  actual latency of the listener. The app cannot find this difference.
- A reconnect during a song loses the auto-boost of that song when the block changed during the reconnect.

## Open Items

- The agent that wrote this record selected the defaults of rule 9. The operator can change them.

## Acceptance Criteria

### Mechanical

- The song key follows rule 4 for a `music` state, a `song` state, a `chapter` state, a `podcast` state and a state with no value
  identity. The tests set each switch of rule 9 on and off (Core tests with the payloads of the 2026-11-26 capture).
- The settings store keeps the four switches of rule 9 with their defaults (Core tests).
- The trigger completes one candidate for the key sequence: first key A, key B, empty key, with the play time from
  the arrival of B to the empty key (Core tests).
- A different key after a reconnect drops the candidate and starts no candidate (Core tests).
- `scripts/check.sh` passes.

### Visual

- On a curiohoster live show, the song, the artist, the album and the image change when the song changes in the
  audio.
- A `music` block or a `song` block heard from its start for the minimum play time gets one auto-boost in the history.
- **Boost** pays the recipients of the shown block.
- The Auto-boost screen shows the group **Live show blocks** with four switches. The group is disabled while
  **Stations and live items** is off.
