# ADR 0034: The playback queue

- Status: accepted. `PlaybackQueue`, its file store, the queue screen and the queue actions have code (app task 005
  and app task 008). The visual acceptance criteria are open.
- Date: 2026-12-02
- Changed by: [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md)
- Revised: 2026-12-07. §The end of the queue item 2: the switch **Then play the station** becomes the setting
  **At end of queue**, with three options. Operator choice of 2026-12-07, Finding 2 of the [findings of 2026-12-07](../reviews/2026-12-07-manual-check-findings.md).
- Revised: 2026-12-11. §Start, add and remove item 4: **Clear** and the swipe delete of an item of **Up Next** show
  the undo pill of ADR 0058 item 59. **Undo** puts back each item at its position. Source: musicindex ADR 0174.
- Revised: 2026-12-12. §Persistence: the app also stores the last source (a station, a live item or the queue). After
  a restart, the mini player shows that source. Finding of the operator on the iPhone build of `3ff3291`: the mini
  player always showed the last track.
- Revised: 2026-12-12. §Persistence: the function `launchShown` of musicindex-lib `cb8c2a8` holds the rule of the
  last source (musicindex ADR 0117 R-CORE-1). The app keeps the file store and the live row filter.
- Revised: 2026-12-20. §The end of the queue item 1: the player shows the first item at 0:00, paused, and not the
  last item at its end. Orchestrator choice for the operator, musicindex-lib `bdee525`
  ([task](../tasks/queue-end-task-001-cue-first-item.md)).
- Revised: 2026-12-26. §The parts of the queue: the current item can also come from the history. musicindex ADR 0170
  (`~/build/musicindex/docs/adr/0170-a-row-of-the-phone-queue-plays-on-a-tap.md`) owns the tap and the actions of
  each row of the queue screen.
- Revised: 2026-12-26. The section **Up Next** has the name **Queue**, and the section **Playing from** has the name
  **Next from: TITLE**. The handle is at the right side of a row, and the queue screen has a Select mode.
  musicindex ADR 0171 (`~/build/musicindex/docs/adr/0171-the-phone-queue-has-short-rows-and-a-select-mode.md`) owns
  the row, the words and Select mode.
- Revised: 2026-12-29. §The preload of the next item is new. Operator words of 2026-12-29: "rainbrook should also
  preload playlist songs in advance to avoid stalling between each track".
- Bar: crosses modules. The queue decides what `RadioPlayer` plays, what the lock screen commands do
  ([ADR 0035](0035-transport-seek-and-the-hls-window.md)) and when an auto-boost occurs
  ([ADR 0047](0047-boosts.md)).
- Operator choice, 2026-12-02: the operator approved the queue concept of the playback mockup in this session. The
  mockup is the private artifact "Rainbrook browser layout", boards 6 to 12.
- Class: situational. Supersede this record when the app plays from a different list model, for example a shared
  queue across devices.
- Related:
  - [ADR 0035](0035-transport-seek-and-the-hls-window.md): Previous, Next and seek for each source.
  - [ADR 0047](0047-boosts.md): the auto-boost of a track that the queue plays.
  - [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md): the player screen.
  - [ADR 0057](0057-the-musicindex-browser.md): the browser that fills the queue, and the sources of a context.

## Context

The app plays one URL with one `AVPlayer` today (`RadioPlayer.swift:301`). It has no list of items. The station is
the only source.

The browser mockup of 2026-12-02 adds three sources from musicindex: an album or a playlist, an episode, and a live
item. A track of an album or a playlist has an audio address (`TrackResponse.enclosure_url`) and a duration
(`duration_secs`). A station and a live item have no end. They play until the listener stops them.

Music apps on iPhone use two lists. The context is the album or the playlist that the listener started. **Queue**
is the list of items that the listener adds. The items of **Queue** play before the rest of the context. The
operator approved this model in the mockup.

## Decision

### The parts of the queue

`PlaybackQueue` in `Rainbrook/Core/` holds three parts:

1. **The context**: the ordered items of the album, the playlist or the episode that the listener started, and the
   position of the current item in it.
2. **Queue**: the items that the listener added. They play in their sequence, before the next item of the context.
3. **The history**: the items that played in this queue, newest first. The app keeps a maximum of 50 items.

An item of the queue is an on-demand item. It has an audio address and a duration. A track of an album or a playlist
is an item. An episode is one item.

The current item has an origin: the context, **Queue** or the history. While an item from **Queue** or the history
plays, the context position does not change. After that item, the next item of **Queue** plays. When **Queue** is
empty, the next item of the context plays.

### A station and a live item

1. A station or a live item is not an item of the queue. It has no end, so no item after it can start.
2. When the listener starts a station or a live item, the queue stays. The app keeps the context, its position and
   **Queue**.
3. When the listener stops the station and starts the queue again, the app plays the item that was current. It starts
   at the position where that item stopped.

### Start, add and remove

1. A tap on a track of an album or a playlist makes that list the context. The tapped track is the current item.
   The new context replaces the old context. **Queue** stays.
2. **Play Next** puts an item at the start of **Queue**. **Add to Queue** puts an item at the end of **Queue**.
3. The listener can reorder **Queue** and remove an item from it. The queue screen uses the shared list rules
   below.
4. **Clear** removes all items of **Queue**. The context stays. **Clear** and the swipe delete of an item show the
   undo pill of ADR 0058 item 59. **Undo** puts back each removed item at its position. An item that plays at that
   time does not come back.

### The end of the queue

1. When the last item of the context ends and **Queue** is empty, playback stops. The player shows the first item
   of the context at 0:00, paused, and **Play** starts it. The last item goes to the history. The crate gives this
   result as `QueueResult.cue` (musicindex-lib `docs/tasks/api-task-066.md`). With an empty context, the player
   shows the last item, stopped at its end.
2. Settings has the setting **At end of queue**, with three options. Item 1 describes the first option:
   - **Stop** is the default. Playback stops.
   - **Play selected station** starts the selected station. With no selected station, playback stops.
   - **Repeat** plays the context again from its first item. With an empty context, playback stops.
3. The app moves the stored value of the earlier switch **Then play the station** one time: on gives
   **Play selected station**, and off gives **Stop**.

### The preload of the next item

A preload is an item that loads its first audio before the current item ends. `QueuePreload` in `Rainbrook/Core/`
selects the item and the time. `RadioPlayer` holds the item in one `AVQueuePlayer`, after the current item.

1. The app preloads only the item that plays next. A station and a live item have no preload, and a station that
   starts at the end of the queue has no preload.
2. The preload starts in the last 30 seconds of the current item, after the current item is fully loaded. In the last
   10 seconds, it starts in each case. The player gets a preferred forward buffer of 10 seconds for the preload. This
   value is a request to iOS, and iOS can load more.
3. A preload is not a play. It changes no resume position, no play count, no boost state and no queue.
4. The app drops the preload when a different item becomes the next item. It also drops the preload when a drop of the
   current item starts (ADR 0021), so that the current item gets the full network capacity.
5. At the track change, a loaded item starts with no `connecting` state and no chime. An item that is not loaded
   starts with the `connecting` state. The time limit for the first audio applies to the two.
6. The preload uses the first source of the item (musicindex ADR 0150 R-SOURCEORDER-2), or the downloaded file. When
   the preload fails, the usual source trial starts at the track change, from its first source.
7. An item that starts at a stored position does not use the preload.

Operator choice, open: the values 30, 10 and 10 seconds in item 2. The app session selected them on 2026-12-29.

### Persistence

The app stores the queue in a file in its Application Support folder. After a restart of the app, the queue shows
the same items and the same position. Playback does not start by itself.

The app also stores the last source in a second file in the same folder. The last source is the station, the live
item or the queue that the listener started last. After a restart, the mini player shows that source. Playback does
not start by itself. The function `launchShown` of musicindex-lib holds the rule, and its case file
`api/cases/player/launch-source-cases.json` proves it. The functions `lastSourceRead` and `lastSourceJson` read and
write the file. The app gives the IDs of all stations and the IDs of the live rows that can play:

1. A stored station shows when the station list has that station.
2. A stored live item shows when the Live tab gives it as live now. Until the app reads the Live tab rows, the result
   is `waitForLive`, and the mini player shows the current queue item.
3. A stored queue shows the current queue item.
4. In each other case, the mini player shows the current queue item. When the queue is empty, it shows no item. A
   station that the listener deleted gives the same result.
5. A missing file or a bad file gives the stored queue. This is the result for an app that stored no source before.

Operator choice, open: item 4 for a live item that is not live at launch and for a deleted station. The orchestrator
selected it on 2026-12-12.

### The words

The queue shows these words: **Queue**, **Next from: TITLE** or **Next** with no title (musicindex ADR 0171
R-QUEUELOOK-2), **Play Next**, **Add to Queue**, **Clear**, **History**, **At end of queue**, **Stop**,
**Play selected station** and **Repeat**. Each word needs a glossary row, or an entry in "Shown Words With No Row",
before it ships (musicindex ADR 0087 R-WORD-13). The glossary of musicindex has the words of the sections and their
actions. The words of the setting **At end of queue** are open until musicindex records them.

### The shared interface rules

These musicindex rules name only musicindex.org, Studio and HitIt. This record adopts them for the queue screen:

- musicindex ADR 0080 R-LIST-3: a reorder shows an insertion line. The drag handle is at the right side of a row of
  **Queue** (musicindex ADR 0171 R-QUEUELOOK-1).
- musicindex ADR 0068 R-TARGET-1: each row and each button has a touch target of 44 points.
- musicindex ADR 0085 R-CASE-1: buttons have title case. Rows have sentence case.
- musicindex ADR 0026 R-EMPTY-1: an empty **Queue** tells how to add an item.

## Alternatives considered

- **One flat list.** The listener cannot add one track without a change to the album. Music apps on iPhone do not
  use this model.
- **A station as a queue item that never ends.** Each item after it never plays. A listener who adds an item after
  the station sees an item that cannot start.
- **Clear the queue when a station starts.** The listener loses the album and **Queue** for a short station check.
- **A second `AVPlayer` for the next item.** The video layer, the observers and the background sound of the app use one
  player. A change of the player at each track must move all of them.
- **Preload the full next track.** It uses mobile data for a track that the listener possibly does not play.
- **Play the station at the end by default.** A radio app can do that, but a stream that starts by itself uses data
  and can surprise the listener. The operator approved the default off.

## Consequences

- The app needs a second player path for on-demand items. [ADR 0035](0035-transport-seek-and-the-hls-window.md)
  gives the transport of each source.
- A station session no longer ends the queue. A listener can check a live item and come back to the album.
- The queue file grows to a maximum of the context, **Queue** and 50 history items.
- [ADR 0057](0057-the-musicindex-browser.md) §The sources of a context gives the sources of a context.

## Invariants

These rules apply while this decision is current. `PlaybackQueueTests` enforces each rule, except the two rules on
a station and on the end of the queue. The app task that starts a station or the end of the queue tests them:

- **Queue** plays before the next item of the context.
- A new context keeps **Queue**.
- A station or a live item does not enter the queue, and it does not change the queue.
- At the end of the queue, **Stop** stops playback, **Play selected station** starts the station and **Repeat**
  plays the first item of the context.
- An item from **Queue** does not change the context position.
- The history keeps a maximum of 50 items.

`QueuePreloadTests` enforces the selection of the item and the start time (§The preload of the next item items 1
and 2). No test executes `AVPlayer`, so the visual checks below replace a test for items 3 to 7.

## Acceptance criteria

### Mechanical

- `PlaybackQueueTests` exists, and it tests each invariant above.
- The queue model exposes the context, its position, **Queue** and the history. A test reads each part.
- A test stores a queue in a file, reads it again and gets the same items and position.
- `PlaybackQueueTests`: the undo of **Clear** and of one delete puts back each item at its position, and not the item
  that plays (item 4).
- `QueuePreloadTests`: the preload follows each change of the queue and does not change the queue. It starts only at the
  times of item 2.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- A tap on a track of an album plays that track, and the next track of the album follows.
- **Play Next** and **Add to Queue** put the item in the correct position of **Queue**.
- A drag from the handle at the right side reorders **Queue**, with an insertion line.
- **Clear** in **Queue**: the pill floats above the lower edge of the sheet. **Undo** puts back the items.
- A station that starts and stops leaves the queue as it was.
- With **At end of queue** set to **Stop**, playback stops at the end of the queue.
- With **Play selected station**, the selected station starts at the end of the queue.
- With **Repeat**, the first track of the context starts at the end of the queue.
- On a good network, each track of a playlist follows the track before it with no loading state and no chime. Do this
  check also with the phone locked.
- On a bad network, the current track does not stop because of the preload.
- A video track that follows a different track shows its picture.
- A station and a live item play as before.
