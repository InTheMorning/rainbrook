# Boost Lib Task 001: The App Uses The Lib Boost Types

- Owner: orchestrator choice of 2026-12-13 (durable design): the app uses the boost logic of musicindex-lib and keeps
  only the I/O. The lib tasks are api task 033 (L3, the boost record), api task 034 (L4, the Lightning address and
  BOLT11 steps), api task 035 (the settings) and api task 036 (L5, the payer), in `~/build/musicindex-lib/docs/tasks/`.
  Rainbrook ADR 0023 and ADR 0047 give the boost rules. They do not change.
- Lib: musicindex-lib `c0f36ff`. `scripts/build-musicindex-ffi.sh` has `lib_revision=c0f36ff`. Do not change the pin.
- Requester: the orchestrator session, 2026-12-13.
- Status: Part 1 is implemented. The iPhone checks are open. The history store waits for lib task L6 (D1).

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

## Rules for the implementer

- Write prose in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. The main session reads the diff, runs the gate and makes the commit.
- Do not change the lib pin and do not change files in `~/build/musicindex-lib`. If a lib function is missing,
  stop and report it.
- Follow D1. Do not change the history file form.
- Put build output in `.build/`, not in `/tmp`. After `scripts/check.sh`, restore the operator app:
  `rm -rf xtool/Rainbrook.app && cp -a .build/operator-3ff3291/xtool/Rainbrook.app xtool/`.

## Implementation Report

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
