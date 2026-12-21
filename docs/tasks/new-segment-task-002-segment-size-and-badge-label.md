# New Segment Task 002: One Label Size In The Segment Row, And The Badge Label

Owner: musicindex ADR 0155 R-NEW-1 item 2 and R-NEW-7 item 5. The orchestrator session sent the two defects on
2026-12-20 after Rainbrook commit `6c4caac`.

Status: done.

## Defects

1. The Library has six segments. On a phone of 402 points, the labels "Releases" and "Podcasts" are smaller than
   the other labels. Cause: `LibraryPresentation.segmentsFit` in `Rainbrook/Core/LibraryPresentation.swift`
   accepts a row when each label fits at `ColorTokens.segmentedMinimumLabelScale`. The fixed row then shrinks the
   long labels (`minimumScaleFactor` in `Rainbrook/SegmentedControl.swift`).

   Correction: `segmentsFit` accepts the row only when the widest label fits at full size, with
   `2 * ColorTokens.segmentedMinimumLabelSpace`, in each of the equal segments. Else the row scrolls sideways, as
   the Android app does (ADR 0155 R-NEW-1 item 2). Correct the doc comment of the function. Change the cases in
   `Tests/RainbrookCoreTests/LibrarySegmentTests.swift` to the new rule, and add one case: six labels with the
   widths of the Library labels on a row of 370 points do not fit.

2. VoiceOver reads the Library tab badge as "2 items". The crate gives `lists.new.badgeLabel`, for example
   "2 new items". In `Rainbrook/RootView.swift`, give `badgeLabel` to the Library tab as its accessibility value,
   if SwiftUI allows it. Try `.accessibilityValue(...)` on the `Label` of `.tabItem`. If the SDK gives an API for
   the badge text of a tab, use it. Do not use a UIKit appearance proxy or a search of the view tree. If no API
   gives the value, leave the code as it is and write the limit in the Result section.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Segment fit rule | extend | Rainbrook/Core/LibraryPresentation.swift | The rule uses the full label size. |
| Segment row | reuse | Rainbrook/SegmentedControl.swift | It already scrolls when the rule says that the labels do not fit. |
| Tab bar | extend | Rainbrook/RootView.swift | The accessibility value of the Library tab. |

## Checks

- Run `scripts/check.sh` from the repository root with
  `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1`. It must print "All checks passed".
- Do not run the simulator. The main session examines the screen. Do not commit. Do not stage `.claude/`.
- Write comments and prose in ASD-STE100 (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Delete your temporary files.

## Result

The segment fit rule uses the full label width and the minimum space on each side. The tests cover the fit boundary
and six Library labels in 370 points. The Library tab label gets the badge accessibility value from the crate.
The iOS build accepts the modifier. A device check must examine what VoiceOver reads.

`scripts/check.sh` passed with 616 core tests and the iOS build. There was no simulator test.
