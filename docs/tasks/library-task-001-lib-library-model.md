# Library Task 001: The Library Uses The LibraryModel Of musicindex-lib

Status: blocked by the lib API.

## Source

- Sender: the orchestrator session, 2026-12-10.
- Brief: `~/build/musicindex-research/research_notes/client-apps/rainbrook-library-move-brief.md`
  (musicindex-research `8ced703`). Read it first. This task file adds the Rainbrook details.
- Model: musicindex-lib `4a5f9fc` (api tasks 010 to 013 of musicindex-lib).

## Owning Records

- musicindex ADR 0117 R-CORE-1, ADR 0121 R-IO-1 and ADR 0125: client logic is in musicindex-lib, and the app does
  the I/O of the effects.
- musicindex ADR 0128 R-QUERY-27: the saved filter also removes Library rows.
- Rainbrook ADR 0044 (the Library), ADR 0045 (a private feed in the Library), ADR 0046 (the Library segments and
  the list menu) and ADR 0048 (the saved filter).

## Goal

The Library of Rainbrook uses `LibraryModel` of musicindex-lib through the UniFFI binding. Rainbrook then removes
its Swift copy of the Library logic. The screens show the same rows as before. A row can be different only where a
lib choice of the brief §Differences From The Swift Code changes it.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library model | reuse | ~/build/musicindex-lib/ffi/src/library.rs | `LibraryModel`, `library_list_sorts`, `library_add_items`, `library_add_tracks` and the view records, through the binding. |
| Binding build | extend | scripts/build-musicindex-ffi.sh | `lib_revision` changes to `4a5f9fc`. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It also does the `Send` and `WakeAt` effects of `LibraryModel`. Do not write a second runner. |
| File stores | reuse | Rainbrook/Core/LibraryStore.swift | `JSONFileStore` and `FollowFileStore` (at this time in `Rainbrook/Core/Follows.swift`) do the file I/O. Move the two types to `Rainbrook/Core/FileStores.swift` without a change of behavior. |
| App Library model | extend | Rainbrook/LibraryModel.swift | It holds the one `LibraryModel` of the app and does its effects. |
| Follows model | extend | Rainbrook/FollowsModel.swift | Follow and unfollow send events to the same `LibraryModel`. |

## Files To Remove

Remove the Library logic in these files of `Rainbrook/Core/`: `LibraryStore.swift`, `Follows.swift`,
`LibraryLists.swift`, `LibraryArtists.swift`, `LibrarySegment.swift` and `LibraryTrackSource.swift`. Keep only the
parts of the brief §What Stays In Swift.

## Steps

1. Before you change code, write the fixtures of mechanical criterion 2 with the current Swift encoder. Put them in
   `Tests/RainbrookCoreTests/Fixtures/`. The Library file has these items:
   - a public release with two tracks and `artistInputs`,
   - one track of a different release, with no other track of that release,
   - a private release (ADR 0045) with its source, `medium`, `podcastGuid` and value blocks,
   - a private show with one episode.

   The follow file has one follow of each kind. Record the expected releases, tracks and follows in the test.
2. Change `lib_revision` in `scripts/build-musicindex-ffi.sh` to `4a5f9fc`. Start the script.
3. Do steps 3 to 7 of the brief.
4. The one `LibraryModel` is in `Rainbrook/LibraryModel.swift`. At the start, read the two files with the file
   stores and send `Load` with their bytes. Write the bytes of each `SaveLibrary` and `SaveFollows` effect with the
   file stores.
5. The views read `LibraryView` of the model. `FollowsModel`, `PlaylistsView`, `LibraryView.swift`,
   `SearchView.swift`, `BrowserPages.swift` and `LibraryActions.swift` use `contains_feed`, `contains_track` and
   `is_followed`.
6. Keep `ReleaseShow`, the download state filter, `entityColor`, the `DateFormatter` detail text and the personal
   playlists in Swift.
7. Remove the Swift logic of the base components table and the tests of that logic. Keep a test that examines a
   Swift part that stays.
8. For each removed test case, find the lib case that examines the same behavior in
   `~/build/musicindex-lib/library/` or `~/build/musicindex-lib/ffi/`. Write the result in §Result: the test name,
   and the lib case or "no lib case".
9. When a lib choice of the brief §Differences From The Swift Code changes a screen, write the screen and the change
   in §Result. Do not add a Swift rule to correct it.

## Mechanical Criteria

1. No Swift file has the types `LibraryContents`, `FollowList`, `LibraryArtistInputs` or `LibraryTrackSource`. Prove
   it with `grep -rn` in `Rainbrook/` and `Tests/`.
2. A test reads the fixture Library file and the fixture follow file through `Load`. It gets the same releases,
   tracks and follows as the Swift encoder of step 1 wrote.
3. A test proves that the list runner does a `Send` effect of `LibraryModel` and gives the response to the model as
   a `Response` event. The test also proves that a transport error goes to the model as `NetworkFailed`.
4. A test proves that a Library add of a release with no valid audio URL gives `unplayableRelease`.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual Criteria

The main session examines these on the simulator. The orchestrator and then the operator examine the screenshots.

1. The four Library segments show the same rows as before. A difference of §Result is permitted.
2. Follow on an artist page, a label page and a curator page shows the followed state after a tap.

## Rules For The Delegate

- Read `/home/citizen/.agents/skills/asd-ste100/SKILL.md`. Write the code comments and §Result in STE.
- Do not commit. Keep the change in the working tree. The main session reads the diff, runs the gate and commits.
- Do not change a file in `~/build/musicindex-lib`. If the lib API cannot do a step, stop and write the problem in
  §Result.
- Do not make an architecture decision. If a step needs one, stop and write the question in §Result.

## Result

The migration is blocked by the lib API. The app continues to use its current Swift Library model.

### API Blocker

At `4a5f9fc`, `ffi/src/library.rs` exposes only the combined `LibraryView.followed_feeds` list.
It exposes no feed list for an individual follow.
`Rainbrook/FollowsModel.swift`, method `liveRows(for:)`, needs that individual list to select the live rows of an artist page.
The combined list would show live rows from other follows on that page.
This change is not one of the permitted differences in the brief.

The task requires a stop when the lib API cannot do a step.
The lib must supply the cached feed GUIDs for each follow, identified by its `kind` and `key`.
Then the app can remove `FollowedFeeds` without a second Swift copy of its read logic.
No file in musicindex-lib changed.

### Completed Preparation

Before a model change, the current Swift encoder wrote these fixtures:

- `Tests/RainbrookCoreTests/Fixtures/library-swift.json`
- `Tests/RainbrookCoreTests/Fixtures/follows-swift.json`

The Library fixture contains a public release with two tracks and artist inputs.
It also contains one track from a different release, a private release with value blocks, and a private show with one episode.
The follow fixture contains one follow for each `Follow.Kind` value.
`LibraryMigrationFixtureTests` records the expected releases, tracks, sources, value blocks and follows through equality with explicit Swift values.
`Package.swift` includes the fixtures as test resources.
The fixture test reads files and does not write them.

No component was extended, and no new runtime component was written.
No existing test was removed, so no test mapping applies.
No screen changed, and no visual check ran.
The binding revision stays at `367b723` until the blocker is resolved.
Mechanical criteria 1 to 4 remain open.
The fixture test does not use the lib `Load` input.

### Checks

`APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed with exit status 0.
The gate ran 892 tests with no failures and completed the iOS build.
Its last output line was `==> All checks passed`.
The gate used the unchanged binding revision `367b723`.
This result does not prove the migration criteria.

The base components guard and `git diff --check` passed.
The shared STE checker reported findings in the task instructions and technical terms.
Those instructions were not rewritten.
No commit was made.

