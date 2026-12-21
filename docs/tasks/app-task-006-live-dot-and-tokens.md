# App task 006: The live dot, the copy of `tokens.json` and its check

- Decision: [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The player screen items 5 and 6, and
  §Open points. [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §A live item item 3 and §The shared interface
  rules. musicindex ADR 0032 R-DOT-2 owns the copy and its check. musicindex ADR 0045 R-LIVE-1 and ADR 0067 items 39
  to 48 own the red.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 4, step A.
- Depends on: no task. App task 002 runs at the same time. The two tasks change different files.
- Operator choice by the main session, 2026-12-04: this task makes the dot and its check, and no screen uses the
  dot in this task. App task 004 puts the dot on the Live tab and on the player of a live item. The plan put the use first and
  the dot after it. The dot has no dependency, so it moves to step A.
- Operator choice by the main session, 2026-12-04: the dot does not pulse. So Reduce Motion changes nothing
  (musicindex ADR 0068 R-A11Y-1).
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

Rainbrook keeps a copy of `tokens.json` of musicindex-assets. Core gives the size of the dot and the two live
colors as constants. A Core test compares the constants with the copy. `scripts/check.sh` compares the copy with
musicindex-assets. A SwiftUI view shows the live dot followed by the words **Live now**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Copy check of a shared file | extend | scripts/check.sh | Add a second `cmp` step in the form of the amount case file step. |
| Test vectors folder | reuse | Tests/RainbrookCoreTests/Vectors | The copy goes in `Vectors/musicindex-assets/`. The test target already holds `Vectors` as a resource. |
| Live dot values | new | Rainbrook/Core/LiveDotStyle.swift | Searched Rainbrook/, Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type keeps a token value. musicindex-lib has no Swift code. |
| Live dot view | new | Rainbrook/LiveDot.swift | Searched Rainbrook/ on 2026-12-04. No view shows a dot or the words Live now. |

## Files to read

- `docs/adr/0035-transport-seek-and-the-hls-window.md` §The player screen
- `~/build/musicindex/docs/adr/0032-the-type-dot-is-one-shared-marker.md`
- `~/build/musicindex-assets/tokens/tokens.json`: `entity.dark.live`, `entity.light.live` and `shape.type-dot`
- `scripts/check.sh`, `Package.swift` (the resources of the test target)
- `Tests/RainbrookCoreTests/LiveTabTests.swift` for the form of a `Bundle.module` read

## Files to change

- `Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json` (new, a byte copy)
- `Rainbrook/Core/LiveDotStyle.swift` (new)
- `Tests/RainbrookCoreTests/LiveDotStyleTests.swift` (new)
- `Rainbrook/LiveDot.swift` (new)
- `scripts/check.sh`: one new step only

## Do not touch

- All documents, `project.pbxproj`, each other file in `Rainbrook/`, and `Package.swift` unless the test target
  cannot read the new folder. If `Package.swift` must change, stop and report.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// musicindex ADR 0032 R-DOT-2: the values of `tokens.json` that Rainbrook uses.
public enum LiveDotStyle {
    /// `shape.type-dot.size-px`, in points.
    public static let sizePoints: Double = 8
    /// `color.entity.dark.live`.
    public static let darkHex = "#ff453a"
    /// `color.entity.light.live`.
    public static let lightHex = "#d70015"
    /// The red, green and blue parts of a "#rrggbb" text, from 0 to 1. Nil for another form.
    public static func rgb(_ hex: String) -> (red: Double, green: Double, blue: Double)?
}
```

Use the JSON paths that `tokens.json` has. If a path in the comments above is not correct, use the correct path and
report it.

## Constraints

- The copy has the same bytes as `~/build/musicindex-assets/tokens/tokens.json`. Use `cp`.
- The new step of `scripts/check.sh` comes after the amount case file step. It reads
  `${MUSICINDEX_ASSETS:-$root/../../musicindex-assets}/tokens/tokens.json`. When that file is missing, the step fails
  with a message that tells the person to clone musicindex-assets next to the xcode folder or to set
  `MUSICINDEX_ASSETS`. When the bytes differ, the message is:
  `musicindex ADR 0032 R-DOT-2: the tokens.json copy differs from musicindex-assets. Copy tokens/tokens.json of musicindex-assets to Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json again, then update Rainbrook/Core/LiveDotStyle.swift.`
- `LiveDotStyleTests` reads the copy with `Bundle.module` and compares `sizePoints`, `darkHex` and `lightHex` with it.
  Each failure message names musicindex ADR 0032 R-DOT-2 and tells the person to change `LiveDotStyle.swift`.
- `LiveDot` is a view with an `HStack` of a circle of `LiveDotStyle.sizePoints` and the text **Live now**. The circle
  uses `darkHex` in dark mode and `lightHex` in light mode, from `@Environment(\.colorScheme)`. The text uses the
  primary style, not red, so the color is never the only sign (musicindex ADR 0068 R-STATUS-1). The circle is hidden
  from VoiceOver, and VoiceOver reads "Live now". The dot does not pulse.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `LiveDotStyleTests`: the three constants agree with the copy. `rgb("#ff453a")` gives 1, 69/255 and 58/255.
   `rgb("ff453a")` and `rgb("#ff45")` give nil.
2. A change of one byte in the copy makes `scripts/check.sh` fail at the new step with the message above. The main
   session checks this by hand in the review and restores the copy.
3. `swift test --build-system native` passes.
4. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

App task 004 puts the dot on a screen. Its packet lists the visual checks of the dot.

## Escalation

Stop and report, with no further change, in these conditions:

- `tokens.json` has no live color or no dot size at the paths of the API comments, and no other path gives them.
- The test target cannot read the new folder without a change of `Package.swift`.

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
