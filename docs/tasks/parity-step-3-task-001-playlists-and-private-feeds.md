# Parity step 3 task 001: Personal playlists and private feeds use musicindex-lib bd7c753

- Decision: musicindex ADR 0117 R-CORE-1 (client logic is in musicindex-lib) and ADR 0121 R-IO-1 and R-IO-2 (the
  crate makes no network call, no identifier and no clock read). Rainbrook ADR 0044 (the Library, with personal
  playlists) and ADR 0045 (a private feed in the Library) keep their behavior.
- Crate: musicindex-lib `bd7c753`, the pin of `scripts/build-musicindex-ffi.sh`. The main session moved the pin and
  built the binding. Read lib files only with `git -C ~/build/musicindex-lib show bd7c753:PATH`.
- Lib design: `docs/tasks/api-task-028.md` at `bd7c753`. Its sections §Result and §Review list each difference from
  Swift. The brief is `~/build/musicindex-research/research_notes/client-apps/playlists-private-feeds-lib-brief.md`.
- Orchestrator choice on 2026-12-11: these differences from Swift are accepted. Do not add Swift code to hide them.
  - A hexadecimal split, for example `0x1.8p2`, gives no value in the crate.
  - A playlist identifier is text. The two letter cases of one UUID are not equal.
  - A URL with a backslash after the host gives a request in the crate.
  - The playlist sort uses the `order_key` of the crate.

## Goal

The app gets the personal playlist rules, the playlist sections and the private feed rules from the binding. The
Swift copies of these rules are deleted, with the tests that the crate cases cover. The app keeps only platform work.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Playlist model | reuse | /home/citizen/build/musicindex-lib/api/src/library/playlists.rs | `PlaylistsModel` owns the playlist actions, the stored form and the restore. |
| Private feed rules | reuse | /home/citizen/build/musicindex-lib/api/src/library/private_feed.rs | The fetch step, the release, the refresh, the rows and the value play. |
| Library model | reuse | /home/citizen/build/musicindex-lib/api/src/library/mod.rs | `AddPrivateFeed`, `ApplyPrivateFeed` and `LibraryView.private_feeds`. |
| Playlist app model | extend | Rainbrook/PersonalPlaylistsModel.swift | It holds a `PlaylistsModel` and writes `playlists.json` on `SavePlaylists`. |
| Library app model | extend | Rainbrook/LibraryModel.swift | It sends the private feed events and runs the fetch steps. |
| Private feed HTTP adapter | reuse | Rainbrook/URLSessionPrivateFeedHTTP.swift | The HTTP call and the HTTPS redirect policy stay in Swift. |

## Files to read

- `docs/tasks/api-task-028.md` at `bd7c753`, and the brief above.
- The binding: `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`. Search it for `PlaylistsModel`,
  `PlaylistsEvent`, `PlaylistsEffect`, `PlaylistsView`, `PlaylistsSnapshot`, `playlistsSections`,
  `playlistsSectionTitle`, `AddPrivateFeed`, `ApplyPrivateFeed`, `privateFeeds`, `PrivateFeedStep`,
  `privateFeedAdd`, `privateFeedRefresh`, `privateFeedFinish`, `privateFeedErrorText`, `privateFeedAlertTitle`,
  `privateFeedRowMark`, `privateReleaseRow`, `privateTrackRow`, `privateValuePlay` and `privateValuePayload`.
- The case files of the crate: `api/cases/library/` at `bd7c753` (the playlist cases and the private feed cases).
- The Swift rules to delete: `Rainbrook/Core/PersonalPlaylists.swift`, `PlaylistsSections.swift`,
  `PrivateFeedLibrary.swift`, `PrivateFeedFetch.swift` and `PrivateFeedText.swift`, and `personalPlaylistRows` in
  `Rainbrook/Core/LibraryPresentation.swift`.
- The callers: `Rainbrook/PersonalPlaylistsModel.swift`, `PersonalPlaylistPage.swift`, `PlaylistsView.swift`,
  `PlaylistSheets.swift`, `LibraryModel.swift`, `LibraryView.swift`, `PrivateFeedSheet.swift`, `MoreSheet.swift`,
  `ListControls.swift`, `BoostModel.swift`, `URLSessionPrivateFeedHTTP.swift`, `Core/ActionMessage.swift`,
  `Core/MusicIndexAPI.swift` and `Core/LibraryPresentation.swift`.
- The tests: `PersonalPlaylistsTests`, `PlaylistsSectionsTests`, `PrivateFeedFetchTests`, `PrivateFeedLibraryTests`,
  `UndoPillsTests`, `SavedCatalogFilterTests`, `TrackValuePlayTests` and `PlayerScreenModelTests`.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- The callers above, and each other file that the compiler names.
- Delete the Swift rule files above, or keep only the parts that step 3 names.
- The tests above, and new Core test files.
- `Tests/RainbrookCoreTests/Vectors/playlists/` (new) for the fixtures of step 1.
- This file: write only the result section.

## Do not touch

- `Vendor/`, `scripts/`, `Package.swift`, musicindex-lib, `AGENTS.md` and each document except this file.
- The station code, the Live tab code and `TrackInfoModel`.

## What to build

1. **The fixtures first.** Before you delete a Swift rule, use the current Swift code to write two fixture files
   with example data and no personal data:
   - `playlists.json` with two playlists, one with three entries, in the form that `PersonalPlaylistsModel` writes.
   - `library.json` with one private release that has the private source and the value blocks, in the form that
     the Library store writes.
   Put them in `Tests/RainbrookCoreTests/Vectors/playlists/`. Record in the result section how you made them.
2. **Call the binding.**
   - `PersonalPlaylistsModel` holds one `PlaylistsModel`. It sends `PlaylistsEvent` values with the identifiers and
     the time from the app. On `PlaylistsEffect.savePlaylists` it writes the bytes to `playlists.json`. It reads the
     file at start. The undo pill uses `snapshot` and `restore`.
   - The playlist screens use `PlaylistsView`, `playlistsSections` and `playlistsSectionTitle`.
   - `LibraryModel` adds a private feed with `LibraryEvent.addPrivateFeed` and refreshes it with
     `applyPrivateFeed`. The fetch uses `privateFeedAdd` or `privateFeedRefresh`, then the app does the GET of
     `PrivateFeedStep` `request` through `PrivateFeedHTTP`, then `privateFeedFinish`. A `done` step needs no GET.
   - The private feed rows use `privateFeedRowMark`, `privateReleaseRow` and `privateTrackRow`. The error and alert
     texts use `privateFeedErrorText` and `privateFeedAlertTitle`.
   - `BoostModel` and the player use `privateValuePlay` and `privateValuePayload`.
3. **Keep in Swift.** These parts are platform work:
   - The HTTP call and the HTTPS redirect policy (`PrivateFeedHTTP` and its URLSession adapter).
   - The file store of `playlists.json` and `library.json`.
   - The identifiers and the clock.
   - The download check and start.
   - The refresh loop and its cancellation.
   - The undo pill, and the payment and boost code.
   - The sheet labels of `PrivateFeedText` (`addRow`, `sheetTitle`, `urlLabel`, `add` and `copyURL`).
4. **Delete.** Delete each Swift rule that the binding now gives. Delete each test that only checks such a rule,
   because the crate cases cover it. Keep or change a test that checks app work of step 3.
5. **The stored file test.** A Core test reads the two fixtures of step 1 through the binding. It asserts the
   playlist names, the entry count and sequence, the `created` values, the private release title, the private
   source URL and the value blocks. It writes them again and asserts the same JSON value.
6. If a rule cannot move as this file says, stop and report it. If a change makes a difference from Swift that
   api task 028 does not name, also stop and report it. Write no Swift copy of a crate rule (musicindex ADR 0117 R-CORE-1).

## Rules for the implementer

- Do not commit. Leave the change in the working tree. The main session reads the diff, runs the gate and commits.
- Do not change the binding or the pin.

## Acceptance criteria

Mechanical:

1. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes, with the xtool iPhone build in Swift 6 language mode.
2. The test of step 5 passes with the fixtures of step 1.
3. `git grep -n "struct PersonalPlaylists\b\|enum PlaylistsSections\|PrivateFeedFetcher\|enum PrivateFeedLibrary" Rainbrook`
   gives no line.

Visual (open, for a person on an iPhone):

1. Make a playlist, add two tracks, move one, remove one, and tap **Undo**. The playlist shows the earlier entries.
2. Add a private feed by its URL. Its release shows in the Library with the private mark. A refresh keeps it.
3. Play a track of a private release with a value block. The boost sheet shows the split of the feed.

## Result

Implemented without a commit. The binding and the pin have no change from the start of this task.

Extended components:

- `PersonalPlaylistsModel` holds one binding `PlaylistsModel`, sends events and writes each `savePlaylists` effect.
  The app supplies the identifiers and Unix time. Undo keeps a binding snapshot and calls `restore`.
  If a write fails, the app reloads the saved file and shows the existing error.
- `LibraryModel` sends `addPrivateFeed` and `applyPrivateFeed`. It uses the binding fetch steps and `privateFeeds` view.
  The app keeps the download check, identifiers, clock, refresh loop, cancellation and stale response check.
- The playlist screens use the binding view, sections and section titles. Playlist identifiers stay as text in navigation and undo.
- `ListOrder` and `LibraryListSections` can show letter headings without changing the row sequence from the crate.
- The private rows and alerts call the binding text functions. `BoostModel` calls `privateValuePayload`.
  The payment integration test also calls `privateValuePlay`.

New component:

- `PrivateFeedHTTPRunner` does the HTTP call from a binding step through the existing `PrivateFeedHTTP` protocol.
  It forwards the response to `privateFeedFinish`. A `done` step makes no HTTP call.

The Swift playlist rules, private release builder, refresh rules, value rules, row text and fetch decisions are deleted.
The tests that checked only those rules are deleted. App tests keep the file store, HTTP adapter, payment record and undo checks.
The HTTP call, redirect policy, file stores, sheet labels, clipboard access, payment code and undo pill stay in Swift.
A small source decoder reads only the stored feed URL for the clipboard. It does not write or change the source.

### Fixtures

Before deleting the Swift rules, a temporary `testGenerateParityFixtures` method used the current Swift code.
It passed through `swift test --filter PersonalPlaylistsTests/testGenerateParityFixtures`.
The method used example data and wrote these files:

- `Tests/RainbrookCoreTests/Vectors/playlists/playlists.json`: `PersonalPlaylists.create` made two playlists.
  `PersonalPlaylistStore.write` used the Swift encoder. The first playlist has three entries.
  The creation dates include a fractional second.
- `Tests/RainbrookCoreTests/Vectors/playlists/library.json`: `LibraryRelease(privateFeed:source:)` made one private release.
  The Library model produced the bytes, and `JSONFileStore.writeBytes` wrote them.
  The release has its source and channel value blocks.

The temporary method is deleted. `PlaylistMigrationFixtureTests` reads the two files through the binding and writes them again.
It checks the names, entry sequence, creation dates, release title, source URL and value blocks.
Each saved file has the same JSON value as its fixture.
The earlier Library fixture test compares source JSON values, because equivalent date numbers can have different text forms.

### Checks

- `GIT_OPTIONAL_LOCKS=0 APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`: passed.
  Output: `==> All checks passed`.
- The gate used the existing binding at `bd7c753`. It did not regenerate the binding.
- The Core suite reported 800 tests with zero failures.
- xtool compiled the iPhone app in Swift 6 language mode.
- The required `git grep` command returned no line.
- `git diff --check`: passed.
- The stored file tests passed, with the fractional creation date and private value blocks.
- The iPhone visual checks remain open.

No commit or push was made. No command changed the `.git` folder.


### Main session review

- `LibraryModel.addPrivateFeed` made the key of the new release with `"private:" + id`. That is a copy of the crate
  rule in `add_private_feed`. The main session changed it: the model now gives the key of the private feed that was
  not in `LibraryView.privateFeeds` before the event.
- `LibrarySource` reads only the stored feed URL of a track for **Copy RSS URL**. A playlist entry can keep a private
  track after its release leaves the Library, so a lookup in `privateFeeds` does not replace it.
- Open: `BoostModel`, `TrackInfoModel`, `MusicIndexAPI` and `PlaybackQueue` still examine the `private:` prefix of a
  key. That code was there before this task. A later step can give that check from the crate.
- The main session ran the gate: 800 tests and 0 failures, with the xtool iPhone build.
