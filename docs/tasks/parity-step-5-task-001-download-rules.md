# Parity Step 5 Task 001: Call The Download Rules Of musicindex-lib

- Owner: musicindex ADR 0117 R-CORE-1 and R-CORE-6, ADR 0121 R-IO-1 and R-IO-2, ADR 0125 and ADR 0126. Rainbrook
  ADR 0044 items 25 to 33.
- Crate: musicindex-lib `0158b91` (on top of `8ae6157`). The lib task is `docs/tasks/api-task-030.md` of
  musicindex-lib. Its §Review gives the accepted differences.
- The orchestrator sent this task on 2026-12-12. Orchestrator choice of 2026-12-12: the rules of the Swift
  `DownloadModel` move to the crate `DownloadModel` too (the pending deletions, the recovery after a restart, the task
  match, the stop filter, the download filter, the progress step and `may_store`).

## Goal

Rainbrook calls the download rules of the binding. The Swift copies of the rules and their mapped tests are deleted
(R-CORE-6). The `URLSession`, its background events, the lock of the delegate, the file system store, the setting
store, `LibraryActions` and the screens stay in Swift.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Download queue and model | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | The binding objects `DownloadQueue` and `DownloadModel` of lib `0158b91` hold the rules. |
| Download platform glue | extend | Rainbrook/DownloadModel.swift | Keep the `URLSession`, the delegate and the main actor. Send each event to the binding model and act on each effect. |
| File store | extend | Rainbrook/Core/DownloadStore.swift | Keep the file system work. Call the binding for the file name, the GUID of a file name and the stored forms. |
| Setting store | extend | Rainbrook/Core/DownloadWhatYouAddSetting.swift | Keep the `UserDefaults` store. Read the key and the default from the binding. |
| Item state | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `LibraryItemState`, `trackItemState`, `releaseItemState` and the word, tap and color role functions. |
| State icon source | extend | Rainbrook/ListControls.swift | The app keeps the icon of each state (musicindex ADR 0126 R-LIBRARY-5). |
| Playback source | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `playbackSource(item:downloaded:)` selects the file or the stream. `RadioPlayer` makes the URL. |

## Files to read

- `git -C ~/build/musicindex-lib show 0158b91:docs/tasks/api-task-030.md` (all), and
  `git -C ~/build/musicindex-lib show 0158b91:ffi/src/download.rs`. Read the lib files only with `git show`.
- The generated binding after step 1: `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift` (search
  `DownloadModel`, `DownloadQueue`, `DownloadEvent`, `DownloadEffect`, `LibraryItemState`, `PlaybackSource`).
- `Rainbrook/Core/DownloadQueue.swift`, `Rainbrook/Core/DownloadStore.swift`,
  `Rainbrook/Core/DownloadWhatYouAddSetting.swift`, `Rainbrook/DownloadModel.swift` and each caller:
  `Rainbrook/BrowserPages.swift`, `Rainbrook/Core/LibraryPresentation.swift`, `Rainbrook/LibraryActions.swift`,
  `Rainbrook/ListControls.swift` (`TrackStateControl`, `LibraryStateIcon`), `Rainbrook/PlaybackSettingsView.swift`,
  `Rainbrook/RadioPlayer.swift`.
- The tests: `Tests/RainbrookCoreTests/DownloadQueueTests.swift`, `DownloadStoreTests.swift`,
  `LibraryItemStateTests.swift`, `CoverStoreTests.swift`, `ListMenuTests.swift`.
- `docs/tasks/parity-step-6-task-001-boost-rules.md`: the same kind of move for the boost rules.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- `scripts/build-musicindex-ffi.sh` line 15 only.
- The Swift files and the tests in §Files to read, and each other file that the compiler names.
- This file: write only the §Result section.

## Do not touch

- Each document except this file. `Package.swift`, `AGENTS.md`.
- `xtool/` and its contents. Do not run `xtool` and do not run `scripts/check.sh`. The operator checks the current
  build in `xtool/Rainbrook.app`. The main session runs the gate and keeps that build.
- The boost files, the player row of task `player-row-task-001` except the state source of item 6 below.

## What to build

1. **The pin.** Set `lib_revision=0158b91` in `scripts/build-musicindex-ffi.sh`. Run
   `scripts/build-musicindex-ffi.sh`. `Vendor/musicindex-ffi/revision` must name `0158b91`.
2. **The model.** `DownloadModel.swift` holds one binding `DownloadModel`. Each Swift entry point sends one
   `DownloadEvent` and runs the returned effects in their sequence:
   - `StartDownload { job }`: make the `URLSession` task. Then send `TaskStarted { track_guid, task_id }` before the
     next event of any kind. This is the app contract of api task 030 §Review item 1.
   - `ResumeTask`, `CancelTask`: find the task by its identifier and resume or cancel it. Act on each `CancelTask`.
   - `DeleteFiles`: delete the files through the file store.
   - `SaveQueue`, `SavePendingDeletions`: write the bytes to `queue.json` and `pending-deletions.json`.
   - `WakeAt { at_ms }`: one timer. A new `WakeAt` replaces the earlier timer. The timer sends `Wake`.
   - The times are `now_ms` of the monotonic clock (`ProcessInfo.processInfo.systemUptime * 1000`, as `UInt64`).
   - The delegate calls `may_store(track_guid, task_id)` before it moves a file. Keep the lock of the delegate.
   - The launch reads the two files and lists the downloaded files, then sends `Launch`. The background session
     gives its tasks, then the model gets `Recovered`.
   - The published state of the screens comes from the queries `track_state`, `release_state`, `can_download`,
     `has_download` and `plays_from_file`.
3. **The file store.** `DownloadStore.swift` keeps the file system work. The file name, the GUID of a file name and
   the stored forms come from the binding. Delete the Swift rules.
4. **The item state.** Delete the Swift `LibraryItemState` rules (state, word, page word, tap, color role) and use the
   binding type and functions. The app keeps the icon (symbol) of each state.
5. **The playback source.** `RadioPlayer` uses `playbackSource(item:downloaded:)` and makes the file URL through the
   file store.
6. **The player row icon.** `TrackStateControl` (task `player-row-task-001`, commit `10cde1b`) and the player row
   icon must get their state from the binding model, the same as a track row. Give the result in §Result.
7. **The tests.** Delete each Swift test that api task 030 §Swift test map moves to a case. Keep each test of the
   file system, the `UserDefaults` store and the icon. For `LibraryItemStateTests`, `CoverStoreTests` and
   `ListMenuTests`, delete only the assertions of rules that the crate owns, and give each deletion in §Result.
8. **The fixture test.** Add a test that reads a stored iPhone `queue.json` and `pending-deletions.json` through the
   binding, writes them again, and compares the JSON values with no loss. Use the old Swift JSON form, with a queued
   job, a running job, a failed job with three tries, and an audio URL with a query. Use example data only.
9. **Stop.** If the binding does not give a value or an operation that a caller needs, stop and report. Do not add a
   Swift rule in its place. Do not change musicindex-lib.

## Acceptance criteria

Mechanical:

1. `Vendor/musicindex-ffi/revision` names `0158b91`, and the script pins `0158b91`.
2. No file in `Rainbrook/` declares a Swift type or function with the name of a moved rule:
   `rg -n "struct (DownloadJob|DownloadQueue)\b|enum (DownloadJobState|LibraryItemState|PlaybackSource)\b" Rainbrook`
   gives no result.
3. `swift build --build-tests` and `swift test` pass. Give the test count before and after. The count falls only by
   the mapped tests, and rises by the fixture test.
4. The fixture test of item 8 passes.
5. Each `StartDownload` effect gets its `TaskStarted` event before the next event. Give the code lines in §Result.

Visual (the main session or the operator, on an iPhone build):

1. A Library track downloads, shows the ring, and plays with no network.
2. A stop and a retry work. **Remove Download** removes the file.
3. The player row icon shows the same state as the track row of the song.

## Report

Write §Result: the changed files, the result of each mechanical criterion, each deleted test and each open point. Do
not commit. Leave each change in the working tree. The main session reads the diff, runs the gate and makes the
commit.

## Result

Implemented on 2026-12-12. No commit was made. No command wrote to `.git`.

### Changed files and components

- `scripts/build-musicindex-ffi.sh`: changed only line 15 to pin `0158b91`.
- `Rainbrook/DownloadModel.swift`: extended the session adapter to use one binding model and its effects.
- `Rainbrook/Core/DownloadStore.swift`: extended the file store to use binding names and stored forms.
- `Rainbrook/Core/DownloadWhatYouAddSetting.swift`: extended the setting store to read the binding key and default.
- `Rainbrook/Core/DownloadQueue.swift`: deleted the Swift rules. Only the icon extension of the binding state remains.
- `Rainbrook/ListControls.swift`: changed the tap, word, and color sources to binding functions.
- `Rainbrook/BrowserPages.swift`: changed the release action to binding functions.
- `Rainbrook/RadioPlayer.swift`: calls the binding playback source and resolves the file through the file store.
- `Tests/RainbrookCoreTests/DownloadQueueTests.swift`: deleted the mapped tests and the file.
- `Tests/RainbrookCoreTests/DownloadStoreTests.swift`: kept platform checks and added the stored-file fixture test.
- `Tests/RainbrookCoreTests/LibraryItemStateTests.swift`: kept the seven icon checks and deleted the rule checks.
- `docs/tasks/parity-step-5-task-001-download-rules.md`: added this result section only.

The build regenerated the ignored files in `Vendor/musicindex-ffi/`: the Swift binding, header, module map, artifact manifest, revision, and three static libraries.
No new base component was added. The binding queue, model, item state, and playback source are reused.

### Mechanical criteria

1. Passed. The script pins `0158b91`. `Vendor/musicindex-ffi/revision` names `0158b91abe9458bb34b71a57ec865adb2b688402`.
2. Passed. The specified `rg` search finds no moved Swift type declaration in `Rainbrook/`.
3. Passed. `swift build --build-tests` and `swift test` pass. The count changed from 668 to 659 tests, with no failures.
   Ten test functions were deleted, and one fixture test was added. Platform test functions remain.
4. Passed. `testStoredIPhoneDownloadFilesRoundTripWithoutLoss` reads and writes the two stored files through the binding.
   It compares JSON values and compares pending deletions as sets. The queue has all three states and the query URL.
5. Passed by code inspection. `Rainbrook/DownloadModel.swift` lines 108 to 113 create and register each task synchronously.
   Line 113 sends `TaskStarted` directly through the locked adapter before the next effect or event.

The delegate holds its lock during `mayStore` and the file move. The same lock protects each model update.
The timer uses one captured monotonic time for its delay. A new `WakeAt` cancels the earlier timer.

The iOS compilation also passed with this command:

```sh
swift build --build-system native --swift-sdk darwin --triple arm64-apple-ios --scratch-path /tmp/rainbrook-download-ios-native -j 2
```

The default build system reported `error: unable to find platform for 'iphoneos'`.
The native build system compiled the app with SDK 27 in an isolated temporary folder.

### Deleted tests and assertions

| File | Deleted test or assertion | Crate coverage |
| --- | --- | --- |
| `DownloadQueueTests.swift` | `testSequenceSkipsBusyReleasesAndLimitsRunningJobs` | Queue cases |
| `DownloadQueueTests.swift` | `testThreeFailuresAndExplicitRetry` | Queue cases |
| `DownloadQueueTests.swift` | `testRateLimitStopsHostAndFileDropsTheStop` | Queue and stored cases |
| `DownloadQueueTests.swift` | `testRecoveryCancellationAndRoundTrip` | Queue cases |
| `DownloadQueueTests.swift` | `testLibraryItemStatePrecedenceAndWords` | Item state cases |
| `DownloadQueueTests.swift` | `testRetryAfterPreservesWholeSecondParsing` | Model cases |
| `DownloadStoreTests.swift` | `testPlaybackSourceAndLibraryJob` | Playback cases |
| `DownloadStoreTests.swift` | Extension assertions in `testStoreMovesSafeFileAndDeletesAcrossExtensions` | File name cases |
| `DownloadStoreTests.swift` | Empty and invalid JSON assertions in `testQueueAndPendingDeletionsPersistenceAndInvalidFiles` | Stored cases |
| `DownloadStoreTests.swift` | Default assertion in `testSettingDefaultsOffAndPersists` | Playback cases |
| `LibraryItemStateTests.swift` | Color, tap, word, and page word assertions in `testSevenStatesGiveSymbolColorTapAndWord` | Item state cases |
| `LibraryItemStateTests.swift` | `testTrackUsesJobThenFileThenLibrary` | Item state cases |
| `LibraryItemStateTests.swift` | `testReleasePrecedenceAndCombinedProgress` | Item state cases |
| `LibraryItemStateTests.swift` | `testProgressBoundsKeepWordsAndReleaseFractionsValid` | Item state cases |

The file store persistence checks remain in `testQueueAndPendingDeletionsPersistence`. The icon checks remain in `testSevenStatesGiveSymbols`.
`CoverStoreTests.swift` and `ListMenuTests.swift` have no assertions of moved download rules. Their tests remain unchanged.

### Player icon and open checks

`TrackStateControl` gets its state from `DownloadModel.state(trackGuid:library:)`, which calls the binding model query.
`PlayerView` uses this same control. Thus the player icon and the track row use the same binding state source.

The iPhone visual checks remain open: download progress, playback without a network, stop, retry, removal, and matching player icons.
The task forbids `xtool` and `scripts/check.sh`, so the main session must run the full gate.
The current `xtool/` build was not changed.

### Main session

- The main session read the full diff.
- Operator choice: `progress` publishes a change only when the item state changes. The binding model keeps a new
  fraction only when the rounded percent changes. Before this correction, each byte callback caused the screens to
  draw again.
- Operator choice: a job URL that is not HTTP gets no task. The adapter sends `TaskStarted` with the id
  `unstarted-TRACK` and then a failed `Completed` event. Before this correction, the adapter used a force unwrap.
- ADR 0044 §Mechanical names the case files of musicindex-lib in place of the deleted Swift tests.
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed: 659 tests, 0 failures, with the xtool iPhone build.
- After the gate, `xtool/Rainbrook.app` was restored to the operator build of e09fc9d.
