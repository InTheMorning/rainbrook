# Live lists task 001: The Live tab, the recent feeds, the artist names and the node options come from the crate

- Decision: musicindex ADR 0125 R-VIEW-1 to R-VIEW-4 and R-API-2, in `~/build/musicindex/docs/adr/0125-*.md`.
  musicindex ADR 0117 and ADR 0121.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/rainbrook-live-lists-brief.md` at
  research commit `0a7af97`.
- Crate: musicindex-lib `8f14f6b`, not pushed. Build from the local checkout `~/build/musicindex-lib`. The FFI types
  are in `~/build/musicindex-lib/ffi/src/api.rs` and `ffi/src/relay.rs`.
- Depends on: [search list task 001](search-list-task-001-crate-view.md), commit `17e5f8a`.

## Goal

The crate owns the rules of the Live tab, the recent feeds, the artist names and the node options. Swift keeps the
HTTP request, the timers, the screens and the platform behavior. One generic runner runs the effects of each crate
list. Swift deletes its own copies of these rules in the same change.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API lists core | reuse | /home/citizen/build/musicindex-lib/ffi/src/api.rs | ADR 0125 R-API-1: the rows, the sort, the paging, the 429 pause, the state and the timer of each list. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | Make it generic over a crate list. Do not copy it for each list. |
| Live tab model | extend | Rainbrook/Core/LiveTab.swift | Its rules move to the crate. It keeps only the runner part. |
| Node options | extend | Rainbrook/Core/NodeCapabilities.swift | Remove the file. The crate functions `nodeOptionsUrl` and `nodeOptions` replace it. |
| HTTP transport | extend | Rainbrook/Core/MusicIndexAPI.swift | It sends the request of each effect. Delete the moved routes and their row types. |
| Follows model | extend | Rainbrook/FollowsModel.swift | It owns the Live tab runner and sends the follows. |
| Field panel names | extend | Rainbrook/Core/SearchFields.swift | The names come from the artist names list. |
| Library public lists | extend | Rainbrook/Core/LibraryLists.swift | Only the node options read changes. The playlists wait for a crate change (item 6). |
| Library artist facts | extend | Rainbrook/Core/LibraryArtists.swift | The link facts come from the node options. |

## Files to read

- The brief, and `~/build/musicindex-lib/ffi/src/api.rs`: `ListEffect`, `ListState`, `NodeOptions`,
  `node_options_url`, `node_options`, `RecentFeedsList`, `ArtistNamesList`, `LiveTabList` and their events and
  views. The lib files `~/build/musicindex-lib/api/src/recent_feeds.rs`, `artist_names.rs` and `live_tab.rs` give the
  rules in their comments.
- After step 1, the generated Swift names in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`.
- `Rainbrook/Core/SearchListRunner.swift`, `Rainbrook/Core/LiveTab.swift`, `Rainbrook/Core/NodeCapabilities.swift`,
  `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/SearchFields.swift`, `Rainbrook/Core/LibraryLists.swift`,
  `Rainbrook/Core/LibraryArtists.swift`, `Rainbrook/Core/PlayerScreenModel.swift`.
- `Rainbrook/FollowsModel.swift`, `Rainbrook/LiveView.swift`, `Rainbrook/SearchView.swift`,
  `Rainbrook/SearchFieldPanel.swift`, `Rainbrook/PlaylistsView.swift`, `Rainbrook/LibraryModel.swift`,
  `Rainbrook/RadioPlayer.swift`, `Rainbrook/TrackInfoModel.swift`.
- `Tests/RainbrookCoreTests/SearchListRunnerTests.swift`, `LiveTabTests.swift`, `MusicIndexAPITests.swift`,
  `PlayerScreenModelTests.swift`, and the tests of `SearchFields`, `LibraryLists` and `LibraryArtists`.

## Files to change

- `scripts/build-musicindex-ffi.sh`: only the line `lib_revision=c2da563`, to `lib_revision=8f14f6b`. Then run
  `scripts/build-musicindex-ffi.sh` to make the new `Vendor/musicindex-ffi/` output.
- The files of the table above with the status `extend`, and the app files that use the changed types.
- Remove: `Rainbrook/Core/NodeCapabilities.swift`.
- Tests: change `SearchListRunnerTests.swift` for the generic runner and add the tests of item 8. Remove or change
  each test of deleted code.
- `Rainbrook.xcodeproj/project.pbxproj`: remove the deleted file, and add each new Core file, as for the other files.

## Do not touch

- Each document, `Package.swift`, the other lines of `scripts/`, and musicindex-lib.
- `FollowedFeeds` and the route `.feedsByName`. The follows still read the feeds of an artist.
- The routes `.feed`, `.track`, `.trackValue`, `.playlistPublishers` and `.artistFacts`. Their lists do not move yet.
- `Rainbrook/Core/LiveItemEvent.swift`. Its `.liveItems` is a different enum.

## What to build

1. **The pin.** Move the pin to `8f14f6b` and make the FFI output. Change the code to the new names:
   `SearchListEffect` is `ListEffect`, `SearchListScopeState` is `ListState`, and the unavailable text is the crate
   root constant.
2. **The runner.** Make `SearchListRunner` generic, for example `public actor ListRunner<List: CrateList>`, and keep
   `public typealias SearchListRunner = ListRunner<SearchList>` when that keeps the callers simple.
   - `CrateList` is a protocol that the four crate classes `SearchList`, `RecentFeedsList`, `ArtistNamesList` and
     `LiveTabList` get in an extension. It gives the associated `Event` and `View` types, `update`, `view`, and the
     event makers for the response, the network failure, the clock, the closed event and the test of a closed
     event. The Live tab clock and the resume event also need the Unix seconds.
   - The runner has one copy of the effect code: `.send(request:url:)` starts one task that calls `http.get`, and
     `.wakeAt(atMs:)` starts one task that sleeps and then sends the clock event. The closed event cancels each
     open task. The runner gets injected clocks (monotonic milliseconds and Unix seconds) and an injected sleep.
   - The runner has no sort, no page logic, no 429 logic, no time limit and no row filter.
   - Keep the extensions of the search view (the row target, the scope count and `countLabel`).
3. **The node options.** Delete `Core/NodeCapabilities.swift` and the route `.nodeCapabilities`. One small Core
   function reads `nodeOptionsUrl(baseUrl:)` through `MusicIndexClient` (its HTTP and its 429 state) and gives
   `nodeOptions(status:body:)`. A thrown request gives the options of status 0 from the crate. Use it in
   `SearchView` (`options.list` for the runner, and the plan for the field panel), in
   `LibraryLists.PublicData.read` (`list.playlistLinks`) and in `LibraryArtists.Data.read` (`linkFacts` and
   `list.playlistLinks`).
4. **The empty search.** `SearchView` shows **Releases** from a runner of `RecentFeedsList` with
   `.open(query:)` and no artist key, medium or limit. Show the rows of the view with the same row label as now.
   The subtitle is `subtitle`, muted when `subtitleIsFallback` is true. A `failed` state shows its text as the
   current "unavailable" text shows. A progress indicator shows while the state is `loading` and the view has no
   rows. Send `.closed` when the screen leaves, and the pause and the resume events with the scene phase, as for
   the search runner.
5. **The field panel names.** `SearchFields.readNames` is replaced by a runner of `ArtistNamesList`. The panel sends
   `.open(prefix:)` with the typed prefix, and shows the rows of the view as `.name(row.name)`. Delete the Swift
   prefix filter, the `prefix(8)` and the order key call that only this read uses. The field rows of
   `fieldListRows` do not change.
6. **The public playlists: not in this task.** At `8f14f6b` the crate `RecentFeedRow` has no confirmed and no
   unconfirmed publisher link, and `LibraryLists.publicRows` needs both (ADR 0044 item 36). The orchestrator has
   the report. `LibraryLists.PublicData.read` keeps the route `.recentFeeds` and `FeedSummaryRow`. Change only its
   read of the node options (item 3).
7. **The Live tab.**
   - `FollowsModel` owns one runner of `LiveTabList` and publishes its `LiveTabView`. `LiveView` sends `.open` when
     it appears with the followed feeds (`followedFeeds.allFeeds`) and the artist name keys, `.follows` after each
     change of the follows or of the followed feeds, `.closed` when it leaves, `.appPaused` when the scene phase
     leaves `active` and `.appResumed` when it comes back.
   - Delete the 60-second loop of `LiveView`. Keep the read of the followed feeds when the follows change, and call
     `player.updateLiveItemStatus` with `liveNow` after each new view.
   - The sections show `liveNow`, `startingSoon`, `recentlyLive` and `newReleases` of the view. A `failed` state
     shows its text in the secondary style in place of "musicindex is not available".
   - Replace `LiveTab.Row` with the crate type `LiveTabRow`, and `LiveTab.Release` with `RecentFeedRow`. Small
     extensions give `Identifiable`, `imageURL: URL?` and `streamURL: URL?` where the app needs them. Use
     `showsLiveDot` and `canPlay` of the row. Change `RadioPlayer`, `TrackInfoModel`, `PlayerScreenModel` and
     `PlayerScreenModelTests` to the crate row.
   - `FollowsModel.liveRows(for:)` reads `liveNow` and `startingSoon` of the view.
   - `Core/LiveTab.swift` keeps only the runner part and `needsFollow`. It has no sort, no 7-day limit, no page loop,
     no join of releases and no interval.
8. **The tests**, with the fake `MusicIndexHTTP` and an injected clock and sleep. Use the bodies of the existing
   fixtures. For each of `RecentFeedsList`, `ArtistNamesList` and `LiveTabList`, and for `SearchList` as now:
   - An open gives the requests of the crate, and a response gives the rows of the view.
   - `.closed` before the response: the late response gives no rows.
   - `.appPaused` before an open gives no request until `.appResumed`.
   - A `wakeAt` effect gives one clock event at its time.
   - Put the shared test code in one place. Do not copy it for each list.
   - One test of the node options read: a good body gives the options, and a thrown request gives the defaults.
9. **The deletions.** Delete each route, page loop and row type of `MusicIndexAPI.swift` that has no caller after
   items 3 to 7, for example `.liveItems`, `.nodeCapabilities`, `.artistNames`, `ArtistNameRow` and the live item
   row types. Keep `.recentFeeds` and `FeedSummaryRow` for item 6. Delete each test of deleted code, for example `LiveTabTests.swift` when its tests test
   only moved rules. Keep the `private:` guard test of `MusicIndexClient` with a route that stays.

## Acceptance criteria

Mechanical:

1. `Rainbrook/Core/NodeCapabilities.swift` does not exist. A search of `Rainbrook/` for `NodeCapabilities`,
   `readInterval`, `recentlyLiveSeconds`, `newReleaseCount`, `.liveItems(` and `.artistNames(` finds nothing.
   `.recentFeeds(` shows only in `Rainbrook/Core/LibraryLists.swift`.
2. `SearchListRunnerTests` (or its renamed file) proves the cases of item 8 for each of the four lists.
3. One generic runner holds the effect code. A search of `Rainbrook/Core/` finds `http.get` in the runner and the
   node options read, and in no other new code.
4. `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes with the xtool iPhone build.
5. The report lists each deleted test and each new test, and the test count before (837) and after.

Visual, for the operator, open until a person checks them: the visual criteria of the brief.

## Checks

- `swift build` and `swift test`. Then `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Write each comment in Simplified Technical English: `~/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave each change in the working tree. Report the files, the tests and the counts.
- Item 6 is the known crate gap. Do not stop for it. If the crate needs another change, or a decision changes a rule of musicindex ADR 0125, stop and report.
