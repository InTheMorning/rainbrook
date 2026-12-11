# Parity step 2 task 001: The queue and the player screen come from musicindex-lib

- Decision: musicindex ADR 0117 R-CORE-1, R-CORE-6 and R-CORE-9, in `~/build/musicindex/docs/adr/0117-*.md`.
  Rainbrook ADR 0034, ADR 0035, ADR 0022 and ADR 0047 give the behavior. The crate now holds each rule.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/queue-and-player-rainbrook-brief.md`
  at research commit `92ee270`. This task does the brief without the relay part of `TrackInfoModel.swift`.
  Task 002 does the relay part after a lib change.
- Crate: musicindex-lib `ba3536a`. Read `docs/tasks/api-task-025.md` and `docs/tasks/api-task-026.md` in
  `~/build/musicindex-lib`. Their result tables map each Swift test to a lib case or to a reason to keep it.
- The pin of `scripts/build-musicindex-ffi.sh` is `ba3536a` in the working tree. The binding is built. Do not change
  that script.

## Goal

Rainbrook calls the binding for the queue, the end action, the play count and the playback log. It also calls the
binding for the player screen state, the transport values, the play state and the time text. The change deletes the
Swift copy of each rule (R-CORE-6). Swift keeps only the platform parts of the brief, Work item 3.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue, end action, play count, log | reuse | /home/citizen/build/musicindex-lib/ffi/src/player.rs | The crate owns the rules (api task 025). |
| Player screen, transport, play state, time text | reuse | /home/citizen/build/musicindex-lib/ffi/src/player.rs | The crate owns the rules (api task 026). |
| Queue file store | extend | Rainbrook/Core/PlaybackQueue.swift | `PlaybackQueueFileStore` keeps the file I/O. It writes the bytes of `toJson()` and reads with `PlaybackQueue.read(bytes:)`. |
| Log file store | extend | Rainbrook/PlaybackLogStore.swift | It keeps the file I/O and holds the binding `PlaybackLog`. |
| Queue settings store | extend | Rainbrook/Core/QueueSettings.swift | It keeps the `UserDefaults` access and calls `queueEndActionSetting`. |
| Track actions | extend | Rainbrook/Core/TrackActions.swift | `TrackActions` and `ManualBoostTarget` stay in Swift (parity step 6). They move from `Rainbrook/Core/PlayerScreenModel.swift` to this file. |

## Files to read

- The brief, and the two lib task files above.
- `~/build/musicindex-lib/ffi/src/player.rs` at `ba3536a` (`git -C ~/build/musicindex-lib show ba3536a:ffi/src/player.rs`).
  The lib working tree has changes of a different session. Read the lib files only with `git show ba3536a:PATH`.
- The generated Swift names in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`. Search for
  `PlaybackQueue`, `QueueEvent`, `QueueView`, `QueueItem`, `OnDemandPlays`, `PlaybackLog`, `PlaybackState`,
  `TransportSource`, `transport`, `playTime`, `playerScreen`, `sourceName` and `queueEndAction`.
- The Swift files that the section "Files to change" names, and their tests in `Tests/RainbrookCoreTests/`.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- Remove: `Rainbrook/Core/OnDemandPlays.swift`, `Rainbrook/Core/PlayedAudio.swift`, `Rainbrook/Core/PlaybackLog.swift`,
  `Rainbrook/Core/TransportModel.swift`, `Rainbrook/Core/PlaybackState.swift`, `Rainbrook/Core/PlayTimeText.swift`.
- Reduce to the platform parts: `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/QueueSettings.swift`,
  `Rainbrook/Core/PlayerScreenModel.swift` (remove the file after the move of `TrackActions`).
- New: `Rainbrook/Core/TrackActions.swift`.
- Each caller: `Rainbrook/RadioPlayer.swift`, `Rainbrook/TrackInfoModel.swift`, `Rainbrook/BoostModel.swift`,
  `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/PlayerView.swift`, `Rainbrook/RootView.swift`, `Rainbrook/QueueView.swift`,
  `Rainbrook/MoreSheet.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/PlaybackSettingsView.swift`,
  `Rainbrook/PlaybackLogStore.swift`, `Rainbrook/PlaybackLogView.swift`, `Rainbrook/ListControls.swift`,
  `Rainbrook/Core/ItemRow.swift`, `Rainbrook/Core/ChimeSetting.swift`, `Rainbrook/Core/SearchListRunner.swift`,
  `Rainbrook/Core/LibraryPlatform.swift`, `Rainbrook/Core/DownloadStore.swift`, `Rainbrook/Core/LibraryRequests.swift`,
  and each other file that the compiler names.
- Tests in `Tests/RainbrookCoreTests/`: `PlaybackQueueTests.swift`, `QueueSettingsTests.swift`,
  `OnDemandPlaysTests.swift`, `PlayedAudioTests.swift`, `PlaybackLogTests.swift`, `TransportModelTests.swift`,
  `PlayerScreenModelTests.swift`, `PlayTimeTextTests.swift`. Also change each other test file that uses a changed type.
- New fixtures in `Tests/RainbrookCoreTests/Vectors/player/` (see item 8).
- `Rainbrook.xcodeproj/project.pbxproj`: remove the deleted files and add the new files, as for the other Core files.
- This file: write only the result section.

## Do not touch

- The relay part of `Rainbrook/TrackInfoModel.swift`: `handle(_:)`, the `sync` property and each use of it,
  `schedule`, `firePendingApply`, `cancelPendingApplies`, `scheduleValueEnd`, `releaseValueEnd`, `armTimer`,
  `fireDueItems`, `audioClockChanged`, `icyTextChanged`, `alternateStreamStarted` and the Socket.IO path. Change
  `TrackInfoModel.swift` only where it uses a type that this task replaces.
- `Tests/RainbrookCoreTests/BoostBeforeIcyTests.swift` and `JingleReplayTests.swift`, except a change of a replaced
  type name.
- Each document except this file, `Package.swift`, `Vendor/`, `scripts/`, `AGENTS.md` and musicindex-lib.

## What to build

1. **The play state.** Delete the Swift `PlaybackState`. Use the binding enum. Use `playbackStatusText`,
   `playbackCanStop` and `playbackErrorMessage` in place of the Swift properties. A small Swift extension that only
   calls these functions is permitted. It must not contain a rule.
2. **The transport.** Delete `TransportModel`. Use `TransportSource`, `LockCommand`, `MainControl`, `PreviousNext`,
   `SeekRange` and the functions `transportLockCommands`, `transportPreviousNext`, `transportSeekRange`,
   `transportHasWindow` and `transportMainControl`. The skip and the restart constants come from the binding
   functions. If `TransportModel.swift` has a value that the binding does not give, stop and report it.
3. **The time text.** Delete `PlayTimeText`. Use `playTimeText`, `playTimeBehindLive` and `playTimeSpoken`.
4. **The player screen.** Delete the state rules of `PlayerScreenModel`. `PlayerView` and `RootView` use
   `playerScreen(input:)`, `playerSeekRow` and `sourceName(...)`. The app gives `appName: "Rainbrook"`.
5. **The queue.** Delete the Swift `PlaybackQueue` struct, `QueueOrigin`, `IndexedQueueItem` and the Swift
   `QueueItem` struct. Use the binding types.
   - `RadioPlayer` holds one binding `PlaybackQueue` object and a stored `queueView: QueueView`. After each
     `update(event:)`, it sets `queueView = queue.view()` and saves `queue.toJson()` through
     `PlaybackQueueFileStore`. The screens read `queueView`.
   - `previousTrack` and `nextTrack` send `QueueEvent.previous(positionSeconds:)` and
     `QueueEvent.next(endAction:hasStation:)`, and act on the `QueueResult`. `RadioPlayer` keeps only the platform
     steps: the seek, the stop, the station start and the audio start. The end action comes from `QueueSettings`.
   - Keep in Swift (brief Work item 3): `QueueItem.cover` as an extension on the binding `QueueItem`; `withNewID()`
     as an extension that gives a copy with `UUID().uuidString`; and the check of a negative restore index before
     `RestoreUpNext` (the event uses `UInt32`). Add extensions `imageURL: URL?` and `audioURL: URL?` only if callers
     need `URL` values. Add `Identifiable` conformance if a SwiftUI list needs it.
   - `PlaybackQueueFileStore.load` gives `PlaybackQueue.read(bytes:)`, which gives an empty queue for a bad file.
6. **The end action.** Delete the Swift `QueueEndAction` enum. `QueueSettings.endAction` reads the two keys, calls
   `queueEndActionSetting(stored:thenPlayStation:)`, and writes or removes the keys as the result says. A stored
   value of a different type is `Some("")`. The set writes `queueEndActionText(action:)`.
   `PlaybackSettingsView` uses `queueEndActionLabel(action:)`. Keep the two key constants in Swift. They are part of
   the `UserDefaults` access (brief Work item 3). Operator choice (main session, 2026-12-11): the binding of
   `ba3536a` exports no key constant.
7. **The play count and the log.** Delete `OnDemandPlays`, `PlayedAudio` and the Swift `PlaybackLog`. Use the
   binding objects. The app gives each play ID as `UUID().uuidString`. `BoostPlan` uses `PlayMoment` and
   `boostThresholdSeconds(durationSeconds:minimumPlaySeconds:)`. `PlaybackLogStore` holds a binding `PlaybackLog`,
   reads with `PlaybackLog.read(bytes:)` and writes `toJson()`. A log date is
   `Date().timeIntervalSinceReferenceDate`. `PlaybackLogView` uses `text()`.
8. **The update keeps each file (brief Work item 5).**
   - Copy `api/cases/player/queue/iphone-queue.json` and `iphone-queue-no-context-title.json` from lib `ba3536a`
     into `Tests/RainbrookCoreTests/Vectors/player/`. Rainbrook `226681e` wrote them with the Swift encoder of this
     app.
   - Before you delete `PlaybackLog.swift`, write `Tests/RainbrookCoreTests/Vectors/player/playback-log.json` with
     the current `PlaybackLog.encoded()` and three entries with fixed dates and no personal data. Record the command
     in the result section.
   - A new test `PlayerFileTests` reads each fixture through the binding. It compares the complete `QueueView` with
     values in the test, and the entries and `text()` of the log.
9. **The tests.**
   - Delete each Swift test that the tables of lib tasks 025 and 026 map to a lib case.
   - Keep each test that the tables keep in Swift and that tests code that stays in this task: `withNewID`, the two
     identity tests, the negative restore index, the file store with invalid files, and the 7 `TrackActions` tests.
     Change a kept test to the binding types where necessary.
   - `testRestartContextFromUpNextKeepsRemainingItems`: no Swift code stays for it, because the app reaches
     `RepeatContext` only through `Next` at the end of the queue. Delete it, and give this reason in the result.
   - A test that uses a replaced type in a different file: change it to the binding type. Do not delete it.
   - The result gives a table with each Swift test that stays in a changed test file, and its reason.

## Rules for the implementer

- No Swift file keeps a rule of the moved subjects (brief mechanical criterion 2). A Swift wrapper only passes values.
- If a rule cannot move as this file says, or a choice changes the behavior, stop and report it.
- Do not commit. The main session reads the diff, runs the gate and commits.

## Acceptance criteria

Mechanical:

1. `swift test` passes on Linux.
2. `xtool dev build` passes (the iPhone build in Swift 6 language mode).
3. `git grep -nE "struct PlaybackQueue\b|struct PlayedAudio|struct OnDemandPlays|enum PlaybackState|enum PlayTimeText|struct TransportModel|enum QueueEndAction|struct QueueItem\b|struct PlaybackLog\b" Rainbrook`
   gives no line.
4. `PlayerFileTests` reads the two queue fixtures and the log fixture through the binding and gives the same queue
   and log (brief mechanical criterion 3).
5. The result gives the test table of item 9.

Visual: none in this task. The brief lists the human checks on an iPhone.

## Result

The app uses the binding for the queue, end action, play count, log, transport, player screen, playback state and time text.
The two UserDefaults key constants stay in Swift.
The relay logic and the binding build script have no change from this task.
No commit was made.
The initial `git status --short` query used no optional-lock protection.
That query possibly refreshed `.git/index`.
Subsequent Git queries used optional-lock protection.

The queue file store, log file store and settings store were extended.
TrackActions and ManualBoostTarget moved to `Rainbrook/Core/TrackActions.swift`.
No new base component was written.
ReorderRow accepts String identities and UUID identities.
The boost boundary converts the supplied play UUID string to the existing boost UUID type.

The Xcode project uses a synchronized Rainbrook folder and links RainbrookCore through SwiftPM.
It has no entry for an individual Core file.
Thus `project.pbxproj` needs no change for the file removals or the new TrackActions file.

### File Compatibility

The two queue fixtures are byte copies from musicindex-lib `ba3536a`.
PlayerFileTests compares each complete QueueView with explicit expected values.
It also compares all three log entries and the complete log text.

The log fixture used the initial `PlaybackLog.encoded()` before the Swift file was deleted.
A temporary script contained the initial PlaybackLog source and these encoder inputs:

```swift
let log = PlaybackLog(entries: [
    PlaybackLog.Entry(date: Date(timeIntervalSinceReferenceDate: 800000000.25), text: "Play: Example station"),
    PlaybackLog.Entry(date: Date(timeIntervalSinceReferenceDate: 800000061), text: "ICY: Artist - Title"),
    PlaybackLog.Entry(date: Date(timeIntervalSinceReferenceDate: 800000120.5), text: "Stop")
])
try log.encoded().write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
```

The command was:

```sh
swift /tmp/rainbrook-player-log-fixture.swift Tests/RainbrookCoreTests/Vectors/player/playback-log.json
```

### Test Changes

The initial source had 912 test methods.
The changed source has 839 test methods.
The change removes 77 tests and adds four tests.
The mapped lib cases cover the removed rule tests.
The new tests cover three stored files and the negative restore index conversion.

The initial source cannot compile with the new binding without type qualification.
An isolated baseline copy reported `error: ambiguous use of 'PlaybackState'` in PlayerScreenModelTests.
The initial test count is a source count, not a passing test run.

`testRestartContextFromUpNextKeepsRemainingItems` was deleted.
No Swift code stays for it.
The app reaches RepeatContext only through Next at the end of the queue.

`LibraryStoreTests.testQueueItemKeepsPlaybackDataAndGetsANewID` stays without a change.
It checks the platform conversion and UUID creation.
The table lists each test that stays in a changed test file.

| Swift test | Reason |
| --- | --- |
| `AutoBoostHeartTests.testFillFollowsPlayedAudioAndClampsAtBothEnds` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testDefaultAndReleaseOverrideAmounts` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testVoiceOverBeforeAndAfterThreshold` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testUnavailableAutoBoostHasNoFillOrAmountAndUsesExistingReason` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testReduceMotionRoundsDownToQuartersWithoutChangingVoiceOver` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testMarkStaysUntilNextPlayOrNextResult` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testMarkOfResultBeforeNextPlayShowsOnNextPlay` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testMarkStaysAtQueueEndAndNextResultChangesIt` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testMarkClassifiesFailedPaidUnknownAndMixedParts` | The heart and the boost payment checks stay in Swift. |
| `AutoBoostHeartTests.testFullHeartWaitsForBoostMomentAndNextPlayStartsEmpty` | The heart and the boost payment checks stay in Swift. |
| `BoostPlanTests.testDisabledSkips` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testNoTrackSkips` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testNoPayloadSkips` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testPaidBlockSkips` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testOutOfScopeSkipsAfterDisabledCheck` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testPaidSongSkipsOnlyForTheSameDayAndKnownIdentity` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testOverDailyLimitSkipsWithRemainingSats` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testDailyLimitStopsAnOverrideAmount` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testNoLimitPaysEvenWhenSpentTotalIsLarge` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testNoLimitWithZeroAmountDoesNotGiveOverDailyLimit` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testFeeOverOneHundredPercentUsesTheSharesMethod` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testPayGivesThePayloadAndTheParts` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testPlayedSecondsBelowTheMinimumGivesTooShort` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testPlayedSecondsEqualToTheMinimumGivesPay` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testMinimumOfZeroGivesPayForAVeryShortPlay` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testNoPayloadSkipsBeforeTheMinimumPlayTimeCheck` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testRuleOrder` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testManualNoTrackSkips` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testManualNoPayloadSkips` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testManualPaysSharesWhoseTotalIsOverOneHundredPercent` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testManualPayGivesThePayloadAndTheParts` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testManualPaysWhereAutoBoostStopsForThePaidBlockAndTheDailyLimit` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testManualRuleOrder` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testOnDemandDecisionOrderAndOverrideLimit` | The boost payment rules stay in Swift until parity step 6. |
| `BoostPlanTests.testOnDemandSecondPlayAndDailySongRecord` | The boost payment rules stay in Swift until parity step 6. |
| `ChimeSettingTests.testChimeIsEnabledByDefault` | The app controls its connection chime. |
| `ChimeSettingTests.testDisabledChimeIsSaved` | The app controls its connection chime. |
| `ChimeSettingTests.testChimePlaysOnlyWhileConnecting` | The app controls its connection chime. |
| `ChimeSettingTests.testStartPhaseChimePlaysAtOnce` | The app controls its connection chime. |
| `ChimeSettingTests.testPlayedPhaseChimeWaitsThreeSeconds` | The app controls its connection chime. |
| `ChimeSettingTests.testPlayingStateNeverChimes` | The app controls its connection chime. |
| `ChimeSettingTests.testDisabledChimeNeverPlays` | The app controls its connection chime. |
| `ItemRowTests.testRowHeightIsOneConstant` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testRowTextWrapsAtTheAccessibilityTextSizes` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testTheTwoFollowRowsUseOneStackedLayout` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testStateIconsOfAListHaveOneColumn` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testLinkRowsOfAListWithMoreKeepTheIconColumn` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testStateIconOfEachRowOpensTheMoreSheet` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testClearedMessageKeepsItsDownloadsUntilUndoOperates` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testDurationColumnHasTheWidthOfTheLongestDuration` | The app controls the row dimensions and the row layout. |
| `ItemRowTests.testNoSecondRowViewDrawsTheRowParts` | The app controls the row dimensions and the row layout. |
| `PlaybackQueueTests.testWithNewIDKeepsAllOtherFields` | Swift supplies the UUID for each copy. |
| `PlaybackQueueTests.testTwoAddsOfOneSourceHaveDifferentIDs` | Swift supplies different identities for two source copies. |
| `PlaybackQueueTests.testFileStoreRoundTripAndInvalidFiles` | The app owns file access and atomic writes. |
| `PlaybackQueueTests.testNegativeRestoreIndexStartsAtZero` | Swift converts the signed restore index before the binding event with an unsigned index. |
| `PlayerFileTests.testQueueFromSwiftEncoder` | The binding must read the stored bytes of the earlier Swift encoder. |
| `PlayerFileTests.testQueueWithoutContextTitleFromSwiftEncoder` | The binding must read the stored bytes of the earlier Swift encoder. |
| `PlayerFileTests.testLogFromSwiftEncoder` | The binding must read the stored bytes of the earlier Swift encoder. |
| `PlayerScreenModelTests.testRoutesWithNoFundingGiveBoostOnAndSupportLinksOff` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |
| `PlayerScreenModelTests.testFundingWithNoPayableRoutesGivesSupportLinksOnAndBoostOff` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |
| `PlayerScreenModelTests.testTrackChangeChangesBothStatesInOneValue` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |
| `PlayerScreenModelTests.testEndedValueBlockTurnsOffBothButtons` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |
| `PlayerScreenModelTests.testOnDemandPlayWithPayableValueGivesBoostOn` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |
| `PlayerScreenModelTests.testOnDemandPlayWithNoPayableValueGivesBoostOff` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |
| `PlayerScreenModelTests.testNoTrackGivesBothButtonsOff` | TrackActions and ManualBoostTarget stay in Swift until parity step 6. |

### Checks

| Check | Result |
| --- | --- |
| `swift test` | Passed: 839 tests, zero failures. |
| `xtool dev build` | Passed: the iPhone app was built in Swift 6 mode. |
| Removed Swift type search from acceptance criterion 3 | No matching declaration. |
| PlayerFileTests | Passed: the two queues and the log. |
| ADR and document links | Passed. |
| `git diff --check` | Passed. |
| Base component guard | The main session changed the Track actions row to the new path. |

The full `scripts/check.sh` gate remains open.
The task assigns that gate to the primary session.
The shared STE checker examined this Result section and the new comments.
Its remaining findings identify technical terms and table labels.
No new document, document move or broken relative link resulted from this task.
No visual check applies to this task.

### Main session review

- Operator choice: the VoiceOver step of the track seek bar in `PlayerView.swift` stays the literal 15 seconds.
  The delegate used `skipBackwardSeconds()`. The value is the same, but the VoiceOver step is not the HLS skip.
- `AGENTS.md` no longer names the deleted Core models, and it names the subjects that moved.
- An independent review by `gpt-6-astra -e high` found no correctness defect.
- The first `scripts/check.sh` run failed one time test, `NWCClientTests.testRequestWithNoResponseTimesOutAndTheNextPaymentIsSent`
  (1.256 s, limit 1.0 s). This task does not change that file. The test passed alone.
- The second `scripts/check.sh` run passed: 839 tests, zero failures, and the xtool iPhone build.
- The human visual checks of the brief stay open.
