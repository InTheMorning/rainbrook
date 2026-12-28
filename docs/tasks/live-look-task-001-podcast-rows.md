# Live look task 001: The rows of the segment Podcasts

- Decision: musicindex ADR 0140 R-LIVETAB-5 (`../../musicindex/docs/adr/`). The operator accepted it on 2026-12-28.
- Mockup: `../../musicindex-research/research_notes/ui-design/mockups/live-podcasts/iphone.png`, frame "C1 corrected".
- Operator choice, 2026-12-28, relayed by the orchestrator: **Add** and **Added** are plain glyphs with no circle.

## Goal

A row of **Podcasts** gives its full width to the title and the show name. A listener can open the show page from it.

## Requirements

1. `LiveRowControls` selects the look of a row. **Podcasts** has icons, **Music** has the words, and the other live rows
   have only the play action.
2. The row follows R-LIVETAB-5 items 1 to 6, 8 and 9. The two looks use the same `add()` function and the same bell.
3. The symbols are `play.fill` in a filled circle, `bell`, `bell.fill`, `plus`, `checkmark` and `chevron.forward`.
4. The fixture `-RainbrookUITestLiveReminders` answers `/podcast/v1/live-items` with one live row and two upcoming
   rows. One upcoming row is explicit. It shows after a change of **Show explicit content** to on.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Live row | extend | Rainbrook/LiveView.swift | It gets the second look. |
| Bell | reuse | Rainbrook/LiveBell.swift | It has the two states and the target of 44 points. |
| Explicit mark | reuse | Rainbrook/ExplicitMark.swift | It puts the mark after the title. |
| Live dot | reuse | Rainbrook/LiveDot.swift | It has the dot and the words. |
| Artwork | reuse | Rainbrook/Artwork.swift | It takes the size of 56 points. |
| Show route | reuse | Rainbrook/Core/BrowserRoute.swift | `BrowserRoute.feed` gives the show page. |
| UI test data | extend | Rainbrook/Core/UITestIndexHTTP.swift | It gets the podcast rows. |

## Session choices

Each choice is open for the operator.

- Only the show name with its chevron opens the show page. Its target is at least 44 points high, and it goes over the
  lower part of the title line. A tap on the remaining part of a live row plays. This is the recommendation of the open
  point of ADR 0140.
- A tap on **Added** does nothing. It does not play the row.
- The play glyph is dark in the dark theme, because the token `onAccent` gives that color. The mockup has white.
- The link has the token `accent`. The mockup has a lighter blue.
- The start time keeps the crate text, such as "Today 8:58 AM · in 40 min". The mockup has no "in 40 min".
- A row with no feed title has no link.

## Mechanical acceptance criteria

1. The fixture gives the live row and the upcoming row in the group `podcast`, and the crate hides the explicit row with
   no saved filter (`UITestLaunchDataTests`).
2. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual acceptance criteria

These checks are open for the operator on an iPhone.

1. The rows agree with the mockup in the light and dark themes, with the bell on and the station added.
2. At an accessibility text size, the controls are below the third line, and no text is cut.
3. A tap on the show name opens the show page from **Live now** and from **Starting soon**.
4. VoiceOver reads the show name as a link, and it reads **Add** and **Added** with the feed title.
