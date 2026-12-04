# Daily limit task 001: A custom daily limit and no limit

- Decision: [ADR 0039](../adr/0039-a-custom-daily-limit-and-no-limit.md). ADR 0036 §The limits and §The limits of a
  retry. ADR 0005 for Swift 6 and the gate.
- Depends on: nothing.
- This task adds a new app file. Add it to `Rainbrook.xcodeproj/project.pbxproj` in the same way as
  `Rainbrook/AutoBoostSettingsView.swift`, with the next free IDs `000000000000000000000212` and
  `000000000000000000000213`.

## Goal

The listener can set the daily limit to one of six amounts, to a custom amount from 1 to 1,000,000 sats, or to no
limit. The Wallet section and the Auto-boost screen show the same setting with one shared view.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Daily limit model and store | extend | Rainbrook/Core/SpendingLimit.swift | Replace the `Int` limit with the typed value of ADR 0039 item 4. Keep the keys. |
| Boost decision | extend | Rainbrook/Core/BoostPlan.swift | Read the typed limit. No other change. |
| Settings draft | extend | Rainbrook/Core/StreamSettingsDraft.swift | Replace `dailyLimitSats` with `dailyLimit`. |
| Retry limit check | extend | Rainbrook/BoostModel.swift | Read the typed limit in the retry check. |
| Daily limit picker | new | Rainbrook/DailyLimitPicker.swift | Searched Rainbrook/ and ~/build/musicindex-lib on 2026-12-03. Two screens have the same `Picker` copy (`WalletSettingsView.swift:55`, `AutoBoostSettingsView.swift:84`). The new view replaces both. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0039-a-custom-daily-limit-and-no-limit.md` (all)
- `Rainbrook/Core/SpendingLimit.swift`, `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/StreamSettingsDraft.swift`
- `Rainbrook/BoostModel.swift` lines 195 to 215 and 438 to 455, `Rainbrook/SettingsView.swift`,
  `Rainbrook/WalletSettingsView.swift`, `Rainbrook/AutoBoostSettingsView.swift`
- `Tests/RainbrookCoreTests/SpendingLimitTests.swift`, `BoostPlanTests.swift`, `StreamSettingsDraftTests.swift`

## Files to change

- `Rainbrook/Core/SpendingLimit.swift`, `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/StreamSettingsDraft.swift`
- `Rainbrook/BoostModel.swift`, `Rainbrook/SettingsView.swift`, `Rainbrook/WalletSettingsView.swift`,
  `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/DailyLimitPicker.swift` (new)
- `Rainbrook.xcodeproj/project.pbxproj` (the new file only)
- `Tests/RainbrookCoreTests/SpendingLimitTests.swift`, `BoostPlanTests.swift`, `StreamSettingsDraftTests.swift`, and
  each other test file that the type change breaks

## Do not touch

- All documents. Each file that is not in "Files to change", unless the type change breaks it. Report each such file.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0039 item 4: the daily limit is an amount in sats, or no limit.
public enum DailyLimit: Hashable, Sendable {
    case sats(Int)
    case noLimit
    /// ADR 0039 item 2.
    public static let customRange = 1...1_000_000
}

public struct SpendingLimit {
    public static let defaultDailySats = 1000
    public static let choices = [100, 500, 1000, 2500, 5000, 10000]   // no change
    public let daily: DailyLimit          // replaces `dailySats`
    /// The sats left on the day, or nil with no limit.
    public func remaining(on day: String) -> Int?
    /// No limit permits each positive amount (ADR 0039 item 3).
    public func permits(_ amount: Int, on day: String) -> Bool
}

public struct SpendingLimitStore {
    // Keys: "rainbrook.dailyLimitSats" (no change) and the new "rainbrook.dailyLimitOff" (Bool).
    public var limit: SpendingLimit
    /// `.noLimit` sets the Bool key and keeps the stored amount. `.sats` stores the amount and clears the Bool key.
    public func setDailyLimit(_ limit: DailyLimit)
}
```

`StreamSettingsDraft` gets `dailyLimit: DailyLimit` and `savedDailyLimit` in place of the two `Int` fields.

`DailyLimitPicker` is a SwiftUI view with `@Binding var dailyLimit: DailyLimit`:

- A `Picker("Daily limit", ...)` with eight rows: the six amounts as "N sats", **Custom** and **No limit**.
- An amount of `choices` selects its row. Another amount selects **Custom**.
- With **Custom**, one row follows: a `TextField("Sats each day", value:, format: .number)` with the number pad. A
  value in `customRange` sets `dailyLimit`. A value out of the range does not change `dailyLimit`. When the listener
  selects **Custom**, the field starts with the last amount.
- Accessibility identifiers: the caller passes the identifier of the picker, so the two screens keep
  `dailyLimitPicker` and `autoBoostDailyLimitPicker`. The field has `<pickerIdentifier>CustomField`.

## Constraints

- `Rainbrook/Core/` imports only `Foundation`. Code must compile in Swift 6 language mode with strict concurrency.
- A stored amount out of `customRange` reads as `defaultDailySats`. A stored amount in the range reads as that amount,
  also when it is not one of `choices`.
- `BoostPlan` gives `.overDailyLimit(remainingSats:)` only with a `.sats` limit. Do not change `BoostSkipReason`.
- The retry check of `BoostModel` (ADR 0036 §The limits of a retry) uses `permits`. With no limit it does not stop.
- The row "Sats sent today" does not change.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0039 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `SpendingLimitTests`: `.noLimit` permits 1 and 10,000,000 sats, and `remaining` gives nil.
2. `SpendingLimitTests`: a stored amount of 750 reads as `.sats(750)`. A stored amount of 0 and of 1,000,001 reads
   as `.sats(1000)`. No stored value reads as `.sats(1000)`.
3. `SpendingLimitTests`: `setDailyLimit(.noLimit)` reads as `.noLimit`. Then `setDailyLimit(.sats(750))` reads as
   `.sats(750)`. After `.sats(750)` then `.noLimit`, the amount key still holds 750.
4. `BoostPlanTests`: with `.noLimit` and a large spent total, the plan pays. It never gives `.overDailyLimit`.
5. `StreamSettingsDraftTests`: a change from `.sats(1000)` to `.noLimit` alone makes the draft changed.
6. `swift test --build-system native` passes.
7. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

The visual criteria of ADR 0039. The main session reports them to the operator. Do not report them as met.

## Escalation

Stop and report, with no further change, in these conditions:

- A caller of `dailySats` needs a number with no limit, and no rule of ADR 0039 tells what to give.
- The shared picker cannot keep the two accessibility identifiers.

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
