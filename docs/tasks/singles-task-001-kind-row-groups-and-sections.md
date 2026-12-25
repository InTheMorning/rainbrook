# Singles task 001: The kind row, the singles groups and the release sections

- Decision: musicindex ADR 0169 R-SINGLES-4 to R-SINGLES-7 (`~/build/musicindex/docs/adr/0169-*.md`). Read these rules
  first. The capitals follow musicindex ADR 0163 R-CASE-1. The crate gives them.
- The crate logic is in musicindex-lib `53d3264`. The binding in `Vendor/musicindex-ffi` is built at this revision.
- Layout reference only: `~/build/musicindex-research/research_notes/ui-design/mockups/singles-split/index.html`. Its
  names are old. Its filled buttons are not permitted (musicindex ADR 0051 R-SELECT-1 item 4).
- `Rainbrook.xcodeproj` finds each new file in `Rainbrook/`. Do not change `project.pbxproj`.
- The main session changes `AGENTS.md`, the ADRs and `scripts/`. Do not change them.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Put temporary files of more than 100 MB in `.build/`, not in `/tmp`. Delete your temporary files at the end.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-25 and is open for the operator.

- With two or three covers, the grid of a group repeats covers, as the mosaic of an artist does. With one cover, the
  artwork is that cover.
- The group page has no Shuffle button. R-SINGLES-6 item 2 names only one main action.
- The link shows "All Singles" first. When one read of the target page gives the count, it shows "All n Singles".
- After a change of the kind, the list starts at the top.
- A change of **Show explicit content** or of the saved filter closes an open group page.

## Operator decisions

The operator made these decisions on 2026-12-25 after a look at the screens of the two apps.

- The artwork of a group is a square grid of four full covers, in the row, in the tile and on the group page.
- The link "All n Singles" is directly below the play button, before the list of the singles.
- The tile of a group shows the count, then the dates on a second line. The row does not change.

## Goal

The Releases list of Search shows the singles of one artist as one group, and a kind row selects the kinds. A group
opens its page. Artist pages and Backstage pages show "Albums and EPs", then "Singles".

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Segmented control | reuse | Rainbrook/SegmentedControl.swift | It has the look of musicindex ADR 0051 R-SEG-1. |
| Browse model | extend | Rainbrook/Core/SearchBrowse.swift | It gets the selected kind and the query of the kind. |
| Newest list | extend | Rainbrook/SearchBrowseView.swift | `NewestBrowseList` gets rows that are a release or a group. |
| Page load guard | reuse | Rainbrook/Core/SearchBrowse.swift | `ArtistRowDemand` knows the rows that show at the end of a list. |
| Row and tile | reuse | Rainbrook/ListControls.swift | `LibraryItemLabel` has the two forms and the entity artwork. |
| Release row | reuse | Rainbrook/SearchView.swift | `RecentSearchReleaseRow` is the row of a single on the group page. |
| Cover grid | extend | Rainbrook/Core/EntityArtworkInput.swift | A new input makes the grid from the cover URLs of a group. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It gives the `SinglesPage` of a group. |
| Page route | extend | Rainbrook/Core/BrowserRoute.swift | It gets the group page and the section of an artist page. |
| Page header | reuse | Rainbrook/PageHeaderView.swift | `PageHeaderView` has the artwork, the title and the date line. |
| Play button | extend | Rainbrook/PageHeaderView.swift | The button of `PageActionRow` becomes a view with a label value. |
| Date text | extend | Rainbrook/Core/PageHeaderText.swift | It makes the two `SpanDay` values of a date range. |
| Release loader | extend | Rainbrook/BrowserPages.swift | The page reads of `loadArtistItems` move to Core, and two pages use them. |
| Works section | extend | Rainbrook/BrowserPages.swift | `PageWorksSection` gets a count in its header. |
| Fixed index answers | extend | Rainbrook/Core/UITestIndexHTTP.swift | A flag gives singles, albums, an artist page and a label page. |
| Group page view | new | Rainbrook/SinglesPageView.swift | Searched Rainbrook/BrowserPages.swift and Rainbrook/LibraryView.swift. `BrowserPage` reads one feed or one name list, and a group is a fixed value with no list. |

## Rules for the code

- Swift has no group rule, no kind rule and no words of its own for this task. Each text comes from the crate: the labels
  of `releaseFilters`, `countText`, `singlesSpanText`, `singlesGroupLabel`, `playLabel`, `allLabel` and the section
  titles.
- Do not copy a component. Extend it.
- 0 is a date. Do not use 0 as "no date".
- Core has no SwiftUI import.

## Steps

### 1. The query and the kind row

1. `SearchBrowse` gets `releaseFilter: ReleaseFilter = .all` and the function `releasesQuery(for:)`, which sets
   `releases:` of `RecentFeedsQuery`. Delete the static `releasesQuery`. The open and **Try Again** of Releases send the
   query of the selected kind. The podcast query and the artist name query do not change.
2. `SearchView` shows a second `SegmentedControl` below the tabs. It shows only with no search text, on the tab
   **Releases**, and when `recent.releaseFilters` is not empty. Its labels are the labels of the crate, with
   `scrollsWhenLabelsDoNotFit: true`. The selected value is `browse.releaseFilter`.
3. A selection sends `.open(query:)` with the new kind. The new list starts at the top. A list from a request of the
   kind before must not show below the new selection as if it were the new kind. Examine how the crate treats an open
   event during a load.
4. The kind stays while the app runs, as the browse tab does. It stays after a page opens and closes, and after a search.

### 2. The groups in the list

1. New Core type `ReleaseListItem`, `Identifiable`, with `.release(RecentFeedRow)` and `.singles(SinglesGroup)`. A
   function makes the items from `RecentFeedsView.items` and `rows`. The ID of a group must not be the ID of a release
   row. Do not trap on an index that is not in `rows`.
2. The list Releases uses these items. The list Podcasts keeps `rows`.
3. New view for a group, in the two forms:
   - It is a `LibraryItemLabel` with the cover grid of `coverImageUrls`, the title `artist` and the feed color for
     missing art.
   - The row has `countText`, " · " and the dates.
   - The two forms have no type dot (musicindex ADR 0032 R-DOT-1 item 5).
   - The tile has `countText` as the type word, and then the dates as the subtitle.
   - The VoiceOver label is `singlesGroupLabel`, and it is one button.
4. `earlyRows` uses the cover grid for a group.
5. A new page can add singles only to a group that already shows. Then no new row appears, and `reachedEnd` does not
   start. When the source row count changes and a row near the end still shows, the list must ask again. Use
   `ArtistRowDemand`. A list that does not show asks for no page, and a list must not load page after page with no scroll
   when its end is not near the screen.

### 3. The dates

1. A function in `PageHeaderText` makes a `SpanDay` from Unix seconds, with the locale and the time zone as parameters
   (`appLocale` and `.current` are the defaults). `monthDayText` uses the template "MMMd", and `dateText` uses "yMMMd".
2. A second function gives the text of `singlesSpanText` for the oldest and the newest date.

### 4. The group page

1. A tap asks the runner for `singlesPage(groupId:allCount:language:)` with no count, and opens the new route
   `BrowserRoute.singles`. The route holds the group ID, the `SinglesPage` value and the runner. Equality and the hash use
   the group ID and the page only. If the crate gives no page, the tap opens nothing.
2. The page keeps that value. A change of the list does not change an open page.
3. `SinglesPageView` in `Rainbrook/SinglesPageView.swift` has, in this sequence: `PageHeaderView` (the artist, the cover
   grid, the dates as the metadata), the play button with `playLabel`, the link with `allLabel`, and the rows with
   `RecentSearchReleaseRow`. The link is a text button with a height of at least 44 points. The page uses the list style,
   the background, the early covers and the bar title of `BrowserPage`. It has no Shuffle, no sort and no Follow button.
4. The play button plays the tracks of each single in the sequence of the page. Do not use `artistPlayItems`, because it
   sorts again. Move the page reads of `loadArtistItems` to a Core function that the two pages use. The button shows the
   progress view during the load. When no track can play, show the text "musicindex is not available" as `BrowserPage`
   does. When the person leaves the page, the load stops and no play starts.
5. The count of the link: read the target page one time. For `.artistPublisher`, read its feed page and use the count of
   its section Singles. For `.artistName`, read the first page of its release list with the saved filter, and use the
   count of its section Singles. For `.search`, read nothing. When there is a count, ask the runner again with the count
   and use only the `allLabel` of the answer. In each other case, keep the label.
6. The link opens the route of `allTarget`. For the two artist routes, it opens the page at the section Singles.
7. `ContentReport`, `LibraryRequests` and each other switch on `BrowserRoute` handle the new route: it has no follow, no
   library release and no report subject.

### 5. The sections of the artist pages

1. The routes `.artistName` and `.artistPublisher` get the value `section: ReleaseSectionKind? = nil`, as `.release` has
   `trackGuid`. The follow does not use it.
2. When a page has `works.sections`, it shows one section for each value, in the sequence of the crate, with the rows
   `listed[index]`. The header has the title and, only when the crate gives it, the count in the number format of
   `appLocale`. VoiceOver reads the title and the count. An empty list shows no section.
3. A page with works and with no sections (a curator page) keeps its section "Playlists". "Claims" does not change.
4. The name page shows `artistView.sections` over its rows in the same way. Its page load near the end stays. The last
   loaded row can now be in the first section, so make sure that the load also starts when the last shown row of the page
   appears.
5. `listedArtistReleaseGuids`, Play and Shuffle keep the sequence of `listed` and of the rows. Do not use the sections
   there.
6. `earlyRows` uses the same section IDs and the same row sequence as the page.
7. With a `section` value, the page goes one time to the header of that section when the section first shows. It does not
   go there again after a refresh, a new page of rows or a return to the page.

### 6. The fixed answers

1. `UITestIndexHTTP` gets the flag `singles`, and `UITestLaunchData` gets the argument `-RainbrookUITestSingles`. Without
   the flag, no answer changes. Put the data in a new file `Rainbrook/Core/UITestSingles.swift`.
2. The data has the capability answer with `list_filters` for `feeds/recent` and the filters that the crate needs, the
   newest releases with dates, and the filter by kind as the node does it. It has these cases:
   - An artist with an artist page and 13 or more singles in one window, over two pages of the list.
   - An artist with no artist page and 3 singles in one window.
   - One single alone, two albums, an EP and a release with no known track count.
   - A label page with a role that is not artist, with albums and singles.
   - An artist page with albums and singles, and with more singles than its group.
   - The page of each release, with one track that has an enclosure URL.
   - Different covers for the singles, with the method that the present test data uses for its covers.
3. Find the exact JSON names and the request parameters in `~/build/musicindex-lib/api/src` and in its tests. Do not
   change that repository.

## Acceptance criteria

### Mechanical

- The query of each kind has the correct `releases` value, and the default is `.all`.
- `ReleaseListItem` keeps the sequence of `items`, and its IDs are unique when an anchor is also a release row ID.
- `SpanDay` has the local day of the given time zone. The date 0 gives a day.
- With the flag `singles`, a `ListRunner<RecentFeedsList>` gives the three filters, a group with 13 or more singles, and
  only the selected kind after an open with that kind.
- The runner gives a `SinglesPage` for a group ID, and nil for an ID that does not exist.
- The Core loader gives the tracks in the sequence of the requested releases.
- The count function gives the count of the target page, and nil for a search target.
- An artist route with a section has the same follow as the route with no section.
- The load guard asks again when the row count changes and an end row still shows. It does not ask for a hidden list.
- With no flag `singles`, the present tests of `UITestIndexHTTP` pass with no change.
- `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

The main session examines these on the simulator. The delegate does not report them as met.

- The four visual points of musicindex ADR 0169, in rows and in tiles, light and dark.
- The kind row, the group and the link at an accessibility text size.
- The section Singles is below the bar after a tap on "All n Singles".

The agent examined these on 2026-12-25 on an iPhone 17 Pro simulator with iOS 27.2 and the fixed data of
`-RainbrookUITestSingles`. Each point showed the expected result. The check of the operator is open.

## Checks

Run `swift test`, then `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`, from the folder `rainbrook`. xtool needs the new view
file in no project file. Report each result with its last lines of output, and each file that you changed or added.
