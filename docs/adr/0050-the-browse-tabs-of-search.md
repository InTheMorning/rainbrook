# ADR 0050: Search has browse tabs before a person types

- Status: accepted. Rainbrook for iPhone has the code of the five tabs. Rainbrook for Android states its progress
  in its own repository. The visual criteria are open.
- Date: 2026-12-10
- Bar: crosses repositories. The record binds this app and Rainbrook for Android, and it uses lists of musicindex-lib
  and Stophammer.
- Operator choice, 2026-12-10: the operator approved the design, the mockups and this record. The orchestrator session
  relayed the approval.
- Revised: 2026-12-18. Item 9: the **Releases** browse tab has the view of the Library **Releases**. **Artists**,
  **Tracks** and the search results keep rows only.
- Operator choice, 2026-12-18, relayed by the orchestrator session: "Search results stay rows. Search tabs are
  browsers." The second answer was "Share with the browse list": Tiles in the **Releases** browse tab also makes the
  Library **Releases** show tiles, and the reverse.
- Changed by: musicindex ADR 0149 R-PODSEARCH-4, at musicindex `ac5c6f5`. It adds the browse tab **Podcasts**
  (items 1, 8, 9, 17 and 31 to 33).
- Changed by: musicindex ADR 0158 R-AGREED-3 item 7, at musicindex-lib `d2dcb81`. It adds the browse tab
  **Backstage** after **Podcasts** (item 1).
- Changed by: musicindex ADR 0169 R-SINGLES-4 and R-SINGLES-6, at musicindex-lib `53d3264`. The browse tab **Releases**
  gets the kind row, and it shows the singles of one artist as one group (item 13).
- Revised: 2026-12-21. The status line, items 9 and 17, the mechanical criteria and §A Labels tab name **Backstage**,
  as musicindex ADR 0158 R-AGREED-3 gives it. No rule changes.
- Changes: [ADR 0042](0042-search-reads-the-shared-query-text.md) items 7 and 10 and the visual check "Before a
  query". The start page of Search has tabs, and the **Artists** tab has a sort menu with no query.
- Uses:
  - musicindex ADR 0138 R-ARTIST-3 (the **Artists** tab is one list).
  - musicindex ADR 0053 R-LIST-8 and R-LIST-9, and musicindex ADR 0054 R-LIST-13 (the sorts).
  - musicindex ADR 0068 R-TARGET-1 (the touch target).
  - musicindex ADR 0117 R-CORE-1 and musicindex ADR 0122 R-CLIENT-2 and R-CLIENT-3 (the crates own the lists and the
    text of a row).
  - musicindex ADR 0128 R-QUERY-25 (the saved filter).
- Related: [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md) gives the segmented control.
- Source: `research_notes/client-apps/browse-tabs-plan.md` of `../musicindex-research` at commit `324a5a2`, and the
  mockups `1-android.png` and `2-iphone.png` in `research_notes/client-apps/screenshots/browse-tabs/`.
- Class: situational. Supersede this record when Search gets a different start page.

This record applies to Rainbrook for iPhone and to Rainbrook for Android. No record of `~/build/rainbrook-android`
gives the start page of Search.

## Terms

- A **browse tab** is a tab that Search shows while the search text is empty. It is a project term.
- The **letter rail** is the column with "#" and the letters A to Z at the right edge of a list. It is a project term.
  Apple calls it a section index.
- An **adjustable control** has a value that a screen reader can increase or decrease with a swipe. It is an
  established term of Apple.

## Context

- Before a query, Search shows only the new releases (ADR 0042 item 7). A person who does not know a name cannot
  browse the artists or the tracks.
- The plan gives these facts of the live node on 2026-12-10. The index has 2,037 rows of artist names and 2 stated
  labels. No route of the node lists the newest tracks.

## Decision

### The tabs

1. While the search text is empty, Search has the browse tabs **Releases**, **Artists**, **Tracks**, **Podcasts** and
   **Backstage**, in that sequence (musicindex ADR 0158 R-AGREED-3 item 7). `browse_tabs()` of musicindex-lib gives
   the sequence. A text with only spaces is empty.
2. The iPhone uses the segmented control of ADR 0041 items 7 to 9. Android uses the tab row that its Search has for
   the results.
3. **Releases** is the default. The app opens on it after a cold start.
4. With a search text, the result scopes and the sort menu of ADR 0042 show. When the person clears the text, the
   last browse tab comes back.
5. Each browse tab keeps its sort and its scroll position while the app runs. This applies also after a page opens
   and closes, and after a search.
6. Search shows no live item, in a browse tab or in a result. ADR 0042 item 7 keeps this rule.
7. The field list and the example queries of ADR 0042 items 11 to 15 do not change.
8. The saved filter applies to **Releases**, **Artists** and **Tracks**. The crate sends no filter for the group
   `podcast`, so it does not apply to **Podcasts** (musicindex ADR 0149 R-PODSEARCH-4 item 2).

### The sorts

9. Each browse tab has these sorts:

   | Tab | Sorts, the first is the default | Sort menu |
   | --- | --- | --- |
   | **Releases** | Newest | No |
   | **Artists** | A to Z, Newest | Yes |
   | **Tracks** | Newest | No |
   | **Podcasts** | Newest | No |
   | **Backstage** | A to Z, Newest | Yes |

   The row "R-LIST-9" of musicindex ADR 0122 confirms these sorts.

   **Releases** and **Podcasts** have a **View** menu with **Rows** and **Tiles**, at the place of the sort menu of item 10. It has the
   **View** group of the list menu of
   [ADR 0046](0046-design-b-tabs-library-segments-and-one-list-menu.md) items 10 to 12. Thus Search uses the control
   of the Library. The menu shows and changes the stored view of the Library **Releases**. A change in one place shows
   in the other. **Artists** and **Tracks** have rows only, and a list of
   search results has rows only (musicindex ADR 0053 R-LIST-10). **Tracks** is a list of tracks. **Artists** is the
   list of artist names of the index, and a name can have no feed and no art (item 19), so it is a list of names.

   **Podcasts** uses the same stored view, because the Library keeps a show as a release.

10. The sort menu of **Artists** is the menu of ADR 0042 item 10 with the two entries **A to Z** and **Newest**. It
    has the same button and the same position. A check mark shows the current entry.
11. A browse sort has no reversed entry. musicindex ADR 0053 R-LIST-9 permits a reversed order for releases and
    artists, and the approved design does not use it.
12. When the node cannot give **Newest** for artists, **Artists** shows **A to Z** and no sort menu.

### The rows

13. **Releases** has no section heading. musicindex ADR 0169 R-SINGLES-4 owns its kind row ("All", "Albums and EPs" and
    "Singles") and its groups of singles. R-SINGLES-6 owns the page of a group.
14. **Artists** follows musicindex ADR 0138 R-ARTIST-3 for the sequence, the dot, the type word and the art.
15. The second line of an artist is the type word and the number of releases, for example "Artist · 3 releases". One
    release gives "Artist · 1 release". With no known number, the line has only the type word.
16. **Tracks** shows the newest tracks first, with a maximum of two tracks for each release in the full list. The
    second line is "Track · " and the credit line. The duration is at the right.
17. The **Tracks** tab shows only when the node states the capability for the list of the newest tracks. Without it,
    Search has four browse tabs. When the last browse tab was **Tracks** and the capability goes away, **Releases**
    shows.
18. Each list loads more rows near its end, until the node has no more rows. A page with no visible row does not stop
    the list, and the person does not tap to continue.
19. A tap on a row does the same as a tap on that kind of row in the search results. An artist name with no feed
    opens the page with the releases of that name. That page reads the list `RecentFeedsList` of musicindex-lib with
    the key of the name and the medium "music", and the node gives the newest release first. A node with no
    capability `artist_newest` ignores the key and gives each release. With such a node, the page shows "musicindex
    is not available" and sends no request for the list.
20. The crates of musicindex-lib give the rows, the text, the heading letter, the letter jump and the pages. An app
    has no rule of its own for them.

### The letter rail

21. **Artists** with the sort **A to Z** has a heading for each letter and the letter rail. **Newest** has no heading
    and no letter rail.
22. A tap on a letter goes to the first artist of that letter. A letter with no artist goes to the next artist in the
    sequence. If no artist follows, the list goes to its end.
23. A drag along the rail also selects a letter, because each letter is smaller than a touch target. The list goes to
    the last letter of the drag. A late answer for an earlier letter does not move the list.
24. After a jump, the person can scroll back to the rows before the letter. No row shows twice, and no row is absent.
25. The rail is one control, not 27 controls. Its touch area is a minimum of 28 points or dp wide. This is the touch
    minimum of musicindex ADR 0068 R-TARGET-1. It does not cover the tap area of a row.
26. The rail marks the letter of the first visible row.
27. When the rail does not have the height for each letter, it shows fewer letters. A drag and a screen reader can
    select each letter.

### The accessible form of the rail

28. VoiceOver and TalkBack read the rail as one adjustable control. Its name is "Letter", and its value is the
    current letter. The value of "#" is "Number or symbol". The musicindex glossary has these words.
29. An increase goes to the next letter, and a decrease goes to the previous letter. The list moves with each step.
    The focus of the screen reader stays on the rail.
30. Each letter heading is a heading for the screen reader.

### The Podcasts tab

31. **Podcasts** lists the newest shows of the node in the group `podcast`. The crate reads them with
    `RecentFeedsQuery.group` (musicindex ADR 0149 R-PODSEARCH-4 items 1 and 2). The tab shows for each node when
    the query is empty.
32. A 404 answer gives no rows, no list error and the crate note "This index has no podcasts." (R-PODSEARCH-4
    item 3).
33. A tap on a show opens the show page in the group `podcast`. Its **Add** adds the show as a release, with the page
    read in that group (musicindex ADR 0149 R-PODSEARCH-1 item 5).

## How This Decision Is Checked

Mechanical, in the tests of each app:

- With an empty text, the browse model gives **Releases**, **Artists**, **Tracks**, **Podcasts** and **Backstage** in
  that sequence when the node states the track capability. Without it, the model gives **Releases**, **Artists**,
  **Podcasts** and **Backstage** (items 1 and 17).
- The first browse tab is **Releases**. After **Artists**, a search text and an empty text, the model gives
  **Artists** (items 3 and 4).
- The last browse tab **Tracks** with no track capability gives **Releases** (item 17).
- The model gives the entries **A to Z** and **Newest** for **Artists**, and no sort menu for **Releases** and
  **Tracks**. Without the capabilities for **Newest**, it gives no sort menu for **Artists** (items 9 to 12).
- The target of an artist name with no feed gives the page of that name (item 19).
- Only **Releases** and **Podcasts** with no query give the view of the Library **Releases**. **Artists**,
  **Tracks** and each tab with a query give no view (item 9, `SearchBrowseTests`).
- The fixed answers of the UI test give the test show in **Podcasts**, and the note after a 404 (items 31 and 32,
  `UITestIndexHTTPTests`).
- The UI test: the **Releases** browse tab has the **View** menu with the view of the Library **Releases**. **Rows**
  in Search shows rows in the Library **Releases**. A search text shows no **View** menu (item 9).
- The UI test: **Podcasts** shows the test show and the **View** menu, and a tap opens the show page. With a node
  that gives 404 for the group `podcast`, **Podcasts** shows the note (items 31 to 33).

Mechanical, in the case files of musicindex-lib and the tests of Stophammer:

- The artist list gives the letter rail only for **A to Z** (item 21).
- An increase of the rail value from "#" gives "A". An increase from "Z" keeps "Z", and a decrease from "#" keeps "#"
  (item 29).
- The artist list reads to the last row, past 10 pages. A page with no visible row does not stop it (item 18).
- A jump to "K" and the loads of the earlier rows give the same sequence as the full list (item 24).
- A jump to a letter with no artist gives the next artist. An answer for an earlier jump does not change the list
  (items 22 and 23).
- The second line has "1 release" for one release, and only the type word with no known number (item 15).
- The list of the newest tracks has a maximum of two tracks of one release across all pages (item 16).

Visual, by an agent on a simulator first, then by the operator, on the iPhone and on Android:

- Each browse tab agrees with its mockup in the light theme and the dark theme. For an artist with no image, item 14
  applies, not the person icon of the mockup.
- No live item shows in a browse tab.
- **Releases** scrolls quickly past 200 rows with no stop.
- A tap and a drag on the letter rail go to the correct letter. The person can then scroll up.
- With the mini player and the largest text size, the rail and the rows do not cover each other.
- With VoiceOver and with TalkBack, the rail is one control. A swipe up or down changes the letter, and the list
  moves.
- After a page opens and closes, each tab has its scroll position.

The agent reviews give the results on the iPhone simulator:
[**Releases** and **Artists**](../reviews/2026-12-10-browse-tabs.md), [**Tracks**](../reviews/2026-12-11-tracks-tab.md)
and [the shared list logic](../reviews/2026-12-11-shared-browse-logic.md).
The checks of the operator are open.

## Alternatives Considered

### A toggle button for the two sorts

One tap changes the sort. But an icon alone does not name the current sort, and the same button opens a menu when
there is a query. The sort menu exists in the two apps.

### A Labels tab

The live index had only 2 stated labels on 2026-12-10. The tab would be almost empty. musicindex ADR 0158 R-AGREED-3
adds the tab **Backstage** and the search scope **Backstage** as a replacement. Each of the two holds each feed with
an agreed role that is not artist.

### A rail with 27 accessible buttons

A screen reader would read 27 items before or after the list. One adjustable control needs one stop.

## Consequences

- Rainbrook for iPhone has the page of item 19: `BrowserRoute.artistName` with the page in
  `Rainbrook/BrowserPages.swift`. Rainbrook for Android has no such page on 2026-12-10, so its task adds it.
- The code change updates the device check "Mockup task 013, visual item 1" in `docs/runbooks/iphone-setup.md`.
- The app can ship **Releases** and **Artists** before the node has the list of the newest tracks.

## Open Points

- Open for the operator, selected by Rainbrook, 2026-12-10: the sort button opens a menu (item 10). The approved
  design says that the button changes between the two sorts.
- Open for the operator, selected by Rainbrook, 2026-12-10: the app does not keep the browse tab and its sort after a
  cold start (items 3 and 5).
- Open for the operator, selected by Rainbrook, 2026-12-10: a letter with no artist (item 22), and fewer letters on a
  low screen (item 27).
- Open for the operator, selected by Rainbrook, 2026-12-11: the app reads the capabilities again each time it comes to
  the foreground (item 17).
- Open for the operator, selected by musicindex-lib, 2026-12-11: when the node gives a page again that the list
  read before, the automatic load stops (item 18). The rail stays after a jump that fails and gives no row (item 21).
- Open for the operator, selected by Rainbrook, 2026-12-11: during a jump, the rail marks the selected letter until the
  list arrives (item 26).
- Open for the operator, selected by Rainbrook, 2026-12-19: **Podcasts** shares the stored view of the Library
  **Releases**, so **Tiles** in one tab also shows tiles in the other (item 9). musicindex ADR 0149 open point 4 keeps
  a show in the Library as a release.
