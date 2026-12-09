# Split amount task 001: Each boost part in millisats

- Decision: musicindex ADR 0114 R-AMOUNT-1 to R-AMOUNT-5 and R-VALUE-4 item 9, in
  `~/build/musicindex/docs/adr/0114-a-split-amount-is-calculated-in-millisats.md`. Rainbrook
  [ADR 0036](../archive/adr/0036-boosts.md) §The split, §The limits and §The history give the Rainbrook choices.
- Reference: `~/build/musicindex-lib/value/src/amount.rs` and `value/src/lib.rs` (`fractions`, `valid`,
  `parse_share`) at musicindex-lib `d58c134`. `value/tests/amounts.rs` shows how the Rust test reads the case file.
- Depends on: nothing.
- This task adds two new files in `Rainbrook/Core/`. The main session adds them to `project.pbxproj`. Do not change
  that file.

## Goal

The boost split gives one part in millisats for each entry with the same steps and the same IEEE 754 operations as
`split_amount` of musicindex-lib. Rainbrook passes each case of a copy of `value/cases/amounts.json`. The gate fails
when the copy differs from musicindex-lib.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Split of a boost | extend | Rainbrook/Core/BoostSplit.swift | Use `BoostAmount` for a live payload. Keep the API names `parts` and `shares`. |
| Part amount in the payment | extend | Rainbrook/Core/BoostPayer.swift | Send the millisats of each part. |
| Boost record | extend | Rainbrook/Core/BoostRecord.swift | `value_msat` is the millisats of the part. |
| Part result in the history | extend | Rainbrook/Core/BoostHistory.swift | Add the millisats of the part. |
| Spending record | extend | Rainbrook/BoostModel.swift | Record the millisats total rounded up to full sats. |
| Sheet row | extend | Rainbrook/BoostSheet.swift | Show the paid sats with 0 to 3 decimals. |
| Amount calculation | new | Rainbrook/Core/BoostAmount.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. `BoostSplit` has the old percent rules and no song block or app recipient. musicindex-lib has the Rust function only, and a Swift app cannot use a Rust crate. |
| Share text parser | new | Rainbrook/Core/BoostAmount.swift | Searched Rainbrook/Core/ on 2026-12-04. `LiveValue.split(from:)` is private and reads JSON values, not the text rule of `parse_share`. |
| Case file copy | new | Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json | Searched Tests/RainbrookCoreTests/Vectors on 2026-12-04. No copy exists. |

## Files to read

- `~/build/musicindex/docs/adr/0114-a-split-amount-is-calculated-in-millisats.md` (all)
- `~/build/musicindex-lib/value/src/amount.rs`, `value/src/lib.rs`, `value/tests/amounts.rs`,
  `value/cases/amounts.json`
- `docs/adr/0036-boosts.md` §The split, §The payment, §The limits, §The limits of a retry, §The history
- `Rainbrook/Core/BoostSplit.swift`, `BoostPlan.swift`, `BoostPayer.swift`, `BoostRecord.swift`, `BoostHistory.swift`,
  `LiveValue.swift`
- `Rainbrook/BoostModel.swift` (each use of `paidSats`, `unknownSats` and `.sats`), `Rainbrook/BoostSheet.swift`,
  `Rainbrook/BoostHistoryView.swift`
- `Tests/RainbrookCoreTests/BoostSplitTests.swift`, `BoostPayerTests.swift`, `BoostRecordTests.swift`,
  `BoostHistoryTests.swift`, `BoostPlanTests.swift`, `MusicIndexAPITests.swift` (how a test reads a file of
  `Vectors/`)
- `scripts/check.sh`

## Files to change

- `Rainbrook/Core/BoostAmount.swift` (new), `Rainbrook/Core/BoostSplit.swift`, `Rainbrook/Core/BoostPayer.swift`,
  `Rainbrook/Core/BoostRecord.swift`, `Rainbrook/Core/BoostHistory.swift`
- `Rainbrook/BoostModel.swift`, `Rainbrook/BoostSheet.swift`, and `Rainbrook/BoostHistoryView.swift` only if the type
  change breaks it
- `Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json` (new: a byte copy, `cp`, no edit)
- `Tests/RainbrookCoreTests/BoostAmountTests.swift` (new), `BoostSplitTests.swift`, and each other test file that the
  change breaks
- `scripts/check.sh`

## Do not touch

- All documents, `project.pbxproj`, and each file in `~/build/musicindex-lib` and `~/build/musicindex`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// musicindex ADR 0114: the part of each recipient entry of one payment, in millisats.
public enum BoostAmount {
    public struct Entry: Equatable, Sendable { public var share: Double?; public var fee: Bool }
    public struct SongBlock: Equatable, Sendable { public var remotePercentage: Double?; public var entries: [Entry] }
    public struct Payment: Equatable, Sendable {
        public var amountMsat: UInt64; public var appPercents: [Double]
        public var episode: [Entry]; public var songs: [SongBlock]
    }
    public struct Parts: Equatable, Sendable {
        public var app: [UInt64]; public var episode: [UInt64]; public var songs: [[UInt64]]
    }
    public enum Failure: Error, Equatable, Sendable { case appPercent, remotePercentage }

    public static func split(_ payment: Payment) throws(Failure) -> Parts
    /// R-AMOUNT-1 item 3.
    public static func wholeSats(_ msat: UInt64) -> UInt64
    /// The rule of `parse_share`.
    public static func parseShare(_ text: String) -> Double?
    /// The percentage of each share with the shares method (ADR 0075 R-VALUE-5), as `percentages` of the lib.
    public static func percentages(_ shares: [Double?]) -> [Double?]
}
```

`BoostPart` keeps `destination`, and gets `msat: Int64`. `sats` becomes a computed value `Int(msat / 1000)`.
`BoostShare` keeps `percent` and gets `msat: Int64`. `BoostPartResult` gets `msat: Int64`, stored with the key `msat`.
A history file with no `msat` key decodes `msat` as `sats × 1000`.

## Constraints

- Port `split_amount`, `fractions`, `valid`, `percent_total` and `take` line by line. Sum each list from left to right,
  starting at 0. `take` is `floor(Double(pool) * n / total)`, multiply first, then divide, then floor, then
  `min(pool)`. It gives 0 when `total <= 0` or `n <= 0`. A block with one entry gives (1, 1).
- `BoostSplit.shares` and `parts` call `BoostAmount.split` with `appPercents: []`, `songs: []` and one episode entry
  for each destination (`share: destination.split`, `fee: destination.fee`). An amount of 0, a negative amount and an
  overflow of `amountSats × 1000` give no part, as now.
- ADR 0036 §The split items 2 to 4: a `.node` part pays its millisats. A `.lightningAddress` part pays
  `wholeSats(msat) × 1000`. `parts` leaves out each part with a paid amount of 0. `shares` keeps each entry, with the
  paid amount in `msat`.
- `BoostShare.percent` comes from `BoostAmount.percentages` of the splits.
- `BoostPayer` sends `part.msat` as `amountMsat`. `BoostRecord` gives `value_msat` equal to `part.msat`.
  `value_msat_total` does not change.
- `BoostResult` gets `paidMsat` and `unknownMsat`. `BoostModel` records in `SpendingLimitStore` the paid and unknown
  millisats total rounded up to full sats. The retry record of `BoostModel` does the same with the `msat` of the
  changed parts. Keep `paidSats` and `unknownSats` only where a caller needs them.
- The sheet row shows `msat / 1000` sats with 0 to 3 decimals, for example "42.75 sats".
- `scripts/check.sh` gets one step before the Core tests. It compares the copy with
  `${MUSICINDEX_LIB:-$root/../../musicindex-lib}/value/cases/amounts.json` with `cmp`. When the file of the lib is
  missing, the step fails and says that the lib checkout is missing. When the files differ, the step fails with this
  text: "musicindex ADR 0114 R-VALUE-4 item 9: the case file copy differs from musicindex-lib. Copy
  value/cases/amounts.json of musicindex-lib to Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json again."
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names musicindex ADR 0114 or ADR 0036 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BoostAmountTests` reads the copy of the case file with `JSONSerialization`. For each case it builds a `Payment`
   (`share` with `parseShare`, a `null` or missing `remote_percentage` as nil, `address` ignored), and compares each
   part with `parts_msat`, or the failure with `error` (`app_percent`, `remote_percentage`). The test lists each case
   that differs, with its name. It also checks that the parts of each case total not more than the amount.
2. `BoostAmountTests` checks that the file has a case whose name starts with each of `R-AMOUNT-1`,
   `R-AMOUNT-2 item 3`, `R-AMOUNT-3 item 3`, `R-AMOUNT-4 item 4` and `R-AMOUNT-5`.
3. `BoostAmountTests`: `wholeSats` gives 0, 0, 1, 42 and 812 for 0, 999, 1,000, 42,750 and 812,250.
4. `BoostSplitTests`: a keysend part and a lightning address part with the same share of an odd amount give
   millisats and full sats. A lightning address part below 1 sat is not in `parts`. A keysend part of 500 msat is in
   `parts`. Correct each existing test that tested the old percent rule of a fee, and report each such test.
5. `BoostRecordTests`: `value_msat` is the millisats of the part.
6. `BoostHistoryTests`: a part result with no `msat` key decodes with `sats × 1000`.
7. `scripts/check.sh` fails when one byte of the copy changes. Do this check with a temporary copy, then restore the
   file. Report the output.
8. `swift test --build-system native` passes.
9. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None in this task. The main session reports the sheet row to the operator.

## Escalation

Stop and report, with no further change, in these conditions:

- A case of the file fails, and the cause is not a defect of the port.
- A caller needs a part amount and no rule of this file tells which amount to give.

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
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
