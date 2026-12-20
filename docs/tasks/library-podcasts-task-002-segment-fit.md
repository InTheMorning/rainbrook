# Library Podcasts Task 002: The Segment Row Fits At The Default Text Size

Owner: musicindex ADR 0151 R-LIBPOD-1, Rainbrook ADR 0041 item 7 and ADR 0046 item 6.

Status: done.

## Goal

At the default text size, the five Library segments fit on a 375 pt phone and on a 402 pt phone. The row does not
scroll. The row scrolls only at a larger Dynamic Type size, where the labels do not fit.

## Cause

`LibraryPresentation.segmentsFit` accepts a row only when each label fits at full size, with 2 × 4 pt of space.
The fixed row of `SegmentedControl` lets a label shrink to a scale of 0.75 (`minimumScaleFactor(0.75)`, ADR 0041
item 7). The measure does not use that scale. At 402 pt, the widest label had a margin of 1 pt in the core test, and
the real semibold width is larger. Thus the row scrolled.

Operator choice, 2026-12-20, relayed by the orchestrator: the row must fit at 375 pt and at 402 pt at the default
text size. Android shows all five segments.

## Changes

1. `Rainbrook/Core/ColorTokens.swift`: add `segmentedMinimumLabelScale: Double = 0.75` next to the other segmented
   tokens, with a short comment that cites ADR 0041 item 7.
2. `Rainbrook/SegmentedControl.swift`: the third option of the `ViewThatFits` in `label(_:fixedWidths:)` uses
   `.minimumScaleFactor(ColorTokens.segmentedMinimumLabelScale)` in place of the literal 0.75.
3. `Rainbrook/Core/LibraryPresentation.swift`: `segmentsFit` uses the widest label times
   `segmentedMinimumLabelScale`, plus `2 * segmentedMinimumLabelSpace`, for the segment width. Update its doc
   comment: the row fits when each label fits at the smallest scale of the fixed row.
4. `Tests/RainbrookCoreTests/LibrarySegmentTests.swift`: replace `testLibrarySegmentWidthsAt375And402Points` with
   these tests. The row width is the screen width minus `2 * 16` (the page padding) minus
   `2 * ColorTokens.segmentedTrackSpace`, as in `SegmentedControl.labelsNeedScroll`.
   - At the default size, use label widths with a margin above the real semibold 15 pt widths:
     `[52, 64, 48, 62, 70]` (Artists, Releases, Tracks, Playlists, Podcasts). The row fits at 375 pt and at 402 pt.
   - At a large accessibility size, use the same widths times 2. The row does not fit at 375 pt or at 402 pt.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Segment fit measure | extend | Rainbrook/Core/LibraryPresentation.swift | The measure uses the scale of the fixed row. |
| Segmented control | extend | Rainbrook/SegmentedControl.swift | The literal scale becomes a token. |
| Segmented tokens | extend | Rainbrook/Core/ColorTokens.swift | The scale is a dimension of the control. |

## Acceptance Criteria

Mechanical:

1. `swift build --build-tests` passes, and the two new tests pass.
2. The literal 0.75 does not occur in `SegmentedControl.swift`.

Visual, by the main session: a screenshot of the Library at 375 pt with the default text size shows all five
segments with no fade.

## Rules For The Delegate

- Write code comments in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave the change in the working tree.
- `/tmp` is a RAM disk. Put build output in `.build/`.

## Result

- ChatGPT (`gpt-6-luna -e high`) wrote the change. The main session read the diff.
- Gate: 596 tests, all checks passed. The app builds.
- iPhone SE (3rd generation), 375 × 667 pt, default text size: the Library shows all five segments with no fade.
  "Releases" and "Podcasts" shrink a little. Screenshot: `.build/library-segments-375.png`.
