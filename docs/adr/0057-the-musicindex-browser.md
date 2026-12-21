# ADR 0057: The musicindex browser

- Status: accepted. It restates the live rules of ADR 0037 and its changes. The code exists. The visual acceptance
  criteria are open.
- Date: 2026-12-21
- Supersedes: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md). ADR 0037 had three "Changed by" lines and
  five "Revised" lines that applied other records. The global rule §Consolidate A Changed Decision asks for one
  current decision. This record keeps the section names and the item numbers of ADR 0037. An item that another
  current record now owns names that record and states no rule.
- Uses:
  - [ADR 0042](0042-search-reads-the-shared-query-text.md): Search.
  - [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md): the Library.
  - [ADR 0058](0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md): the tabs, the page header, the Live tab
    segments and sections, and the stations.
  - [ADR 0056](0056-the-node-address-setting.md): the node address.
  - musicindex ADR 0125: the crate `musicindex-api`.
  - musicindex ADR 0155: the follow of a release and the segment **New**.
  - musicindex ADR 0157: the node address.
- Operator choice, 2026-12-02 (ADR 0037): the operator approved the browser layout of the private artifact
  "Rainbrook browser layout", boards 1 to 5. Stophammer gives the stream URL of a live item, and the follow button
  shows **Follow**.
- Operator choice, 2026-12-04 (ADR 0037): Search shows **Releases**, not **Albums**. musicindex ADR 0080 R-WORD-1
  item 2 and the glossary use "Release" for the group and "Album" for one kind.
- Class: situational. Supersede this record when the app gets a different source of music data, or when follows
  move to an account or to a shared store.
- Related:
  - [ADR 0034](0034-the-playback-queue.md): the queue that the browser fills.
  - [ADR 0035](0035-transport-seek-and-the-hls-window.md): the transport of each source. Item 9 of §The HLS window
    gives the live dot.
  - [ADR 0047](0047-boosts.md): the auto-boost of a track from the browser.
  - [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md): the stations.

## Context

A listener uses the browser to follow artists, releases, playlists and curators, and to find their live items. The
stophammer HTTP API gives each object that the browser needs. A read needs no authentication. `docs/API.md` of
stophammer gives the routes. A list uses a cursor. The node limits the requests for each IP address and answers 429
above the limit.

ADR 0037 gave the browser on 2026-12-02. These records changed it after that date:

- ADR 0042 replaced §Search items 1, 2 and 4, and the operator choice of 2026-12-04 on the search kinds.
- ADR 0044 changed §The data source item 6 and §Follows item 6.
- ADR 0048 (which restates ADR 0040) replaced §The tabs items 1 to 3, and changed §The Live tab and §The pages.
- In-place revisions applied ADR 0032, ADR 0050, musicindex ADR 0125, musicindex ADR 0155 and musicindex ADR 0157.

## Decision

### The data source

1. The browser reads the index only through the JSON of the stophammer HTTP API. It reads no RSS feed of the index.
   So musicindex ADR 0101 R-FEED-5 items 2 to 4 do not apply. A private feed of the Library is not an index read
   ([ADR 0045](0045-a-private-feed-in-the-library.md)).
2. The base URL comes from the node address of Settings (musicindex ADR 0157, ADR 0056).
3. Each route, field and limit is of stophammer. This record cites `docs/API.md` and does not restate a field rule.
4. An answer of 429 stops each browser read to that host. The stop lasts for the seconds of a `Retry-After` header,
   or 30 s with no header. Each screen keeps the rows that it shows.
5. A list read follows `pagination.cursor` until `has_more` is false, a maximum of 10 pages. A list that the
   listener scrolls has no maximum. A page with no row for the listener does not stop the read. The crate
   `musicindex-api` reads the pages (musicindex ADR 0125).
6. When a read fails, the screen keeps the rows of the last read in this run and shows one line: musicindex is not
   available. The app keeps no copy of API data on the phone, except the follows and the Library of ADR 0044.

### The tabs

1. ADR 0058 item 1 gives the tabs. **Live** is the start tab.
2. ADR 0058 item 2 gives the mini player.
3. ADR 0058 item 3 gives the place of Settings.
4. Each tab has its own navigation stack. A tap on the current tab goes back to the root of that tab.

### Follows

1. **Follow** is on an artist page, a release page, a playlist page and a curator page. The pressed state shows
   **Following**. A second tap removes the follow (musicindex ADR 0155 R-NEW-2).
2. The app keeps the follows in a file in its Application Support folder, on the phone only. It has no account and no
   sync.
3. A follow keeps its kind, a key and the name to show. The key comes from a row of `GET /v1/artist-names` or from a
   feed:
   - An artist with a `name` row: the `artist_key`.
   - An artist with a `publisher` row: the `feed_guid` of the publisher feed.
   - A release: the `feed_guid` of the release feed.
   - A playlist: the `feed_guid` of the `musicL` feed.
   - A curator: the `feed_guid` of the publisher feed.
4. The **followed feeds** are the feeds whose live items and new items the app shows:
   - For an artist with a `name` row: each release of `GET /v1/feeds/by-name?artist_key=KEY`.
   - For a publisher feed (an artist or a curator): the publisher feed, and each feed that the publisher view of
     stophammer ADR 0102 lists for it.
   - For a release: the release feed (musicindex ADR 0155 R-NEW-2 item 4).
   - For a playlist: the `musicL` feed.
5. The app sends the read of the followed feeds when the app starts and when the Library tab opens. The crate
   `musicindex-api` sends it a maximum of once each 15 minutes (musicindex ADR 0155 R-NEW-8 item 4). The same read
   gives the segment **New** of the Library (musicindex ADR 0155 R-NEW-1).
6. ADR 0044 and ADR 0046 give the Library and its segments. ADR 0058 items 84 to 90 give the stations.

### The Live tab

ADR 0058 items 75 to 83 give the segments of the Live tab. ADR 0058 items 5 and 84 give the place of each
section. The crate `musicindex-api`
gives the rows (list `LiveTabList`, musicindex ADR 0125 R-VIEW-4). Its case file holds the mechanical checks.

1. **Live now** shows each row of `view=now` whose `feed_guid` is a followed feed. A row shows the live dot and the
   words **Live now** (musicindex ADR 0045 R-LIVE-1, ADR 0067 items 39 to 48).
2. **Starting soon** shows each row of `view=upcoming` whose `feed_guid` is a followed feed, with its start time.
3. **Recently live** shows each row of `view=all&status=ended` whose `feed_guid` is a followed feed. The row stays
   for 7 days after its `scheduled_end`, or after its `scheduled_start` when it has no end. A row has no red and no
   dot.
4. The tab reads the live views when it opens, and each 60 s while it shows. It does not read in the background.
5. With no follow, the followed sections tell the listener to follow an artist in **Search**.
6. The app sends no notice when a live item starts.
7. The tab has no section of new releases. New items from the follows show in the Library segment **New**
   (musicindex ADR 0155 R-NEW-9).

### Search

1. ADR 0042 gives the kinds and their reads.
2. ADR 0042 gives **All**.
3. A row for an artist, a playlist or a curator has **Follow**.
4. ADR 0042 gives the read of the artist names.

### The pages

ADR 0058 items 31 to 34 give the header, the actions and the order of a page.

1. An artist page shows the live items of the followed feeds of the artist, and its releases.
2. A release page and a playlist page show the tracks in feed order, each with its duration (musicindex ADR 0085
   R-DATE-1). **Play** starts the first track that can play.
3. A curator page shows the playlists that the publisher view of stophammer ADR 0102 gives for its feed. This record
   does not select links. It shows what that view gives.
4. The list of playlists with a track of an artist is not in the app. The API gives no read for it.

### The sources of a context

This section gives the sources that [ADR 0034](0034-the-playback-queue.md) asks for. A feed read gives no audio
address for a track, so the app reads each track with `GET /v1/feeds/{guid}/tracks/{track_guid}`. That read gives
`enclosure_url` and `duration_secs`.

1. A release: the tracks of `GET /v1/feeds/{guid}?include=tracks`, in feed order.
2. A playlist: the `remote_items` of the `musicL` feed, in feed order. The app reads the track of each entry with
   its `remote_feed_guid` and `remote_track_guid`. An entry with no `remote_track_guid` is not resolved.
3. A track that is not resolved, or that has no `enclosure_url`, is not in the context. The page shows it in gray,
   and it cannot play. When no track can play, the page has no **Play**.
4. An episode comes from the podcast group of the node at `/podcast/v1` (stophammer ADR 0110 §5). ADR 0042 and
   ADR 0050 give the Podcasts scope and browse tab.
5. A live item is not a context (ADR 0034 §A station and a live item). A tap plays it as a station plays.

### A live item

1. The app plays the stream of the row. Stophammer ADR 0120 owns the fields `enclosure_url`, `enclosure_type` and
   `alternate_enclosures`. A row with a null `enclosure_url` shows in the Live tab, but it has no **Play**.
2. The transport follows the stream: an HLS stream has the window of ADR 0035, and an Icecast stream has **Stop**.
3. The live dot and **Live now** show only while the row is in `view=now`. A station never shows them (ADR 0035
   §The HLS window item 9).
4. When the row has a live value, the app reads it as
   [ADR 0032](0032-curiohoster-socket-io-live-value.md) §The live value of a live item states. A live item can have
   more than one live value (stophammer ADR 0125).

### The words

The browser shows these words: **Live**, **Live now**, **Starting soon**, **Recently live**, **Library**,
**Search**, **Follow**, **Following**, **Artists**, **Releases**, **Tracks**, **Playlists**, **Curators** and
**Stations**. Each word has a glossary row, or an entry in "Shown Words With No Row" (musicindex ADR 0087
R-WORD-13). ADR 0042 gives the words of the search scopes.

### The shared interface rules

These musicindex rules name only musicindex.org, Studio and HitIt. This record adopts them for the browser:

- musicindex ADR 0068 R-TARGET-1: each row and each button has a touch target of 44 points.
- musicindex ADR 0085 R-CASE-1: buttons have title case. Rows have sentence case.
- musicindex ADR 0085 R-DATE-1: dates and durations.
- musicindex ADR 0045 R-LIVE-1 and ADR 0067 items 39 to 48: red only for a live item that is live now.
- musicindex ADR 0026 R-EMPTY-1: an empty list tells how to fill it.

ADR 0042 makes Search use musicindex ADR 0085 R-SCOPE-1.

### Durable And Situational Rules

Each rule of this record is situational, as the Class line states.

## Rules Of ADR 0037 That This Record Does Not Restate

- §The tabs items 1 to 3 (three tabs and a Settings button on each tab): ADR 0048 items 1 to 3 replaced them.
  ADR 0058 items 1 to 3 own them now.
- §Follows item 6 (the Library sections **Artists**, **Playlists**, **Curators** and **Stations**): ADR 0044,
  ADR 0046 and ADR 0051 replaced it. ADR 0044, ADR 0046 and ADR 0058 own it now.
- §Search items 1, 2 and 4, and the operator choice of 2026-12-04 on the search kinds: ADR 0042 replaced them.
- §The sources of a context item 4 (no episode in this phase): the app now reads the podcast group.
- The word **New from your artists**: musicindex ADR 0155 R-NEW-9 removed the section.
- §Open requests: each request is done (stophammer commit `3a0891b`, musicindex commit `0ccdec8`).

## Consequences

- A follow on one phone does not show on another phone.
- A live item that starts while the app is closed shows only when the listener opens the Live tab.
- The app has a second player path for on-demand tracks (ADR 0034 §Consequences).

## Invariants

These tests enforce rules of this record:

- `MusicIndexAPITests`: the 429 stop and the `Retry-After` time (§The data source item 4).
- `BrowserRouteTests`: the kind and the key of a follow (§Follows item 3).
- `FollowsTests`: the followed feeds of each kind (§Follows item 4).
- The case files of the crate `musicindex-api`: the Live tab rows and the list reader (§The Live tab, §The data
  source item 5).

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes with the tests of §Invariants.

Visual:

1. **Follow** and **Following** read clearly in dark mode, and the button does not move when it changes.
2. Red shows only on a live item that is live now.
