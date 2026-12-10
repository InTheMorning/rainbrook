# Library Task 001: The Library Uses The LibraryModel Of musicindex-lib

Status: implemented. Mechanical checks passed. Agent visual checks passed. The visual checks of a person are open. The app uses musicindex-lib `0dcc4b7`.

## Source

- Sender: the orchestrator session, 2026-12-10.
- Brief: `~/build/musicindex-research/research_notes/client-apps/rainbrook-library-move-brief.md`
  (musicindex-research `6c4f69b`). Read it first. This task file adds the Rainbrook details.
- Model: musicindex-lib `6db8dff` (api tasks 010 to 014 of musicindex-lib). Api task 014 adds
  `LibraryView.followedFeedsByFollow`, which closes the blocker of the first attempt.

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
| Binding build | extend | scripts/build-musicindex-ffi.sh | `lib_revision` changes to `0dcc4b7`. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It also does the `Send` and `WakeAt` effects of `LibraryModel`. Do not write a second runner. |
| File stores | reuse | Rainbrook/Core/LibraryStore.swift | `JSONFileStore` and `FollowFileStore` (at this time in `Rainbrook/Core/Follows.swift`) do the file I/O. Move the two types to `Rainbrook/Core/FileStores.swift` without a change of behavior. |
| App Library model | extend | Rainbrook/LibraryModel.swift | It holds the one `LibraryModel` of the app and does its effects. |
| Follows model | extend | Rainbrook/FollowsModel.swift | Follow and unfollow send events to the same `LibraryModel`. |

## Files To Remove

Remove the Library logic in these files of `Rainbrook/Core/`: `LibraryStore.swift`, `Follows.swift`,
`LibraryLists.swift`, `LibraryArtists.swift`, `LibrarySegment.swift` and `LibraryTrackSource.swift`. Keep only the
parts of the brief §What Stays In Swift.

## Steps

1. The first attempt wrote the fixtures of mechanical criterion 2 with the current Swift encoder. Put them in
   `Tests/RainbrookCoreTests/Fixtures/`. The Library file has these items:
   - a public release with two tracks and `artistInputs`,
   - one track of a different release, with no other track of that release,
   - a private release (ADR 0045) with its source, `medium`, `podcastGuid` and value blocks,
   - a private show with one episode.

   The follow file has one follow of each kind. Record the expected releases, tracks and follows in the test.
2. Change `lib_revision` in `scripts/build-musicindex-ffi.sh` to `6db8dff`. Start the script.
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

## Second Attempt

1. Step 1 is done at `206ac1a`. Use those fixtures and `LibraryMigrationFixtureTests` for mechanical criterion 2.
   Change the test so that it reads the fixtures through `Load` and compares the `LibraryView` of the model.
2. `FollowsModel.liveRows(for:)` uses the entry of `followedFeedsByFollow` with the same kind and key. A follow
   with no entry gives no live rows.
3. Replace the §Result text of the first attempt with the result of this attempt.

## Review Corrections

The review of the second attempt found these defects. The main session examined each one in the code.
Correct each defect. Add a test for each defect where a test in `Tests/RainbrookCoreTests/` can reach the code.
Do not change musicindex-lib.

1. `Rainbrook/LibraryModel.swift`: the model is empty until `load()` ends. An add before that time writes a
   `library.json` that has only the new item. The boost lookup of a private track at start also finds no track.
   Correction: in `init`, send `Load` to the model with `libraryStore.readBytes()` and `followStore.readBytes()`
   before the first view, as the earlier `store.read()` did. `load()` then only starts the observation and the filter
   subscription.
2. `Rainbrook/FollowsModel.swift`: `refreshLiveFollows()` always sends `ReadFollowedFeeds` with `refresh: false`.
   The lib starts a read only when it is due (one hour). A new follow or a changed saved filter thus gets no read.
   The earlier code read again when the follow list or the filter changed. Correction: keep the follow list and the
   filter of the last read in `FollowsModel`. Send `refresh: true` when one of them changed.
3. `Rainbrook/LibraryView.swift` `sections`: while a message shows, the sections come only from the Library before
   the change. An added row (for example a private feed) is in no section, so its row, message and Undo do not show.
   Correction: while a message shows, merge the sections before the change and the current sections. Each letter
   gets the union of the IDs. Keep the letter sequence of the current sections, and put a letter that is only in the
   earlier sections after the letter that precedes it there.
4. `Rainbrook/SearchView.swift`: `searchMessage(shown: true)` goes to the model after the remove event. The model
   then shows the sixth match in place of the removed row. Correction: in `SearchResults.act`, send
   `.searchMessage(shown: true)` before the Library action. If the action gives no message, send
   `.searchMessage(shown: false)`.
5. `Rainbrook/Core/LibraryPlatform.swift` `LibraryJSONValue`: each JSON number becomes `Double`. An integer above
   2^53 loses its value, the track does not load, and the playlist file reads as empty. Correction: add an integer
   case that decodes `Int64` before `Double`, and encode it as an integer.
6. `Rainbrook/LibraryModel.swift` `contains(feedGuid:)` and `contains(trackGuid:)`: at lib `6db8dff` each binding
   membership call builds the full Library view. A release with 100 tracks makes 100 of these calls on the main
   thread. Correction: when `contents` changes, keep a `Set` of the release feed GUIDs and a `Set` of the
   `allTracks` track GUIDs, and read these sets. Keep `isFollowed` of the binding for follows. The main session
   reports the lib defect to the lib owner.
7. `Rainbrook/PlaylistsView.swift` `readPublicData()` and `LibraryModel.loadArtists`: after the `readNodeOptions`
   await, a cancelled task still sends `nodeOptions` and the read. Correction: return when `Task.isCancelled` is
   true after that await.
8. `Tests/RainbrookCoreTests/FollowsTests.swift` and `PlaylistsSectionsTests.swift`: the helpers `fixture`,
   `answer` and `playlist` have no caller. Delete them.

Add a short §Review Corrections part to §Result with the test of each correction. Run the gate again.

## Result

The app uses the Library model of musicindex-lib `0dcc4b7` through the binding.
`Rainbrook/LibraryModel.swift` owns the shared model.
`FollowsModel` uses that model for membership, follow changes and the feed GUIDs of each follow.
A follow with no matching `followedFeedsByFollow` entry gives no live rows.

### Components

The binding build and the existing `ListRunner` were extended.
`LibraryIO` adapts Library effects to that runner and the file stores.
It does not supply HTTP request rules or timers.
`JSONFileStore` and `FollowFileStore` moved to `Rainbrook/Core/FileStores.swift`.
Their byte methods give file data to `Load` and write the bytes of the save effects.

The six Swift logic files named in this task were removed.
The screens use the records, lists, sections and search rows of `LibraryView`.
Membership checks use cached GUID sets and the binding `isFollowed` call.
The generated `LibraryList` also supplies the segment identities.

Swift keeps the download filter, personal playlists, date text, colors and platform conversions.
`LibraryRequests.swift` fetches the page data and calls `libraryAddItems` and `libraryAddTracks`.
`LibraryPlatform.swift` adapts URLs, dates and the JSON fields of the binding records.
Personal playlist track coding uses the lib file format through temporary codec models.
Those models do not hold the app data.

The new JSON value adapter supports that file I/O.
Searched `Rainbrook/Core/` and the binding: no existing Swift Codable JSON value adapter was found.
No file in musicindex-lib changed.
No commit was made.

### Mechanical Checks

- `LibraryMigrationFixtureTests.testCurrentSwiftFixturesKeepTheExpectedLibraryAndFollows` reads the two existing fixture files through `Load`.
  It compares the releases, `singleTracks`, `allTracks` and four follows with explicit expected values.
  The fixtures were not changed.
- `LibraryRunnerTests.testSendFeedsResponseBackToLibraryModel` checks the HTTP request and the model rows after its response.
- `LibraryRunnerTests.testTransportErrorFeedsNetworkFailedBackToLibraryModel` checks the `.failed` state after a transport error.
- `LibraryRunnerTests.testRunnerWritesLibraryAndFollowEffectBytes` checks the two save effects through the file stores.
- `LibraryAddTargetTests.testReleaseWithNoValidAudioURLGivesUnplayableRelease` checks a release with a relative audio URL.
  The binding error is named `UnplayableRelease` in generated Swift.
- The existing list menu, download filter, personal playlist and file I/O tests remain.
  `LibraryPresentationTests` also checks the platform date text and entity color.

This command found no matches. Its exit status was 1, as expected for an empty result.

```sh
grep -rnw --include='*.swift' -e LibraryContents -e FollowList -e LibraryArtistInputs -e LibraryTrackSource Rainbrook/ Tests/
```

### Screen Differences

These are the permitted lib differences. The simulator walk of `docs/reviews/2026-12-10-library-move.md` found no
screen change from them.

- Library lists and public playlist rows use `order_key` for the A to Z and Z to A sorts.
  Personal playlists keep their Swift sort.
- Release and track additions require an absolute audio URL.
  A release with no valid audio URL gives `UnplayableRelease` and adds no row.
- Live and artist pages use the follow kind and key for the feed cache.
  A changed follow name does not remove its cached feed GUIDs.
- Artists and Playlists read facts and public data with generated OpenAPI types.
  A response that does not match those types can leave the fallback rows.

### Removed Test Cases

The lib has no `library/` directory at this revision.
These test files are in `~/build/musicindex-lib/api/cases/`.
`api/tests/library_cases.rs` runs them.
`ffi/src/library.rs` supplies the binding and its lock and invalid JSON tests.

The three cases of `LibraryTrackSourceTests` remain in `LibraryRequestsTests` with the same test method names.
They continue to check the HTTP request counts, input sequence and errors.
The removed file I/O cases have no lib case, because Swift owns file I/O.
`LibraryStoreTests` checks missing files, byte writes, generic JSON storage and write failures.

| Removed Swift case | Lib case |
| --- | --- |
| `FeedPageTests.testSavedAlbumKeepsLiteralStoredValues` | `library-track-cases.json`: `track-values-first`, `release-values-when-track-has-none`, `release-record-row-c-uses-release-artist` |
| `FollowsTests.testListIdentifiesAddsAndRemovesAllKinds` | `library-cases.json`: `follow-each-kind-and-deduplicate-by-kind-key` |
| `FollowsTests.testReadGetsFeedsForEachKindAndSkipsPlaylistRequest` | `library-read-add-cases.json`: `Each follow kind uses the Swift values` |
| `FollowsTests.testFailureKeepsPreviousFeedsAndDoesNotAdvanceReadTime` | `library-read-add-cases.json`: `A failed HTTP read at 20 keeps the Swift feeds and time` |
| `FollowsTests.testRemovedFollowLosesItsFeeds` | `library-read-add-cases.json`: `Removed playlist follow loses its feeds` |
| `LibraryArtistsTests.testReleaseBelongsToEachArtistInOneListAndRowsKeepTheirDot` | `library-public-cases.json`: `Swift artist facts preserve inferred and stated dots` |
| `LibraryArtistsTests.testNameFollowJoinsCreditAndDifferentFeedGuidsGiveReleaseCount` | `library-list-cases.json`: `LibraryArtistsTests.testNameFollowJoinsCreditAndDifferentFeedGuidsGiveReleaseCount` |
| `LibraryArtistsTests.testMissingFactsOtherArtistsAndNoArtistIsLast` | `library-list-cases.json`: `LibraryArtistsTests.testMissingFactsOtherArtistsAndNoArtistIsLast` |
| `LibraryArtistsTests.testNewestReleaseDateSortsInEachDirectionAndUndatedFollowIsLast` | `library-list-cases.json`: `LibraryArtistsTests.testNewestReleaseDateSortsInEachDirectionAndUndatedFollowIsLast` |
| `LibraryArtistsTests.testSelectionIncludesEachReleaseAndSingleTrackOfTheRow` | `library-list-cases.json`: `LibraryArtistsTests.testSelectionIncludesEachReleaseAndSingleTrackOfTheRow` |
| `LibraryArtistsTests.testFeedGuidUsesOneArtistInputAndTheNewestItemDate` | `library-list-cases.json`: `LibraryArtistsTests.testFeedGuidUsesOneArtistInputAndTheNewestItemDate` |
| `LibraryArtistsTests.testPublisherTitlePrefersFactsThenLinkThenFollowThenGuid` | `library-public-cases.json`: `Swift publisher facts title precedes link and follow` |
| `LibraryArtistsTests.testMissingInputGuidsAreUniqueAndHydrationPreservesCurrentItems` | `library-list-cases.json`: `LibraryArtistsTests.testMissingInputGuidsAreUniqueAndHydrationPreservesCurrentItems` |
| `LibraryArtistsTests.testFactsReadUsesPaginationCacheExpiryAndRefresh` | `library-public-cases.json`: `Facts pages cache expiry refresh failure and cancellation` |
| `LibraryArtistsTests.testFactsReadFailureAndAbsentCapabilityGiveNoFacts` | `library-public-cases.json`: `Facts pages cache expiry refresh failure and cancellation` |
| `LibraryListsTests.testTracksKeepReleaseDatesAndNewestOrder` | `library-list-cases.json`: `LibraryListsTests.testTracksKeepReleaseDatesAndNewestOrder` |
| `LibraryListsTests.testPublicSortsEachPartAndKeepsCuratorsFirst` | `library-public-cases.json`: `Swift public fallback sorts each part before the playlists` |
| `LibraryListsTests.testArtistsExcludePublicFollowsAndHaveNoDate` | `library-list-cases.json`: `LibraryListsTests.testArtistsExcludePublicFollowsAndHaveNoDate` |
| `LibraryListsTests.testCuratorDetailsPrecedeMissingRouteFollowAndKeepOtherPlaylists` | `library-public-cases.json`: `Swift curator details and followed linked playlists` |
| `LibraryListsTests.testPublicGivesPublicPlaylistsWithNoFollowsAndKeepsFollowsFirst` | `library-public-cases.json`: `Swift public playlists appear without follows and after follows` |
| `LibraryListsTests.testCuratorSortsUseBindingAndMissingDetailsHaveNoSeparators` | `library-public-cases.json`: `Swift curator sorts and absent detail parts` |
| `LibraryListsTests.testPublicDataReadsBothPaginatedRoutesBeforeReturning` | `library-public-cases.json`: `Swift both public routes read all pages` |
| `LibraryListsTests.testPublicDataDisablesDetailsForMissingCapabilityAndFailedReads` | `library-public-cases.json`: `Facts pages cache expiry refresh failure and cancellation`, `Recent network failure` |
| `LibrarySearchTests.testReleaseTitleMatchHasNoTrackDetailEvenWhenTrackMatches` | `library-list-cases.json`: `LibrarySearchTests.testReleaseTitleMatchHasNoTrackDetailEvenWhenTrackMatches` |
| `LibrarySearchTests.testTrackMatchGivesOnlyReleaseWithFirstMatchedTrackInReleaseOrder` | `library-list-cases.json`: `LibrarySearchTests.testTrackMatchGivesOnlyReleaseWithFirstMatchedTrackInReleaseOrder` |
| `LibrarySearchTests.testSingleTracksFollowReleasesInLibraryOrder` | `library-list-cases.json`: `LibrarySearchTests.testSingleTracksFollowReleasesInLibraryOrder` |
| `LibrarySearchTests.testDefaultLimitIsFiveAndReleasesComeFirst` | `library-list-cases.json`: `LibrarySearchTests.testDefaultLimitIsFiveAndReleasesComeFirst` |
| `LibrarySearchTests.testTitleFieldReadsOnlyTitle` | `library-list-cases.json`: `LibrarySearchTests.testTitleFieldReadsOnlyTitle` |
| `LibrarySearchTests.testArtistFieldReadsOnlyArtist` | `library-list-cases.json`: `LibrarySearchTests.testArtistFieldReadsOnlyArtist` |
| `LibrarySearchTests.testReleaseFieldUsesParentReleaseTitleAndSingleTrackReleaseTitle` | `library-list-cases.json`: `LibrarySearchTests.testReleaseFieldUsesParentReleaseTitleAndSingleTrackReleaseTitle` |
| `LibrarySearchTests.testExclusionRemovesMatchingRowsAndSelectsFirstRemainingTrack` | `library-list-cases.json`: `LibrarySearchTests.testExclusionRemovesMatchingRowsAndSelectsFirstRemainingTrack` |
| `LibrarySearchTests.testWordsPhrasesCaseAndDiacriticsUseRustMatch` | `library-list-cases.json`: `LibrarySearchTests.testWordsPhrasesCaseAndDiacriticsUseRustMatch` |
| `LibrarySearchTests.testOtherFieldsDoNotFilterLibraryMatches` | `library-list-cases.json`: `LibrarySearchTests.testOtherFieldsDoNotFilterLibraryMatches` |
| `LibrarySearchTests.testNoMatchAndEmptyQueryGiveNoRows` | `library-list-cases.json`: `LibrarySearchTests.testNoMatchAndEmptyQueryGiveNoRows` |
| `LibrarySearchTests.testMessageKeepsNewSixthTrackOutUntilDismissed` | `library-list-cases.json`: `LibrarySearchTests.testMessageKeepsNewSixthTrackOutUntilDismissed` |
| `LibraryStoreTests.testLibraryTrackUsesItemFieldsAndReleaseFallbacks` | `library-track-cases.json`: `track-values-first`, `release-values-when-track-has-none`, `no-artist-and-no-image`, `track-artist-and-release-image` |
| `LibraryStoreTests.testRemoveTrackKeepsOtherReleaseTracksAsSingleTracks` | `library-cases.json`: `remove-track-keeps-other-release-tracks` |
| `LibraryStoreTests.testReleaseAbsorbsSingleTrackAndDuplicateAddsChangeNothing` | `library-cases.json`: `release-absorbs-single-track-and-duplicate-adds` |
| `LibraryStoreTests.testReleaseReplacementKeepsPositionAndRemovesItsSingleTracks` | `library-cases.json`: `release-replacement-keeps-position` |
| `LibraryStoreTests.testAllTracksRemovesDuplicateGUIDsAndKeepsReleaseOrder` | `library-cases.json`: `all-tracks-deduplicate-in-release-order` |
| `LibraryStoreTests.testRemovalOfReleaseSingleTrackAndUnknownIDs` | `library-cases.json`: `remove-release-single-track-and-unknown-ids` |
| `LibraryStoreTests.testStoreCreatesFolderAndReadsMissingInvalidAndValidFiles` | no lib case |
| `LibraryStoreTests.testGenericStoreUsesGivenEmptyValueAndReadsLibraryFormat` | no lib case |
| `LibraryStoreTests.testStoreThrowsWhenParentIsAFile` | no lib case |
| `LibraryStoreTests.testOldLibraryItemsDecodeAndArtistInputsRoundTrip` | `library-cases.json`: `old-library-items-and-artist-inputs-round-trip` |
| `LibraryStoreTests.testStoredReleaseWordBecomesSingleOnLoadAndIsSaved` | `library-cases.json`: `stored-release-word-becomes-single` |
| `LibraryStoreTests.testStoredKindAndCountGiveTheWordAgain` | `library-cases.json`: `stored-kind-and-count-Album`, `stored-kind-and-count-Single` |
| `PlaylistsSectionsTests.testSectionsKeepPersonalCuratorsAndPublicInOrder` | `library-public-cases.json`: `Swift curator details and followed linked playlists` |
| `PlaylistsSectionsTests.testPublicPlaylistsAppearWithoutFollows` | `library-public-cases.json`: `Public playlists without follows and all sorts` |
| `SavedCatalogFilterTests.testLibraryFieldsAndIndependentReleaseRows` | `library-list-cases.json`: `saved filter applies to lists and search but keeps artists`, `search items use parent host kind date and release title` |
| `SavedCatalogFilterTests.testLibrarySearchReturnsMissingTokensWithLimitedMatches` | `library-list-cases.json`: `saved filter applies to lists and search but keeps artists` |
| `SavedCatalogFilterTests.testPublicDataRejectsEarlierFilter` | `library-public-cases.json`: `Catalog filter restarts public data and preserves page parameters` |
| `SearchListRunnerTests.testPublicReadKeepsOneFilterAndRejectsChangedFilter` | `library-public-cases.json`: `Catalog filter restarts public data and preserves page parameters` |

### Gate And Visual Checks

`APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed with exit status 0.
The gate ran 848 tests with no failures and completed the iOS build.
Its last output line was `==> All checks passed`.
The binding revision was `6db8dff` in commit `fd9d012`, and `0dcc4b7` in the commit after it.

The base components guard and `git diff --check` passed.
The shared STE checker ran on Result and reported technical terms and the required text "no lib case".
Those terms retain their technical meanings.

The simulator app build passed with `BUILD SUCCEEDED`.
A new simulator could not start.
It also could not start with unrestricted permissions.
Its namespace log reported `unshare: unshare failed: No space left on device`.
App installation then reported `Unable to lookup in current state: Shutdown`.
The delegate made no screenshot.

The main session then did the visual walk on p3 with the build of commit `a774221`.
The results and screenshot paths are in `docs/reviews/2026-12-10-library-move.md`.
Each agent result passed. The visual criteria stay open for a person.

### Review Corrections

1. The iOS build passed with synchronous `Load` in the initializer. The host tests cannot reach this iOS model.
2. The iOS build passed with the follow list and filter of the last read. The host tests cannot reach this model.
3. `LibraryPresentationTests.testMergeSectionsKeepsCurrentOrderAndEarlierRows` checks the section sequence and ID union.
4. The iOS build passed with `searchMessage` before the action. The host tests cannot reach this view.
5. `PersonalPlaylistsTests.testTrackCodingKeepsLargeInteger` checks a track integer above 2^53.
6. Commit `fd9d012` used cached release and track GUID sets. Lib `0dcc4b7` (api task 015) reads the membership from the stored data and builds no view. The commit after `fd9d012` removes the sets and uses the binding calls again.
7. The iOS build passed with the two cancellation checks. The host tests cannot reach these iOS functions.
8. The gate passed after the unused test helpers were removed.

The main session reported the binding membership cost to the lib owner. Lib `0dcc4b7` corrects it.
