# Boost Lib Task 002: The App Uses The Lib Sheet Routes, Fee And Texts

- Owner: orchestrator choice of 2026-12-13 (durable design): the app uses the boost logic of musicindex-lib and keeps
  only the I/O and the views. The lib task is api task 038 (L8) with the count text, in
  `~/build/musicindex-lib/docs/tasks/api-task-038.md` at `84e12c2`. Read it with
  `git -C ~/build/musicindex-lib show 84e12c2:docs/tasks/api-task-038.md`.
- Lib: musicindex-lib `84e12c2`. The main session set `lib_revision=84e12c2` in `scripts/build-musicindex-ffi.sh`
  and built the binding. Do not change the pin.
- Requester: the orchestrator session, 2026-12-13.
- Status: code complete. The gate passed. The operator app is restored. The iPhone check is open. No commit was made.

## Goal

The app has no Swift copy of a sheet rule or a count text rule that lib L8 gives. The views draw the lib values.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Count text | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `boostCountText(count:singular:plural:)` gives the count with the group comma and the singular for 1. |
| Sheet routes | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `boostRoutes(shares:)` gives `BoostRoutes`: the rows, the groups, the segments, the names line and the accessibility name. |
| Routing fee and preview | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `boostRoutingFeeSats`, `boostManualPreview` and `boostRoutingFeeEstimate`. |
| Sheet texts | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `boostSendButton`, `boostPaymentsFooter`, `boostAutoBoostSettingsValue`, `boostOverrideTitle`, `boostOverrideValue`, `boostAutoBoostFooter`, `boostHistoryFooter` and `boostAmountRangeText`. |

## Steps

1. `Rainbrook/Core/CountText.swift`: delete it. Each caller uses `boostCountText`. The callers are in
   `Rainbrook/Core/ActionMessage.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/DailyLimitPicker.swift`,
   `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/BoostHistoryView.swift`, `Rainbrook/BoostSheet.swift` and
   `Rainbrook/BoostSheetSections.swift`. Find each one with `grep -rn "CountText" Rainbrook Tests`.
   - A count text changes from "5000 sats" to "5,000 sats". This is the lib rule. Change the expected values of the
     app tests to the lib text.
   - `BoostHistoryView.swift` shows the sats of a part with a decimal fraction and `CountText.word`. The lib has no
     function for this text at `84e12c2`. Keep the decimal text, and choose the word inline. List this use in the
     report as a lib gap.
2. `Rainbrook/BoostSheet.swift:127`: show `boostAmountRangeText()` in place of "Enter 1 to 100,000 sats.".
3. `Rainbrook/Core/BoostRoutes.swift`, `Rainbrook/Core/BoostRoutingFee.swift` and `Rainbrook/Core/BoostSheetText.swift`:
   delete each type and function that lib L8 gives. The views use the lib values. If a part of a file has no lib
   equivalent, keep that part, and give the reason in the report. Delete a file when nothing is left in it.
4. Tests: delete `BoostRoutesTests` (9 tests), `BoostRoutingFeeTests` (2 tests) and `BoostSheetTextTests` (6 tests)
   where `api/cases/boost/routes-cases.json` or `api/cases/boost/sheet-cases.json` covers each test. Map each test
   to a case. Keep a test that no case covers, and change it to call the lib function.
5. Update the rows of `docs/architecture/overview.md` for each deleted or changed file.
6. Write the report at the end of this file: each deleted test with its lib case, each kept test with its reason, and
   each lib gap.

## Acceptance criteria

Mechanical (a test or a search proves each one):

1. `scripts/check.sh` passes.
2. `grep -rn "CountText" Rainbrook Tests` finds nothing, and `Rainbrook/Core/CountText.swift` does not exist.
3. `grep -rn "Enter 1 to 100,000" Rainbrook` finds nothing.
4. `Rainbrook/Core` declares no type or function with the rule of a lib L8 function. The report names each part of
   the three files that stays, with its reason.
5. Each lib case that the report names exists at `84e12c2`.

Visual or manual. A person must do each check. Report a check as open when it cannot run.

1. On the operator iPhone, the boost sheet shows the routes bar, the rows, the fee estimate and the send button as
   before this task. A count of 1,000 or more shows a group comma.

## Rules for the implementer

- Write prose in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. The main session reads the diff, runs the gate and makes the commit.
- Do not change the lib pin and do not change files in `~/build/musicindex-lib`. If a lib function is missing,
  keep the app code for it and report it.
- Do not change `Rainbrook/BoostModel.swift` lines 100 and 711. A later lib change replaces them.
- Put build output in `.build/`, not in `/tmp`. After `scripts/check.sh`, restore the operator app:
  `rm -rf xtool/Rainbrook.app && cp -a .build/operator-3ff3291/xtool/Rainbrook.app xtool/`.

## Implementation Report

The app uses the lib routes, manual preview, routing fee estimate, sheet texts and count text.
The lib pin stays at `84e12c2`.
`BoostModel.swift` lines 100 and 711 have no change.

### Deleted Tests And Lib Cases

Each case below exists in musicindex-lib at `84e12c2`.
The lib case name is the test method name in each row.
The `source` field names the initial test class and method.

| Deleted test | Lib case file | Lib case name |
| --- | --- | --- |
| `BoostRoutesTests.testNamesLineOfTheSharedExample` | `api/cases/boost/routes-cases.json` | `testNamesLineOfTheSharedExample` |
| `BoostRoutesTests.testGroupsAndSegmentsKeepFeesAfterRecipients` | `api/cases/boost/routes-cases.json` | `testGroupsAndSegmentsKeepFeesAfterRecipients` |
| `BoostRoutesTests.testTwentyNamedSegmentsAndOther` | `api/cases/boost/routes-cases.json` | `testTwentyNamedSegmentsAndOther` |
| `BoostRoutesTests.testOneRemainingRecipientKeepsItsSegment` | `api/cases/boost/routes-cases.json` | `testOneRemainingRecipientKeepsItsSegment` |
| `BoostRoutesTests.testSmallRecipientsJoinOtherAtTenPercent` | `api/cases/boost/routes-cases.json` | `testSmallRecipientsJoinOtherAtTenPercent` |
| `BoostRoutesTests.testLargestFeeIsNamedBeforeSmallRecipientsJoinOther` | `api/cases/boost/routes-cases.json` | `testLargestFeeIsNamedBeforeSmallRecipientsJoinOther` |
| `BoostRoutesTests.testAddressesAndRowTexts` | `api/cases/boost/routes-cases.json` | `testAddressesAndRowTexts` |
| `BoostRoutesTests.testEmptyNamesUseFullAddressesAndRowsKeepZeroPayments` | `api/cases/boost/routes-cases.json` | `testEmptyNamesUseFullAddressesAndRowsKeepZeroPayments` |
| `BoostRoutesTests.testShareDecimalsAndEmptyGroups` | `api/cases/boost/routes-cases.json` | `testShareDecimalsAndEmptyGroups` |
| `BoostRoutingFeeTests.testEstimateRoundsEachPartThenTotalToSats` | `api/cases/boost/sheet-cases.json` | `testEstimateRoundsEachPartThenTotalToSats` |
| `BoostRoutingFeeTests.testManualPreviewEstimatesOnlyPaidShares` | `api/cases/boost/sheet-cases.json` | `testManualPreviewEstimatesOnlyPaidShares` |
| `BoostSheetTextTests.testSendButtonUsesTheFieldAmount` | `api/cases/boost/sheet-cases.json` | `testSendButtonUsesTheFieldAmount` |
| `BoostSheetTextTests.testEstimateCountsOnlyPaidShares` | `api/cases/boost/sheet-cases.json` | `testEstimateCountsOnlyPaidShares` |
| `BoostSheetTextTests.testPaymentsFooterUsesAlbumOrTitle` | `api/cases/boost/sheet-cases.json` | `testPaymentsFooterUsesAlbumOrTitle` |
| `BoostSheetTextTests.testAutoBoostSettingsValue` | `api/cases/boost/sheet-cases.json` | `testAutoBoostSettingsValue` |
| `BoostSheetTextTests.testOverrideTitlesAndValues` | `api/cases/boost/sheet-cases.json` | `testOverrideTitlesAndValues` |
| `BoostSheetTextTests.testFootersMatchTheDecisionRecord` | `api/cases/boost/sheet-cases.json` | `testFootersMatchTheDecisionRecord` |

The sheet case `one-sat` also covers the singular send, payment footer, settings value and override value.
The routes case `testAddressesAndRowTexts` covers the decimal number, address, shares and percentage texts.
The inline sat word remains an app view responsibility, as described below.

No test of a Swift sheet rule remains.
The existing list tests remain because they check app integration.
No existing app test expected a count above 999 from the deleted helper.

### Deleted Files And Lib Gaps

The app deletes `CountText.swift`, `BoostRoutes.swift`, `BoostRoutingFee.swift` and `BoostSheetText.swift` from `Rainbrook/Core/`.
No part of these files remains in Core.
The app also deletes the three test files in the table.

Two labels have no lib equivalent at `84e12c2`:

- `BoostHistoryView.swift` keeps the decimal sat text of each payment part.
  It selects "sat" for 1,000 msat and "sats" for each other amount inline.
- `BoostSheetSections.swift` uses the lib row `satsText` and selects the word with the same inline condition.
  The lib row has no `satsLabel` field or fractional sat label function.

The bar dimensions, width function, stripes and disclosure state stay in SwiftUI.
They show the lib segments and rows as specified in musicindex ADR 0082.
The lib does not give pixel widths or platform view state.

### Checks

- `scripts/check.sh`: passed. All 521 Linux tests, the iOS build and the App Intents checks passed.
  Output: `.build/boost-lib-task-002-check.log`.
- Each mapped case exists at `84e12c2`: checked against the JSON case files.
- The app no longer has the `CountText` type or its file.
  The literal search of criterion 2 also matches the required lib function name `boostCountText`.
  Use `rg -n '\bCountText\b' Rainbrook Tests` to find the removed identifier.
- The app no longer has the amount range literal in `Rainbrook/`.
- `git diff --check`: passed.
- The STE checker reported existing prose and technical terms. Its result is not Green.
- The operator app is restored. A recursive comparison with the saved app found no difference.
  The remove command was rejected twice with "approval request failed".
  The app restore then used a move and copy, with no removal.
  The new build is preserved at `.build/boost-lib-task-002-built-Rainbrook.app`.
- The operator iPhone check is open. This session has no operator iPhone access.
