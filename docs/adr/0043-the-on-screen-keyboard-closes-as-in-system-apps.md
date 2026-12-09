# ADR 0043: The on-screen keyboard closes as in the system apps

- Status: accepted. Phase 1 of the mockup build plan gives the code. The visual criteria are open.
- Operator choice, 2026-12-05: the operator accepted this record as written. The orchestrator session relayed the
  answer.
- Date: 2026-12-05
- Bar: opposite choice by mistake. On 2026-12-05 the app has six number fields, and the user cannot close
  their keyboard. Without this record, each new field can cause that defect again.
- Class: durable. The rule describes the iOS platform behavior. It applies to each screen design.
- Operator choice, 2026-12-05: when the app is built, the on-screen keyboard closes "like in normal apps".
- Related: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) moves the fields of Settings, the boost
  sheet and the station editor. This record applies to each field on each screen.

## Context

- These Swift files have a text field on 2026-12-05:
  - `Rainbrook/BoostSheet.swift`: the amount (`.numberPad`) and the message (more than one line).
  - `Rainbrook/AutoBoostSettingsView.swift`: the boost amount and the minimum play time (`.numberPad`).
  - `Rainbrook/WalletSettingsView.swift`: the boost amount (`.numberPad`), the boost message (more than one line),
    **From** and **App name**.
  - `Rainbrook/DailyLimitPicker.swift`: the custom daily limit (`.numberPad`).
  - `Rainbrook/BoostOverrideSheet.swift`: the boost amount (`.numberPad`).
  - `Rainbrook/StationEditorView.swift`: the name and three URL fields (`.URL`).
- No Swift file uses `scrollDismissesKeyboard`, a keyboard toolbar or `@FocusState`.
- On an iPhone, the number pad has no Return key. Thus the keyboard of each `.numberPad` field stays open until the
  sheet closes. This is an inference from the source. No run on a device confirmed it.
- A field with more than one line uses Return for a new line. Thus Return does not close its keyboard.

## Decision

1. Each scroll view, list and form that contains a text field closes the keyboard when the user scrolls it. In
   SwiftUI, this is `.scrollDismissesKeyboard(.interactively)`.
2. Each keyboard that has no Return key that closes it has a **Done** button above the keyboard. A tap on **Done**
   closes the keyboard. This applies to the number pad, the decimal pad and each field with more than one line.
3. In a single-line field, Return closes the keyboard. The user fills some groups of fields in sequence, such as the
   station editor. In such a group, Return moves to the next field, and Return in the last field closes the keyboard. The Return key shows
   **Next** or **Done** for that action (`.submitLabel`).
4. When a field loses focus, the value applies with the save method of its screen (ADR 0048 §The save method). A
   field does not keep a value that the user cannot see.
5. The app uses one shared modifier for items 1 and 2. A view with a text field applies that modifier. A view does
   not write its own copy of the **Done** button.

## How This Decision Is Checked

Mechanical:

- `scripts/check.sh` searches each Swift file in `Rainbrook/` for `TextField(`, `SecureField(` and `TextEditor(`.
  Each file that has one also applies the shared modifier of item 5. The failure message names this record and the
  modifier. This check exists because the defect of the Context section occurred.

Visual, for the operator:

- On an iPhone, open each field of the Context list. Scroll the screen: the keyboard closes.
- In each number field and in each boost message, tap **Done** above the keyboard: the keyboard closes.
- In the station editor, Return moves from the name to the stream, and so on to the last field. Return in the last
  field closes the keyboard.
- These checks need a Mac and an iPhone or a simulator. Until that run, the gate is open.

## Open Points

- The task packet chooses how the shared modifier closes the keyboard: a `@FocusState` binding for each field, or one
  action that ends the editing of the current field. The result of items 1 and 2 is the same.
- The search field of ADR 0042 uses the system search field. The system closes its keyboard with the Search key and
  with a scroll of the results. Item 1 still applies to the result list.

## Alternatives Considered

### A tap outside the field closes the keyboard

The system apps do not do this in a form. A tap outside a field can also hit a row or a button by mistake.

### Only the Return key

The number pad has no Return key, so this does not close the keyboard of a number field.
