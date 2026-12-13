# Boost Lib Task 001: The App Uses The Lib Boost Types

- Owner: orchestrator choice of 2026-12-13 (durable design): the app uses the boost logic of musicindex-lib and keeps
  only the I/O. The lib tasks are api task 033 (L3, the boost record), api task 034 (L4, the Lightning address and
  BOLT11 steps), api task 035 (the settings) and api task 036 (L5, the payer), in `~/build/musicindex-lib/docs/tasks/`.
  Rainbrook ADR 0023 and ADR 0047 give the boost rules. They do not change.
- Lib: part 1 used musicindex-lib `c0f36ff`. Part 2 uses `abb531e` (lib api task 039, L6). The main session set
  `lib_revision=abb531e` in `scripts/build-musicindex-ffi.sh` and built the binding. Do not change the pin.
- Requester: the orchestrator session, 2026-12-13.
- Status: parts 1 and 2 are implemented. The iPhone checks are open.

## Goal

The app has no Swift copy of a boost rule that the lib gives. The app does the HTTPS requests, the NWC session,
the `UserDefaults` reads and writes, the spending record and the history file. Each other boost rule comes from the
binding. Commit `36aee80` added private type aliases, because the lib and the app had types with the same names.
This task deletes those aliases.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Boost record and TLV records | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `BoostSender`, `BoostContext`, `BoostAction`, `boostRecordJson` and `boostTlvRecords` of lib L3. |
| Lightning address and BOLT11 steps | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | The `lightningAddress…` functions and `bolt11AmountMsat` of lib L4. |
| Payer step function and part results | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `BoostPayer`, its effects, its inputs, `BoostPartResult`, `BoostRetryPayment` and `boostResultSummary` of lib L5. |
| Settings parse | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `boostParseAmount` and `boostParseMinimumPlaySeconds` of lib task 035. |
| Wallet call | reuse | Rainbrook/Core/NWCClient.swift | The NWC session stays app I/O. |
| Settings store | extend | Rainbrook/Core/BoostSettings.swift | Keeps the `UserDefaults` reads and writes. Gives the lib `BoostSender` from the stored values. |
| Boost history store | extend | Rainbrook/Core/BoostHistory.swift | Keeps the history file. Stores the lib part results (D1). |
| Payer effect runner | extend | Rainbrook/Core/BoostPayer.swift | Keeps only the I/O: it runs each `fetch` and `pay` effect of the lib payer and gives the result back. |
| Routing fee estimate | reuse | Rainbrook/Core/BoostRoutingFee.swift | The lib at `c0f36ff` has no routing fee function. It stays. |

## Decisions

- D1, orchestrator choice of 2026-12-13: the lib does task L6 (the history file form) next. The lib part result
  types have no `Codable` form at `c0f36ff`. Thus this task changes no type of the history store.
  - `Rainbrook/Core/BoostHistory.swift` keeps its `BoostFailure`, `BoostRetryPayment`, `BoostPartResult` and their
    `Codable` rules. Do not write a new `Codable` copy of the lib types.
  - Each file that imports `MusicIndexFFI` and uses a history type keeps a private type alias of that history type.
    Delete the alias when the history store moves to lib L6.
  - The history store gives two conversions: from a lib `BoostPartResult` to a history part, and from a history part
    to a lib `BoostPartResult`. The payer runner uses the first after `finished`. A retry uses the second before
    `BoostPayer.retry(parts:)`. Delete the two conversions when the history store moves to lib L6.

## Steps

1. `BoostRecord.swift`: delete the Swift `BoostSender`, `BoostAction`, `BoostContext`, `BoostRecord.json` and
   `BoostRecord.tlvRecords`. Callers use the lib functions. `BoostSettings` gives a lib `BoostSender` from the stored
   values. The lib cuts the message and the names (`boostCutMessage`, `boostCutName`).

   The Swift initializer made blank texts nil: give the lib the same values, and use a lib function if the lib gives this rule.
2. `LightningAddress.swift` and `Bolt11.swift`: delete each function that the lib L4 gives. Keep only the HTTPS
   request code, if the payer runner needs it.
3. `BoostPayer.swift`: replace the Swift payer with a runner of the lib `BoostPayer`. The runner calls `start` for a
   new boost or a retry. It runs each effect (`fetch` with the HTTPS client, `pay` with `NWCClient`). It gives the result
   back with `step` (`fetched`, `fetchFailed`, `walletAnswered` or `walletFailed`), and it stops at `finished`.

   Read the exact method names in the binding. `BoostModel.swift` calls the runner for a new boost and for a retry.
4. `BoostHistory.swift`: add the two conversions of D1. Make no other change to the history types.
5. `BoostSettings.swift`: delete `parseAmount` and `parseMinimumPlaySeconds`. `BoostSheet.swift` and
   `BoostOverrideSheet.swift` call `boostParseAmount`. Convert `Int64` to `Int` at the call.
6. Delete the private type aliases of `36aee80` for `BoostSender`, `BoostContext` and `BoostAction`. Keep an alias
   of a history type only where D1 permits it.
7. Tests: delete each test function that a lib case file covers. Keep each test of app I/O.
   - `Bolt11Tests` (13 tests) and `LightningAddressTests` (40 tests): `api/cases/boost/lightning-address-cases.json`
     has a case with the name of each test. Delete a test only when its case exists.
   - `BoostPayerTests` (30 tests): `api/cases/boost/payer-cases.json` has a case with the name of each test. Delete
     them. Add tests of the runner with a fake HTTPS client and a fake wallet: one new boost, one retry, one fetch
     failure and one wallet failure.
   - `BoostRecordTests` (19 tests): `api/cases/boost/record-cases.json` uses other case names. Map each test to a
     case. Delete a test only when a case covers it. Report each test that has no case.
   - `BoostSettingsTests` (24 tests): delete the parse tests that `settings-cases.json` covers. Keep the
     `UserDefaults` tests.
   - `BoostHistoryTests`: keep the file tests and the legacy JSON tests. They must pass without a change of their
     expected values.
8. Update the rows of `docs/architecture/overview.md` for each deleted or changed file.

## Acceptance criteria

Mechanical (a test or a search proves each one):

1. `scripts/check.sh` passes.
2. `grep -rn "typealias Boost" Rainbrook Tests` finds only aliases of `BoostPartResult`, `BoostRetryPayment` and
   `BoostFailure` (D1).
3. `Rainbrook/Core` declares no type named `BoostSender`, `BoostContext` or `BoostAction`, and no function named
   `parseAmount`, `parseMinimumPlaySeconds` or `amountMsat`.
4. The runner tests of step 7 pass with a fake HTTPS client and a fake wallet.
5. A test converts a history part to a lib part and back, and gets the same history part. It does this for a sent
   part, a failed keysend part with a retry and a failed Lightning address part with a retry.
6. The `BoostHistoryTests` legacy JSON tests pass with their expected values of `36aee80`.
7. The report lists each deleted test with the lib case that covers it, and each kept test with its reason.

Visual or manual. A person must do each check. Report a check as open when it cannot run.

1. Do one manual boost of a keysend split and one of a Lightning address split on the operator iPhone with a
   wallet. Each boost gives the same status text and history entry as before this task.
2. A history file of the version before this task opens with each entry and its result line.

## Part 2: The history store

Owner: D1, and the orchestrator choice of 2026-12-13 after the gate of lib `abb531e` (L6) and `42504d7` (two record
cases). Lib api task 039 gives the history form and its rules. Read `~/build/musicindex-lib/docs/tasks/api-task-039.md`
at `abb531e` (`git -C ~/build/musicindex-lib show abb531e:docs/tasks/api-task-039.md`).

The binding at `abb531e` declares `BoostHistoryEntry`, `BoostEntryKind`, `BoostEntryResult` and
`BoostStoredHistory`. The app declares types with the same names. Thus the app does not compile before this part.

### Base components of part 2

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| History entry, list rules, file form and texts | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `BoostHistoryEntry`, `boostHistoryAdd`, `boostHistoryUpdate`, `boostReadHistory`, `boostWriteHistory`, the `boostEntry…` functions and the `boostHistory…` texts of lib L6. |
| History file store | extend | Rainbrook/Core/BoostHistory.swift | `BoostHistoryFileStore` keeps the file, the folder and the atomic write. It calls the lib read and write. |

### Steps of part 2

1. `Rainbrook/Core/BoostHistory.swift`: delete the app types `BoostPaymentResult`, `BoostFailure`,
   `BoostRetryPayment`, `BoostPaymentPath`, `BoostPartResult`, `BoostEntryResult`, `BoostHistoryEntry`,
   `BoostHistory` and `BoostHistoryText`, their `Codable` code, and the two conversions of part 1. Keep only the I/O:
   the `BoostHistoryStoring` protocol and `BoostHistoryFileStore`. The store holds `[BoostHistoryEntry]` of the lib.
2. The store reads the file bytes with `boostReadHistory`. If `rewrite` is true, it writes the history again at once.
   It adds and updates with `boostHistoryAdd` and `boostHistoryUpdate`. It writes with `boostWriteHistory`. If the
   write gives nil, the store keeps the old file and logs the error. A missing file gives an empty history.
3. The app gives the entry id (`UUID().uuidString`) and the date (`Int64(Date().timeIntervalSince1970)`). A view
   that shows the date makes a `Date` from `dateSeconds`.
4. `BoostModel.swift`, `BoostHistoryView.swift`, `BoostSheet.swift` and `BoostsSettingsView.swift` use the lib entry
   and the lib functions for the result, the sums and the texts. A retry makes the new entry with the same fields
   and the new parts, in place of `replacingParts`.
5. Delete the last type aliases in `Rainbrook/BoostModel.swift` and `Tests/RainbrookCoreTests/BoostPayerTests.swift`.
6. Delete `BoostRecordTests.testPodcastIsThePodcastNameOfThePayloadWhenAStationNameIsAlsoSet` and
   `BoostRecordTests.testRecordWithoutMessageAndSenderNameUsesTheSenderAppName`. The lib record cases
   `podcast_name_wins_over_station_name` and `app_name_without_message_and_sender_name` cover them.
7. `BoostHistoryTests`: delete each test that has a case with the same name in
   `api/cases/boost/history-cases.json`. Delete `testHistoryPartsConvertToLibAndBack`. Keep or add store tests with
   a temporary file in the test folder: load of a missing file, add and load, update and load, and one bad entry
   between two good entries (the store keeps two entries and writes the file again).
8. Update `docs/architecture/overview.md` and the report below.

Main session correction (2026-12-13): the history store does not write over a file that it could not read. At
HEAD, a damaged file gave an empty list, and the next add replaced the file with one entry. Now the store moves a file
that the lib cannot read to `<name>.unreadable-<seconds>`. If the store cannot read the file or move it, it does not
write the file. The Astra review of part 2 found this defect.

### Acceptance criteria of part 2

Mechanical:

1. `scripts/check.sh` passes.
2. `grep -rn "typealias Boost" Rainbrook Tests` finds nothing.
3. `Rainbrook/Core/BoostHistory.swift` declares no type except `BoostHistoryStoring` and `BoostHistoryFileStore`,
   and has no `Codable` conformance.
4. `grep -rn "libPart\|init(libPart" Rainbrook Tests` finds nothing.
5. The store tests of step 7 pass.
6. The report lists each deleted history test with its lib case.

Visual or manual:

1. On the operator iPhone, the boost history of the version before this task shows each entry with its result line.

## Rules for the implementer

- Write prose in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. The main session reads the diff, runs the gate and makes the commit.
- Do not change the lib pin and do not change files in `~/build/musicindex-lib`. If a lib function is missing,
  stop and report it.
- Follow D1. Do not change the history file form.
- Put build output in `.build/`, not in `/tmp`. After `scripts/check.sh`, restore the operator app:
  `rm -rf xtool/Rainbrook.app && cp -a .build/operator-3ff3291/xtool/Rainbrook.app xtool/`.

## Implementation Report Of Part 1

The app uses the lib boost types at `c0f36ff`. The lib pin and the history JSON format stay unchanged.

### Deleted Tests

Each case path below is relative to `~/build/musicindex-lib/api/cases/boost/`.

| Deleted test | Lib case |
| --- | --- |
| `Bolt11Tests.testMicroMultiplier` | `lightning-address-cases.json`: `Bolt11Tests.testMicroMultiplier` |
| `Bolt11Tests.testMilliMultiplier` | `lightning-address-cases.json`: `Bolt11Tests.testMilliMultiplier` |
| `Bolt11Tests.testNanoMultiplierOnTestnet` | `lightning-address-cases.json`: `Bolt11Tests.testNanoMultiplierOnTestnet` |
| `Bolt11Tests.testPicoMultiplierThatIsAMultipleOfTen` | `lightning-address-cases.json`: `Bolt11Tests.testPicoMultiplierThatIsAMultipleOfTen` |
| `Bolt11Tests.testPicoMultiplierThatIsNotAMultipleOfTenGivesNil` | `lightning-address-cases.json`: `Bolt11Tests.testPicoMultiplierThatIsNotAMultipleOfTenGivesNil` |
| `Bolt11Tests.testNoMultiplierIsBitcoin` | `lightning-address-cases.json`: `Bolt11Tests.testNoMultiplierIsBitcoin` |
| `Bolt11Tests.testNoAmountGivesNil` | `lightning-address-cases.json`: `Bolt11Tests.testNoAmountGivesNil` |
| `Bolt11Tests.testInvalidPrefixGivesNil` | `lightning-address-cases.json`: `Bolt11Tests.testInvalidPrefixGivesNil` |
| `Bolt11Tests.testUppercaseInvoice` | `lightning-address-cases.json`: `Bolt11Tests.testUppercaseInvoice` |
| `Bolt11Tests.testLongerNetworkNamesComeFirst` | `lightning-address-cases.json`: `Bolt11Tests.testLongerNetworkNamesComeFirst` |
| `Bolt11Tests.testLeadingZeroGivesNil` | `lightning-address-cases.json`: `Bolt11Tests.testLeadingZeroGivesNil` |
| `Bolt11Tests.testOtherCharacterInAmountGivesNil` | `lightning-address-cases.json`: `Bolt11Tests.testOtherCharacterInAmountGivesNil` |
| `Bolt11Tests.testOverflowGivesNil` | `lightning-address-cases.json`: `Bolt11Tests.testOverflowGivesNil` |
| `LightningAddressTests.testWellKnownURL` | `lightning-address-cases.json`: `LightningAddressTests.testWellKnownURL` |
| `LightningAddressTests.testCommentIsTheMessage` | `lightning-address-cases.json`: `LightningAddressTests.testCommentIsTheMessage` |
| `LightningAddressTests.testCommentWithoutMessageNamesTheApp` | `lightning-address-cases.json`: `LightningAddressTests.testCommentWithoutMessageNamesTheApp` |
| `LightningAddressTests.testDecodesPayRequest` | `lightning-address-cases.json`: `LightningAddressTests.testDecodesPayRequest` |
| `LightningAddressTests.testMissingCommentAllowedIsZero` | `lightning-address-cases.json`: `LightningAddressTests.testMissingCommentAllowedIsZero` |
| `LightningAddressTests.testPayRequestErrorStatusThrowsServiceError` | `lightning-address-cases.json`: `LightningAddressTests.testPayRequestErrorStatusThrowsServiceError` |
| `LightningAddressTests.testWrongTagThrowsNotPayRequest` | `lightning-address-cases.json`: `LightningAddressTests.testWrongTagThrowsNotPayRequest` |
| `LightningAddressTests.testHTTPCallbackThrowsInsecureCallback` | `lightning-address-cases.json`: `LightningAddressTests.testHTTPCallbackThrowsInsecureCallback` |
| `LightningAddressTests.testCallbackWithoutHostThrowsInsecureCallback` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackWithoutHostThrowsInsecureCallback` |
| `LightningAddressTests.testMinMoreThanMaxThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testMinMoreThanMaxThrowsInvalidResponse` |
| `LightningAddressTests.testZeroMinSendableThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testZeroMinSendableThrowsInvalidResponse` |
| `LightningAddressTests.testBooleanSendableThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testBooleanSendableThrowsInvalidResponse` |
| `LightningAddressTests.testFractionalSendableThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testFractionalSendableThrowsInvalidResponse` |
| `LightningAddressTests.testStringSendableThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testStringSendableThrowsInvalidResponse` |
| `LightningAddressTests.testBooleanCommentAllowedThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testBooleanCommentAllowedThrowsInvalidResponse` |
| `LightningAddressTests.testMissingCallbackThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testMissingCallbackThrowsInvalidResponse` |
| `LightningAddressTests.testNonObjectThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testNonObjectThrowsInvalidResponse` |
| `LightningAddressTests.testCallbackURLKeepsQueryAndAddsAmount` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLKeepsQueryAndAddsAmount` |
| `LightningAddressTests.testCallbackURLAddsCommentCutToCommentAllowed` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLAddsCommentCutToCommentAllowed` |
| `LightningAddressTests.testCallbackURLAddsFullCommentWhenItFits` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLAddsFullCommentWhenItFits` |
| `LightningAddressTests.testCallbackURLCutsA300CharacterCommentTo100` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLCutsA300CharacterCommentTo100` |
| `LightningAddressTests.testCallbackURLWithCommentAllowedZeroHasNoComment` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLWithCommentAllowedZeroHasNoComment` |
| `LightningAddressTests.testCallbackURLAmountOutOfRangeThrows` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLAmountOutOfRangeThrows` |
| `LightningAddressTests.testDecodeInvoiceGivesInvoiceWithEqualAmount` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeInvoiceGivesInvoiceWithEqualAmount` |
| `LightningAddressTests.testDecodeInvoiceAmountMismatchThrows` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeInvoiceAmountMismatchThrows` |
| `LightningAddressTests.testDecodeInvoiceWithoutAmountThrowsMismatch` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeInvoiceWithoutAmountThrowsMismatch` |
| `LightningAddressTests.testDecodeInvoiceErrorStatusThrowsServiceError` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeInvoiceErrorStatusThrowsServiceError` |
| `LightningAddressTests.testDecodeInvoiceWithoutStringPrThrowsInvalidResponse` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeInvoiceWithoutStringPrThrowsInvalidResponse` |
| `LightningAddressTests.testKeysendURL` | `lightning-address-cases.json`: `LightningAddressTests.testKeysendURL` |
| `LightningAddressTests.testDecodeKeysendOfTheAlbyAnswer` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendOfTheAlbyAnswer` |
| `LightningAddressTests.testDecodeKeysendGivesALowercasePubkey` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendGivesALowercasePubkey` |
| `LightningAddressTests.testDecodeKeysendWithAWrongTagThrows` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendWithAWrongTagThrows` |
| `LightningAddressTests.testDecodeKeysendWithAShortPubkeyThrows` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendWithAShortPubkeyThrows` |
| `LightningAddressTests.testDecodeKeysendWithANonHexPubkeyThrows` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendWithANonHexPubkeyThrows` |
| `LightningAddressTests.testDecodeKeysendWithStatusErrorThrows` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendWithStatusErrorThrows` |
| `LightningAddressTests.testDecodeKeysendOfAnHTMLBodyThrows` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendOfAnHTMLBodyThrows` |
| `LightningAddressTests.testDecodeKeysendSkipsACustomKeyThatIsNotADecimalNumber` | `lightning-address-cases.json`: `LightningAddressTests.testDecodeKeysendSkipsACustomKeyThatIsNotADecimalNumber` |
| `LightningAddressTests.testDecodePayRequestReadsPayerDataName` | `lightning-address-cases.json`: `LightningAddressTests.testDecodePayRequestReadsPayerDataName` |
| `LightningAddressTests.testCallbackURLWithPayerNameAndAcceptsPayerNameHasPayerData` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLWithPayerNameAndAcceptsPayerNameHasPayerData` |
| `LightningAddressTests.testCallbackURLWithoutAcceptsPayerNameOrWithoutANameHasNoPayerData` | `lightning-address-cases.json`: `LightningAddressTests.testCallbackURLWithoutAcceptsPayerNameOrWithoutANameHasNoPayerData` |
| `BoostPayerTests.testRoutingFeeCasePaysEachFullSplitPart` | `payer-cases.json`: `testRoutingFeeCasePaysEachFullSplitPart` |
| `BoostPayerTests.testTwoNodePartsGiveOneCallWithTwoKeysendPayments` | `payer-cases.json`: `testTwoNodePartsGiveOneCallWithTwoKeysendPayments` |
| `BoostPayerTests.testLightningAddressPartFetchesTheInvoiceAndPaysIt` | `payer-cases.json`: `testLightningAddressPartFetchesTheInvoiceAndPaysIt` |
| `BoostPayerTests.testInvoiceForADifferentAmountIsNotPaid` | `payer-cases.json`: `testInvoiceForADifferentAmountIsNotPaid` |
| `BoostPayerTests.testWellKnownStatus404FailsOnlyThatPart` | `payer-cases.json`: `testWellKnownStatus404FailsOnlyThatPart` |
| `BoostPayerTests.testPaidWalletErrorPaidGivesTwoPaidParts` | `payer-cases.json`: `testPaidWalletErrorPaidGivesTwoPaidParts` |
| `BoostPayerTests.testPaidTimeoutNotSentGivesOnePaidAndOneUnknownPart` | `payer-cases.json`: `testPaidTimeoutNotSentGivesOnePaidAndOneUnknownPart` |
| `BoostPayerTests.testWalletThrowGivesZeroPaid` | `payer-cases.json`: `testWalletThrowGivesZeroPaid` |
| `BoostPayerTests.testNoPaymentLeftGivesNoWalletCall` | `payer-cases.json`: `testNoPaymentLeftGivesNoWalletCall` |
| `BoostPayerTests.testMessageGoesIntoTheKeysendRecordAndTheLNURLComment` | `payer-cases.json`: `testMessageGoesIntoTheKeysendRecordAndTheLNURLComment` |
| `BoostPayerTests.testNoMessageGivesTheAppNameComment` | `payer-cases.json`: `testNoMessageGivesTheAppNameComment` |
| `BoostPayerTests.testKeysendPartWithAWalletErrorKeepsTheReasonTheRecordsAndOneAttempt` | `payer-cases.json`: `testKeysendPartWithAWalletErrorKeepsTheReasonTheRecordsAndOneAttempt` |
| `BoostPayerTests.testUnsupportedPartHasNoRetryData` | `payer-cases.json`: `testUnsupportedPartHasNoRetryData` |
| `BoostPayerTests.testTimeoutPartHasNoFailureAndNoRetryData` | `payer-cases.json`: `testTimeoutPartHasNoFailureAndNoRetryData` |
| `BoostPayerTests.testLNURLFailureKeepsTheReasonAndTheRetryDataWithTheComment` | `payer-cases.json`: `testLNURLFailureKeepsTheReasonAndTheRetryDataWithTheComment` |
| `BoostPayerTests.testRetrySendsOnlyTheRetryablePartAndKeepsTheConfirmedPart` | `payer-cases.json`: `testRetrySendsOnlyTheRetryablePartAndKeepsTheConfirmedPart` |
| `BoostPayerTests.testRetriedPartThatIsPaidBecomesConfirmedWithTwoAttempts` | `payer-cases.json`: `testRetriedPartThatIsPaidBecomesConfirmedWithTwoAttempts` |
| `BoostPayerTests.testRetryNeverSendsAnUnknownPartOrAFailedPartWithNoRetryData` | `payer-cases.json`: `testRetryNeverSendsAnUnknownPartOrAFailedPartWithNoRetryData` |
| `BoostPayerTests.testRetryOfALightningAddressPartWithNoRecordFetchesOnlyANewInvoice` | `payer-cases.json`: `testRetryOfALightningAddressPartWithNoRecordFetchesOnlyANewInvoice` |
| `BoostPayerTests.testRetryWithAWalletThrowGivesNotSentAndKeepsTheRetryData` | `payer-cases.json`: `testRetryWithAWalletThrowGivesNotSentAndKeepsTheRetryData` |
| `BoostPayerTests.testAnAddressWithAKeysendAnswerIsPaidByKeysendWithTheRecordAndThe696969Record` | `payer-cases.json`: `testAnAddressWithAKeysendAnswerIsPaidByKeysendWithTheRecordAndThe696969Record` |
| `BoostPayerTests.testAnAddressWithNoKeysendAnswerIsPaidByInvoice` | `payer-cases.json`: `testAnAddressWithNoKeysendAnswerIsPaidByInvoice` |
| `BoostPayerTests.testAnHTMLKeysendAnswerWithStatus200GivesAnInvoice` | `payer-cases.json`: `testAnHTMLKeysendAnswerWithStatus200GivesAnInvoice` |
| `BoostPayerTests.testAKeysendWithAWalletErrorIsPaidByInvoiceInASecondCall` | `payer-cases.json`: `testAKeysendWithAWalletErrorIsPaidByInvoiceInASecondCall` |
| `BoostPayerTests.testAKeysendThatIsNotSupportedIsPaidByInvoice` | `payer-cases.json`: `testAKeysendThatIsNotSupportedIsPaidByInvoice` |
| `BoostPayerTests.testAKeysendWithATimeoutGetsNoInvoice` | `payer-cases.json`: `testAKeysendWithATimeoutGetsNoInvoice` |
| `BoostPayerTests.testAKeysendThatIsPaidOrInvalidGetsNoInvoice` | `payer-cases.json`: `testAKeysendThatIsPaidOrInvalidGetsNoInvoice` |
| `BoostPayerTests.testAKeysendWithAWalletErrorAndAFailedInvoiceRequestKeepsTheRetryData` | `payer-cases.json`: `testAKeysendWithAWalletErrorAndAFailedInvoiceRequestKeepsTheRetryData` |
| `BoostPayerTests.testTheInvoiceSendsThePayerNameWhenThePayRequestListsIt` | `payer-cases.json`: `testTheInvoiceSendsThePayerNameWhenThePayRequestListsIt` |
| `BoostPayerTests.testRetryOfALightningAddressPartWithARecordTriesTheKeysendAgainWithTheSameRecord` | `payer-cases.json`: `testRetryOfALightningAddressPartWithARecordTriesTheKeysendAgainWithTheSameRecord` |
| `BoostSettingsTests.testParseAmountGivesTheWholeNumber` | `settings-cases.json`: `testParseAmountGivesTheWholeNumber` |
| `BoostSettingsTests.testParseAmountGivesNilForAnInvalidText` | `settings-cases.json`: `testParseAmountGivesNilForAnInvalidText` |
| `BoostSettingsTests.testParseMinimumPlaySecondsGivesTheWholeNumber` | `settings-cases.json`: `testParseMinimumPlaySecondsGivesTheWholeNumber` |
| `BoostSettingsTests.testParseMinimumPlaySecondsGivesNilForAnInvalidText` | `settings-cases.json`: `testParseMinimumPlaySecondsGivesNilForAnInvalidText` |
| `BoostRecordTests.testConstants` | `record-cases.json`: `manual_with_all_keys` |
| `BoostRecordTests.testSenderKeepsItsTexts` | `record-cases.json`: `sender_text_keeps_spaces` |
| `BoostRecordTests.testSenderEmptyTextsGiveNilAndTheDefaultAppName` | `record-cases.json`: `empty_sender_texts` |
| `BoostRecordTests.testSenderWhiteSpaceTextsGiveNilAndTheDefaultAppName` | `record-cases.json`: `blank_sender_texts` |
| `BoostRecordTests.testJSONWithAllOptionalKeys` | `record-cases.json`: `manual_with_all_keys` |
| `BoostRecordTests.testJSONWithoutOptionalKeys` | `record-cases.json`: `auto_without_optional_keys` |
| `BoostRecordTests.testJSONWithMessageAndSenderName` | `record-cases.json`: `manual_with_all_keys` |
| `BoostRecordTests.testBoostRecordHexOfShortJSON` | `record-cases.json`: `auto_without_optional_keys` |
| `BoostRecordTests.testCustomRecordFollowsTheBoostRecord` | `record-cases.json`: `custom_record` |
| `BoostRecordTests.testNonNumericCustomKeyGivesNoCustomRecord` | `record-cases.json`: `invalid_custom_key_'podcast'` |
| `BoostRecordTests.testCustomKeyWithoutValueGivesNoCustomRecord` | `record-cases.json`: `custom_key_without_value` |
| `BoostRecordTests.testPodcastIsTheStationNameWhenThePayloadHasNoPodcastName` | `record-cases.json`: `station_name_fallback` |
| `BoostRecordTests.testNoPodcastNameAndNoStationNameGiveNoPodcastKey` | `record-cases.json`: `empty_podcast_blocks_fallback` |
| `BoostRecordTests.testOneUUIDGivesTheSameLowercaseUUIDInTwoSplits` | `record-cases.json`: `two_parts_share_context` |
| `BoostRecordTests.testActionIsAutoForAnAutoBoostAndBoostForAManualBoost` | `record-cases.json`: `manual_with_all_keys`, `auto_without_optional_keys` |

### Kept Tests

| Kept test | Why kept |
| --- | --- |
| `BoostRecordTests.testSenderReadsTheSettings` | The test checks UserDefaults I/O. |
| `BoostRecordTests.testValueMsatIsTheMillisatsOfThePart` | No record test case checks fractional sats. The test uses the lib function. |
| `BoostRecordTests.testPodcastIsThePodcastNameOfThePayloadWhenAStationNameIsAlsoSet` | No record case sets a podcast name and a station name together. The test uses the lib function. |
| `BoostRecordTests.testRecordWithoutMessageAndSenderNameUsesTheSenderAppName` | No record case sets an app name that is not the default, with no message and no sender name. The test uses the lib function. |
| `BoostSettingsTests.testDefaultsAreOffAndOneHundredSats` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testStoredValuesAreSaved` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testLiveBlockDefaultsAndStoredValues` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testAutoBoostScopeDefaultsAndStoredValues` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testStoredAmountOfZeroGivesOneHundredSats` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testStoredAmountOverTheMaximumGivesOneHundredSats` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testStoredAmountOfOneStays` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testStoredAmountOfOneHundredThousandStays` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testMessageDefaultIsEmpty` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testMessageSetterCutsTwoHundredFiftyCharactersToTwoHundred` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testSenderNameDefaultIsEmpty` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testSenderNameSetterCutsSeventyCharactersToSixtyFour` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testAppNameDefaultIsRainbrook` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testAppNameSetterCutsSeventyCharactersToSixtyFour` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testEmptyAppNameGivesRainbrook` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testWhiteSpaceAppNameGivesRainbrook` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testAppNameIsStoredWithoutOuterWhiteSpace` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testMinimumPlaySecondsDefaultIsSixty` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testMinimumPlaySecondsStoredValueIsSaved` | The test checks UserDefaults I/O. |
| `BoostSettingsTests.testStoredMinimumPlaySecondsOverTheMaximumGivesSixty` | The test checks UserDefaults I/O. |
| `BoostHistoryTests.testPartWithoutMsatUsesSatsAsTheLegacyAmount` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testPaidGivesConfirmed` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testUnsupportedGivesFailed` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testWalletErrorGivesFailed` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testTimeoutGivesUnknown` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testInvalidResponseGivesFailed` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testNotSentGivesFailed` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testFailureForEachOutcome` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testIsRetryableForEachFailure` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAWalletErrorMessageOf250CharactersKeeps200` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAPartThatDidNotFailHasNoFailureAndNoRetryData` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAPartWithAFailureThatIsNotRetryableHasNoRetryData` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testRetryablePartsAndRetryableSats` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAnEntryWithNoRetryablePart` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testReplacingPartsKeepsTheOtherFields` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testUpdateReplacesTheEntryAtItsPositionAndKeepsTheOtherEntries` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testUpdateWithAnUnknownIdChangesNothing` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testFileStoreUpdateWritesTheUpdatedEntry` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAddPutsTheNewestEntryFirst` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAfter201EntriesTheHistoryHas200AndTheFirstEntryIsGone` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testEncodedThenDecodeGivesAnEqualHistory` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testEncodedThenDecodeKeepsTheFailureTheRetryDataAndTheAttempts` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testTheHistoryFileOfADR0013DecodesWithOneAttempt` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testTheHistoryFileOfADR0016WithALightningAddressPartAndItsRetryDataDecodesWithNoPath` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testEncodedThenDecodeKeepsThePathAndTheNewRetryData` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAKeysendPartAlwaysHasThePathKeysend` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testLoadOfAMissingFileIsEmpty` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testANewStoreOnTheSameFileLoadsTheEntryAfterAdd` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testAFileWithBadJSONLoadsAsEmpty` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testLabelForEachResult` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testResultLineGivesFailedPartsPrecedence` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testResultLineGivesUnknownPartsPrecedenceOverConfirmedParts` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testEntryGivesEachOfTheFourResults` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testResultLineForConfirmedPayments` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testPathTextForALightningAddressPart` | The test checks history storage, legacy JSON or the history model. |
| `BoostHistoryTests.testReasonForEachFailure` | The test checks history storage, legacy JSON or the history model. |

### New Tests

| Test | Function |
| --- | --- |
| `BoostPayerTests.testRunnerPaysANewBoostThroughHTTPSAndWallet` | Checks HTTPS addresses, the wallet batch and TLV records. |
| `BoostPayerTests.testRunnerRetriesHistoryThroughWallet` | Checks the history conversion and the wallet payment. |
| `BoostPayerTests.testRunnerReportsFetchFailureWithoutWalletCall` | Checks the HTTPS error. The wallet gets no call. |
| `BoostPayerTests.testRunnerReportsWalletFailure` | Checks the wallet error and the retained retry data. |
| `BoostHistoryTests.testHistoryPartsConvertToLibAndBack` | Checks the two conversions and legacy optional fields. |

Runner tests check a new boost and a retry with fake I/O.
They also check HTTPS and wallet errors.
History conversion tests check confirmed parts and parts with errors.
They include keysend retry data and Lightning address retry data.

The private-feed test `testValueAndBoostRecordUseOnlyPublishedIdentifiers` stays.
It checks that a private feed supplies only published identifiers to the boost record.

### Verification

- `scripts/check.sh` passed: 567 host tests, the iOS build and the App Intents checks.
- The host tests include the legacy history JSON tests, with unchanged expected values.
- The source searches found only the permitted history type aliases.
- The shared prose checker examined the changed documentation. The checker also reported findings in unchanged prose.
- The operator app is restored from `.build/operator-3ff3291/xtool/Rainbrook.app` after the gate.
- The iPhone keysend boost, Lightning address boost and existing history file checks remain open.

## Implementation Report Of Part 2

The app uses the lib history types at `abb531e`. The lib pin stays unchanged.
`BoostHistory.swift` keeps only the store protocol and the file store actor.
The lib reads and writes the existing JSON format, and supplies the history rules and result texts.
The store writes the file again when the lib removes an invalid entry.
If a write fails, the store logs an error.

If the lib cannot encode the entries, the previous file stays.

The app supplies the UUID text and Unix seconds of each new entry.
The history view makes a `Date` from `dateSeconds`.
Retries use lib parts directly and keep the other fields of the entry.
All boost type aliases and history conversions are deleted.
`BoostsSettingsView.swift` uses the shared history view and needs no change.

### Deleted History Tests

Each case path below is relative to `~/build/musicindex-lib/api/cases/boost/`.
The history case file names the outcome maps and part rules as cases of lib api task 036.

| Deleted test | Lib case |
| --- | --- |
| `BoostHistoryTests.testPartWithoutMsatUsesSatsAsTheLegacyAmount` | `history-cases.json`: `testPartWithoutMsatUsesSatsAsTheLegacyAmount` |
| `BoostHistoryTests.testPaidGivesConfirmed` | `payer-cases.json`: `testPaidWalletErrorPaidGivesTwoPaidParts` |
| `BoostHistoryTests.testUnsupportedGivesFailed` | `payer-cases.json`: `testUnsupportedPartHasNoRetryData` |
| `BoostHistoryTests.testWalletErrorGivesFailed` | `payer-cases.json`: `testKeysendPartWithAWalletErrorKeepsTheReasonTheRecordsAndOneAttempt` |
| `BoostHistoryTests.testTimeoutGivesUnknown` | `payer-cases.json`: `testTimeoutPartHasNoFailureAndNoRetryData` |
| `BoostHistoryTests.testInvalidResponseGivesFailed` | `payer-cases.json`: `testAKeysendThatIsPaidOrInvalidGetsNoInvoice` |
| `BoostHistoryTests.testNotSentGivesFailed` | `payer-cases.json`: `testPaidTimeoutNotSentGivesOnePaidAndOneUnknownPart` |
| `BoostHistoryTests.testFailureForEachOutcome` | `payer-cases.json`: `testPaidWalletErrorPaidGivesTwoPaidParts`, `testPaidTimeoutNotSentGivesOnePaidAndOneUnknownPart`, `testUnsupportedPartHasNoRetryData`, `testAKeysendThatIsPaidOrInvalidGetsNoInvoice` |
| `BoostHistoryTests.testIsRetryableForEachFailure` | `payer-cases.json`: `testRetryNeverSendsAnUnknownPartOrAFailedPartWithNoRetryData`, `testLNURLFailureKeepsTheReasonAndTheRetryDataWithTheComment`, `testAKeysendThatIsPaidOrInvalidGetsNoInvoice` |
| `BoostHistoryTests.testAWalletErrorMessageOf250CharactersKeeps200` | `payer-cases.json`: `error_201_graphemes` |
| `BoostHistoryTests.testAPartThatDidNotFailHasNoFailureAndNoRetryData` | `payer-cases.json`: `part_result_constructor_rules` |
| `BoostHistoryTests.testAPartWithAFailureThatIsNotRetryableHasNoRetryData` | `payer-cases.json`: `part_result_constructor_rules` |
| `BoostHistoryTests.testRetryablePartsAndRetryableSats` | `history-cases.json`: `testRetryablePartsAndRetryableSats` |
| `BoostHistoryTests.testAnEntryWithNoRetryablePart` | `history-cases.json`: `testAnEntryWithNoRetryablePart` |
| `BoostHistoryTests.testReplacingPartsKeepsTheOtherFields` | `history-cases.json`: `testReplacingPartsKeepsTheOtherFields` (the read and write of an entry with new parts). No test checks the entry that `BoostModel.swift` makes for a retry. |
| `BoostHistoryTests.testUpdateReplacesTheEntryAtItsPositionAndKeepsTheOtherEntries` | `history-cases.json`: `testUpdateReplacesTheEntryAtItsPositionAndKeepsTheOtherEntries` |
| `BoostHistoryTests.testUpdateWithAnUnknownIdChangesNothing` | `history-cases.json`: `testUpdateWithAnUnknownIdChangesNothing` |
| `BoostHistoryTests.testFileStoreUpdateWritesTheUpdatedEntry` | `history-cases.json`: `testFileStoreUpdateWritesTheUpdatedEntry` |
| `BoostHistoryTests.testAddPutsTheNewestEntryFirst` | `history-cases.json`: `testAddPutsTheNewestEntryFirst` |
| `BoostHistoryTests.testAfter201EntriesTheHistoryHas200AndTheFirstEntryIsGone` | `history-cases.json`: `testAfter201EntriesTheHistoryHas200AndTheFirstEntryIsGone` |
| `BoostHistoryTests.testEncodedThenDecodeGivesAnEqualHistory` | `history-cases.json`: `testEncodedThenDecodeGivesAnEqualHistory` |
| `BoostHistoryTests.testEncodedThenDecodeKeepsTheFailureTheRetryDataAndTheAttempts` | `history-cases.json`: `testEncodedThenDecodeKeepsTheFailureTheRetryDataAndTheAttempts` |
| `BoostHistoryTests.testTheHistoryFileOfADR0013DecodesWithOneAttempt` | `history-cases.json`: `testTheHistoryFileOfADR0013DecodesWithOneAttempt` |
| `BoostHistoryTests.testTheHistoryFileOfADR0016WithALightningAddressPartAndItsRetryDataDecodesWithNoPath` | `history-cases.json`: `testTheHistoryFileOfADR0016WithALightningAddressPartAndItsRetryDataDecodesWithNoPath` |
| `BoostHistoryTests.testEncodedThenDecodeKeepsThePathAndTheNewRetryData` | `history-cases.json`: `testEncodedThenDecodeKeepsThePathAndTheNewRetryData` |
| `BoostHistoryTests.testAKeysendPartAlwaysHasThePathKeysend` | `payer-cases.json`: `part_result_constructor_rules` |
| `BoostHistoryTests.testLoadOfAMissingFileIsEmpty` | `history-cases.json`: `testLoadOfAMissingFileIsEmpty` |
| `BoostHistoryTests.testANewStoreOnTheSameFileLoadsTheEntryAfterAdd` | `history-cases.json`: `testANewStoreOnTheSameFileLoadsTheEntryAfterAdd` |
| `BoostHistoryTests.testAFileWithBadJSONLoadsAsEmpty` | `history-cases.json`: `testAFileWithBadJSONLoadsAsEmpty` |
| `BoostHistoryTests.testLabelForEachResult` | `history-cases.json`: `testLabelForEachResult` |
| `BoostHistoryTests.testResultLineGivesFailedPartsPrecedence` | `history-cases.json`: `testResultLineGivesFailedPartsPrecedence` |
| `BoostHistoryTests.testResultLineGivesUnknownPartsPrecedenceOverConfirmedParts` | `history-cases.json`: `testResultLineGivesUnknownPartsPrecedenceOverConfirmedParts` |
| `BoostHistoryTests.testEntryGivesEachOfTheFourResults` | `history-cases.json`: `testEntryGivesEachOfTheFourResults` |
| `BoostHistoryTests.testResultLineForConfirmedPayments` | `history-cases.json`: `testResultLineForConfirmedPayments` |
| `BoostHistoryTests.testPathTextForALightningAddressPart` | `history-cases.json`: `testPathTextForALightningAddressPart` |
| `BoostHistoryTests.testReasonForEachFailure` | `history-cases.json`: `testReasonForEachFailure` |
| `BoostHistoryTests.testHistoryPartsConvertToLibAndBack` | No lib case. The two Swift conversions are deleted, so this test has no subject. |

### Deleted Record Tests

| Deleted test | Lib case |
| --- | --- |
| `BoostRecordTests.testPodcastIsThePodcastNameOfThePayloadWhenAStationNameIsAlsoSet` | `record-cases.json`: `podcast_name_wins_over_station_name` |
| `BoostRecordTests.testRecordWithoutMessageAndSenderNameUsesTheSenderAppName` | `record-cases.json`: `app_name_without_message_and_sender_name` |

### Store Tests

The previous file store tests have cases in the lib. New tests check the Swift file I/O.
Each test uses a temporary folder in `.build/boost-history-tests/`.

| Test | Function |
| --- | --- |
| `testStoreLoadsMissingFileWithoutCreatingIt` | Checks that a missing file stays missing and gives no entries. |
| `testStoreCreatesFolderAndPersistsAddedEntries` | Checks folder creation and a new store after two adds. |
| `testStorePersistsUpdatedEntryAtItsPosition` | Checks an update and a new store on the same file. |
| `testStoreRemovesBadEntryAndRewritesFileDuringLoad` | Checks two good entries around one bad entry, and the rewritten bytes. |
| `testStoreKeepsBadJSONFileWhenItAddsAnEntry` | Checks that bad JSON gives no entries, and that an add keeps the old bytes in a second file. |
| `testStoreKeepsAnEmptyHistoryFileInPlace` | Checks that a valid empty history file stays in place. |
| `testStoreKeepsOldFileWhenLibCannotEncodeEntry` | Checks that an invalid UUID prevents a write and keeps the previous file. |
| `testStoreReturnsEntryWhenFileWriteFails` | Checks that a file write error does not remove the result in memory. |

The four payer runner tests stay. They use fake app HTTPS and wallet I/O with lib part results.
The settings tests and the two remaining record tests stay for the reasons in the part 1 report.
The private-feed test stays because it checks the identifiers from the feed.

### Verification Of Part 2

- The host test run passed: 537 tests, with no failures.
- `scripts/check.sh` passed: 537 host tests, the iOS build and the App Intents checks.
- Source searches found no boost type aliases, history conversions or Swift copies of the removed boost types.
- The operator app was restored from `.build/operator-3ff3291/xtool/Rainbrook.app`. Its files match the saved copy.
- The shared prose checker examined the documentation. Technical terms and findings in unchanged prose remain.
- The iPhone manual boosts and the history check remain open. This session has no operator iPhone or connected wallet.
