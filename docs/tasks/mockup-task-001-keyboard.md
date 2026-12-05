# Mockup task 001: The on-screen keyboard closes as in the system apps

- Decision: [ADR 0043](../adr/0043-the-on-screen-keyboard-closes-as-in-system-apps.md) items 1 to 5.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 1.
- Depends on: no task.
- Operator choice, selected by Rainbrook, 2026-12-05 (ADR 0043 §Open Points): the **Done** button runs one action
  that ends the editing of the current field. The modifier needs no `@FocusState` binding for each field. Only the
  station editor uses `@FocusState`, for the Return sequence of item 3.
- Operator choice, selected by Rainbrook, 2026-12-05: the modifier has two places. A screen applies `.screen`, and it
  adds the scroll rule and the **Done** button. A part of a screen applies `.part`, and it adds nothing. Two
  **Done** buttons above one keyboard are a defect, and `DailyLimitPicker` and `WalletSettingsView` are parts of
  other screens.
- Operator choice, selected by Rainbrook, 2026-12-05: **Done** shows above each keyboard of a screen with the
  modifier. It also shows above a keyboard with a Return key. ADR 0043 item 2 requires it for the number pad and for a
  field with more than one line. The record does not forbid it for other keyboards.
- The main session adds the new file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The user can close each on-screen keyboard of the app. A scroll of the screen closes it. A **Done** button above the
keyboard closes it. In the station editor, Return moves to the next field. `scripts/check.sh` finds each Swift file
with a text field that does not apply the shared modifier.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Keyboard modifier | new | Rainbrook/KeyboardDismissal.swift | Searched Rainbrook/, ~/build/musicindex-lib and ~/build/HitIt for scrollDismissesKeyboard, a keyboard toolbar, FocusState and submitLabel on 2026-12-05. None exists. |
| Gate | extend | scripts/check.sh | Add one step after the design token step. |
| Settings screen | extend | Rainbrook/SettingsView.swift | It holds the Form of the parts WalletSettingsView and DailyLimitPicker. |
| Auto-boost screen | extend | Rainbrook/AutoBoostSettingsView.swift | Two number fields, and the part DailyLimitPicker. |
| Station editor | extend | Rainbrook/StationEditorView.swift | Four single-line fields in sequence. |
| Override sheet | extend | Rainbrook/BoostOverrideSheet.swift | One number field. |
| Boost sheet | extend | Rainbrook/BoostSheet.swift | A number field and a field with more than one line. |
| Wallet part | extend | Rainbrook/WalletSettingsView.swift | A part of the Settings Form. |
| Daily limit part | extend | Rainbrook/DailyLimitPicker.swift | A part of the Settings Form and of the Auto-boost Form. |

## Files to read

- `docs/adr/0043-the-on-screen-keyboard-closes-as-in-system-apps.md`
- Each file in "Files to change"
- `scripts/check.sh`

## Files to change

- `Rainbrook/KeyboardDismissal.swift` (new)
- `Rainbrook/SettingsView.swift`, `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/StationEditorView.swift`,
  `Rainbrook/BoostOverrideSheet.swift`, `Rainbrook/BoostSheet.swift`, `Rainbrook/WalletSettingsView.swift`,
  `Rainbrook/DailyLimitPicker.swift`
- `scripts/check.sh`

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/` and each test file.
- The values, the bindings, the save behavior and the texts of each field. This task changes only how the keyboard
  closes.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0043 item 5: the place of a view that applies the keyboard modifier.
enum KeyboardDismissalPlace {
    /// A screen: a Form, a List or a ScrollView that the user scrolls.
    case screen
    /// A part of a screen. The screen applies `.screen`.
    case part
}

extension View {
    /// ADR 0043 items 1, 2 and 5.
    func keyboardDismissal(_ place: KeyboardDismissalPlace = .screen) -> some View
}
```

## Constraints

- `.screen` applies `.scrollDismissesKeyboard(.interactively)` (ADR 0043 item 1). It also adds one toolbar item with
  the placement `.keyboard`: a flexible space, then a button **Done** (ADR 0043 item 2). The button ends the editing
  of the current field, for example with
  `UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)`.
- `.part` returns the view with no change.
- Apply `.screen` to the root Form of `SettingsView`, `AutoBoostSettingsView`, `StationEditorView`,
  `BoostOverrideSheet` and `BoostSheet`. Apply `.part` in `WalletSettingsView` and `DailyLimitPicker`.
- A sheet is a new screen. `BoostOverrideSheet` applies `.screen` also when `AutoBoostSettingsView` shows it.
- The station editor (ADR 0043 item 3): use one `@FocusState` with a case for each field. The fields are **Name**,
  **Stream**, **Alternate stream** and **Live value address**, in that sequence. Each field except the last has
  `.submitLabel(.next)`, and Return moves the focus to the next field. The last field has `.submitLabel(.done)`,
  and Return removes the focus. Keep the `urlField` helper, and give it the focus value as a parameter.
- The other single-line fields keep the system Return, which closes the keyboard.
- The `scripts/check.sh` step comes after the design token step and before the Core tests. Its name is
  `==> On-screen keyboard (ADR 0043)`. For each Swift file in `Rainbrook/` that contains `TextField(`,
  `SecureField(` or `TextEditor(`, the file must also contain `.keyboardDismissal(`. The failure message is:

  ```text
  ADR 0043 item 5: FILE has a text field but does not apply the shared keyboard modifier. Add .keyboardDismissal() to the root Form of the screen, or .keyboardDismissal(.part) when a parent screen applies it.
  ```

  FILE is the path of each file that fails. The step lists each such file, then fails.
- The Swift code uses Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0043 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `scripts/check.sh` passes with all changes in place. Run it as
   `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
2. The new step fails on a file with a text field and no modifier. Prove it: remove `.keyboardDismissal(.part)` from
   `DailyLimitPicker.swift`, run the step, read the message, and put the line back. Give the output in the report.
3. Each of the seven view files contains `.keyboardDismissal(`. Only the five screens of the constraints use the
   `.screen` place.
4. `StationEditorView.swift` has four `.submitLabel(` calls: three `.next` and one `.done`.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. In Settings, tap **Boost amount** and scroll the screen. The keyboard closes.
2. In each number field and in the boost message, tap **Done** above the keyboard. The keyboard closes. One
   **Done** button shows, not two.
3. In the station editor, Return moves from **Name** to **Stream**, and so on to **Live value address**. Return in
   the last field closes the keyboard.

## Escalation

Stop and report, with no further change, in these conditions:

- A view in the list has no Form, List or ScrollView at its root.
- The toolbar item with the placement `.keyboard` does not compile in one of the views.
- A Swift file outside the list contains a text field.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed file
- do not commit and do not stage
