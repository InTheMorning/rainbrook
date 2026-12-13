# Boost Lib Task 001: The App Uses The Lib Boost Types

- Owner: orchestrator choice of 2026-12-13 (durable design): the app uses the boost logic of musicindex-lib and keeps
  only the I/O. The lib tasks are api task 033 (L3, the boost record), api task 034 (L4, the Lightning address and
  BOLT11 steps), api task 035 (the settings) and api task 036 (L5, the payer), in `~/build/musicindex-lib/docs/tasks/`.
  Rainbrook ADR 0023 and ADR 0047 give the boost rules. They do not change.
- Lib: musicindex-lib `c0f36ff`. `scripts/build-musicindex-ffi.sh` has `lib_revision=c0f36ff`. Do not change the pin.
- Requester: the orchestrator session, 2026-12-13.
- Status: open. Part 1 is open. The history store waits for lib task L6 (D1).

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
