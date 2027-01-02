# ADR 0042: Search reads the shared query text of musicindex

- Status: accepted. Phase 8 of the mockup build plan gives the code. The visual criteria are open.
- Date: 2026-12-05
- Bar: crosses repositories. Rainbrook calls the crate `musicindex-search` of musicindex-lib through
  `musicindex-ffi`. It also uses rules of five musicindex ADRs.
- Operator choice, 2026-12-05: Search in Rainbrook has the query text, the field list, the scope counts, the notes
  and the example queries of musicindex.org. This choice replaces the operator choice of 2026-12-04 in ADR 0037: the browser
  now uses musicindex ADR 0085 R-SCOPE-1.
- Operator choice, 2026-12-05: live items stay in their own page, the Live tab. Search shows no live item.
- Operator choice, 2026-12-05: "i accept the rainbrook mockups". The orchestrator session relayed the acceptance.
  The mockups show the Search tab of this record.
- Changes: ADR 0037 §Search items 1, 2 and 4.
- Changed by: [ADR 0046](0046-design-b-tabs-library-segments-and-one-list-menu.md). In **All**, Search shows the Library matches first (item 2).
- Changed by: musicindex ADR 0158 R-AGREED-3 items 6 and 7. The scope **Backstage** replaces **Labels** (item 5).
- Changed by: [ADR 0050](0050-the-browse-tabs-of-search.md). Before a query, Search has browse tabs (item 7), and the
  **Artists** tab has a sort menu (item 10).
- Revised: 2026-12-08. The search list moved to the crate `musicindex-api` (musicindex ADR 0125 R-API-2). The
  mechanical checks of the requests and the role query are now in the case file of that crate.
- Revised: 2026-12-08. The node options, the artist names of the field panel and the **Releases** of the empty
  search moved to the same crate (musicindex ADR 0125 R-VIEW-2 and R-VIEW-4). The edit of the text for a field
  panel row, with the quote and escape rule of a name, moved to the binding function `apply_field_row` (musicindex
  ADR 0117 R-CORE-1).
- Revised: 2026-12-18. Items 5 and 8 add the scope **Podcasts**, the scope row that scrolls sideways and its edge fade
  of musicindex ADR 0149 R-PODSEARCH-1. The operator chose the row that scrolls on 2026-12-18, and the orchestrator session relayed
  this choice.
- Revised: 2026-12-22. Item 11 adds the release titles after `release:` and the hosts after `host:`. It also adds the
  Library names after `artist:` and `release:` (musicindex ADR 0118 R-QUERY-7 item 2).
- Revised: 2026-12-23. Items 12, 13 and 15 apply the operator choice of 2026-12-22 in musicindex ADR 0118 R-QUERY-7
  items 4 and 7. An empty field shows no list, and each row is one line.
- Revised: 2027-01-01, item 10. musicindex ADR 0181 gives each list one list menu
  ([task](../tasks/list-menu-task-001-one-list-menu.md)).
- Uses:
  - musicindex ADR 0049 R-QUERY-1 to R-QUERY-6.
  - musicindex ADR 0118 R-QUERY-7 to R-QUERY-9 and R-QUERY-21.
  - musicindex ADR 0062 R-QUERY-13 to R-QUERY-17.
  - musicindex ADR 0085 R-SCOPE-1.
  - musicindex ADR 0112 R-QUERY-18 to R-QUERY-20.
  - musicindex ADR 0117 R-CORE-5 and R-CORE-6.
- Related: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) gives the position of Search in the
  tabs. [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md) gives the look of the scope bar.

## Context

- `Rainbrook/Core/BrowserSearch.swift` sends the typed text as words. It sends one read for each of 7 kinds
  (ADR 0037 §Search). It does not read a field, so `artist:` is a word in `q`. It has no field list, no count, no
  note and no help.
- musicindex.org, Studio and HitIt read one query text (musicindex ADR 0049). The crate `musicindex-search` in
  musicindex-lib holds the parser, the plan of the requests, the field list, the notes and the order key. The case
  files `search/cases/query-text-cases.json` and `search/cases/order-key-vectors.json` give the required results.
- On 2026-12-05, `musicindex-ffi` calls only `musicindex-value`. Swift cannot call `musicindex-search`.
- musicindex ADR 0117 R-CORE-1 item 2 names search as a subject that moves to the crates. R-CORE-6 item 3 makes the
  app delete its own copy in the same change.
- The scope lines of musicindex ADR 0049 and ADR 0085 name musicindex.org, Studio and HitIt, not Rainbrook. This
  record makes Rainbrook follow them. The Bar line of musicindex ADR 0118 names Rainbrook.

## Decision

### The query text

1. Search reads the query text of musicindex ADR 0049 R-QUERY-1. The app gets the terms, the scope and the requests
   from `musicindex-search` through `musicindex-ffi`. Swift writes no parser and no request rule.
2. The app gives `Library::Absent` to the crate. The requests of Search read the index. **All** also shows the Library
   matches (ADR 0046 item 24), and the field list shows Library names (item 11). With `Library::Absent`, `is:`,
   `playlist:`, `has:` and `in:` have no row in the field list (ADR 0046 item 28). A typed Library field gives the note
   of musicindex ADR 0049 R-QUERY-2.
3. The app sends each request with its own HTTP code (`MusicIndexClient`). The crate does no I/O (musicindex
   ADR 0049 R-QUERY-4 item 2).
4. The order key of the artist names comes from the crate. The app deletes `BrowserSearch.sortKey` in the same
   change (musicindex ADR 0117 R-CORE-6 item 3).

### The scopes

5. Search has the scopes **All**, **Releases**, **Tracks**, **Artists**, **Backstage** and **Podcasts**, in that
   sequence (musicindex ADR 0158 R-AGREED-3 items 6 and 7). The crate gives the scopes and their words.
   **Releases** holds albums, EPs, singles and playlists. **All**
   has the section **Podcasts** after the music sections (musicindex ADR 0149 R-PODSEARCH-1 items 1 to 6). A node
   with no group `podcast` has no **Podcasts** (R-PODSEARCH-2).
6. Each scope except **All** shows a count (musicindex ADR 0118 R-QUERY-9).
7. Search shows no live item, before a query or after a query. The Live tab is the page of the live items.
   This differs from musicindex ADR 0107 R-SITE-3, which shows **Live now** first on musicindex.org. ADR 0050
   gives the tabs of the start page. The app deletes the Live part of `BrowserSearch` in the same change.
8. The scope bar is the segmented control of ADR 0041 items 7 to 9. It has 6 segments in one row that scrolls
   sideways (musicindex ADR 0149 R-PODSEARCH-1 item 7). Each segment has the width of its label and count, and the
   row moves the selected segment into view. An edge with a segment out of view shows the fade of R-PODSEARCH-1
   item 8.
9. A curator row shows only under **All** (musicindex ADR 0118 R-QUERY-23 and ADR 0085 R-SCOPE-1 item 4).
10. With a query, the title row has the list menu of musicindex ADR 0181. It has only the group **Sort**, so it
    shows the entries with no submenu (R-PHONEMENU-2 item 9): **Relevance**, **A to Z**, **Z to A**, **Newest** and
    **Oldest** (musicindex ADR 0054 R-LIST-13 item 2).
    **Relevance** is the default. musicindex-lib gives the menu, and it gives none for a list with fewer than two rows.
    A result has rows only, with no view (musicindex ADR 0053 R-LIST-10). ADR 0050 items 9 to 12 give the sorts before a
    query.

### The field list

11. The field list follows musicindex ADR 0118 R-QUERY-7 items 1 to 3. The crate gives the rows.
    The node gives the name rows after `artist:`, `release:` and `host:`. Without the capability `host_list`, there
    are no rows after `host:` (musicindex ADR 0112 R-QUERY-19 and R-QUERY-20). The Library also gives name rows after
    `artist:` and `release:`, before the rows of the node. Each name row states its source, **Library** or
    **Music Index**.
12. The typed text opens the list as R-QUERY-7 item 4 gives. An empty field and a term with no letters show no field
    row. A phone has no Tab key and no arrow keys, so the keys of that item change for Rainbrook:
   - The list is a set of rows above the keyboard.
   - The list is as high as its content, with a maximum of 220 pt (orchestrator choice, 2026-12-23). More rows scroll.
   - When the current name request fails, the panel shows below the rows: "Names from Music Index did not load. The next
     change of the text tries again." (orchestrator choice, 2026-12-23).
   - A tap on a row puts it into the text.
   - The Search key of the keyboard runs the search and closes the list.
   - The list closes when the field loses focus.
13. Each row is one line (R-QUERY-7 item 7) and a button for VoiceOver. Its name is the text of the row. The name of a
    field row also has the description of the field, which the row does not show.

### The notes and the example queries

14. A text that sends no request shows the note of the crate (musicindex ADR 0118 R-QUERY-8). The app adds no words,
    except one sentence that names its own controls, as R-QUERY-8 item 2 permits.
15. The list of example queries follows musicindex ADR 0118 R-QUERY-21. It shows on a result page with no
    rows, and not in the field list. The crate gives the list. A tap on an example query runs it. The
    app shows no help "How to Search".

### The binding

16. `musicindex-ffi` exposes the functions of `musicindex-search` that items 1 to 15 need. The lib session owns the
    names. The Swift test of the binding runs the two case files (musicindex ADR 0117 R-CORE-5 item 2).
17. The binding gives each text position in UTF-16 code units. The crate counts bytes, and the binding converts.

## How This Decision Is Checked

Mechanical:

- In musicindex-lib: the Swift test of `musicindex-ffi` passes `query-text-cases.json` and
  `order-key-vectors.json`.
- In musicindex-lib: the case file of the search list of `musicindex-api` gives the requests of the search plan
  (musicindex ADR 0125 R-VIEW-1 item 5).
- A Core test gives the count text of a scope: "20", "20+" and no number for a count that did not load
  (`SearchListRunnerTests.testScopeCountTextAndVoiceOverName`).
- Core tests give no panel for an empty text, a space and `foo `, and a panel for `art`, `kind:` and a field error
  (`SearchFieldsTests`).
- A Core test gives `Library::Absent` and no row of `is:`, `playlist:`, `has:` or `in:`.
- A search of `Rainbrook/` for `sortKey` gives no Swift copy of the order key.
- A Core test gives no live row in a search result for a text that matches the title of a live item.

Visual, for the operator:

- On an iPhone, type `artist:` and select a name from the list. Type `kind:` and select `single`. Run the search.
  Compare the scopes, the counts and the rows with musicindex.org for the same text.
- Type `is:downloaded`. The note of musicindex ADR 0049 R-QUERY-2 shows.
- Before a query, the start page of Search shows the browse tabs of ADR 0050, with **Releases** selected and no
  **Live now**.
- Clear the field. No list shows above the keyboard. Type `art`. The row `artist:` shows on one line.
- Search for `zzqxjv`. The list of example queries shows below "No results", and a tap on an example query runs it.
- These checks need a Mac and an iPhone or a simulator. Until that run, the gate is open.

## Open Points

- Operator choice, selected by Rainbrook, 2026-12-05: item 2. The Library of ADR 0044 is new, and the Library fields
  of the crate are for a full local library, as in HitIt. A later record can give the Library fields to Search.
- Operator choice, selected by Rainbrook, 2026-12-05: item 9. **Curators** is not a scope of R-SCOPE-1, and
  R-SCOPE-1 item 4 shows a publisher feed with no known role only under **All**.
- The node capabilities. The crate reads `GET /v1/node/capabilities` (`node_options`, musicindex ADR 0125 R-VIEW-2)
  and sets these options of `SearchPlanOptions`:
  - `sendExclusionsOnly` for the capability of musicindex ADR 0112 R-QUERY-18.
  - `searchMedium` when the list has `search_medium` (Stophammer ADR 0100 item 9). Without it, a feed search finds
    no playlists.
- The binding is in musicindex-lib commit `9b14776` or a subsequent commit. That commit sends `kind:playlist` only
  with a positive term (Stophammer ADR 0123 §1). The field list and the list of example queries take
  `SearchPlanOptions`.
- `SearchPlanOptions` has `search_role_filter` (musicindex-lib commit `52d4967`). The app sets it from the capability
  `search_role_filter` of `GET /v1/node/capabilities` (Stophammer ADR 0124). Without that capability, `role:` gives
  the note of the crate.
- The live node lists `search_medium`, `search_exclusion_only` and `search_role_filter`. Stophammer v0.26.0-rc.5
  (commit `dd804fe`) adds `search_role_filter`. On 2026-12-05, `role:curator` gives four publisher feeds on the live
  node. The crate sends `role=curator` only with the capability.
- The minimum musicindex-lib commit for this record is `c03b25a`. It holds `3f16698`, in which `SearchSkip` has the value
  `tooManyExclusions`, with the note "Music Index takes up to 10 exclusions". The app shows it as it shows each other
  note of item 14. In `c03b25a`, the example query for playlists is "kind:playlist songs", which gives rows on the
  live node. The app changes its minimum commit in the same change as the code of this record. The operator
  pushed `c03b25a` on 2026-12-05.
- Under **All**, when the plan has no track request, the app sends `type=feed`. With no type, the node gives track
  rows that `medium` does not filter (Stophammer ADR 0100 item 9). The website corrected the same defect in musicindex
  commit `8668b50`. The orchestrator session relayed this on 2026-12-05.
- The glossary rows are in musicindex commit `9310d10`, file `docs/glossary.md`:
  - The row "Artist, Artists, Label, Labels, Curator and each other role word" gives **Artists** and **Labels** as
    search scopes (musicindex ADR 0102 R-WORD-3 and R-WORD-7, ADR 0081, ADR 0085 R-SCOPE-1 items 3 and 4).
  - When the operator accepts this record, the website session changes the rows "Release, Releases" and "All" for
    Rainbrook.

## Alternatives Considered

### A Swift parser in Rainbrook

It needs no change in musicindex-lib. It is a fifth copy of the rules, and musicindex ADR 0117 R-CORE-1 does not
permit it.

### The 7 kinds of ADR 0037 with fields added

The operator asked for the search of musicindex.org. 7 segments are more than the maximum of 5 (ADR 0041 item 7).
