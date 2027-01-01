# ADR 0050: Search has browse tabs before a person types

- Status: accepted. Rainbrook for iPhone has the code of the five tabs. Rainbrook for Android states its progress
  in its own repository. The visual criteria are open.
- Date: 2026-12-10
- Bar: crosses repositories. The record binds this app and Rainbrook for Android, and it uses lists of musicindex-lib
  and Stophammer.
- Operator choice, 2026-12-10: the operator approved the design, the mockups and this record. The orchestrator session
  relayed the approval.
- Operator choice, 2026-12-18, relayed by the orchestrator session: "Search results stay rows. Search tabs are
  browsers."
- Revised: 2026-12-31, items 5 and 9 to 12, the mechanical criteria and the open points. musicindex ADR 0180 R-CLIENT-6,
  R-CLIENT-7 and "The Phone Lists" now own the sorts and the views of the browse tabs, for the two apps.
- Revised: 2027-01-01, items 4, 10 and 12. musicindex ADR 0181 gives each list one list menu
  ([task](../tasks/list-menu-task-001-one-list-menu.md)).
- Changed by: musicindex ADR 0149 R-PODSEARCH-4, at musicindex `ac5c6f5`. It adds the browse tab **Podcasts**
  (items 1, 8, 9, 17 and 31 to 33).
- Changed by: musicindex ADR 0158 R-AGREED-3 item 7, at musicindex-lib `d2dcb81`. It adds the browse tab
  **Backstage** after **Podcasts** (item 1).
- Changed by: musicindex ADR 0169 R-SINGLES-4 and R-SINGLES-6, at musicindex-lib `53d3264`. The browse tab **Releases**
  gets the kind row, and it shows the singles of one artist as one group (item 13).
- Revised: 2026-12-21. The status line, items 9 and 17, the mechanical criteria and §A Labels tab name **Backstage**,
  as musicindex ADR 0158 R-AGREED-3 gives it. No rule changes.
- Changes: [ADR 0042](0042-search-reads-the-shared-query-text.md) items 7 and 10 and the visual check "Before a
  query". The start page of Search has tabs, and a browse tab has a menu with no query.
- Uses:
  - musicindex ADR 0138 R-ARTIST-3 (the **Artists** tab is one list).
  - musicindex ADR 0180 R-CLIENT-6, R-CLIENT-7 and "The Phone Lists" (the sorts, the views and their menu).
  - musicindex ADR 0068 R-TARGET-1 (the touch target).
  - musicindex ADR 0117 R-CORE-1 and musicindex ADR 0180 R-CLIENT-2 and R-CLIENT-3 (the crates own the lists and the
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
4. With a search text, the result scopes and the list menu of ADR 0042 show. When the person clears the text, the
   last browse tab comes back.
5. Each browse tab keeps its scroll position while the app runs. This applies also after a page opens and closes, and
   after a search. The phone keeps the sort and the view of each tab, also after a cold start (musicindex ADR 0180
   R-CLIENT-6 item 4).
6. Search shows no live item, in a browse tab or in a result. ADR 0042 item 7 keeps this rule.
7. The field list and the example queries of ADR 0042 items 11 to 15 do not change.
8. The saved filter applies to **Releases**, **Artists** and **Tracks**. The crate sends no filter for the group
   `podcast`, so it does not apply to **Podcasts** (musicindex ADR 0149 R-PODSEARCH-4 item 2).

### The sorts and the views

9. musicindex ADR 0180 "The Phone Lists" gives the sorts, the default and the views of each browse tab. The crate gives
   the entries of the menu, and it leaves out an entry that the node cannot give.
10. The menu is in the title row, at the place of the list menu of ADR 0042 item 10. musicindex ADR 0181 gives its
    groups and its control. A tab with no entry to select has no menu.
11. A browse tab does not share its view with the Library. **Releases** and **Podcasts** show tiles until the person
    selects a view, as the Library **Releases** does.
12. A list of search results has rows only (musicindex ADR 0053 R-LIST-10). It keeps the list menu of ADR 0042 item 10.

### The rows

13. **Releases** has no section heading. musicindex ADR 0169 R-SINGLES-4 owns its kind row ("All", "Albums and EPs" and
    "Singles") and its groups of singles. R-SINGLES-6 owns the page of a group.
14. **Artists** follows musicindex ADR 0138 R-ARTIST-3 for the sequence, the dot, the type word and the art.
15. The second line of an artist is the dot of the link state, the number of releases and the state word (musicindex
    ADR 0180 R-ROWTEXT-4). For example: "3 releases".
16. **Tracks** shows the newest tracks first, with a maximum of two tracks for each release in the full list. The
    second line is the credit line and the duration (musicindex ADR 0180 R-ROWTEXT-4).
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

21. **Artists** with the sort **A to Z** or **Z to A** has a heading for each letter and the letter rail. The rail follows
    the direction of the sort. A sort by date has no heading and no letter rail.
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

31. **Podcasts** lists the shows of the node in the group `podcast`. The crate reads them with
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
- A stored sort gives one first request, and a change of the view gives no request (items 5 and 9).
- The target of an artist name with no feed gives the page of that name (item 19).
- A change of the view of a browse tab does not change the view of the Library, and the reverse (item 11).
- The fixed answers of the UI test give the test show in **Podcasts**, and the note after a 404 (items 31 and 32,
  `UITestIndexHTTPTests`).
- The UI test: the menu of the **Releases** browse tab changes the view of only that tab. A search text shows no menu
  with a view (items 11 and 12).
- The UI test: **Podcasts** shows the test show and its menu, and a tap opens the show page. With a node
  that gives 404 for the group `podcast`, **Podcasts** shows the note (items 31 to 33).

Mechanical, in the case files of musicindex-lib and the tests of Stophammer:

- The artist list gives the letter rail only for **A to Z** and **Z to A** (item 21).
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

- Open for the operator, selected by Rainbrook, 2026-12-10: the app does not keep the browse tab after a cold start
  (item 3).
- Open for the operator, selected by Rainbrook, 2026-12-10: a letter with no artist (item 22), and fewer letters on a
  low screen (item 27).
- Open for the operator, selected by Rainbrook, 2026-12-11: the app reads the capabilities again each time it comes to
  the foreground (item 17).
- Open for the operator, selected by musicindex-lib, 2026-12-11: when the node gives a page again that the list
  read before, the automatic load stops (item 18). The rail stays after a jump that fails and gives no row (item 21).
- Open for the operator, selected by Rainbrook, 2026-12-11: during a jump, the rail marks the selected letter until the
  list arrives (item 26).
