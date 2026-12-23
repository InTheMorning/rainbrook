# Mockup task 020: The boost sheet with Payments, Auto-boost and Boost history

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 14, 28 and 52 to 58, and
  its visual criteria for the boost sheet. ADR 0036 §Manual boost, §The history and §The retry. musicindex ADR 0082
  R-ROUTES-1 to R-ROUTES-5 and ADR 0068 R-STATUS-1 in `~/build/musicindex/docs/adr/`.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 10, second of two task packets.
- Depends on: mockup task 019 (`docs/tasks/mockup-task-019-boost-sheet-models.md` in commit `4873cdc`) (`BoostRoutes`, `BoostSheetText` and
  `BoostHistoryText.resultLine(for:)`). It is in the working tree and has no commit. Use its API. Do not change its
  files, except where §Files to change names them.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

- Operator choice, 2026-12-06: the Boosts screen keeps the row **Boost history** last (ADR 0040 item 28, revised).
  The row and the boost sheet show one history view.
- Each other choice is selected by Rainbrook on 2026-12-06:
  - The leading button is **Cancel** before **Send** and **Close** after **Send**, as now. After **Send**, nothing
    is left to cancel, and the boost continues when the sheet closes.
  - One view, `BoostHistoryList`, draws the entries of items 57 and 58. The boost sheet shows it as a section. The
    Boosts screen shows it in a screen with the title "Boost history". `BoostHistoryView` and
    `BoostHistoryDetailView` go away.
  - An entry opens in place with a `DisclosureGroup`. The open content keeps **Retry** of ADR 0036 §The retry, the
    failure reason of a failed part and the count of attempts.
  - After **Send**, the new entry is at the top and open (item 54).
  - A row of **Payments** opens in place with a `DisclosureGroup`. **Copy** puts the full address on
    `UIPasteboard.general` and shows "Copied" for 2 seconds. The info menu of the player does the same.
  - The bar of **Payments** has a height of 8 points, a gap of 2 points and a minimum segment of 3 points. It uses
    the full width of the row. The split bar of a row is 64 × 6 points (R-ROUTES-4 item 3). The share color is the
    `track` entity color of `ColorTokens`. The share track color is the system fill color.
  - An override row opens `BoostOverrideSheet` with that one target. The player gives the targets to the boost
    sheet. The player and the sheet use one function for the targets, the function that the auto-boost line of the
    player uses now.
  - **Auto-boost settings** opens `SettingsView` in a sheet over the boost sheet, at the Auto-boost screen. **Done**
    closes that sheet, and the boost sheet shows again (item 14). The back button of the Auto-boost screen goes to
    **Boosts** and then to the Settings root.

## Goal

The boost sheet has the target lines and the four sections of item 52: the send group, **Payments**, **Auto-boost**
and **Boost history**. The Boosts screen opens the same history.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Sheet models | reuse | Rainbrook/Core/BoostRoutes.swift | Task 019 gives the bar, the names line, the groups and the rows. |
| Sheet texts | reuse | Rainbrook/Core/BoostSheetText.swift | Task 019 gives each text. |
| History texts | reuse | Rainbrook/Core/BoostHistory.swift | `BoostHistoryText.resultLine(for:)`, `label(for:)`, `reason(for:)` and `path(for:)`. |
| Boost sheet | extend | Rainbrook/BoostSheet.swift | The four sections. |
| History view | extend | Rainbrook/BoostHistoryView.swift | Becomes `BoostHistoryList`, one view for the sheet and the Boosts screen. |
| Override sheet | reuse | Rainbrook/BoostOverrideSheet.swift | The override row opens it. |
| Settings | extend | Rainbrook/SettingsView.swift | Opens at the Auto-boost screen when the boost sheet asks. |
| Boosts screen | extend | Rainbrook/BoostsSettingsView.swift | The **Boost history** row opens `BoostHistoryList`. |
| Player | extend | Rainbrook/PlayerView.swift | Gives the override targets and the auto-boost line to the sheet. |

## Files to read

- ADR 0040 items 12 to 15, 26 to 29 and 52 to 58. ADR 0036 §Manual boost, §The history and §The retry.
- musicindex ADR 0082 §Decision.
- Task 019 and its files.
- Each file of §Files to change, and `Rainbrook/BoostModel.swift`, `Rainbrook/AutoBoostSettingsView.swift` (or the
  file that holds `AutoBoostSettingsView`) and `Rainbrook/PlayerView.swift`.

## Files to change

- Changed: `Rainbrook/BoostSheet.swift`, `Rainbrook/BoostHistoryView.swift`, `Rainbrook/SettingsView.swift`,
  `Rainbrook/BoostsSettingsView.swift`, `Rainbrook/PlayerView.swift`, `Rainbrook/Core/BoostHistory.swift` (only the
  removal of `summary(for:)` when no caller stays), `Tests/RainbrookCoreTests/BoostHistoryTests.swift` (only the
  removal of the tests of `summary(for:)`)
- A new view file is permitted when a view of the sheet is longer than 150 lines. Name it in the report.

## Do not touch

- All documents and `project.pbxproj`.
- `BoostRoutes.swift` and `BoostSheetText.swift`. Report a defect in them. Do not correct it.

## Constraints

### The sheet (item 52)

- The title is **Boost**. Below it, the title and the artist of the target.
- The sections are in this sequence: the send group, **Payments**, **Auto-boost**, **Boost history**.

### The send group (items 53 and 54)

- **Amount** starts at **Boost amount**. **Message** starts empty. The estimate text of `BoostSheetText` is below
  **Message**. The main button has the prominent style and the text "Send N sats".
- The field rules of the present sheet stay: the amount range text and the message length limit.
- After **Send**, the group shows the result text of `BoostModel.sendManualBoost`. "Payment details" goes away.

### Payments (item 55)

- The bar, the names line, the groups **Recipients** and **Fees**, the rows and the footer of `BoostRoutes` and
  `BoostSheetText`. The bar has the accessible name of `BoostRoutes`. The names line is hidden from VoiceOver.
- The address of a row uses a monospaced font and one line with an ellipsis at the end.
- With no share, the section does not show.

### Auto-boost (item 56)

- The rows: the auto-boost line of the player, one override row for each target, and **Auto-boost settings**. The
  footer text of `BoostSheetText`.

### Boost history (items 57 and 58)

- The rows of item 57, newest first. A row has a touch target of 44 points or more.
- The open entry shows each part with its name, its sats and its result word with its mark, then the message.
- The footer text of item 58.
- With no entry, the text "No boosts yet."

### All code

- Swift 6 language mode with strict concurrency.
- Each control has a touch target of 44 points or more and a VoiceOver name.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. A search of `Rainbrook/` for `Payment details`, `BoostHistoryDetailView` and `BoostHistoryText.summary` gives no
   result.
2. A search of `Rainbrook/BoostSheet.swift` for `BoostRoutes(` and `BoostSheetText.` gives one result or more.
3. A search of `Rainbrook/BoostsSettingsView.swift` for `Boost history` gives one result.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. Open the boost sheet while a track with a value block plays. The sheet shows the four sections in the sequence
   of item 52.
2. **Payments** shows the bar, the names line and the groups. A fee segment has stripes. Compare it with the value
   routes of the same feed on musicindex.org.
3. Tap a row of **Payments**. The full address shows with **Copy**, and the type and the shares lines.
4. Send a boost. The sheet stays open, the result shows, and the new entry is open at the top of **Boost history**.
5. Tap **Auto-boost settings**. Settings opens at the Auto-boost screen. Tap **Done**. The boost sheet shows again.
6. Open **Settings › Boosts › Boost history**. It shows the same entries as the sheet.

## Escalation

Stop and report, with no further change, in these conditions:

- The API of task 019 is different from its packet.
- `SettingsView` cannot open at the Auto-boost screen with a small change of its navigation.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
