# Split amount task 002: The routing fee on top of the boost, and its estimate

- Decision: musicindex ADR 0114 R-AMOUNT-6 and R-AMOUNT-7, at musicindex `046a7df`, in
  `~/build/musicindex/docs/adr/0114-a-split-amount-is-calculated-in-millisats.md`. Rainbrook
  [ADR 0036](../archive/adr/0036-boosts.md) §The routing fee gives the estimate method and the Rainbrook choices.
- Correction by the main session, 2026-12-04: the first text of this file gave
  ceil for the 1 ppm part, and criterion 2 needs floor. The delegate followed criterion 2. Floor is the LND rule.
- Depends on: [split amount task 001](split-amount-task-001.md), committed as `a061a63`.
- This task adds one new file in `Rainbrook/Core/`. The main session adds it to `project.pbxproj`. Do not change that
  file.
- Glossary: musicindex commit `4d26c0e` puts "Routing fees, About N sats" and the Auto-boost text in "Shown Words With
  No Row" (musicindex ADR 0087 R-WORD-13). Each shown text for a routing fee keeps the word "Routing", because the
  glossary word "Fees" is the feed fee. Use the exact texts of this file.

## Goal

Two tests prove the two app checks of musicindex ADR 0114 §How This Decision Is Checked. The boost sheet and the
Auto-boost screen show the routing fee estimate of ADR 0036 §The routing fee.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Boost sheet state | extend | Rainbrook/BoostModel.swift | `manualShares` becomes `manualPreview`, which also holds the estimate. |
| Sheet rows | extend | Rainbrook/BoostSheet.swift | One row for the estimate. |
| Auto-boost screen | extend | Rainbrook/AutoBoostSettingsView.swift | One footer text below **Boost amount**. |
| Payer tests | extend | Tests/RainbrookCoreTests/BoostPayerTests.swift | Use `FakeWallet`. |
| Case file copy | reuse | Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json | The expected parts of the payer test. |
| Routing fee estimate and preview | new | Rainbrook/Core/BoostRoutingFee.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type gives a routing fee. musicindex ADR 0114 R-VALUE-4 item 11 keeps the routing fee out of the crate. |

## Files to read

- `docs/adr/0036-boosts.md` §Manual boost, §The routing fee, §The payment
- musicindex ADR 0114 §R-AMOUNT-6, §R-AMOUNT-7 and §How This Decision Is Checked
- `Rainbrook/Core/BoostSplit.swift`, `Rainbrook/Core/BoostPayer.swift`, `Rainbrook/Core/NWCPayment.swift`
- `Rainbrook/BoostModel.swift` (`manualShares` and each caller), `Rainbrook/BoostSheet.swift`,
  `Rainbrook/AutoBoostSettingsView.swift`
- `Tests/RainbrookCoreTests/BoostPayerTests.swift`, `Tests/RainbrookCoreTests/BoostAmountTests.swift`

## Files to change

- `Rainbrook/Core/BoostRoutingFee.swift` (new), `Rainbrook/BoostModel.swift`, `Rainbrook/BoostSheet.swift`,
  `Rainbrook/AutoBoostSettingsView.swift`
- `Tests/RainbrookCoreTests/BoostRoutingFeeTests.swift` (new), `Tests/RainbrookCoreTests/BoostPayerTests.swift`

## Do not touch

- All documents, `project.pbxproj`, the case file copy, `BoostSplit.swift`, `BoostAmount.swift` and
  `BoostPayer.swift`. If R-AMOUNT-6 needs a change of `BoostPayer.swift`, stop and report.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0036 §The routing fee item 2.
public enum BoostRoutingFee {
    /// The estimate for the parts that the app pays: for each part, 1,000 msat plus floor(part.msat / 1,000,000)
    /// msat. The total is rounded up to full sats.
    public static func estimateSats(parts: [BoostPart]) -> Int
}

/// The state of the boost sheet for one amount, before Send (ADR 0036 §Manual boost).
public struct ManualBoostPreview: Equatable, Sendable {
    public let shares: [BoostShare]
    /// The estimate for the shares that the app pays (msat more than 0). 0 when no share is paid.
    public let routingFeeSats: Int
    public init(amountSats: Int, destinations: [LiveValueDestination])
    public static let empty: ManualBoostPreview
}
```

## Constraints

- `BoostModel.manualPreview(track:amountSats:) -> ManualBoostPreview` replaces `manualShares`. It gives `.empty` when
  `BoostPlan.decideManual` does not give `.pay`.
- The sheet, in the section of the split, after the share rows: a `LabeledContent("Routing fees")` with the value
  "About N sats", with the identifier `manualBoostRoutingFee`. The row shows only when the preview has one or more
  shares.
- `AutoBoostSettingsView`: below the **Boost amount** row, a footer or secondary text "Routing fees are extra, about
  1 sat for each recipient." Look at how the screen shows other secondary text, and use the same style.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names musicindex ADR 0114 or ADR 0036 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BoostPayerTests` (R-AMOUNT-6): read the case of the copy whose name starts with `R-AMOUNT-3 item 3`. Make one
   keysend destination for each episode entry, with the share and the fee flag of the case. Pay the parts of
   `BoostSplit.parts` for `amount_msat / 1000` sats with `FakeWallet`. Each sent `NWCPayment` has an amount equal to
   the part of its entry in `parts_msat.episode`, in the same sequence. The test names musicindex ADR 0114
   R-AMOUNT-6 in its comment and in its failure message.
2. `BoostRoutingFeeTests`: 7 parts of 100,000 msat give 7 sats. 1 part of 2,000,000,000 msat (2,000,000 sats) gives
   1 + 2 = 3 sats. No part gives 0. A part of 500 msat gives 1 sat.
3. `BoostRoutingFeeTests` (R-AMOUNT-7): `ManualBoostPreview(amountSats: 100, destinations:)` with 2 keysend
   destinations has 2 shares and `routingFeeSats` 2. A preview with a lightning address share of 0 msat does not
   count that share. The test names musicindex ADR 0114 R-AMOUNT-7.
4. `swift test --build-system native` passes.
5. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

The main session reports these to the operator. Do not report them as met.

- The boost sheet shows "Routing fees" with "About N sats" below the split, before **Send**.
- The Auto-boost screen shows the routing fee text below **Boost amount**.

## Escalation

Stop and report, with no further change, in these conditions:

- `BoostPayer` changes an amount, or sends a fee limit to the wallet.
- A caller of `manualShares` needs a value that `ManualBoostPreview` does not give.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints"

Do not touch:
- the items of "Do not touch"

Acceptance criteria:
- the items of "Acceptance criteria", section "Mechanical"

Test commands:
- `swift test --build-system native`
- `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
