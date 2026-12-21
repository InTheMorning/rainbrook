# ADR 0037: The musicindex browser

- Status: accepted. The tabs, Search, the pages, **Follow**, the Live tab and the Library have code (app tasks 001,
  003, 004 and 008). The live node gives the stream of a live item after the next stophammer deploy. The visual
  acceptance criteria are open.
- Date: 2026-12-02
- Changed by: [ADR 0048](0048-the-tabs-settings-pages-player-and-boost-sheet.md), which restates [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md).
- Changed by: [ADR 0042](0042-search-reads-the-shared-query-text.md)
- Changed by: [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md)
- Revised: 2026-12-07. §A live item item 4 names ADR 0032 §The live value of a live item. A live item can have more
  than one live value (stophammer ADR 0125).
- Revised: 2026-12-08. The rules of §The Live tab items 1 to 5 moved to the crate `musicindex-api`, list
  `LiveTabList` (musicindex ADR 0125 R-VIEW-4). The mechanical checks of the Live tab model and of the list reader
  are now in the case file of that crate.
- Revised: 2026-12-10. The page of an artist name reads `GET /v1/feeds/recent` with the key of the name (ADR 0050
  item 19). The crate `musicindex-api` reads the pages, and a list that the person scrolls has no page limit (§The
  data source item 5).
- Revised: 2026-12-20. musicindex ADR 0155 adds the follow of a release, sets the read limit of the followed feeds
  to 15 minutes, and removes **New from your artists** from the Live tab (R-NEW-2, R-NEW-8 item 4, R-NEW-9). §Follows
  items 4 and 5 and §The Live tab items 4 to 7 change in place.
- Revised: 2026-12-21. musicindex ADR 0157 gives the index base from the node address of Settings. §The data source
  item 2 changes in place. ADR 0056 gives the Rainbrook parts.
- Operator choice, 2026-12-02: the operator accepted this record after the review of the same day.
- Bar: crosses repositories. The browser reads the stophammer HTTP API, which stophammer ADR 0045 §5 owns. It shows
  words that need rows in the musicindex glossary. It fills the queue of
  [ADR 0034](0034-the-playback-queue.md).
- Operator choice, 2026-12-02: the operator approved the browser layout of the private artifact "Rainbrook browser
  layout", boards 1 to 5. The operator chose that stophammer gives the stream URL of a live item, and that the follow
  button shows **Follow**.
- Operator choice, 2026-12-04: Search shows **Releases**, not **Albums**. The read with `type=feed`
  and `medium=music` also gives EPs and singles. musicindex ADR 0080 R-WORD-1 item 2 and the glossary use "Release"
  for the group and "Album" for one kind.
- Operator choice, 2026-12-04: the browser keeps its own set of search kinds, and does not adopt musicindex
  ADR 0085 R-SCOPE-1 (§The shared interface rules).
- Class: situational. Supersede this record when the app gets a different source of music data, or when follows
  move to an account or to a shared store.
- Related:
  - [ADR 0034](0034-the-playback-queue.md): the queue that the browser fills.
  - [ADR 0035](0035-transport-seek-and-the-hls-window.md): the transport of each source. Item 9 of §The HLS window
    gives the live dot.
  - [ADR 0047](0047-boosts.md): the auto-boost of a track from the browser.
  - [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md): the stations that the Library keeps.

## Context

The app plays one station today. The operator wants a browser for musicindex, so that a listener can follow
artists, playlists, curators and, most important, live items.

The stophammer HTTP API gives each object that the browser needs. A read needs no authentication. The default base
URL of HitIt and musicindex-lib is `https://api.musicindex.org`. `docs/API.md` of stophammer gives these routes:

| Need | Route |
| --- | --- |
| Search | `GET /v1/search` |
| The releases of an artist | `GET /v1/feeds/recent?artist_key=KEY&medium=music` |
| An album, a playlist or a publisher feed | `GET /v1/feeds/{guid}` with `include=tracks,remote_items,publisher` |
| One track with its audio | `GET /v1/feeds/{guid}/tracks/{track_guid}` |
| Live items | `GET /v1/live-items?view=now`, `upcoming` or `all` |

A list uses a cursor. The node limits requests for each IP address and answers 429 above the limit.

A live item row had no stream URL. On the request of this record, stophammer ADR 0120 (commit `3a0891b`) adds the
stream to each live item row.

## Decision

### The data source

1. The browser reads only the JSON of the stophammer HTTP API. It reads no RSS feed. So musicindex ADR 0101
   R-FEED-5 items 2 to 4 do not apply yet (AGENTS.md §The Design Rules).
2. The base URL comes from the node address of Settings (musicindex ADR 0157, ADR 0056).
3. Each route, field and limit is of stophammer. This record cites `docs/API.md` and does not restate a field rule.
4. An answer of 429 stops each browser read to that host. The stop lasts for the seconds of a `Retry-After` header,
   or 30 s with no header. Stophammer sends no such header on 2026-12-02. Each screen keeps the rows that it shows.
5. A list read follows `pagination.cursor` until `has_more` is false, a maximum of 10 pages. A list that the
   listener scrolls has no maximum. A page with no row for the listener does not stop the read.
6. When a read fails, the screen keeps the rows of the last read in this run and shows one line: musicindex is not
   available. The app keeps no copy of API data on the phone, except the follows.

### The tabs

1. The app has three tabs: **Live**, **Library** and **Search**. **Live** is the start tab.
2. A mini player is above the tabs while a source is loaded. A tap opens the player screen of
   [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md). The player screen does not change.
3. **Settings** opens from a button at the top of each tab.
4. Each tab has its own navigation stack. A tap on the current tab goes back to the root of that tab.

### Follows

1. **Follow** is on an artist page, a playlist page and a curator page. The pressed state shows **Following**.
   A second tap removes the follow.
2. The app keeps the follows in a file in its Application Support folder, on the phone only. It has no account and no
   sync in this phase.
3. A follow keeps its kind, a key and the name to show. The key comes from a row of `GET /v1/artist-names` or from a
   feed:
   - An artist with a `name` row: the `artist_key`.
   - An artist with a `publisher` row: the `feed_guid` of the publisher feed.
   - A playlist: the `feed_guid` of the `musicL` feed.
   - A curator: the `feed_guid` of the publisher feed.
4. The **followed feeds** are the feeds whose live items the Live tab shows:
   - For an artist with a `name` row: each release of `GET /v1/feeds/by-name?artist_key=KEY`.
   - For a publisher feed (an artist or a curator): the publisher feed, and each feed that the publisher view of
     stophammer ADR 0102 lists for it.
   - For a playlist: the `musicL` feed.
   - For a release: the release feed (musicindex ADR 0155 R-NEW-2 item 4).
5. The app sends the read of the followed feeds when the app starts and when the Library tab opens. The crate
   `musicindex-api` sends it a maximum of once each 15 minutes (musicindex ADR 0155 R-NEW-8 item 4). The same read
   gives the segment **New** of the Library (musicindex ADR 0155 R-NEW-1).
6. The Library has the sections **Artists**, **Playlists**, **Curators** and **Stations**. A row shows the stored
   name. A row of an artist with no release shows the name alone. **Stations** shows the stations of
   [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md).

### The Live tab

1. **Live now** shows each row of `view=now` whose `feed_guid` is a followed feed. A row shows the live dot and the
   words **Live now** (musicindex ADR 0045 R-LIVE-1, ADR 0067 items 39 to 48).
2. **Starting soon** shows each row of `view=upcoming` whose `feed_guid` is a followed feed, with its start time.
3. **Recently live** shows each row of `view=all&status=ended` whose `feed_guid` is a followed feed. The row stays
   for 7 days after its `scheduled_end`, or after its `scheduled_start` when it has no end. The API gives no time of
   the true end. A row has no red and no dot.
4. The tab reads the three live views when it opens, and each 60 s while it shows. It does not read in the
   background.
5. With no follow, the tab tells the listener to follow an artist in **Search**.
6. This phase sends no notice when a live item starts.
7. The tab has no section of new releases. New items from the follows show in the Library segment **New**
   (musicindex ADR 0155 R-NEW-9).

### Search

1. Each kind has one read:

   | Kind | Read |
   | --- | --- |
   | **Artists** | `GET /v1/artist-names` with `from` set to the query text |
   | **Releases** | `GET /v1/search` with `type=feed` and `medium=music` |
   | **Playlists** | `GET /v1/search` with `type=feed` and `medium=musicL` |
   | **Curators** | `GET /v1/search` with `type=publisher` |
   | **Tracks** | `GET /v1/search` with `type=track` |
   | **Live** | the rows of `view=now` and `view=upcoming` whose title or feed title has the query text |

2. **All** shows the first five rows of each kind. A row shows its kind as a type word (musicindex ADR 0067). A
   release row keeps its type word **Album**, **EP** or **Single**.
3. A row for an artist, a playlist or a curator has **Follow**.
4. `from` of `GET /v1/artist-names` starts the list at the query text, and the list follows `sort_name`. It does
   not find a name that contains the text. Stophammer `docs/API.md` at commit `e829451` gives this. So **Artists**
   keeps a row when its `sort_name` starts with the sort key of the text. The read stops at the first page that
   ends after that key.

### The pages

1. An artist page shows the live items of the followed feeds of the artist, and its releases.
2. An album page and a playlist page show the tracks in feed order, each with its duration (musicindex ADR 0085
   R-DATE-1). **Play** starts the first track that can play.
3. A curator page shows the playlists that the publisher view of stophammer ADR 0102 gives for its feed. This record
   does not select links. It shows what that view gives.
4. The list of playlists with a track of an artist is not in this phase. The API gives no read for it.

### The sources of a context

This section gives the sources that [ADR 0034](0034-the-playback-queue.md) asks for. A feed read gives no audio
address for a track, so the app reads each track with `GET /v1/feeds/{guid}/tracks/{track_guid}`. That read gives
`enclosure_url` and `duration_secs`.

1. An album: the tracks of `GET /v1/feeds/{guid}?include=tracks`, in feed order.
2. A playlist: the `remote_items` of the `musicL` feed, in feed order. The app reads the track of each entry with
   its `remote_feed_guid` and `remote_track_guid`. An entry with no `remote_track_guid` is not resolved.
3. A track that is not resolved, or that has no `enclosure_url`, is not in the context. The page shows it in gray,
   and it cannot play. When no track can play, the page has no **Play**.
4. An episode: not in this phase. A node that holds the podcast group serves it at `/podcast/v1` (stophammer
   ADR 0110 §5).
5. A live item is not a context (ADR 0034 §A station and a live item). A tap plays it as a station plays.

### A live item

1. The app plays the stream of the row. Stophammer ADR 0120 owns the fields `enclosure_url`, `enclosure_type` and
   `alternate_enclosures`. A row with a null `enclosure_url` shows in the Live tab, but it has no **Play**.
2. The transport follows the stream: an HLS stream has the window of ADR 0035, and an Icecast stream has **Stop**.
3. The live dot and **Live now** show only while the row is in `view=now`. A station never shows them (ADR 0035
   §The HLS window item 9).
4. When the row has a live value, the app reads it as
   [ADR 0032](0032-curiohoster-socket-io-live-value.md) §The live value of a live item states.

### The words

The browser shows these words: **Live**, **Live now**, **Starting soon**, **Recently live**,
**New from your artists**, **Library**, **Search**, **Follow**, **Following**, **Artists**, **Releases**,
**Tracks**, **Playlists**, **Curators**, **Stations** and **All**. Each word has a glossary row, or an entry in
"Shown Words With No Row" (musicindex ADR 0087 R-WORD-13). musicindex commit `0ccdec8` gives **Follow** and
**Following**. musicindex commit `e5a795c` gives the other words, and musicindex commit `4c59721` gives **Releases**.

### The shared interface rules

These musicindex rules name only musicindex.org, Studio and HitIt. This record adopts them for the browser:

- musicindex ADR 0068 R-TARGET-1: each row and each button has a touch target of 44 points.
- musicindex ADR 0085 R-CASE-1: buttons have title case. Rows have sentence case.
- musicindex ADR 0085 R-DATE-1: dates and durations.
- musicindex ADR 0045 R-LIVE-1 and ADR 0067 items 39 to 48: red only for a live item that is live now.
- musicindex ADR 0026 R-EMPTY-1: an empty list tells how to fill it.

The browser does not adopt musicindex ADR 0085 R-SCOPE-1. A search row can follow a playlist or a curator, so
**Playlists** and **Curators** are separate kinds. The kinds are **All**, **Artists**, **Releases**, **Tracks**,
**Playlists**, **Curators** and **Live** (§Search). Operator choice, 2026-12-04.

### Open requests

1. Stophammer: the stream of a live item on each live item row. Done in stophammer commit `3a0891b` (ADR 0120). The
   live node gives the fields after the next stophammer deploy.
2. The website session: the glossary entry for **Follow** and **Following**. Done in musicindex commit `0ccdec8`.

## Alternatives considered

- **Read the RSS of the feed for the stream of a live item.** The app does not wait for stophammer. But it needs a
  second feed parser in Swift, and musicindex ADR 0101 R-FEED-5 then applies in full. The operator chose the API.
- **Subscribe in place of Follow.** It is the word of the mockup and of Podcasting 2.0 apps. Apple Podcasts changed
  it to **Follow** in 2021, because listeners thought that it means a payment. Boost moves money, so that confusion
  costs more here.
- **Follows on a server or in Nostr.** A listener with two devices keeps one list. But it needs an account or a key,
  and no suite rule gives one. It stays open.
- **A push notice when a live item starts.** It needs a server that knows the follows of each phone. The stophammer
  event route is deferred (stophammer ADR 0037). It stays open.
- **A Library tab as the start tab.** The operator wants live items first.

## Consequences

- The browser cannot play a live item before the live node runs stophammer ADR 0120, or when the feed gives no
  enclosure.
- A follow on one phone does not show on another phone.
- A live item that starts while the app is closed shows only when the listener opens the Live tab.
- The Live tab reads three views each 60 s while it shows, with more pages when a view has more than 200 rows.
  With the default node limits of 50 requests each second, that is far below the limit.
- The app needs a second player path for on-demand tracks (ADR 0034 §Consequences).

## Acceptance criteria

No code exists. The change that adds the browser adds these tests.

### Mechanical

- A Core decoder reads the live item, search, name list, feed and track answers of `docs/API.md`. A test decodes
  each example.
- The follow store keeps, reads and removes each of the four kinds of follow. A test checks each kind.
- The follow model gives the followed feeds of each kind from the API answers. A test checks each kind.
- The Live tab model gives **Live now**, **Starting soon** and **Recently live** from rows and followed feeds. A test
  checks that a row of a feed that is not followed is not in a section. A test checks that an ended row leaves 7 days
  after its `scheduled_end`, and 7 days after its `scheduled_start` when it has no end.
- The model gives the live dot only for a row of `view=now`. A test checks a `pending` and an `ended` row.
- The model gives **Play** for a live item row only with an `enclosure_url`. A test checks a row with a null value.
- The list reader follows the cursor past a page with no followed row, and stops at 10 pages. A test checks both.
- The context model has the resolved tracks with an `enclosure_url`, in feed order. A test checks an entry with no
  `remote_track_guid` and a track with no audio.
- A 429 answer stops each browser read to the host for the time of `Retry-After`, or 30 s. A test checks both.

### Visual

- The three tabs, the mini player and the Settings button match boards 1 to 4 of the mockup, with **Follow** in
  place of **Subscribe**.
- **Follow** and **Following** read clearly in dark mode, and the button does not move when it changes.
- Red shows only on a live item that is live now.
