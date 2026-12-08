# Search list task 001: The search screen shows the view of the crate

- Decision: musicindex ADR 0125 R-VIEW-1 to R-VIEW-3, R-API-1 and R-API-2, in
  `~/build/musicindex/docs/adr/0125-*.md`. musicindex ADR 0117 R-CORE-6 item 3.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/rainbrook-search-list-brief.md` at
  research commit `aa953c3`.
- Crate: musicindex-lib `c2da563`. The FFI types are in `~/build/musicindex-lib/ffi/src/api.rs`. The pin of
  `scripts/build-musicindex-ffi.sh` is `c2da563` in the working tree. Do not change that script.

## Goal

The search screen shows the view of the crate type `SearchList`. Swift keeps the HTTP request, the timers, the
screen and the platform behavior. Swift deletes its own search list logic in the same change.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Search list core | reuse | /home/citizen/build/musicindex-lib/ffi/src/api.rs | ADR 0125 R-API-1: the rows, the sort, the paging, the 429 pause and the state. |
| Event runner | extend | Rainbrook/Core/RelayClientRunner.swift | The actor pattern with injected I/O. The new runner follows it and does not duplicate its code. |
| HTTP transport | extend | Rainbrook/Core/MusicIndexAPI.swift | `MusicIndexClient` gives its `MusicIndexHTTP` and its base URL. Its search route and `SearchRow` are deleted. |
| Node options | extend | Rainbrook/Core/NodeCapabilities.swift | Give `SearchListOptions` with `playlist_links`. |
| Search screen | extend | Rainbrook/SearchView.swift | It shows the crate view. |
| Search list logic | extend | Rainbrook/Core/BrowserSearch.swift | Remove the file. The crate replaces it. |

## Files to read

- The brief, and `~/build/musicindex-lib/ffi/src/api.rs` (the FFI types and their comments).
- The generated Swift names in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`. Search for `SearchList`.
- `Rainbrook/SearchView.swift`, `Rainbrook/Core/BrowserSearch.swift`, `Rainbrook/Core/MusicIndexAPI.swift`,
  `Rainbrook/Core/NodeCapabilities.swift`, `Rainbrook/Core/RelayClientRunner.swift`, `Rainbrook/FollowsModel.swift`.
- `Tests/RainbrookCoreTests/BrowserSearchTests.swift` and `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`.

## Files to change

- New: `Rainbrook/Core/SearchListRunner.swift` and `Tests/RainbrookCoreTests/SearchListRunnerTests.swift`.
- `Rainbrook/SearchView.swift`, `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/NodeCapabilities.swift`.
- Remove: `Rainbrook/Core/BrowserSearch.swift` and `Tests/RainbrookCoreTests/BrowserSearchTests.swift`.
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`: remove the tests of the removed code.
- `Rainbrook.xcodeproj/project.pbxproj`: add the new Core file and remove the deleted file, as for the other files.

## Do not touch

- Each document, `Package.swift`, `Vendor/`, `scripts/` and musicindex-lib.
- `Rainbrook/Core/CachedLoads.swift`. It has no search part. `ArtworkLoader` uses it.
- The other routes of `MusicIndexClient` and their 429 state.

## What to build

1. **The runner.** `public actor SearchListRunner` in `Rainbrook/Core/SearchListRunner.swift` holds one
   `SearchList`. Its inputs are an `any MusicIndexHTTP`, the base URL, the `SearchListOptions`, a clock closure that
   gives monotonic milliseconds, and a sleep closure. Tests inject the clock and the sleep.
   - `func send(_ event: SearchListEvent)` calls `update`, runs each effect and publishes `view()`.
   - The effect `send(request:url:)` starts one task. The task calls `http.get`. It gives
     `.response(request:status:retryAfter:body:nowMs:)`, or `.networkFailed(request:)` when `get` throws.
   - The effect `wakeAt(atMs:)` starts one task that sleeps until that time and then gives `.clock(nowMs:)`.
   - `views: AsyncStream<SearchListView>` gives the view after each event.
   - The event `.closed` also cancels each open task of the runner.
   - The runner has no sort, no page logic, no 429 logic and no row filter. It only passes the events and the
     effects (brief mechanical criterion 1).
   - Small Core mappings are allowed: `SearchListRowTarget` to `BrowserRoute`, the image URL, the track GUID of a
     track row, and the count text of a scope tab (see item 4).
2. **The transport.** `MusicIndexClient` gives `nonisolated` access to its `MusicIndexHTTP` and its base URL. The
   runner uses them for the URL of each effect. Remove the route case `.search`, its URL code, `SearchRow` and
   `typeWordFacts`. Remove each other search type of the file that has no other user.
3. **The options.** `NodeCapabilities` gives `SearchListOptions(plan:playlistLinks:)` from one read of the node
   capabilities. `SearchFieldPanel` keeps `SearchPlanOptions` through `.plan`.
4. **The screen.** `SearchView` makes one runner when the options are read, and shows the last view.
   - Keep the field, the clear button, the cursor fix, the field panel, the recent releases and the examples.
   - Keep the typing delay of 500 ms and the search with no delay on submit. After the delay, send `.open(text:)`.
     An empty text shows the recent releases and sends no event.
   - The scope tabs are All, Releases, Tracks, Artists and Labels. All shows `view.all` in the sections
     "Releases", "Tracks" and "Artists and labels". The other tabs show the rows of their scope in the sequence of
     the view.
   - The tab title of a scope is the title and the count: the row count, with "+" when `hasMore` is true. The
     VoiceOver name is "TITLE, N results" or "TITLE, N or more results". Keep the rule of the current
     `countText`: no count while the scope has no rows and `hasMore` is true.
   - The sort menu sends `.sort(sort:)` and shows `view.sort`. The titles are "Relevance", and the titles of
     `ListSort` for A to Z, Z to A, Newest and Oldest.
   - A progress indicator shows during the typing delay and while the state of the shown scope is `loading`. The
     text of a `failed` state shows in the secondary style. The note of the scope or of All shows as before.
   - "No results for QUERY." and the examples show when the last open text is the query, the state is `idle`, the
     rows are empty and no note shows.
   - When the last row of a scope appears and `canLoadMore` is true, send `.loadMore(scope:)` (R-VIEW-2 item 3).
     Use the row ID as the `ForEach` ID.
   - Send `.closed` in `onDisappear`. Send `.appPaused` when the scene phase leaves `active`, and
     `.appResumed(nowMs:)` when it comes back.
   - A row opens the route of its target. Keep the follow button, the dot, the ring, the type word, the muted
     fallback subtitle and the track Library state.
5. **The tests** in `SearchListRunnerTests` with a fake `MusicIndexHTTP` and an injected clock and sleep. Use a
   search response body from the existing fixtures:
   - An open gives one request for each request of the plan, and the response gives the rows of the view.
   - `.closed` before the response: the late response gives no rows.
   - `.appPaused` before an open gives no request until `.appResumed`.
   - A `wakeAt` effect gives one `.clock` event at its time.
   - A throw of the fake HTTP gives a `failed` state.
   - The count text and the VoiceOver name of a scope.

## Acceptance criteria

Mechanical:

1. No Swift code sorts, pages, filters by role or pauses the search rows. A search of `Rainbrook/` for
   `BrowserSearch`, `SearchRow` and `.search(entity:` finds nothing.
2. `SearchListRunnerTests` proves the cases of item 5.
3. `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes with the xtool iPhone build.
4. The report lists each deleted test and each new test, and the test count before and after.

Visual, for the operator, open until a person checks them: the visual criteria of the brief.

## Checks

- `swift build` and `swift test`. Then `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Write each comment in Simplified Technical English: `~/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave each change in the working tree. Report the files, the tests and the counts.
- If the crate needs a change, or a decision changes a rule of musicindex ADR 0125, stop and report.
