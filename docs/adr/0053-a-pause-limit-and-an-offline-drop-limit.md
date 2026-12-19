# ADR 0053: A pause limit and an offline drop limit

- Status: accepted on 2026-12-16. The operator gave the limits on 2026-12-16 (D1 and D2 of the energy brief).
  musicindex-lib `1e81297` has the logic, and the app uses it. The visual acceptance criteria are open.
- Date: 2026-12-16
- Bar: crosses modules and repositories. The countdown logic goes to musicindex-lib, and Rainbrook for Android follows
  the same rules.
- Changes: [ADR 0021](0021-stalls-on-a-bad-network.md) §The stall budget and §The chime: a drop in the played phase
  gets a total limit and a chime limit. [ADR 0035](0035-transport-seek-and-the-hls-window.md) §Pause and Stop: a
  pause gets a limit.
- Changed by: musicindex ADR 0150 (`docs/adr/0150-a-client-tries-each-media-source-and-each-live-value-in-order.md`
  in musicindex), R-SOURCEORDER-2 item 4: at the total drop limit, the player tries the next source. The load
  error shows only after the last source. The 300 s value does not change.
- Related:
  - [ADR 0020](0020-stream-quality-and-hls-live-offset.md): the **HLS buffer** setting.
  - musicindex ADR 0117 (client logic lives in Rust crates in musicindex-lib) and musicindex ADR 0121 (a client crate
    makes no network call and gives a step function).
  - Research brief `musicindex-research/research_notes/performance/pause-and-offline-limits-brief.md`, part A, and
    the energy audit `2026-12-16-phone-energy-audit.md` items D1 and D2.

## Context

The energy audit of 2026-12-16 examined Rainbrook `b1dd9ea`. It found two states that use the network and the
battery with no limit:

- **D1, a long pause.** A paused HLS item keeps its window current
  (`canUseNetworkResourcesForLiveStreamingWhilePaused`). The relay display client and the relay value client stay
  open. ADR 0035 §Pause and Stop keeps the item and the relay session during a pause. A pause of one hour
  loads the playlist and keeps the sockets open for one hour.
- **D2, a long offline drop.** ADR 0021 §The stall budget counts only the seconds with a satisfied network path.
  With no path, the app waits for the network with no end. The chime of §The chime plays during all of that wait.

On 2026-12-16 the operator chose a limit of 5 minutes for each state, and a chime limit of 30 seconds.

## Decision

### The pause limit

1. A pause starts a limit of 300 s on the clock. **Play**, Stop and a new source cancel it. A seek during a pause
   starts the limit again from 0.
2. At the limit, the app does to the network and the audio session what Stop does. It releases the player item,
   closes the relay display client and the relay value client, and deactivates the audio session.
3. The app keeps the source, the queue and the position. The main control stays **Play**. The lock screen and the
   notification show **Play**. The player shows no error.
4. **Play** after the limit makes a new item:
   - For a track or an episode, playback starts at the kept position.
   - For an HLS station or a live item, the new item starts with the setting of ADR 0020. ADR 0035 §The HLS window
     item 4 gives this start. The times of a new AVPlayer item do not continue the times of the released item.
     Thus the kept position has no place in the new window.
5. The limit sends no boost that Stop does not send. At the limit, the boost session ends as at Stop
   (ADR 0047 §The trigger): the trigger session of the station ends, and an on-demand play keeps its play record, as
   a pause before Stop does.
6. The limit applies to each source with **Pause**. An Icecast station has no **Pause** (ADR 0035 §Pause and Stop
   item 1), so it does not change.
7. The app can be suspended during a pause in the background, and then no timer runs. The app examines the deadline
   when it runs again and at **Play**. When the deadline is in the past, it does the action of item 2 first.

### The offline drop limit

1. In the played phase, the chime of a drop stops 30 s after it starts. It does not start again in the same drop. A
   new drop has its own chime limit.
2. A drop also has a total limit of 300 s on the clock. This limit counts the seconds with no network path too. The
   stall budget of ADR 0021 (60 s with a satisfied path) does not change. The first limit that ends applies.
3. At the total limit, the app stops and keeps the position, as at the pause limit (§The pause limit items 2 to 4).
   The player shows the reason as the error of a failed stream, with this text: "The network did not come back
   within 5 minutes. Tap Play to continue."
4. The app does not start playback when the network path comes back after the limit.
5. The start phase does not change. Its connection limit is 20 s (ADR 0021 §Two phases).
6. An Icecast station has no position. At the total limit, it stops as at Stop and shows the same error.

### The place of the logic

1. The countdown logic is in musicindex-lib (`api/src/player/`), so that both apps use the same rules (musicindex
   ADR 0117 and ADR 0121). The lib model takes the events and the time. It gives the next deadline and the action at
   that deadline. It runs no timer and does no I/O.
2. The apps run the timers and do the actions.
3. `Rainbrook/Core/StallBudget.swift` moves to musicindex-lib in the same work, because the drop limit needs it. No
   second copy stays in Swift.
4. Rainbrook for Android follows this record. Its drop behavior today was not examined. The Android part reports it
   first.

## Alternatives considered

- **No pause limit, and stop only the relay clients during a pause.** The paused HLS item still loads the playlist.
  The audio session stays active.
- **Close the item at once at each pause.** A short pause then loses the HLS position and needs a new connection.
- **A drop limit that counts only the seconds with a network path.** That is the stall budget of ADR 0021. With no
  path, it never ends.
- **The limits in each app.** Two copies of the same rules drift. musicindex ADR 0117 puts client logic in lib.

## Consequences

- A pause of more than 5 minutes makes no network request and keeps no audio session. **Play** then needs a new
  connection, so the audio starts later than after a short pause.
- On HLS, a pause of more than 5 minutes often leaves the window. Then **Play** starts at the offset of ADR 0020.
- A listener with no network for more than 5 minutes must tap **Play** again. The chime is silent after 30 s.
- ADR 0021 §Consequences item "A long loss of the network does not stop the app" is no longer true after 5 minutes.

## Invariants

These rules apply while this decision is current.

- The pause limit is 300 s. A seek during a pause starts it again.
- The chime of a drop in the played phase stops 30 s after it starts.
- The total drop limit is 300 s on the clock, also with no path.
- The musicindex-lib cases `api/cases/player/limits-cases.json` (lib `1e81297`) enforce these values.
  `PlaybackLimitsDriverTests` enforces the chime of a drop that ends, and the release before Play after a
  suspension.

## Acceptance criteria

### Mechanical

- The lib cases cover these conditions:
  - a pause of 299 s and a pause of 300 s
  - **Play** before the limit, and a seek during a pause
  - a drop with no path for 300 s, and the chime end at 30 s
  - a drop that ends at 59 counted seconds of the stall budget
- A test in each app shows that the player item, the relay clients and the audio session are released at the pause
  limit.
- A test in each app shows that **Play** after the limit starts a track at the kept position.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- Pause an HLS station for 1 hour with the screen off. Compare the battery percent and the data use with the build
  before this record.
- Turn off the network during playback. The chime stops after 30 s, and the app stops after 5 minutes with the error
  text.
- After a pause of more than 5 minutes, **Play** continues a track at its position.
