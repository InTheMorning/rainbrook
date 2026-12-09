# Auto-boost scope task 002: The Auto-boost screen and the wiring in the app

- Decision: [ADR 0036](../archive/adr/0036-boosts.md) §Settings, §Where auto-boost applies and §The limits.
  [ADR 0038](../adr/0038-socket-io-timing-and-auto-boost.md) rules 8 to 11. ADR 0005 for Swift 6 and the gate.
- Plan: [auto-boost scope plan](../plans/auto-boost-scope-plan.md).
- Depends on: [task 001](auto-boost-scope-task-001-core.md). Start this task only after the main session commits
  task 001.

## Goal

1. The Wallet section of Settings gets the row **Auto-boost**. The row shows "On" or "Off" and opens the Auto-boost
   screen (ADR 0036 §Settings).
2. The Auto-boost screen shows the groups of ADR 0036 §Where auto-boost applies that apply to a station. The plan
   gives the rows of this phase.
3. `BoostModel` gives the switch **Stations and live items** to the trigger, and gives `inScope` and the daily song
   record to `BoostPlan.decide`.
4. `BoostModel` adds the song identity to the daily song record in the same step as `paidBlocks`, and saves the
   record through `DailySongRecordFileStore`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Settings sheet | extend | Rainbrook/SettingsView.swift | Load and save the three new draft values. |
| Wallet section | extend | Rainbrook/WalletSettingsView.swift | Replace the auto-boost rows with one navigation row. |
| Boost model | extend | Rainbrook/BoostModel.swift | Give the scope to the trigger and the record to the plan. |
| Daily song record and store | reuse | docs/tasks/auto-boost-scope-task-001-core.md | Task 001 adds them in `Rainbrook/Core/DailySongRecord.swift`. |
| Boost settings and draft | reuse | Rainbrook/Core/BoostSettings.swift | Task 001 adds the three settings. |
| Daily spending | reuse | Rainbrook/Core/SpendingLimit.swift | The sats sent today come from `SpendingLimitStore().limit`. |
| Auto-boost screen | new | Rainbrook/AutoBoostSettingsView.swift | Searched rainbrook and ~/build/musicindex-lib on 2026-12-03. The auto-boost rows are inline in `WalletSettingsView`. No screen exists. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0036-boosts.md` §Settings, §Where auto-boost applies and §The limits
- `docs/adr/0038-socket-io-timing-and-auto-boost.md` rules 8 to 11
- `docs/plans/auto-boost-scope-plan.md` §The rows of this phase
- `Rainbrook/SettingsView.swift`, `Rainbrook/WalletSettingsView.swift`, `Rainbrook/BoostModel.swift`
- `Rainbrook/TrackInfoModel.swift` (read only: the callers of `BoostModel`)
- `Rainbrook/Core/BoostSettings.swift`, `Rainbrook/Core/StreamSettingsDraft.swift`,
  `Rainbrook/Core/DailySongRecord.swift`, `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/SpendingLimit.swift`
- `~/.agents/skills/apple-hig/SKILL.md` and `~/.agents/skills/swiftui-specialist/SKILL.md`
- `Rainbrook.xcodeproj/project.pbxproj`: the entries of `BoostHistoryView.swift`

## Files to change

- `Rainbrook/AutoBoostSettingsView.swift` (new)
- `Rainbrook/WalletSettingsView.swift`, `Rainbrook/SettingsView.swift`, `Rainbrook/BoostModel.swift`
- `Rainbrook.xcodeproj/project.pbxproj`: one file reference and one build file for `AutoBoostSettingsView.swift`.
  Copy the shape of the `BoostHistoryView.swift` entries. Use new unique IDs.

## Do not touch

- `Rainbrook/Core/` and `Tests/`. If a Core change is necessary, stop and report.
- `Rainbrook/TrackInfoModel.swift`. The Socket.IO key path already goes through `BoostModel.icyText`. The trigger
  keeps the scope of each candidate there.
- All documents.

## Implementation steps

1. `SettingsView`: give the three new values of `BoostSettings` to the draft, and save them in `save()`, as for
   `liveBlocks`.
2. `AutoBoostSettingsView`: a `Form` with bindings to the draft values. It has the sections of the plan
   §The rows of this phase. The **Live show blocks** rows have `.disabled(!stationsAndLiveItems)` (ADR 0038
   rule 10). The **Limit** section has the same **Daily limit** picker as the Wallet section, and one row with the
   sats sent today.
3. `WalletSettingsView`: remove the **Auto-boost** toggle, the **Minimum play time** field and the **Live show
   blocks** rows. Add one `NavigationLink` with the title **Auto-boost** and the value "On" or "Off". Keep
   **Boost amount**, **Boost message**, **From**, **App name**, **Boost history** and the result line. Keep each
   `accessibilityIdentifier` on the control that moves.
4. `BoostModel`:
   - Before each call of `trigger.receiveIcyText` and `trigger.selectedTrack`, set
     `trigger.stationsAndLiveItems` from `BoostSettings()`.
   - Keep a `DailySongRecord` in memory. Load it from `DailySongRecordFileStore` in `init`, as the history loads.
     The file is `Rainbrook/auto-boost-songs.json` in the Application Support folder.
   - In `boost(_:)`, give `inScope: completed.inScope`, and give the record only when **Once per song each day** is
     on.
   - In the `.pay` case, insert the song identity in the same step as `paidBlocks.insert`, before the first part.
     Then save the record in a `Task`. A payload with no song identity adds nothing.
   - `sessionEnded()` does not clear the daily song record.

## Constraints

- Each control has a touch target of 44 points. Buttons have title case. Rows have sentence case. A disabled group
  shows its rows in the disabled style, and its footer says why: "Turn on Stations and live items to use these."
- Use only the shown words of ADR 0036 §Where auto-boost applies, ADR 0038 rule 9 and the plan. Do not add a new
  shown word. A footer sentence is not a new shown word.
- The settings sheet keeps one **Save**. The Auto-boost screen has no **Save** of its own.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `swift test --build-system native` passes with no change to a test.
2. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes. If `xtool` is not on the PATH, report this criterion as open.
3. `grep -n "Rule 10 has no effect" Rainbrook/` gives no line.
4. `BoostModel` calls `paidBlocks.insert` and the record insert in one synchronous block with no `await` between
   them. The main session checks this in the diff.

### Visual

A person must examine these items on an iPhone. The main session reports each item as open until a person
completes it.

1. Settings shows the row **Auto-boost** with "Off" by default. A tap opens the Auto-boost screen.
2. The screen shows the groups of the plan. **Once per song each day**, **Stations and live items** and **Songs**
   are on. The other three block switches are off.
3. With **Stations and live items** off, the **Live show blocks** rows are gray, and the footer says why.
4. With **Stations and live items** off, a V4V station track heard from its start to its end gives no auto-boost.
5. With **Once per song each day** on, the same song gets one auto-boost in one day, also after a restart of the app.

## Escalation

Stop and report, with no further change, in these conditions:

- A Core change is necessary.
- The navigation row cannot open the screen from the settings sheet with the draft bindings.
- A shown word that is not in the ADRs or the plan seems necessary.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the steps of "Implementation steps"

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
