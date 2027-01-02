# ADR 0046: Design B: four tabs with Settings, four Library segments and one list menu

- Status: accepted. The code comes in the packets of design B. The visual criteria are open.
- Date: 2026-12-09
- Revised: 2026-12-09, item 25. The match of musicindex-lib applies `title:`, `artist:` and `release:`
  (musicindex-lib `docs/tasks/search-task-004.md`). Item 29 names its commit.
- Operator choice, 2026-12-09: the operator selected design B. The orchestrator session relayed the choice. The
  source is `research_notes/ui-design/design-b/README.md` of musicindex-research, commit `c86e325`, items P-1 to
  P-10. The boards are in `research_notes/ui-design/design-b/boards/` of the same commit. This record gives
  P-1 to P-7, P-9 and P-10 for Rainbrook in words.
- Revised: 2026-12-20, item 6. The Library has five segments from the crate, and **Podcasts** is the last segment.
  Source: musicindex ADR 0151 ([task](../tasks/library-podcasts-task-001-podcast-segment.md)).
- Revised: 2026-12-31, item 6. The Library has six segments, and the crate gives the first one. Source: musicindex
  ADR 0155 R-NEW-1 ([task](../tasks/lib-pin-task-002-first-library-segment.md)).
- Revised: 2027-01-01, item 17. A row of **Your playlists** has no "on this iPhone" (musicindex ADR 0180 R-ROWTEXT-4).
- Revised: 2026-12-26, item 23. The sheet and its sections have the words of musicindex ADR 0171 R-QUEUELOOK-2.
- Revised: 2027-01-01, items 6, 10, 11, 15 and 16. musicindex ADR 0181 gives each list one list menu
  ([task](../tasks/list-menu-task-001-one-list-menu.md)).
- Bar: crosses modules. The record changes the tab bar, the Settings root, the Library, the playlists, the list
  controls and Search.
- Changes: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 1, 3, 12, 13 and 14 and the
  tab criteria. Settings is a tab, and no tab root has a **Settings** button.
- Changes: [ADR 0042](0042-search-reads-the-shared-query-text.md) item 2. In **All**, Search also shows the
  Library items that match.
- Changes: [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md) items 1, 10, 13, 14, 35 to 37,
  40 and 42, and the criteria of the Playlists tab. **Playlists** is the fourth Library segment, the queue is only in
  the queue sheet, and the Library has one list menu.
- Changes: [ADR 0045](0045-a-private-feed-in-the-library.md) item 11. **Add Private Feed…** is the last row of
  **Releases**, not a `plus` button in the title row.
- Uses: musicindex ADR 0053 R-LIST-8, R-LIST-10 and R-LIST-12, ADR 0054 R-LIST-13 and R-LIST-14 (the sort and the
  view of a list). musicindex ADR 0068 R-TARGET-1 (the touch target). musicindex ADR 0179 R-LIBRARY-2 (the state
  icon of a row).
- Class: situational. Supersede this record when the app gets a different tab set, a different Library layout or a
  different list menu.
- Related:
  - [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md): the segmented control, the colors and
    the grain. Design B keeps them.
  - [ADR 0034](0034-the-playback-queue.md): the queue and the **Queue** sheet of the player.

## Context

On 2026-12-09 the app has the tabs **Live**, **Library**, **Playlists** and **Search**. Settings is a sheet that
a gear button in the title row of each tab opens. The Library title row has a `plus` button, **Select**, a sort menu
and two view icons. The Playlists tab has the segments **Queue**, **Personal** and **Public**. The queue thus shows
in two places: the Playlists tab and the **Queue** sheet of the player.

The operator compared three designs on 2026-12-09 and selected design B. Design B keeps the look of Rainbrook
(ADR 0041) and the player (ADR 0058 §The player screen). It changes the tabs, the Library and one Search section.

The README of design B also gives item P-8, the auto-boost heart of the player. P-8 changes the boost signals.
ADR 0036 had three "Changed by" lines, so the fourth change needed a consolidated boosts record (global
`CLAUDE.md` §Consolidate A Changed Decision). [ADR 0047](0047-boosts.md) gives P-8. This record does not give P-8.

## Decision

### The tabs

1. The app has four tabs, in this sequence: **Live**, **Library**, **Settings** and **Search**. **Live** is the start
   tab. The Playlists tab is removed.
2. No tab root has a **Settings** button. A page that the listener opened from a tab has a back button at the top
   left. ADR 0058 item 4 continues to apply: each tab has its own navigation stack.
3. The **Settings** tab shows the Settings root of ADR 0058 items 12 and 13 as its root screen. The root has no
   **Done**, because it is a tab and not a sheet.
4. The **Auto-boost settings** row of the boost sheet (ADR 0058 item 56) opens the Auto-boost screen in a sheet.
   That sheet has **Done**, and **Done** goes back to the boost sheet.
5. The app follows the light or dark appearance of the system. No screen has a light and dark button (P-10).

### The Library

6. The title row of the Library tab has the title **Library** and the list menu of musicindex ADR 0181. It has no other
   button, except **Select all** or **Clear Selection** in Select mode (R-PHONEMENU-5). Below the title row is a
   segmented control with the six segments of musicindex ADR 0155 R-NEW-1 item 1: **New**, **Artists**, **Releases**,
   **Tracks**, **Playlists** and **Podcasts**. The crate gives the sequence. On a small phone, the row scrolls sideways
   (musicindex ADR 0151 R-LIBPOD-1 items 3 and 4). At its first show, the tab opens the segment of
   `LibraryModel.firstSegment()` (R-NEW-1 items 5 to 8). That is **New** with one or more New rows, and **Artists**
   without them. The segment that the person selects always wins.
7. **Playlists** has no **Select**, because a playlist has no Library action.
8. ADR 0044 items 2 to 9 continue to give the rows and the footers of **Releases**, **Artists** and **Tracks**.
9. The last row of **Releases** is **Add Private Feed…**, in the accent color, as **Add Station** in the Live tab
   (ADR 0058 item 7). It opens the sheet of ADR 0045 items 12 to 14. It has a touch target of 44 points. It does
   not show during a selection.

### The list menu of the Library

10. musicindex ADR 0181 R-PHONEMENU-1 and R-PHONEMENU-3 give the symbol `line.3.horizontal.decrease`, the dot of an
    active filter and the VoiceOver name. `CrateListMenu` is the one view of the control.
11. musicindex-lib gives the groups and their sequence (musicindex ADR 0181 R-PHONEMENU-2 and R-PHONEMENU-6). The
    lists of item 12 have these groups, and **New** and **Podcasts** have no list menu:
    1. **Sort**: one submenu row with the current sort (R-PHONEMENU-2 item 9). The submenu has the sorts of item 12 for
       the segment.
    2. **Show**, only on **Releases**: **All releases**, **Downloaded only** and **Private feeds only**.
    3. **View**: **Rows** and **Tiles**.
    4. The entry **Select**, except on **Playlists** (item 7).
12. The sorts and the default views of the lists:

    | List | Sorts, the first is the default | Default view |
    | --- | --- | --- |
    | **Releases** | Newest, Oldest, A to Z, Z to A | Tiles |
    | **Artists** | A to Z, Z to A, Newest, Oldest | Rows |
    | **Tracks** | Newest, Oldest, A to Z, Z to A | Rows |
    | **Playlists** | Newest, Oldest, A to Z, Z to A | Rows |

13. **All releases** is the default of **Show**. **Downloaded only** shows each release with the state
    **Downloaded** or **Partly downloaded** of ADR 0044 item 15. **Private feeds only** shows each release of a
    private feed (ADR 0045). With no row, the segment shows "No release matches this filter." and **Show All
    Releases**, which sets **All releases**.
14. ADR 0044 items 11 and 12 continue to give the sort names, the sequence and the letter row. ADR 0044 item 13
    continues to give the tile.
15. The app keeps the sort, the view and the **Show** entry of each list on the phone. The app also filters the rows.
16. ADR 0042 item 10 gives the sorts of the search results.

### The Playlists segment

17. **Playlists** has three sections, in this sequence:
    1. **Your playlists**, with the button **+ New** at the end of the heading. **+ New** opens the sheet of
       ADR 0044 item 39. A row shows the artwork, the name and a lock icon with "N tracks".
    2. **Curators you follow**: the followed curators, with the rows of ADR 0044 item 36 (musicindex ADR 0119
       R-CURATOR-7 to R-CURATOR-9).
    3. **Public playlists**: each followed playlist with no confirmed curator, then each public playlist of the
       index that the listener does not follow. ADR 0044 item 36 gives the source and the rows.
18. A section with no row does not show, except **Your playlists**. With no personal playlist, **Your playlists**
    shows "Make a playlist with + New." (musicindex ADR 0026 R-EMPTY-1).
19. The sort of the menu applies to each section. The view of the menu applies to each section.

### Your playlists and public playlists

20. The header of a personal playlist page shows a lock icon and "Your playlist · on this iPhone" in the place of the
    type word. Its actions are **Play** and **More** (ADR 0044 item 42). ADR 0044 item 43 continues to give the
    drag handle.
21. A public playlist page keeps the header of ADR 0058 item 31 with the playlist dot. Its actions are **Play**,
    **Follow** and **Support links** (ADR 0058 item 32).
    No action on the page changes the playlist.
22. **Add to Playlist…** shows **New Playlist**, then each personal playlist. A row shows the artwork, the name and
    "N tracks". The footer is "Your playlists stay on this iPhone. A public playlist is a feed. You follow it, and you
    cannot change it here."

### The queue

23. The queue shows only in the **Queue** sheet of the player (ADR 0034, ADR 0058 item 39). The Library has no
    queue segment. The sheet keeps the sections **Now playing**, **Queue**, **Next from: TITLE** and **History**.

### Search

24. In **All** with a query, Search shows the section **In your Library** first, then the sections of the index.
25. **In your Library** shows each Library release and each Library track that matches each word and each phrase of
    the query. A match compares the title, the artist name and the release title and ignores the letter case and the diacritics. A
    term with `-` excludes the rows that it matches. A field term `title:`, `artist:` or `release:` reads only its
    field. Each other field term has no effect on the section.
26. The section shows at most five rows, releases first, then tracks. A row uses `LibraryItemLabel` with its state
    icon (ADR 0044 items 15 and 51). A release that matches only through a track title shows `track "TITLE"` at the
    end of its second line.
27. With no match, the section does not show. The other scopes do not show the section.
28. The query parse continues to use `Library::Absent` (ADR 0042 item 2). Thus the field list does not change, and
    `is:`, `playlist:`, `has:` and `in:` continue to give the note of musicindex ADR 0049 R-QUERY-2.
29. The match of item 25 is client logic that Rainbrook for Android also uses. It comes from musicindex-lib through
    `musicindex-ffi` (musicindex ADR 0117 R-CORE-1). musicindex-lib gives it from commit `c4a73f0`.

## Alternatives Considered

### Keep the Playlists tab and add Settings as a fifth tab

Five tabs fit on a phone. But the queue then continues to show in two places, and the personal playlists stay away from
the other items of the listener. The operator selected design B, with four tabs.

### A Show group on each Library list

**Tracks** could also show **Downloaded only**. The board of design B gives the group only on **Releases**. A group
that the board does not show is a new design choice, so this record does not add it.

### The Library match in Swift

A Swift match in Core is easy to write. Rainbrook for Android builds the same section at the same time, so a Swift
match and a Kotlin match can give different rows. musicindex ADR 0117 R-CORE-1 puts that logic in musicindex-lib.

## Consequences

- `PlaylistsSegment`, the **Queue** segment and the Playlists tab root go away. `PlaylistsSegmentTests` goes away
  with them.
- The Settings sheet of the tab roots goes away. The Settings views stay, and the Settings tab shows them.
- The stored sort and view of the lists **Public** and **Personal** go away. The **Playlists** list starts with its
  defaults.
- A filter of **Show** can hide each row of **Releases**. Item 13 gives the empty state with a button that shows all releases again.

## Open Points

- Open for the operator, selected by the orchestrator session, 2026-12-09: in **All**, the Library matches come
  first (items 24 to 27, design B open item 1).
- Open for the operator, selected by the orchestrator session, 2026-12-09: the queue is only in the **Queue** sheet (item
  23, design B open item 2).
- Open for the operator: §Auto-boost items 1 to 6 of design B (open item 4). [ADR 0047](0047-boosts.md) gives P-8.
- Design B open item 5 is about HitIt, Studio and musicindex.org. It does not apply to Rainbrook.
- Operator choice, selected by Rainbrook, 2026-12-09: the **Auto-boost settings** row of the boost sheet opens the
  Auto-boost screen in a sheet with **Done** (item 4). The cause: a switch to the Settings tab closes the boost sheet
  and the player.
- Operator choice, selected by Rainbrook, 2026-12-09: **Playlists** has no **Select** (item 7). The board P1 shows
  no **Select**.
- Operator choice, selected by Rainbrook, 2026-12-09: the empty states of items 13 and 18, and the limit of five
  rows of item 26. The boards do not show them.
- Operator decision, 2026-12-29: each page with a Play button has **Shuffle**, also the personal playlist page
  (ADR 0034 §Shuffle on a page).
- The new shown words need a glossary row before they ship (musicindex ADR 0087 R-WORD-13): **List Options**,
  **Show**, **All releases**, **Downloaded only**, **Private feeds only**, **Rows**, **Tiles**, **Show All
  Releases**, **Add Private Feed…**, **Your playlists**, **+ New**, **Curators you follow**, **Public playlists**,
  "Your playlist · on this iPhone", **In your Library**, **Now playing** and **History**. The
  orchestrator session asks the website session.

## Acceptance Criteria

### Mechanical

- `BrowserTabsTests`: the tab model gives **Live**, **Library**, **Settings** and **Search**, in that sequence, and
  **Live** is the start tab (item 1).
- `LibrarySegmentTests`: the crate gives the six segments of item 6 in that sequence. The first segment is **New** with a
  New row and **Artists** without one.
- The case files of musicindex-lib prove the groups of item 11 (musicindex ADR 0181, checks 1 to 6).
- `LibraryPlaylistsUITests` and `QueueUITests`: checks 7 and 8 of musicindex ADR 0181.
- `LibraryReleaseFilterTests`: **Downloaded only** and **Private feeds only** give the rows of item 13.
  `ListPreferencesTests`: the stored **Show** entry stays after a new start.
- `PlaylistsSectionsTests`: the Playlists segment model gives the three sections of item 17 in that sequence, and
  hides an empty section except **Your playlists**.
- A test of item 24: in **All**, the search view model puts **In your Library** first. It comes with the code of
  item 29.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone, in dark and in light. Report each item as open until a person
completes that check. Each screen agrees with its board of design B, with no change label.

- The tab bar shows **Live**, **Library**, **Settings** and **Search** (boards B1 to B4). No tab root has a gear.
- The Library title row shows only the list menu. The visual checks of musicindex ADR 0181 apply.
- **Releases** ends with **Add Private Feed…** in the accent color (board B2).
- **Playlists** shows **Your playlists**, **Curators you follow** and **Public playlists** (board P1).
- A personal playlist page shows the lock and "Your playlist · on this iPhone", and drag handles (board P3).
- A public playlist page shows the playlist dot, **Follow** and **Support links** (board P2).
- **Add to Playlist…** shows only the personal playlists (board P4).
- The player **Queue** sheet shows the queue (board N4). No Library segment shows the queue.
- In **All**, **In your Library** shows first (board Q2).
