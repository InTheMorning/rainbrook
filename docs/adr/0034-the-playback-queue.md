# ADR 0034: The playback queue

- Status: accepted. `PlaybackQueue`, its file store, the queue screen and the queue actions have code (app task 005,
  app task 008 and [queue play task 001](../tasks/queue-play-task-001-play-button-shuffle-random-album.md)). The visual acceptance criteria are open.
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
- Revised: 2026-12-29. §The Play button of a page is new. A tap on the large Play button of a page removes the items of
  **Queue**. Before this change, each new context kept **Queue**. A tap on one track still keeps it.
- Operator decision, 2026-12-29, relayed by the orchestrator session: items 1 to 6 of §The Play button of a page, except
  the parts that the section "Open points" names.
- Revised: 2026-12-29. §Shuffle on a page and §Shuffle on the queue screen are new. **Shuffle** on a page removes the
  items of **Queue**, the same as **Play**. When nothing plays, **Play Next** and **Add to Queue** of the Play button
  start the playback. Before this change, they did not start it.
- Operator decision, 2026-12-29, relayed by the orchestrator session: these three changes, except the parts that the
  section "Open points" names. Operator words: "Add shuffle where it is missing" and "A shuffle button on
  the queue view should shuffle the queue."
- Revised: 2026-12-29. **Shuffle** of the queue screen is a text button in the header of **Queue**. The button "Play N
  Singles" also removes the items of **Queue**. §Add a random album is new.
- Operator decision, 2026-12-29, relayed by the orchestrator session: these three changes, except the parts that the
  section "Open points" names. The random album replaces the idea to mix full albums. Operator words: "just a single
  album at a time with proper visual feedback that allows a user to click it a few times".
- Operator decision, 2026-12-29, relayed by the orchestrator session: **Add a Random Album** is in a bar at the lower
  edge of the queue screen. The operator selected it from screenshots of three positions.
- Revised: 2026-12-29. §The tool bar of the queue screen and §Add more from the album or the artist are new. **History**
  moves from the list of the queue screen to its own sheet.
- Operator decision, 2026-12-29, relayed by the orchestrator session: the bar with three tools. The operator selected it
  from screenshots of four layouts. Operator words: "I agree with 2. Make the album icon have a cd/vinyl circle inside
  the square". The parts that the section "Open points" names are not a part of this decision.
- Operator choice, 2026-12-30, relayed by the orchestrator session: the French texts of **More from…** use "Continuer
  avec" and the name. "Plus de" can mean "no more", and "avec" needs no "de" or "d’" before a name. musicindex ADR 0171
  R-QUEUELOOK-3 item 7 owns the texts.
- Revised: 2026-12-29. A gray tool of the bar accepts a tap and shows its reason. The album item adds only the tracks
  that the queue does not have. musicindex ADR 0171 R-QUEUELOOK-3 items 4 and 11 to 13 own these rules.
- Operator decision, 2026-12-30, relayed by the orchestrator session: the heading of **Next from** does not show when
  the section has no row.
- Revised: 2027-01-01. §Shuffle on the queue screen item 1 and §The tool bar of the queue screen item 6: **Shuffle**,
  **Clear** and **Select** are entries of the list menu of **Queue** (musicindex ADR 0181 R-PHONEMENU-4,
  [task](../tasks/list-menu-task-001-one-list-menu.md)).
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
   The new context replaces the old context. **Queue** stays. §The Play button of a page gives the start of a full page.
2. **Play Next** puts an item at the start of **Queue**. **Add to Queue** puts an item at the end of **Queue**.
3. The listener can reorder **Queue** and remove an item from it. The queue screen uses the shared list rules
   below.
4. **Clear** removes all items of **Queue**. The context stays. **Clear** and the swipe delete of an item show the
   undo pill of ADR 0058 item 59. **Undo** puts back each removed item at its position. An item that plays at that
   time does not come back.

### The Play button of a page

This section applies to Rainbrook and to Rainbrook for Android. The **Play button** is the large button in the center of
the action row (musicindex ADR 0166 R-PAGEHEADER-3). A release page, a show page, an artist page, a public playlist page
and a personal playlist page have this button. The **tracks of the page** are the tracks that **Play** starts on that
page, in the same sequence.

1. The Play button has three actions:
   - **Play** makes the tracks of the page the new context and removes all items of **Queue**. The first track of the
     page plays.
   - **Play Next** puts the tracks of the page at the start of **Queue** (§Start, add and remove item 2).
   - **Add to Queue** puts the tracks of the page at the end of **Queue** (§Start, add and remove item 2).
2. A tap does the action that the setting **Play button** selects. The default is **Play**.
3. A long press opens a menu with the three actions, in the sequence of item 1. The menu is the same for each value of
   the setting. A screen reader gives the three actions without a long press.
4. The button shows the text and the glyph of the selected action. The glyphs of **Play Next** and **Add to Queue** are
   the glyphs of the same actions in ⋯ (musicindex ADR 0166 R-PAGEHEADER-1 item 3).
5. When **Play** removes one item or more, the undo pill shows (musicindex ADR 0174 R-NOTICE-2). Its text is the text of
   **Clear**. **Undo** puts back each removed item at its position in **Queue**. The new context continues to play. When
   **Queue** is empty, no pill shows.
6. **Play Next** and **Add to Queue** show the pill of the same actions in ⋯ (musicindex ADR 0174 R-NOTICE-4 and
   R-NOTICE-6). When nothing plays, they also start the playback. musicindex-lib gives the item that starts. ⋯ keeps its
   two actions, and they do not start the playback. "Nothing plays" means that the queue has no current item or that the
   queue ended. With a paused track or a station that plays, the two actions only add.
7. The setting is in the screen **Playback** of Settings, after **At end of queue**. Its values are **Play**,
   **Play Next** and **Add to Queue**. A change applies immediately, on each page. The line below its name is:
   "Sets what a tap on the large button of a page does. Press and hold the button to choose Play, Play Next or Add to
   Queue."
8. When the page cannot play, the Play button is not available, and it opens no menu.
9. musicindex-lib holds the queue rules of the three actions and the undo (musicindex ADR 0117 R-CORE-1). The apps hold
   no copy of them.
10. The button "Play N Singles" on the page of a group of singles is not the Play button. A tap makes the singles the
    new context and removes all items of **Queue**, with the undo pill of item 5. The button has no menu, and the
    setting **Play button** does not change it.

### Shuffle on a page

This section applies to Rainbrook and to Rainbrook for Android.

1. Each page that has the Play button also has **Shuffle**. The page of a group of singles also has **Shuffle**.
2. **Shuffle** mixes the tracks of the page one time and makes them the new context. The first track of the new sequence
   plays. **Shuffle** is an action, not a mode of the player.
3. **Shuffle** removes all items of **Queue**, with the undo pill of §The Play button of a page item 5.
4. **Shuffle** has no menu and no setting. The setting **Play button** does not change it.
5. In the mixed sequence, two adjacent tracks do not have the same artist or the same release, when the tracks permit
   it. musicindex-lib holds this rule. The app gives the artist and the release of each track, and it holds no order
   rule.

### Shuffle on the queue screen

This section applies to Rainbrook and to Rainbrook for Android.

1. The queue screen has a **Shuffle** action for **Queue**. It mixes the items of **Queue** one time, with the order
   rule of §Shuffle on a page item 5. It is an action, not a mode.
   It is an entry of the list menu in the header of **Queue**, immediately before **Clear** (musicindex ADR 0181
   R-PHONEMENU-4). **Next from** and the top bar have no **Shuffle**.
2. The current item, **Next from** and **History** do not change.
3. musicindex-lib holds the event. The app holds no rule for it.

### Add a random album

This section applies to Rainbrook and to Rainbrook for Android.

1. One tap on **Random Album** adds one random album of the Library at the end of **Queue**. The tracks of the
   album keep their sequence. An album is a release of the type album or EP. A single and a show are not an album. The
   tap only adds. It does not start the playback when nothing plays.
2. The Library is the only source. musicindex-lib selects the album. It does not select an album that is in **Queue** or
   that is the context.
3. Each tap shows the addition pill (musicindex ADR 0174 R-NOTICE-6) with the title and the cover of the album. This
   applies also to an album with one track. musicindex-lib gives the text.
   **Undo** removes only the album of the last tap (R-NOTICE-6 item 10).
4. The control is in the bar of §The tool bar of the queue screen. It keeps its position after a tap, and it stays
   available for the next tap.
5. When no album can be added, the control is not available (§The tool bar of the queue screen item 3).

### Add more from the album or the artist

This section applies to Rainbrook and to Rainbrook for Android.

1. The tool **More from…** opens a menu for the current track. The menu has **More from “ALBUM”**, then **More from
   ARTIST**. An item with no track that the app can play does not show. With no item, the tool is not available.
   `queueMore` of the Library model in musicindex-lib gives the items (musicindex ADR 0117 R-CORE-1).
2. **More from “ALBUM”** adds the tracks of the album that are not the current track, not in **Queue** and not in the
   context (musicindex ADR 0171 R-QUEUELOOK-3 item 12). They go to the end of **Queue**, in the sequence of the album. A
   track of the history can be added again. When the title is not known, the item is **More from This Album**.
3. The album item does not show when the album itself plays, because **Next from** has its other tracks. An album plays
   when the context has more than one track and each track is of that album.
4. When the Library does not have the album, the tap reads the album from musicindex. A failure shows its text at the top
   of the bar. When the album has no other track, the text is "This release has no other tracks." When the queue has each
   other track, the text is "The queue already has all tracks of this release." (R-QUEUELOOK-3 item 13).
5. **More from ARTIST** adds one release of the artist of the current track. It is the first release in the Library that
   is not in **Queue** and not in the context. The next tap adds the next release. The names compare as in the list
   **Artists** of the Library, so letter case and more spaces make no difference.
6. Each tap shows the addition pill with the title and the cover, the same as §Add a random album item 3. The tap only
   adds. It does not start the playback.
7. An episode and an item of a private show have no items. A track of a private feed has the album item only when the
   Library has the release.
8. In French, the album item is **Continuer avec « ALBUM »**, or **Continuer avec cet album** when the title is not known.
   The artist item is **Continuer avec ARTIST**. The tool is **Continuer avec…**. Each item is one text with no line break
   (musicindex ADR 0171 R-QUEUELOOK-3 item 7).

### The tool bar of the queue screen

This section applies to Rainbrook and to Rainbrook for Android.

1. A bar at the lower edge of the queue screen has three tools with the same width, from left to right: **Random Album**,
   **More from…** and **History**. Each tool has an icon above its text.
2. The icon of **Random Album** is a die. The icon of **More from…** and of its album item is a disc in a square. The icon
   of **History** is a clock with an arrow.
3. The bar keeps its position, and a pill floats above it. A tool that is not available stays in its place and is gray.
   It accepts a tap, does no action and shows its reason in the pill (musicindex ADR 0171 R-QUEUELOOK-3 items 4 and 11,
   musicindex ADR 0174 R-NOTICE-8). musicindex-lib gives the reason, and `QueueToolReason.text` gives the text.
4. The list has the current track, **Queue** and **Next from** as one long list. It has no **History**.
   When **Next from** has no row, its heading does not show.
5. **History** opens a sheet with the history, newest first. A tap on a row plays it, and ⋯ has the actions of a row of
   **Next from**. The sheet has no Select mode. With no history, the tool is not available.
6. In Select mode, the bar of the batch actions replaces this bar. The list menu of
   **Queue** has **Select** (musicindex ADR 0181 R-PHONEMENU-4).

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

### The audio cache

musicindex ADR 0176 R-AUDIOCACHE-1 to R-AUDIOCACHE-4 own the audio cache. This section states how Rainbrook does them.

1. `AudioCache` in `Rainbrook/Core/` holds the bytes. `AudioCachePlayback` gives them to the player through an HTTP
   server on `127.0.0.1`. The player gets a local address, and the cache makes the only load from the source. Do not
   use `AVAssetResourceLoaderDelegate`. The loader probe on iOS 27.2.1 selected the server.
2. The early load of the next item starts when the current item is fully loaded, or when 60 seconds or less remain. The
   preload of the player keeps its own time (§The preload of the next item).
3. A source that the cache cannot hold plays as before. Examples are a source with no ranges, a playlist and a video.
   The local server then answers with a redirect to the source. A local item that fails before its first audio starts
   again one time with the address of the source.
4. Set the remote commands and the Now Playing data before each track change. On a locked iPhone, iOS refuses a start
   in the background with no Now Playing data.
5. A local item does not permit external playback, because an AirPlay device cannot open an address of the iPhone. The
   sound goes to AirPlay as audio. One constant in `AudioCachePlayback` holds this value.
6. The app writes no address of a source in a log.

Choices of the app session, open for the operator: the local item with no external playback, and the full load with
Low Data Mode or mobile data (musicindex ADR 0176, open points).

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
R-QUEUELOOK-2), **Play Next**, **Add to Queue**, **Clear**, **History**, **At end of queue**, **Stop**, **Play selected
station** and **Repeat**. §The Play button of a page adds **Play button** and its line, and the queue screen adds
**Shuffle**, **Random Album** and **More from…**. The menu adds **More from “ALBUM”**, **More from This Album** and
**More from ARTIST**. VoiceOver says "Add a Random Album" for **Random Album**. Each word needs a glossary row, or an
entry in "Shown Words With No Row", before it ships (musicindex ADR 0087 R-WORD-13). The glossary of musicindex does not
have **Random Album** and the words of **More from…** at this time. The website session owns those rows.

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
- **Keep Queue after a tap on the Play button.** The items of **Queue** then play after the first track of the release.
  The operator decided against it on 2026-12-29.
- **Play the station at the end by default.** A radio app can do that, but a stream that starts by itself uses data
  and can surprise the listener. The operator approved the default off.

## Consequences

- The app needs a second player path for on-demand items. [ADR 0035](0035-transport-seek-and-the-hls-window.md)
  gives the transport of each source.
- A station session no longer ends the queue. A listener can check a live item and come back to the album.
- The queue file grows to a maximum of the context, **Queue** and 50 history items.
- [ADR 0057](0057-the-musicindex-browser.md) §The sources of a context gives the sources of a context.

## Invariants

These rules apply while this decision is current. `PlaybackQueueTests` enforces each rule, except the two rules on a
station and on the end of the queue. The app task that starts a station or the end of the queue tests them. The tests of
musicindex-lib enforce the rules on **Shuffle** for **Queue** and on the random album:

- **Queue** plays before the next item of the context.
- A context that starts from a tap on one track keeps **Queue**.
- **Play** of the Play button, "Play N Singles" and **Shuffle** on a page remove all items of **Queue**, and **Undo**
  puts them back.
- **Shuffle** for **Queue** on the queue screen changes only the sequence of **Queue**.
- **Random Album** never adds an album that is in **Queue** or that is the context.
- **More from…** never adds the current track, and it has no album item when the album itself plays. The cases
  `queue_more` of musicindex-lib enforce this rule.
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
- `AudioCacheTests` and `AudioCacheHTTPTests` prove the mechanical checks of musicindex ADR 0176 for the audio cache.
  Their transport records each load. `QueuePreloadTests` proves the time of the early load.
- A musicindex-lib test: a start of a context that clears **Queue** gives the removed items, and the undo puts back each
  item at its position. A start from one track keeps **Queue**.
- A musicindex-lib test: **Play Next** and **Add to Queue** of the Play button start the playback when nothing plays,
  and only then. A paused track and a station that plays do not give this result.
- A musicindex-lib test: the random album comes from the Library and goes to the end of **Queue** in its track sequence.
  It is an album or an EP. It is not in **Queue**, and it is not the context. With no such album, the result says that
  the control is not available.
- `QueueToolTests`: each reason has a text, and each reason has a state for the UI test with the data of a shared case.
- `QueueUITests`: each of the three tools goes through each of its reasons. The tap shows the text above the bar and does
  not change the queue. `scripts/check.sh` does not run the UI tests.
- The cases `queue_more` of musicindex-lib: the rules of §Add more from the album or the artist items 1 to 3, 5 and 7.
- A musicindex-lib test: the mixed sequence has each track one time. It has no two adjacent tracks with the same artist
  or the same release when the tracks permit it.
- A musicindex-lib test: **Shuffle** for **Queue** keeps the current item, **Next from** and **History**.
- A Core test: the setting **Play button** has the default **Play**. Each value gives its action, text and glyph.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- A tap on a track of an album plays that track, and the next track of the album follows.
- **Play Next** and **Add to Queue** put the item in the correct position of **Queue**.
- A drag from the handle at the right side reorders **Queue**, with an insertion line.
- With two items in **Queue**, a tap on **Play** of a release plays the release and shows the undo pill. **Undo** puts
  the two items back, and the release continues to play.
- A long press on the Play button shows **Play**, **Play Next** and **Add to Queue**. Each one does its action.
- For each value of the setting **Play button**, the button shows that text, and a tap does that action. The text is not
  cut on a small phone.
- With two items in **Queue**, a tap on **Shuffle** of a playlist plays the playlist in a mixed sequence and shows the
  undo pill.
- With nothing that plays and the tap set to **Add to Queue**, a tap on the Play button starts the playback.
- **Shuffle** on the queue screen mixes **Queue**, and the current track continues with no interruption.
- The header of **Queue** shows its title and the list menu, and the two are not cut with the largest text size.
- With two items in **Queue**, a tap on "Play N Singles" plays the singles and shows the undo pill.
- **More from…** of a track in a playlist adds the other tracks of its album. Do this check also with an album that the
  Library does not have.
- **History** opens its sheet, and a tap on a row plays that track.
- The three tools are readable and not cut on a small phone, in English and in French, and with large text.
- Two taps on **Random Album**, one immediately after the other, add two albums. Each tap shows the title and the
  cover of its album, and the control does not move.
- **Clear** in **Queue**: the pill floats above the lower edge of the sheet. **Undo** puts back the items.
- A station that starts and stops leaves the queue as it was.
- With **At end of queue** set to **Stop**, playback stops at the end of the queue.
- With **Play selected station**, the selected station starts at the end of the queue.
- With **Repeat**, the first track of the context starts at the end of the queue.
- On a good network, each track of a playlist follows the track before it with no loading state and no chime. Do this
  check also with the phone locked.
- On a bad network, the current track does not stop because of the preload.
- A track that plays from the audio cache continues on an AirPlay speaker, and the next track follows.
- A video track that follows a different track shows its picture.
- A station and a live item play as before.

## Open points

On 2026-12-29 the operator kept the present rule of a tap on one track in a list (it keeps **Queue**), and the text of
the pill. These points are open for the operator:

1. The name **Play button**, the line below it and its place after **At end of queue**. The operator examines them on
   the screenshots.
2. **Play Next** and **Add to Queue** from the menu of the Play button start the playback when nothing plays, the same
   as the tap. The operator decided only the tap. Choice of the app session.
3. The meaning of "nothing plays" in §The Play button of a page item 6. Choice of the orchestrator session.
4. Three rules of §Add a random album: the types of an album, a tap that only adds, and **Undo** for only the last
   album. The operator saw these recommendations of the app session and did not object.
5. **Shuffle** of **Queue** has no undo. Choice of the orchestrator session.
6. When **Play Next** or **Add to Queue** of the Play button starts the playback, no pill shows, and **Undo** is not
   available. Item 6 of §The Play button of a page asks for the pill in each case. Choice of the orchestrator session.
7. §Add more from the album or the artist: no album item when the album itself plays, and the item adds only the tracks
   that the queue does not have. Choice of the orchestrator session.
8. §Add more from the album or the artist items 4 and 5: the read of an album that the Library does not have, and one
   release of the artist for each tap, only from the Library. Choice of the app session.
9. **History** has no Select mode, because it is not in the list. Choice of the app session.
