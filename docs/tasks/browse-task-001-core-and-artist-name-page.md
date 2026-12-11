# Browse task 001: The browse model and the page of an artist name

- Decision: [ADR 0050](../adr/0050-the-browse-tabs-of-search.md) items 1 to 5, 9 to 12 and 18 to 29.
- Crate: musicindex-lib `6f415fa`. `scripts/build-musicindex-ffi.sh` has this pin. Do not change that script.
- Subsequent packet: [browse task 002](browse-task-002-browse-tabs-of-search.md) makes the screen.

## Goal

`Rainbrook/Core/` has the runner part and the model of the browse tabs. The page of an artist name with no feed
reads `RecentFeedsList`. The code that loses its last caller is deleted.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | `ArtistBrowseList` conforms to `CrateList`. `RecentFeedsList` gets the end rule that `SearchList` has. |
| Artist browse list | reuse | /home/citizen/build/musicindex-lib/ffi/src/api.rs | The crate owns the rows, the pages, the headings and the jump. |
| Recent feeds list | reuse | /home/citizen/build/musicindex-lib/ffi/src/api.rs | It also gives the releases of one artist key. |
| Sort titles | reuse | Rainbrook/Core/ListSort.swift | `ListSort` has the titles "A to Z" and "Newest". |
| Browse model | new | Rainbrook/Core/SearchBrowse.swift | Searched `Rainbrook/Core/` and musicindex-lib. No file has a browse tab, a letter section or a letter rail. |

## Files to read

- `/home/citizen/.agents/skills/asd-ste100/SKILL.md` for each comment.
- ADR 0050 and `AGENTS.md`.
- `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`: search for `ArtistBrowse`, `RecentFeeds` and `NodeOptions`.
- Each file of the next section.

## Files to change

- New: `Rainbrook/Core/SearchBrowse.swift` and `Tests/RainbrookCoreTests/SearchBrowseTests.swift`.
- `Rainbrook/Core/SearchListRunner.swift`, `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/FilterStateText.swift`,
  `Rainbrook/BrowserPages.swift`.
- `Tests/RainbrookCoreTests/SearchListRunnerTests.swift`, `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`,
  `Tests/RainbrookCoreTests/SavedCatalogFilterTests.swift`, and a fixture that loses its last reader.

Do not change `Rainbrook/SearchView.swift`, a document, `Vendor/`, `scripts/` or musicindex-lib. Do not commit.

## What to build

### 1. The runner

- `ArtistBrowseList` conforms to `CrateList`, as the other lists do.
- `SearchListRowTarget.route` gives `BrowserRoute.artistName(key:name:)` for `.artistName(artistKey:name:)`.
- `ListRunner where List == RecentFeedsList` gets `reachedEnd(of view: RecentFeedsView)`. It stores the rows in the
  position and sends `.loadMore`. `RecentFeedsList.continuation` gives `.loadMore` when the state is `.idle`,
  `canLoadMore` is true, and the rows are empty or are equal to the stored rows. Follow `SearchList`. Thus a page with
  no new row does not stop the list (item 18). A failed page does not continue without the person.
- Rename `SearchListPosition` only if its present name becomes incorrect.

### 2. The browse model in `SearchBrowse.swift`

All types are `public` and `Sendable`. They have no SwiftUI import.

- `enum BrowseTab: CaseIterable` with `.releases` and `.artists` in that sequence, and `title` ("Releases",
  "Artists"). **Tracks** is not a part of this packet, because no capability exists for it (item 17).
- `struct SearchBrowse` with `var tab: BrowseTab`, which starts as `.releases`. A static function
  `sortMenu(tab:sorts:) -> [ArtistBrowseSort]` gives the entries of the menu: `sorts` for `.artists` with more than
  one sort, else an empty array. `showsRail(tab:sort:) -> Bool` is true only for `.artists` with `.aToZ`.
- `ArtistBrowseSort.title` gives the titles of `ListSort.aToZ` and `ListSort.newest`.
- `struct ArtistBrowseSection: Identifiable` with `id: String`, `heading: String?` and `rows: [ArtistBrowseRow]`.
  `ArtistBrowseView.sections` puts consecutive rows with the same heading in one section. The ID is the heading, or
  an empty string for Newest. The ID of a letter must not change when earlier rows of that letter come. Read the rows
  one time, because a list can have 2,000 rows.
- `ArtistBrowseRow.imageURL`.
- `struct LetterRail`:
  - `static let letters`: `#`, then `A` to `Z`, as `[String]`.
  - `static func shown(limit: Int) -> [String]`: all 27 letters when `limit` is 27 or more. Else `limit` letters with
    an equal spacing, with `#` first and `Z` last. The minimum is 2 letters (item 27).
  - `static func letter(at fraction: Double) -> String`: the letter at a part of the height from 0 to 1. A value
    outside the range gives the first or the last letter. Each of the 27 letters has an equal part, also when the rail
    shows fewer letters.
  - `static func spoken(_ letter: String) -> String`: "Number or symbol" for `#`, else the letter (item 28).
  - `static func step(from letter: String, by offset: Int) -> String`: the next or the previous letter. `#` and `Z`
    stop at the ends (item 29).
  - An instance has `private(set) var chosen: String?`, `var visible: String?` and `var value: String`. `value` is
    `chosen`, else `visible`, else `#`.
  - `mutating func choose(_ letter: String)` sets `chosen` and forgets the arrival.
  - `mutating func arrived(_ letter: String?)` stores the letter of the first visible row after the jump, and sets
    `visible`.
  - `mutating func show(_ letter: String?)` sets `visible`. After an arrival, a letter that is not the arrival letter
    removes `chosen` and the arrival. Before an arrival, it keeps `chosen`.
  - The reason for `chosen`: no artist starts with Q. A decrease from R goes to Q, and the list shows R again. The
    next decrease must go to P, so the value stays Q until the person scrolls.

### 3. The page of an artist name

In `BrowserPage` of `Rainbrook/BrowserPages.swift`, the route `.artistName` uses a `ListRunner<RecentFeedsList>`:

- Read the node options first. When `artistNewest` is false, show the unavailable state and open no list. A node
  without that capability ignores `artist_key` and gives all releases.
- Open `RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)`. Bind `SavedCatalogFilter.shared` one time.
- Keep the runner while the page lives. After a child page closes, the task runs again and reads the views of the
  same runner, so the rows and the scroll position stay. Send `.open` again then, because it repeats a failed request.
- The rows come from the view. `FilterStateText.line(view.filter)` gives the filter line. The states `.loading` and
  `.failed` give `isLoading` and `isUnavailable`, as for the other pages. Show no progress row when rows show.
- When one of the last 10 rows appears, call `reachedEnd(of:)`.
- `refreshable` sends `.closed` and `.open` to the runner and returns. It must not wait for the stream of views. With
  no runner, it starts the load task again through a value in the task ID.
- The header, the follow button, the live section, the row look and the section title **Releases** do not change. The
  page has no sort control.

### 4. Delete the code with no caller

- `ListRunner.all(query:)` with `generation`, `readContinuation` and `CrateList.isFilter`, and their tests.
- `MusicIndexRoute.feedsByName`, `.playlistPublishers`, `.artistFacts`, `catalogRoute` and `filterParams`.
- `MusicIndexClient.all`, `.page` and `.currentFilter`, then `MusicIndexPage`, `MusicIndexPagination`,
  `FeedSummaryRow`, `CatalogRows` and `CatalogFilterState`, when no app code calls them.
- A test of the pause after status 429, the private key or another rule that stays must use `object(.feed(guid:))`.
  Do not delete the proof of a rule that stays.

## Acceptance criteria

Mechanical, with `swift test`:

1. The model gives **Releases** and **Artists** in that sequence, and the first tab is **Releases**.
2. After **Artists** is selected, the model keeps **Artists**.
3. The menu has **A to Z** and **Newest** for **Artists**. It is empty for **Releases**, and for **Artists** with one
   sort.
4. The rail shows only for **Artists** with **A to Z**.
5. The sections have one entry for each letter, in the sequence of the rows. After an earlier page, the ID of each
   section stays the same. Newest gives one section with no heading.
6. `shown(limit:)` gives 27 letters for 27 and 40. For 9 it gives 9 different letters with `#` first and `Z` last.
7. `letter(at:)` gives each of the 27 letters for the middle of its part. -1 gives `#` and 2 gives `Z`.
8. A step from `#` gives `A`, a step from `Z` keeps `Z`, and a decrease from `#` keeps `#`.
9. The value stays Q after a jump to Q that shows R. A scroll to S then gives S.
10. The target of an artist name with no feed gives `BrowserRoute.artistName`.
11. The artist runner sends the first request, gives the rows of two pages, and sends the saved filter.
12. With `RecentFeedsList`, a page that gives no new row after `reachedEnd` continues with the next page. A failed
    page does not continue.
13. `rg "feedsByName|CatalogRows|CatalogFilterState|readContinuation" Rainbrook Tests` finds nothing.

Run `swift test` and `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`. Give the output of a failure.

Visual: the main session examines the page on the simulator.
