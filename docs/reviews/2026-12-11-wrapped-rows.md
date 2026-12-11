# Wrapped Rows At The Accessibility Text Sizes

Date: 2026-12-11. Owner of the rule: ADR 0044 item 51.

The shared label `LibraryItemLabel` shows its complete text at an accessibility text size. Each wrapper of the label
gets the change. At these sizes, the button **Follow** is below the row content (`FollowableRow`). The simulator `p3` ran the build with recorded answers of the index.

## Agent Checks

"First" is the size `accessibility-medium`. "Largest" is `accessibility-extra-extra-extra-large`.

| Screen | First, Light | First, Dark | Largest, Light | Largest, Dark |
| --- | --- | --- | --- | --- |
| **Tracks** tab | passed | [passed](2026-12-11-wrapped-rows/tracks-first-dark.png) | [passed](2026-12-11-wrapped-rows/tracks-largest-light.png) | passed |
| **Releases** tab | [passed](2026-12-11-wrapped-rows/releases-first-light.png) | passed | passed | passed |
| **Artists** tab | passed | [passed](2026-12-11-wrapped-rows/artists-first-dark.png) | passed | [passed](2026-12-11-wrapped-rows/artists-largest-dark.png) |
| Search, tracks | [passed](2026-12-11-wrapped-rows/search-first-light.png) | [passed](2026-12-11-wrapped-rows/search-first-dark.png) | [passed](2026-12-11-wrapped-rows/search-largest-light.png) | [passed](2026-12-11-wrapped-rows/search-largest-dark.png) |
| Search, releases | [passed](2026-12-11-wrapped-rows/search-releases-first-light.png) | [passed](2026-12-11-wrapped-rows/search-releases-first-dark.png) | [passed](2026-12-11-wrapped-rows/search-releases-largest-light.png) | [passed](2026-12-11-wrapped-rows/search-releases-largest-dark.png) |
| Library, **Tracks** | [passed](2026-12-11-wrapped-rows/library-tracks-first-light.png) | passed | [passed](2026-12-11-wrapped-rows/library-tracks-largest-light.png) | [passed](2026-12-11-wrapped-rows/library-tracks-largest-dark.png) |
| Release page | [passed](2026-12-11-wrapped-rows/release-first-light.png) | [passed](2026-12-11-wrapped-rows/release-first-dark.png) | [passed](2026-12-11-wrapped-rows/release-largest-light.png) | passed |
| Search row with **Follow** | [passed](2026-12-11-wrapped-rows/follow-first-light.png) | [passed](2026-12-11-wrapped-rows/follow-first-dark.png) | [passed](2026-12-11-wrapped-rows/follow-largest-light.png) | [passed](2026-12-11-wrapped-rows/follow-largest-dark.png) |
| Curator page rows with **Follow** | [passed](2026-12-11-wrapped-rows/curator-first-light.png) | [passed](2026-12-11-wrapped-rows/curator-first-dark.png) | [passed](2026-12-11-wrapped-rows/curator-largest-light.png) | [passed](2026-12-11-wrapped-rows/curator-largest-dark.png) |
| Playlist page | not examined | not examined | [passed](2026-12-11-wrapped-rows/playlist-largest-light.png) | not examined |
| **Up Next** | not examined | not examined | [passed](2026-12-11-wrapped-rows/queue-largest-light.png) | not examined |

- The Library also passed with **Artists**, with **Releases** as rows and with the selection mode, at the largest size
  in Light.
- At the usual size, no row of the **Tracks** tab changed. Below the status bar, 11 pixels of the tab bar differ by 1
  of 255 color levels
  ([before](2026-12-11-wrapped-rows/usual-before.png), [after](2026-12-11-wrapped-rows/usual-after.png)).
- **Follow** and **Following** each show on one line at the largest size, in the Search row
  ([Following](2026-12-11-wrapped-rows/following-largest-light.png)) and in the curator row. The snapshot gives
  the link and the button as separate controls. The button is 75 points high at the largest size. Before the change,
  the name broke into "An/ge/ls/Ju/nk" ([screenshot](2026-12-11-wrapped-rows/follow-largest-before.png)).
- At the usual size, the rows with **Follow** did not change. The old and the new build ran the same steps. The Search
  list has 0 changed pixels below the status bar ([before](2026-12-11-wrapped-rows/follow-usual-before.png),
  [after](2026-12-11-wrapped-rows/follow-usual-after.png)). The rows of the curator page also have 0 changed
  pixels ([before](2026-12-11-wrapped-rows/curator-usual-before.png),
  [after](2026-12-11-wrapped-rows/curator-usual-after.png)). These two images show
  only the rows.
- The button **Follow** in the header of a curator page keeps its text on one line in the two states. It did not change.
- The letter rail of **Artists** passed at the largest size. A tap on M, K, Q and Z put the heading at the top. A
  scroll up after the jump to M showed the earlier artists in the correct sequence.
- The release page had a test answer with 12 copies of one track, to show numbers with two digits.

## Independent Review

ChatGPT (`gpt-6-astra`) found no defect in the app. It found two points, and this change corrects them:

- The guard in `ItemRowTests` did not examine the duration. It does now.
- The first text of this review said that no pixel changed at the usual size. The text above gives the exact count.

A second run of the same model examined the change for **Follow**. It found no change at the usual size and these
three points:

- The guard for `FollowableRow` did not examine the vertical layout. It does now. A test with a horizontal layout
  fails.
- This review gave a pixel count that its images do not show. The count is removed.
- A row separator can have an incorrect edge after a change of the text size. This point stays open (see below).

## Open Points

- At an accessibility text size, VoiceOver reads the duration before the Library state. The visual sequence is the
  same. At a usual size, the sequence did not change. Orchestrator choice, 2026-12-11: this sequence is acceptable.
- These defects were there before the two changes. The orchestrator session shows the first three to the operator:
  - The labels of the five result tabs of Search are cut ("Relea…").
  - The icons of the Library selection bar overlap at the largest size.
  - **Select** breaks into "Se-/lect" on a release page and on a playlist page at the largest size.
  - The clear button of the Search field is wider than the field edge at the largest size.
  - The top of the title **Search** can be partly cut at the largest size.
- A word that is wider than its column breaks between two letters with no hyphen. An example is "Courag/e" on the
  playlist page at the largest size.
- If the text size changes while a curator page is open, one row separator can start at an incorrect edge. The
  separators are correct when the page opens again.
- No phone narrower than 402 points was examined. On such a phone, the text of **Follow** can become smaller before it
  is cut.
- The visual checks on an iPhone are open (ADR 0044 §Visual).
