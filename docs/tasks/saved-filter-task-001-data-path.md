# Saved filter task 001: The data path of the saved filter

- Decision: musicindex ADR 0128 (`~/build/musicindex/docs/adr/0128-one-saved-filter-applies-to-each-catalog-request.md`),
  rules R-QUERY-24 to R-QUERY-27. musicindex ADR 0122 R-CLIENT-3 gives the "Unknown artist" fallback.
- Library: musicindex-lib commit `0a477bf`. Commit `3869ceb` adds the filter functions. Read the library files with
  `git -C ~/build/musicindex-lib show 0a477bf:PATH`. The working tree of that repository has changes of another
  session. Do not read it, and do not change it.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file. A new file in `Rainbrook/Core/` needs no change of that file.
- The main session changes `AGENTS.md` and each ADR. Do not change those files.
- Do not build the settings field. ADR 0128 "What This Record Leaves Open" item 2 gives its place, label and help
  text to an app ADR, and the operator selects a layout first.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).

## Operator choices

Each choice is selected by Rainbrook on 2026-12-09. Each choice stays open until the app ADR of the settings field.

- The saved text is in `UserDefaults` with the key `rainbrook.catalogFilter.text`. Until the settings field exists,
  a launch argument sets it, for example `-rainbrook.catalogFilter.text -host:wavlake.com`.
- `FilterState.full` and `.off` show no line. `.partial` and `.tooManyExclusions` show the note of the crate.
  `.noRow` shows "No result. The saved filter removes each row."
- A Library list with a non-empty `missing` shows "This list does not apply TOKENS of the saved filter", with the
  tokens joined by ", ". This is the text form of the crate note (R-QUERY-26 item 5).

## Goal

The app gives the saved filter and the filter fields of the node to each catalog list. Each list shows the filter
state. The requests that the app builds itself get the filter parameters. The Library rows get the filter through
the crate function.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Binding build | extend | scripts/build-musicindex-ffi.sh | The pin line changes to `0a477bf`. |
| Node options read | reuse | Rainbrook/Core/MusicIndexAPI.swift | `readNodeOptions(now:)` gives `NodeOptions.filterFields`. |
| List runner | reuse | Rainbrook/Core/SearchListRunner.swift | `ListRunner.send(_:)` sends the `.filter(filter:)` event. |
| Route URL | extend | Rainbrook/Core/MusicIndexAPI.swift | `MusicIndexRoute.url(base:cursor:)` adds the filter parameters for `feedsByName` and `playlistPublishers`. |
| Library search input | extend | Rainbrook/Core/LibraryLists.swift | The code that makes `SearchLibraryItem` also gives the four new fields. Use one function for the two callers. |
| List preferences | reuse | Rainbrook/Core/ListPreferences.swift | The style of a `UserDefaults` model. |
| Row subtitle style | reuse | Rainbrook/ListControls.swift | `subtitleIsMuted` already shows a fallback subtitle in the muted style. |
| Saved filter model | new | Rainbrook/Core/SavedCatalogFilter.swift | Searched Rainbrook/Core, Rainbrook/SearchView.swift, Rainbrook/FollowsModel.swift and ~/build/musicindex-lib/ffi. No model keeps the saved text with the filter fields of the node. |

## Files to read

- ADR 0128 §R-QUERY-24 to §R-QUERY-27.
- `0a477bf:ffi/src/api.rs` lines 100 to 300 and 1030 to 1180, and `0a477bf:ffi/src/search.rs` lines 515 to 680.
- `0a477bf:ffi/tests/swift/api/main.swift` lines 300 to 400 and `0a477bf:ffi/tests/swift/search/main.swift` lines
  300 to 360. They show each Swift call.
- `scripts/build-musicindex-ffi.sh` lines 1 to 40.
- `Rainbrook/Core/SearchListRunner.swift`, `Rainbrook/Core/MusicIndexAPI.swift` lines 20 to 60 and 360 to 380.
- The list owners: `Rainbrook/SearchView.swift` near lines 19, 135 and 151, `Rainbrook/SearchFieldPanel.swift` near
  line 69, `Rainbrook/FollowsModel.swift` near line 21, `Rainbrook/LiveView.swift` near line 49 and
  `Rainbrook/Core/LibraryLists.swift` near lines 18, 120 and 169.
- The requests that the app builds: `Rainbrook/BrowserPages.swift` near line 442, `Rainbrook/Core/Follows.swift` near
  line 108 and `Rainbrook/Core/LibraryLists.swift` near line 173.
- `Rainbrook/Core/LibraryStore.swift` lines 1 to 100 (`LibraryTrack`, `LibraryRelease`, `LibrarySource`).
- `Tests/RainbrookCoreTests/SearchListRunnerTests.swift`, `MusicIndexAPITests.swift` and `LibraryListsTests.swift`
  for the test style.

## Steps

1. Pin the library: in `scripts/build-musicindex-ffi.sh`, set `lib_revision=0a477bf`. Run the script. Correct each
   compile error that the new records give, for example the new `filter:` field of each list view in a test.
2. Add `Rainbrook/Core/SavedCatalogFilter.swift`:
   - A `UserDefaults` model with the key `rainbrook.catalogFilter.text`. `text` reads the stored text, or "".
   - `save(_ text: String) -> SavedFilterCheck`. It calls `savedFilterCheck(text:)`. It stores the text only when
     `errors` is empty, and it keeps the previous text when not (R-QUERY-24 item 4). It gives the check result, so
     that a caller can show each error and each warning. An empty text is stored and turns the filter off.
   - `static func listFilter(text: String, fields: FilterFields) -> ListFilter?`. It gives nil for a text with only
     white space.
3. Keep the filter fields of the node. Add one owner (for example a `@MainActor` observable object in
   `Rainbrook/Core/`) that keeps the last `NodeOptions.filterFields` and the saved text, and gives the current
   `ListFilter?`. It reads the text again on `UserDefaults.didChangeNotification`. Each place that reads
   `NodeOptions` gives the new `filterFields` to it. A failed read gives the empty fields of the crate default, and
   the crate then gives `.partial` (R-QUERY-26 item 6).
4. Send the filter to each list: `SearchList`, each `RecentFeedsList`, `ArtistNamesList` and `LiveTabList` that the
   app opens. Send `.filter(filter:)` after the list is made and before its first `.open`. Send it again when the
   saved text or the filter fields change (R-QUERY-26 item 8). The crate opens the list again from the first page.
5. Show the state: add `Rainbrook/Core/FilterStateText.swift` with
   `static func line(_ state: FilterState) -> String?` (see Operator choices). Each view that shows one of the four
   lists shows the line above its rows when the line is not nil. For `SearchListView`, use the `filter` of the
   view, and the `filter` of the scope for a scope. Do not mark a `.partial` list as filtered (R-QUERY-26 item 5).
6. The requests that the app builds: call `listFilterParams(filter:route:medium:)` with `.feedsByName` or
   `.playlistPublishers`, and add each returned `SearchParam` as a query item. When the state is `.noRow` or
   `.tooManyExclusions`, send no request and give no rows. Give the state to the screen that shows the rows, where a
   screen shows them. A background read (for example in `Follows.swift`) uses the parameters and shows no line.
7. The Library rows (R-QUERY-27): one function in `Rainbrook/Core/` makes each `SearchLibraryItem` with the four new
   fields where the app has them:
   - `releaseKind`: map "album", "ep" and "single" to `ReleaseKind`. Each other value gives nil.
   - `releaseDate`: Unix seconds of `releaseDate`.
   - `durationSecs`: `durationSeconds` of a track, limited to `UInt32`. A release gives nil.
   - `feedHost`: the host of the feed URL, only when `LibrarySource` or the stored row has the feed URL. Else nil.
8. `librarySearch` uses the function of step 7. A new function `libraryFiltered(_ contents:text:)` calls
   `libraryFilter(text:items:)` and gives the kept releases and tracks, and the `missing` tokens. The Library
   **Releases** and **Tracks** lists show only the kept rows, and show the line of the Operator choices when
   `missing` is not empty. A release stays when the release row is kept.

## Acceptance criteria

### Mechanical

Each criterion is proved by a test in `Tests/RainbrookCoreTests/`, except the last two.

- `SavedCatalogFilter.save` stores `-host:wavlake.com`. It gives the warning of the crate for `-host:wavlake` and
  stores that text. It gives errors for `kind:playlist` and for `dataman`, and keeps the previous text.
- `SavedCatalogFilter.listFilter` gives nil for "" and for "  ", and a `ListFilter` for `-host:wavlake.com`.
- `FilterStateText.line` gives nil for `.off` and `.full`, the note for `.partial` and `.tooManyExclusions`, and the
  `.noRow` text of the Operator choices.
- A `ListRunner<RecentFeedsList>` test with a recorded capabilities answer that has no `list_filters`: after
  `.filter(filter:)` with `-host:wavlake.com`, the view has `.partial`. After `.filter(filter: nil)`, it has `.off`.
- `MusicIndexRoute.url` for `feedsByName` and `playlistPublishers` adds the parameters of `listFilterParams` and
  keeps the existing parameters.
- The Library filter: with `-host:wavlake.com`, a row with that host goes and a row with no host stays. With
  `kind:album`, an album stays and a single goes. With `role:artist`, each row stays and `missing` is `["role:"]`.
  With "", each row stays.
- `librarySearch` gives the same rows as before (the existing tests pass).
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.
- The main session examines the views and the simulator check, because the views use UIKit.

### Visual

The main session does these checks on the simulator. A person examines them after.

- With `-rainbrook.catalogFilter.text -host:wavlake.com`, the Search list of recent releases shows the note of the
  crate, because the node has no `list_filters`.
- With no saved text, no list shows a line.
- A search row with a placeholder or empty release artist shows "Unknown artist" in the muted style.

## Checks

- `scripts/build-musicindex-ffi.sh`
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`
