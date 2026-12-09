# Mockup task 019: The models of the boost sheet in Core

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 52 to 58. ADR 0036
  §The split, §The routing fee and §The history. musicindex ADR 0082 R-ROUTES-1 to R-ROUTES-5, ADR 0076
  R-ADDRESS-1, ADR 0075 R-VALUE-5 and ADR 0068 R-STATUS-1 in `~/build/musicindex/docs/adr/`.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 10, first of two task packets. Task 020
  gives the views.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-06.

- The names line follows musicindex ADR 0082 R-ROUTES-2: "Name 40.0 % · Name 25.0 % · Name 15.0 % · 3 more
  20.0 %". ADR 0040 item 55 writes ", N more". A Rainbrook ADR cites a shared rule and does not change it, so the
  shared rule applies.
- The bar follows R-ROUTES-1 items 2 to 5 and 8: the sequence, the "Other" segment and the accessible name. The
  sizes in pixels are for the view of task 020.
- The percentage of a row is the `percent` of `BoostShare` (the shares method), with one decimal and " %". The sats
  are the `msat` of `BoostShare` with 0 to 3 decimals, as `BoostSheet.paidAmount` gives them now.
- The short address comes from `shortAddress(text:)` of `MusicIndexFFI` (musicindex ADR 0076 R-ADDRESS-1). A
  Lightning address is `name@host`.
- The type of the open row is "Lightning address" for `.lightningAddress` and "Lightning node" for `.node`
  (R-ROUTES-5 item 4).
- "Shares: N of TOTAL": N is the `split` of the destination and TOTAL is the sum of the `split` values of all
  shares, each with 0 to 2 decimals.
- A fee row also shows "N % of the total", with N the percentage of the row (ADR 0040 item 55).
- The footer of **Payments** is "The split of NAME for N sats." NAME is `TrackDisplay.album` when it is not empty,
  else the track title.
- The estimate text is "Routing fees are extra: about N sats for N payments." With one payment: "for 1 payment". The
  count is the number of shares with `msat` above 0.
- The main button is "Send N sats" with the amount of the field.
- The result line of a history entry (item 57), in this sequence of checks:
  1. A part failed: "✕ N of M payments failed".
  2. Else a part is not known: "? N of M payments not known yet".
  3. Else, with more than one part: "✓ All N payments confirmed". With one part: "✓ Payment confirmed".
  The mark and the words are one text, so that color is not the only sign (R-STATUS-1).
- The result word of a part (item 58) is "Confirmed", "Failed" or "Not known yet". "Unknown" goes away. The
  glossary of musicindex has "Not known yet" (musicindex `30fd6e8`).
- The Auto-boost section (item 56):
  - The value of **Auto-boost settings** is "On, N sats" with the boost amount, or "Off".
  - The title of an override row is "For this release" for `.release` and "For this station" for `.station`.
    `BoostOverrideTarget` has no show, so no "For this show" row shows until a record adds a show target.
  - The value of an override row is "N sats" for `.amount(N)`, "Never" for `.never`, and "Default" with no override.

## Goal

Core gives each text and each value that the boost sheet shows, so that task 020 only draws them.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Split | reuse | Rainbrook/Core/BoostSplit.swift | `BoostShare` gives the percentage and the paid millisats. |
| Fee estimate | reuse | Rainbrook/Core/BoostRoutingFee.swift | `ManualBoostPreview` gives the shares and the estimate. |
| Destination | reuse | Rainbrook/Core/LiveValue.swift | `LiveValueDestination` gives the name, the address, the split and the fee flag. |
| Short address | reuse | Vendor/musicindex-ffi/MusicIndexFFI | `shortAddress(text:)` of the binding. |
| History texts | extend | Rainbrook/Core/BoostHistory.swift | `BoostHistoryText` gets the result line and the new result word. `summary(for:)` goes away when no caller stays. |
| Overrides | reuse | Rainbrook/Core/BoostOverride.swift | `BoostOverrideTarget` and `BoostOverrideChoice`. |
| Value routes | new | Rainbrook/Core/BoostRoutes.swift | Searched Rainbrook/Core and /home/citizen/build/musicindex-lib on 2026-12-06. No code makes the bar, the names line or the groups of R-ROUTES. |
| Sheet texts | new | Rainbrook/Core/BoostSheetText.swift | Searched Rainbrook/Core on 2026-12-06. `BoostStatusText` and `AutoBoostLine` give other texts. No code gives the texts of items 53 and 56. |

## Files to read

- ADR 0040 items 52 to 58. ADR 0036 §The split, §The routing fee and §The history.
- musicindex ADR 0082 (all of §Decision), ADR 0076 R-ADDRESS-1 and ADR 0075 R-VALUE-5.
- `Rainbrook/BoostSheet.swift`, `Rainbrook/BoostHistoryView.swift`, `Rainbrook/BoostOverrideSheet.swift`.
- Each file of "Base components".

## Files to change

- New: `Rainbrook/Core/BoostRoutes.swift`, `Rainbrook/Core/BoostSheetText.swift`,
  `Tests/RainbrookCoreTests/BoostRoutesTests.swift`, `Tests/RainbrookCoreTests/BoostSheetTextTests.swift`
- Changed: `Rainbrook/Core/BoostHistory.swift`, `Tests/RainbrookCoreTests/BoostHistoryTests.swift`,
  `Rainbrook/BoostHistoryView.swift` (only the call of the result word, if the name changes)

## Do not touch

- All documents and `project.pbxproj`.
- The views, except the one call in `BoostHistoryView.swift`. Task 020 changes the views.

## Constraints

### `BoostRoutes`

- `BoostRoutes(shares:)` takes the shares of `ManualBoostPreview`. It gives:
  - `segments`: each recipient with a percentage above 0, in the sequence of R-ROUTES-1 item 3, with the "Other"
    segment of item 4. A segment has its fraction of the bar, a fee flag and an `isOther` flag.
  - `accessibilityName`: each recipient with its percentage, and "fee" for a fee (R-ROUTES-1 item 8).
  - `namesLine`: the text of R-ROUTES-2 items 2 to 4.
  - `groups`: **Recipients**, then **Fees** (R-ROUTES-3 items 2 and 4). Each group has its rows and the empty text
    "No recipients." or "No fees.".
  - A row has the name (R-ROUTES-4 item 2), the fee flag, the short address and the full address. It also has the
    fraction of its split bar and the texts of the percentage, the sats, the type and the shares. A fee row also has
    the text "N % of the total".
- A recipient with 0 sats after the rounding still has its row (ADR 0036 §The split).

### `BoostSheetText`

- One static function for each text of §Operator choices. These are the main button, the estimate and the footer of
  **Payments**. They are also the Auto-boost settings value, the override row title and value, and the footers of
  items 56 and 58. The footers are the texts of ADR 0040 items 56 and 58, word for word.

### `BoostHistoryText`

- `resultLine(for:)` gives the line of item 57. `label(for:)` gives the words of item 58.
- Delete `summary(for:)` and its tests if no caller stays after task 020. Task 019 keeps it, because
  `BoostHistoryView` still calls it. Task 020 removes the caller.

### All code

- Swift 6 language mode with strict concurrency. `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BoostRoutesTests`: the example of R-ROUTES-2 item 3 gives its names line. Recipients of 40, 25, 15, 10, 6 and 4
   with no fee give that line. The fee of a split is in **Fees** and its segment has the fee flag.
2. `BoostRoutesTests`: the "Other" rule of R-ROUTES-1 item 4. A split with 25 equal recipients gives 20 named
   segments and one "Other". A split where one recipient is not named gives no "Other".
3. `BoostRoutesTests`: a node key row gives the short address of R-ADDRESS-1, and a Lightning address row gives
   the full address. A row with no name shows the address as the name. The names line shows only the part before
   "@" of a Lightning address name.
4. `BoostRoutesTests`: the percentage text "33.3 %", the sats text "42.75", the type texts and "Shares: 1 of 3".
5. `BoostSheetTextTests`: each text of §Operator choices, with one payment and with more than one payment.
6. `BoostHistoryTests`: the three result lines of item 57 with the sequence of checks, and the words of item 58.
7. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

Task 020 has the visual criteria.

## Escalation

Stop and report, with no further change, in these conditions:

- `shortAddress(text:)` is not in the binding of `Vendor/musicindex-ffi`.
- A rule of R-ROUTES needs a value that §Operator choices does not give.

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
