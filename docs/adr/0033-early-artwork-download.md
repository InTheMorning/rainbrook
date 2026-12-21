# ADR 0033: The early artwork download

- Status: accepted
- Date: 2026-11-29
- Bar: opposite choice by mistake. Without this record, an agent can remove the download at the arrival of a state
  as a download that the screen does not need yet. Then the relay can remove the image before the screen asks for it.
- Operator choice, 2026-11-29 (through the publisher session): "Rainbrook downloads early". The listener sees almost
  each early state later, so the extra download cost is almost zero.
- Class: situational. Supersede this record when the relay keeps each display image for a time longer than the delay
  of a listener. Then the download at the show is sufficient.
- Evidence: `~/build/musicindex-live-publisher/docs/runbooks/mixxx-vps-log.md`, the check of 23:01 to 23:11 UTC on
  2026-11-29. At 23:07:27 UTC, Rainbrook could not download the image of play 665513 (Michael Jackson, relay seq
  1121) in three attempts. The relay accepted the state at 23:06:53. The next display state came at 23:07:09. The
  Rainbrook HLS player was approximately 34 s behind the relay.
- Related: [ADR 0008](0008-relay-display-metadata.md) §Artwork (the cache), [ADR 0011](0011-icy-sync-of-the-relay-display.md)
  (the ICY match releases the state), [ADR 0055](0055-covers-from-memory-and-animated-covers.md) (URL images),
  [ADR 0022](0022-playback-log-and-artwork-retry.md) §The artwork retry. Relay ADR 0011 §The Retention Rule
  (`~/build/musicindex-live-relay`).

## Context

The relay sends each display state when the play starts on the relay. The listener hears that play later, by the
delay of the player. On HLS, that delay was approximately 34 s. The app loaded the artwork only when the state
showed, at the ICY match.

After each display publish, the relay keeps only these images (relay ADR 0011 §The Retention Rule):

- the image of the present state
- the image of the most recent earlier state with an image
- the listener images

Thus two short plays in the delay of the player can remove an image before the screen asks for it. The relay then
gives HTTP 404, and the retries of ADR 0022 cannot get the image.

## Decision

### The early download

1. When a display state from the relay display client arrives, the app downloads its artwork into the artwork cache
   of ADR 0008. This applies to a streamed state, a snapshot and a replayed state (ADR 0018).
2. The early download does not change the screen. The screen load of ADR 0022 gets the image from the cache when
   the state shows.
3. A failed early download has no retry. The screen load and its retries of ADR 0022 do not change.
4. The playback log records "Artwork early download:" and the type of the artwork for each state with artwork.
5. A Socket.IO state of ADR 0032 does not get an early download. curiohoster gives a URL image, and the relay
   retention rule does not apply to it.

### The shared load

6. The artwork loader runs at most one download for each cache key. A request for an image whose download runs gets
   the result of that download.
7. A caller that stops does not stop the download. The cache keeps its image for a later request. The request
   timeout and the size limits of ADR 0008 and ADR 0015 end each download.
8. The cache capacity of ADR 0008 does not change: 8 images. Approximately 30 s of states is less than 8 states.

## Consequences

- The screen shows the image of a short play when the relay removed the image before the audio got to the play.
- The app downloads the image of each state that it receives, also of a state that it does not show. A state with
  the same hash as a cached image needs no download.
- A replay on connect can give downloads for older states whose images the relay removed. Each such request gets
  HTTP 404 and has no retry.
- When the screen and the early download ask for the same image together, the app downloads it once.

## Acceptance Criteria

Mechanical:

- `CachedLoadsTests` proves rules 6 and 7:
  - An early load gives the value to a later request from the cache.
  - A request while the load runs shares the load.
  - The cache does not keep a nil result.
  - A canceled caller does not stop the load.
- `scripts/check.sh` passes: the Core tests and the iOS build.

Visual. A person must do these checks. Until then, they are open:

- On a relay station with HLS, the playback log shows "Artwork early download: relay" when a state arrives, before
  the ICY match of that state.
- A library song that plays after two short plays shows its image.
