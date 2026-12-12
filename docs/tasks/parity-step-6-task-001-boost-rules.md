# Parity step 6 task 001: The boost rules come from musicindex-lib

- Decision: musicindex ADR 0117 R-CORE-1, R-CORE-6 and R-CORE-9, in `~/build/musicindex/docs/adr/0117-*.md`.
  Rainbrook ADR 0047, ADR 0038, ADR 0039 and ADR 0024 give the behavior. The crate now holds each rule.
- Crate: musicindex-lib `b166600` (on top of `b688ce0`). Read `docs/tasks/api-task-029.md` in
  `~/build/musicindex-lib`. Its §Swift Test Map maps each Swift test to a lib case or to a reason to keep it. Its
  §Review gives the accepted differences from the Swift code.
- The orchestrator sent this task on 2026-12-12 as parity step 6 slice 1.

## Goal

Rainbrook calls the binding for the auto-boost trigger, the pairing, the heart, the heart mark and the plan. It
also calls the binding for the split, the overrides, the daily limit, the daily song record and the status texts. The change deletes the Swift copy of
each rule (R-CORE-6). Swift keeps the stores, the wallet, the payer, the history, the screens and the `BoostModel`
glue.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Boost rules binding | reuse | /home/citizen/build/musicindex-lib/ffi/src/boost.rs | The crate owns the rules (api task 029). |
| Relay binding records | reuse | /home/citizen/build/musicindex-lib/ffi/src/relay.rs | `RelayTrackDisplay`, `RelayValuePayload` and `RelayValueDestination`. |
| Override store | extend | Rainbrook/Core/BoostOverride.swift | It keeps the `UserDefaults` JSON form and calls `boostSetOverride`, `boostValidOverrides` and `boostOverrideAmount`. |
| Limit store | extend | Rainbrook/Core/SpendingLimit.swift | It keeps the `UserDefaults` access and calls `storedDailySats` and `spendingLimitFromStored`. |
| Song record file store | extend | Rainbrook/Core/DailySongRecord.swift | It keeps the file I/O and holds the binding `DailySongRecord`. |
| Payer | extend | Rainbrook/Core/BoostPayer.swift | It keeps the payment and the part results. It gives the binding `BoostResult` counts. |
| Boost model glue | extend | Rainbrook/BoostModel.swift | It drives the binding objects with the clock, the stores and the play identifiers. |
| Track actions | extend | Rainbrook/Core/TrackActions.swift | `TrackActions` stays. The Swift `ManualBoostTarget` goes. Use the binding enum. |

## Files to read

- `~/build/musicindex-lib/docs/tasks/api-task-029.md` (all), and `ffi/src/boost.rs` at `b166600`
  (`git -C ~/build/musicindex-lib show b166600:ffi/src/boost.rs`). Read the lib files only with `git show`.
- The generated Swift names in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift` after the build of step 1.
- The Swift files of §Files to change and their tests in `Tests/RainbrookCoreTests/`.
- `docs/adr/0047-boosts.md` §The signals and §Where auto-boost applies.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- `scripts/build-musicindex-ffi.sh` line 15: `lib_revision=b166600`. Then run `scripts/build-musicindex-ffi.sh`.
  Commit the regenerated files in `Vendor/musicindex-ffi/` that the script writes.
- Remove: `Rainbrook/Core/BoostTrigger.swift`, `Rainbrook/Core/AutoBoostHeart.swift`,
  `Rainbrook/Core/AutoBoostLine.swift`, `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/BoostSplit.swift`,
  `Rainbrook/Core/BoostPairing.swift`, `Rainbrook/Core/BoostStatusText.swift`.
- Reduce to the platform parts: `Rainbrook/Core/BoostOverride.swift`, `Rainbrook/Core/SpendingLimit.swift`,
  `Rainbrook/Core/DailySongRecord.swift`, `Rainbrook/Core/BoostPayer.swift` (only the result counts),
  `Rainbrook/Core/TrackActions.swift` (only `ManualBoostTarget`).
- Each caller: `Rainbrook/BoostModel.swift`, `Rainbrook/TrackInfoModel.swift`, `Rainbrook/PlayerView.swift`,
  `Rainbrook/BoostSheet.swift`, `Rainbrook/BoostSheetSections.swift`, `Rainbrook/BoostOverrideSheet.swift`,
  `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/DailyLimitPicker.swift`, `Rainbrook/BrowserPages.swift`,
  `Rainbrook/Core/BoostRoutingFee.swift`, `Rainbrook/Core/BoostSheetText.swift`, and each other file that the
  compiler names.
- Tests in `Tests/RainbrookCoreTests/`: the files of api task 029 §Swift Tests, and each other test file that uses a
  changed type (for example `BoostPayerTests.swift`, `PrivateFeedLibraryTests.swift`).
- `Rainbrook.xcodeproj/project.pbxproj`: remove the deleted files, as for the other Core files.
- This file: write only the §Result section.

## Do not touch

- Each document except this file, `Package.swift`, `AGENTS.md` and musicindex-lib.
- The wallet, the NWC client, `BoostHistory`, `BoostRecord`, `BoostRoutes` and the screens, except a change of a
  replaced type name.

## What to build

1. **The trigger.** `BoostModel` holds one binding `BoostTrigger`. It gives each ICY text or Socket.IO song key to
   `receiveText(text:track:time:)`, each selected track to `selectedTrack`, and calls `endSession()`. The time is
   the same clock value that the Swift code gives now. The station heart of `530cfdb`
   (`stationAutoBoostHeart`, `heartPlayID`, `candidateChanged`) uses `running()` and
   `boostRunningPlayedSeconds(running:time:)`. The candidate `id` is the heart mark play identifier.
2. **The heart and the line.** Use `autoBoostHeart(...)`, `autoBoostLineBefore(...)` and `autoBoostLineAfter(...)`,
   and the binding `AutoBoostAmount`. `AutoBoostHeartMark` is the binding object. `boostResultFailed(result:)`
   replaces the Swift `failed` value.
3. **The status texts.** Use `boostStatusText`, `boostRetryText`, `boostSkipText` and `boostNoWalletText`. The payer
   gives a binding `BoostResult` with the five counts. The part results and the history stay in Swift.
4. **The split and the plan.** Use `boostShares`, `boostParts`, `boostDecide`, `boostDecideOnDemand` and
   `boostDecideManual`, with the binding `BoostDecision`, `BoostSkipReason` and `ManualBoostTarget`. The payer pays
   each binding `BoostPart` as the Swift part now. A node part pays millisats. A lightning address part pays full
   sats.
5. **The overrides.** The store keeps its `UserDefaults` key and JSON form, and the cleanup of a stored artist
   override (test `testStoredArtistOverrideIsDeletedWithoutLosingOtherOverrides` stays). It converts the stored list
   to the binding `BoostOverride` list. `set` calls `boostSetOverride` and stores the result when it is not nil. The
   read calls `boostValidOverrides`. The amount calls `boostOverrideAmount`. The station identifier is
   `uuid.uuidString`. `boostAmountRange()` replaces the Swift range where a rule reads it. The settings screen can
   keep `BoostSettings.amountRange` if it is equal.
6. **The daily limit.** Use the binding `DailyLimit`, `SpendingLimit`, `spendingLimitRemaining`,
   `spendingLimitPermits`, `spendingLimitRecording`, `dailyLimitConstants()` and `dayKey(year:month:day:)`. The app
   gives the three numbers from its local calendar. `SpendingLimitStore` keeps its keys. It calls
   `storedDailySats(stored:)` and `spendingLimitFromStored(...)`. Give `nil` only for a missing key. Give `0` for a
   stored value that is not an integer (api task 029 §Review).
7. **The daily song record.** The file store holds a binding `DailySongRecord`. It reads with
   `DailySongRecord.read(bytes:)` and writes `write()`. A file that the old Swift code wrote must stay readable. Add a
   test that reads a fixture in the old Swift JSON form through the binding.
8. **The pairing.** `TrackInfoModel` (or the current owner) holds one binding `BoostPairing` and calls the same
   operations in the same sequence as now.
9. **The tests.**
   - Delete each Swift test that api task 029 §Swift Test Map maps to a lib case. Delete a test file when no test
     stays in it.
   - Keep each test that the map keeps in Swift.
   - Keep each test of a Swift store, the payer and the history. Change only the type names.
   - Do not write a new Swift test of a rule that the crate owns.
10. **No new rule in Swift.** A small Swift extension that only calls a binding function is permitted. If the binding
    does not give a value that a caller needs, stop and report it. Do not write the rule in Swift.

## Acceptance criteria

Mechanical:

1. `scripts/build-musicindex-ffi.sh` pins `8ae6157` (on top of `b166600`, with `boost_pairing_capacity()`), and the
   vendored binding is the build of that commit.
2. No file in `Rainbrook/` declares a type or a function with the name of a deleted Swift rule:
   `rg -n "struct (BoostTrigger|AutoBoostHeart|AutoBoostHeartMark|AutoBoostLine|BoostPlan|BoostSplit|BoostPairing|BoostStatusText|DailyLimit|SpendingLimit)\b|enum (BoostDecision|BoostSkipReason|ManualBoostTarget|AutoBoostAmount)\b" Rainbrook`
   gives no result.
3. `swift build` and `swift test` pass. The test count falls only by the tests that the map moves to the crate.
4. The fixture test of item 7 passes.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

Visual (the main session or the operator, on an iPhone build):

1. The heart of an on-demand track and of a station candidate fills as before.
2. A manual boost and an auto-boost give the same status text as before.

## Report

Write §Result: the changed files, the result of each mechanical criterion, the test count before and after, and
each difference from the Swift code that you found. Do not commit. Leave each change in the working tree. The main
session reads the diff and makes the commit.

## Result

The first delegate run stopped at item 10: the binding at `b166600` did not give the pairing capacity. The
orchestrator chose option A: musicindex-lib `8ae6157` exports `boostPairingCapacity()`. The main session then
finished the task. These results come from the main session:

- The script pins `8ae6157`. The vendored binding is the build of
  `8ae6157db70290a71509f71bb17b78b6663f7c39`.
- `TrackInfoModel` gives `Int(boostPairingCapacity())` to `RelayClientRunner` as its replay count.
- The declaration search of criterion 2 gives no result.
- `swift test` passes 668 tests. Before the change, it passed 810 tests. The 143 mapped tests moved to the case files
  in `api/cases/boost/` of musicindex-lib. The new fixture test adds 1.
- `DailySongRecordTests.testFileStoreReadsTheOldSwiftJSONForm` reads the old Swift JSON form through the binding.
- `BoostOverrideTests` reads the old `UserDefaults` JSON form of the overrides.
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes, with the iPhone build.
- ADR 0024, ADR 0026 and ADR 0047 name the lib case files in place of the deleted Swift tests.

Open: the two visual criteria on an iPhone build.
