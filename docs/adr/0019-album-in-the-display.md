# ADR 0019: The album in the display

- Status: accepted
- Date: 2026-10-06
- Revised: 2026-12-27, §Decision. A music track of the queue also shows an album line (musicindex ADR 0173). The iPhone and
  the Android session selected its text, and that choice is open for the operator.
- Revised: 2026-12-29, §Decision. An episode shows the title of its show on the third line (musicindex ADR 0173
  R-PLAYERLINK-7, an operator decision). The lines of a song in an episode are a choice of the iPhone session and are open
  for the operator.
- Class: situational. Supersede this record when the display state gets its album from a different source, or when the player screen changes its track lines.
- Related:
  - [ADR 0008](0008-relay-display-metadata.md) §Display data: this record adds one optional key to the display track.
  - [ADR 0011](0011-icy-sync-of-the-relay-display.md): the album is not part of the ICY key.
  - [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md): the player screen.
  - [Upstream live metadata plan](../plans/upstream-live-metadata-plan.md)
- Task: [album task 001](../tasks/album-task-001-display-album.md)

## Context

On 2026-10-06 the operator asked to show the album of each track.

Upstream facts on 2026-10-06:

- `musicindex-live-relay` ADR 0006 is Implemented and deployed. A display track can have the optional key `album`: a string of 1 to 1,024 characters. A track with no album has no `album` key.
- `musicindex-live-publisher` ADR 0013 is Accepted. The producer reads the album from the Mixxx history row. The publisher is the only sender of the key.
- The album is also in the live value payload (`line[0]`), but only for a V4V track.

## Decision

- `TrackDisplay` decodes the optional `album`. A non-empty string gives the album. A missing key, an empty string or a value that is not a string gives no album. It never makes the state invalid.
- `TrackLines` has an optional `album`. It comes from the relay track only. A track from the ICY title has no album.
- For a music track of the queue, the album line of the player screen is the title of the feed answer. No line shows before
  the answer. A private track has no album line.
- For an episode, the same line is the **third line** and shows the title of the show from the feed answer. It stays while a
  song of the episode shows. Then the title line and the artist line show the song and open no page. A private episode has
  no third line.
- A queue item that is not private keeps the space of the third line before the answer, so no line below it moves.
- The player screen shows the album below the artist, in a smaller secondary style, on one line.
- Now Playing gets the album as its album title, when there is one.
- The ICY key stays `artist - title` (ADR 0011). The album is not part of it.
- The app does not read the album from the live value payload.

## Alternatives considered

- **The album from the live value payload.** It exists only for a V4V track, and it needs the second stream.
- **The album in the ICY key.** The ICY title has no album.

## Consequences

- A track shows its album when the publisher sends it, also a track that pays nobody.
- A track with no album shows as before.
- The player screen gets one more line of text.

## Invariants

These rules apply while this decision is current.

- The album decode rules. `TrackDisplayTests` enforces them.
- The album of a live track comes only from the relay track.
- The album line of a queue track and the third line of an episode. `PlayerLinesTests` enforces them.
- The space of the third line. `PlayerLayoutTests` enforces it.

## Acceptance criteria

### Mechanical

- Each invariant test above exists and passes.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- A track with an album shows the album below the artist.
- The lock screen shows the album.
- A track of a live stream with no album shows no empty line.
- An episode shows its show title below the artist, and the date does not move when the title comes.
