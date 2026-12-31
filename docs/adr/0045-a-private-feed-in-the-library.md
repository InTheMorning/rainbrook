# ADR 0045: A private feed in the Library

- Status: accepted on 2026-12-07 by the operator. The orchestrator session relayed the answers.
- Date: 2026-12-07
- Operator choice, 2026-12-07, question 1: option B. A show is in **Releases** with the type word "Show", and its
  episodes are only on the show page (items 9 and 10).
- Operator choice, 2026-12-07, question 2: a refresh that fails keeps the stored item and shows no alert (item 19).
- Operator choice, 2026-12-07, question 3: an item that left the feed leaves the Library, and an item with a
  downloaded file stays (item 20).
- Operator choice, 2026-12-07, question 5: the URL stays in the Library file and in the iCloud backup, with no
  Keychain item (item 22).
- Changes: [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md) items 2, 4, 5, 6, 7 and 45,
  and §Consequences. A Library item has a source, and a private item has its own key, page and actions.
- Changed by: [ADR 0046](0046-design-b-tabs-library-segments-and-one-list-menu.md). **Add Private Feed…** is the last row of **Releases** (item 11).
- Owner: operator
- Bar: difficult to change. The record adds the source of an item and the fetch values to the Library file on the
  phone. A later change of that format needs a migration of the data of the listener.
- Uses: musicindex ADR 0124 R-PRIVATE-1 to R-PRIVATE-5. This record applies those rules to the Library of
  Rainbrook. It closes musicindex ADR 0124 Open item 5 for this app. It does not change a rule of ADR 0124.
- Uses: musicindex ADR 0087 R-WORD-11 item 3 for the words of a feed that is not music. musicindex ADR 0122
  R-CLIENT-2 for the row text functions, with the medium.
- Source: the brief `research_notes/client-apps/private-feed-rainbrook-brief.md` of `../musicindex-research`, at
  commit `f8134fe`, §Step 1.
- Class: situational. Supersede this record when ADR 0124 is superseded, or when the Library moves to an account.
- Related: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) gives the message of an action.

## Terms

- A **private item** is a Library item that comes from a private feed (musicindex ADR 0124 §Terms). It is a project
  term.
- An **index item** is a Library item that comes from the index. On 2026-12-07 each Library item is an index item.
  It is a project term.
- A **local key** is a key that the app makes on the phone. The app never sends it. It is a project term.
- The **parse result** is the value that `parsePrivateFeed(text, url)` of `musicindex-ffi` gives. It is a project
  term.

## Context

These facts are from Rainbrook at `e2f08a7` and musicindex-lib at `16077c6`:

1. `LibraryRelease` uses `feedGuid` as its ID, and `LibraryTrack` uses `trackGuid`
   (`Rainbrook/Core/LibraryStore.swift` lines 5 to 76). `LibraryContents.add` replaces a release with the same
   `feedGuid`.
2. `QueueItem` and the entries of a personal playlist (ADR 0044 item 38) use the feed GUID and the track GUID as
   their key. A downloaded file has a name from the base64 text of the track GUID
   (`Rainbrook/Core/DownloadStore.swift` lines 90 to 93).
3. A private feed can have no `podcast:guid`. An index item can have the same `podcast:guid` as a private item
   (musicindex ADR 0124 R-PRIVATE-3 item 4). Thus the feed GUID cannot be the key of a private item.
4. The boost record puts the feed GUID in its `guid` field (`Rainbrook/Core/BoostRecord.swift` line 85). The boost
   path reads the value block from the index (`Rainbrook/BoostModel.swift` lines 285 to 298).
5. A tap on a release row opens `BrowserRoute.release`. The release page reads the index (ADR 0044 §Consequences).
6. The title row of the Library has **Select**, the sort menu and the view icons at its trailing side
   (`Rainbrook/LibraryView.swift` lines 119 to 131). Its leading side is empty.
7. The pull to refresh of the Library reloads only the artists (`Rainbrook/LibraryView.swift` line 140).
8. `JSONFileStore` decodes the Library file with `JSONDecoder` (`Rainbrook/Core/LibraryStore.swift` line 224). A
   new optional field decodes as nil in a file from before the change.

## Decision

### The source of an item

1. Each Library release and each Library track has a source: **index** or **private feed**. A file from before this
   record has no source field. The app reads a missing source as **index**. Thus the change needs no migration step.
2. A private item holds the data of ADR 0044 item 4 from the parse result. It also holds the medium of the feed and the
   value blocks of the feed and of each item. When the feed has a `podcast:guid`, the item also holds it.
3. A private item never gets index data. The app makes no index request for it (musicindex ADR 0124 R-PRIVATE-3
   item 4). A tap on a private release opens a page that the app makes from the stored values.

### The key of a private item

4. When the listener adds a private feed, the app makes a local key for the feed from a new UUID. The key has the
   prefix `private:`, so that it cannot be the same as a feed GUID of the index.
5. The app also makes a local key for each private track from a new UUID, with the same prefix. The track keeps its
   item `guid`, or its enclosure URL when the item has no `guid`. A refresh uses that value to find the stored
   track. The key holds no data of the feed, because the download file name contains the key
   (`Rainbrook/Core/DownloadStore.swift` line 91).
6. The local key goes into each place that holds a feed GUID or a track GUID on the phone: the Library, the queue,
   the personal playlists and the downloads.
7. The app never sends a local key. The boost record of a private item gets the `podcast:guid` of the feed, or no
   feed GUID when the feed has none. It never gets the feed URL (musicindex ADR 0124 R-PRIVATE-3 item 2).

### The place of a show

8. A private feed with the medium `music` or `musicL` is a release in **Releases**. Its tracks are in **Tracks**
   (ADR 0044 items 6 and 7).
9. A private feed with each other medium is a show. The show is a row in **Releases**. The row shows the type word
   of `itemTypeWord(medium)`, for example "Show". The episodes of a show are on the show page only. They are not in
   **Tracks**.
10. A private item adds no row to **Artists**, because it has no artist page (musicindex ADR 0124 R-PRIVATE-4
    item 4).

### The action Add Feed by URL…

11. The leading side of the Library title row has an icon button with the `plus` symbol. Its VoiceOver name is
    **Add Feed by URL…**. It has a touch target of 44 points (musicindex ADR 0068 R-TARGET-1). It shows on each
    segment. It does not show during a selection.
12. The button opens a sheet with **Cancel**, the title **Add Feed by URL** and **Add**. The sheet has one field
    **Feed URL**. **Add** is not active while the field is empty.
13. During the fetch, **Add** shows a progress indicator, and **Cancel** stops the fetch.
14. After a successful add, the sheet closes. The app shows no message, because the new row shows the result
    (musicindex ADR 0174 R-NOTICE-6 item 2).
15. When the add fails, the sheet stays open with the URL in the field. The app shows the alert **Rainbrook cannot
    add this feed** with the text of the error. The texts are in the brief §Screen Words.

### The More sheet of a private item

18. **More** on a private release, a show and a private track adds **Copy RSS URL** after **Add to Playlist…**
    (ADR 0044 item 45). It copies the feed URL (musicindex ADR 0124 R-PRIVATE-3 item 3). **Remove from Library**
    of a private release or a show removes the feed and its fetch values. The page of the private release or the
    private show then closes, and the previous screen shows **Undo** (musicindex ADR 0174 R-NOTICE-2 item 5). The page
    of a private release also closes when the listener removes its last track. The page of a private show stays open
    after the removal of its last episode and shows its empty text, because the show stays in the Library (musicindex
    ADR 0177 R-KEEPSHOW-1 item 6 and open point 5). These two results are orchestrator choices of 2026-12-30 and
    2026-12-31, open for the operator.

### The refresh

19. A refresh that fails, or that gets an error of the parse function, keeps the stored item. The app shows no
    alert. The stored item plays from its audio URLs while those URLs work.
20. When a refresh gives a feed with fewer items, an item that left the feed leaves the Library. An item with a
    downloaded file stays until the listener removes it.

### The stored fetch values

21. A private item keeps these fetch values with its source:
    - The feed URL.
    - The `ETag` of the last answer with the status 200, when the answer had one.
    - The `Last-Modified` value of the last answer with the status 200, when the answer had one.
    - The time of the last fetch, with each result.
22. The fetch values stay in the Library file on the phone (musicindex ADR 0124 R-PRIVATE-3 item 1). The Library
    folder is not excluded from backup, so an iCloud backup of the phone contains the URL.

## Options For The Place Of A Show

musicindex ADR 0124 Open item 5 asks each app to record the place of a show. These are the options for a feed that
is not music:

### A: The show in Releases, the episodes in Tracks

- Good: no new segment. The show follows each rule of ADR 0044 for a release.
- Bad: a tap on a track plays the **Tracks** list (ADR 0044 item 7). A talk episode then plays after a song, in the
  middle of music.
- Bad: **Tracks** shows "Episode" rows between music rows.

### B: The show in Releases, the episodes on the show page only (recommended)

- Good: no new segment, and the segmented control of ADR 0044 item 1 stays.
- Good: the **Tracks** context stays music. The episodes play from the show page, as a release plays from its page.
- Good: the row type word "Show" tells the listener what the row is.
- Bad: the segment name **Releases** is a music word. A show is in it with no word that tells this in the segment
  footer.
- Bad: the listener cannot see all episodes of all shows in one list.

### C: A fourth segment Shows

- Good: the words match the item. **Releases** and **Tracks** stay music.
- Bad: it changes ADR 0044 item 1 and the segmented control of ADR 0041. Four segments make each segment narrower.
- Bad: when the segment shows only with a show in the Library, the control changes its layout after an add. When it
  always shows, most listeners see an empty segment.
- Bad: it needs new glossary rows and a new footer, list controls and empty text.

### Recommendation

Option B. Rainbrook is a music app, and a talk show is a rare item. Option B keeps the music context of **Tracks**
and adds no control. If shows become common, a subsequent record can move them to option C.

## Alternatives Considered

### The feed GUID as the key of a private item

A private feed can have no `podcast:guid`, and an index item can have the same GUID. Two items with one key replace
each other in `LibraryContents.add`.

### A key from the feed URL or the enclosure URL

The key then holds data from a secret URL, and the name of a downloaded file holds the same data. A local UUID holds
no data of the feed.

### The action in the More sheet or in the empty text

**More** acts on one item, and the add action makes a new item. The empty text shows only when the Library is
empty.

### The action as a text button

The title row already has **Select** and two icon controls. A text button makes the row too long on a small
phone. The `plus` symbol is the iOS sign for an add action, and VoiceOver reads the full name.

## Consequences

- The Library file gets new optional fields. A file from before this record stays readable.
- A private release page has no index data: no artist link, no **Follow** and no index boost data.
- The pull to refresh of the Library also refreshes the private feeds (musicindex ADR 0124 R-PRIVATE-2 item 3).
- The new shown words need glossary rows before they ship (musicindex ADR 0087 R-WORD-13). The website session
  writes them in Step 0 of the brief.

## Open Points

- The shown words of items 11 to 18 have no glossary row on 2026-12-07. The website session writes them (musicindex
  ADR 0087 R-WORD-13). The texts come from the brief §Screen Words.

## Acceptance Criteria

### Mechanical

- A Core test: the Library store reads a file from before this record, and each item has the source **index**.
- A Core test: two private feeds with the same `podcast:guid`, and an index item with that GUID, give three items.
- A Core test: a private feed with no `podcast:guid` gets a local key with the prefix `private:`.
- A Core test: the boost record of a private item holds the `podcast:guid` of the feed or no feed GUID. It holds no
  local key and no feed URL.
- A Core test: a show gives a row in the **Releases** model and no row in the **Tracks** model and the
  **Artists** model.
- A Core test: the store keeps the URL, the `ETag`, the `Last-Modified` value and the time of the last fetch after a
  new start.
- The mechanical criteria of the brief §Acceptance Criteria.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- The last row of **Releases** is **Add Private Feed…** in the accent color, and the row does not show during a
  selection (ADR 0046 item 9).
- The sheet **Add Feed by URL** shows the field, **Cancel** and **Add**. **Add** is not active with an empty field.
- A talk podcast shows in **Releases** with the type word "Show". Its episodes are on its page and not in
  **Tracks**.
- The visual criteria of the brief §Acceptance Criteria.
